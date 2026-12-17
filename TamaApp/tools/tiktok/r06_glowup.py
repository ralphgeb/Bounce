"""Reel 6: "the Kibi glow up is real". The bunny's life as instant photos snapping onto a pile, from egg
to Wise Elder (the real stage times from the game), then the whole line-up."""
import math
from PIL import Image, ImageDraw
import kit, loc, fx
from kit import W, H, FPS, INK, INK2, YELLOW, WHITE, PINK, LILAC, MINT, ease, back, lerp, clamp

S = {
    "hook": {"en": "the Kibi glow up is real", "ja": "Kibiの成長っぷりがすごい", "ko": "Kibi 성장 과정 실화임", "zh": "Kibi的成长逆袭是真的",
             "es": "el glow up de Kibi es real", "pt": "o glow up do Kibi é real", "fr": "le glow up Kibi est réel",
             "de": "der Kibi-Glow-up ist echt", "ar": "تحوّل Kibi حقيقي"},
    "egg": {"en": "minute 0", "ja": "0分目", "ko": "0분", "zh": "第0分钟", "es": "minuto 0", "pt": "minuto 0", "fr": "minute 0",
            "de": "Minute 0", "ar": "الدقيقة 0"},
    "baby": {"en": "minute 2", "ja": "2分目", "ko": "2분", "zh": "第2分钟", "es": "minuto 2", "pt": "minuto 2", "fr": "minute 2",
             "de": "Minute 2", "ar": "الدقيقة 2"},
    "child": {"en": "hour 3", "ja": "3時間目", "ko": "3시간", "zh": "第3小时", "es": "hora 3", "pt": "hora 3", "fr": "heure 3",
              "de": "Stunde 3", "ar": "الساعة 3"},
    "teen": {"en": "day 2", "ja": "2日目", "ko": "2일째", "zh": "第2天", "es": "día 2", "pt": "dia 2", "fr": "jour 2", "de": "Tag 2",
             "ar": "اليوم 2"},
    "adult": {"en": "day 4", "ja": "4日目", "ko": "4일째", "zh": "第4天", "es": "día 4", "pt": "dia 4", "fr": "jour 4", "de": "Tag 4",
              "ar": "اليوم 4"},
    "senior": {"en": "day 10", "ja": "10日目", "ko": "10일째", "zh": "第10天", "es": "día 10", "pt": "dia 10", "fr": "jour 10",
               "de": "Tag 10", "ar": "اليوم 10"},
    "c_egg": {"en": "an *egg.", "ja": "*タマゴ。", "ko": "*알.", "zh": "*一颗蛋。", "es": "un *huevo.", "pt": "um *ovo.", "fr": "un *œuf.",
              "de": "ein *Ei.", "ar": "*بيضة."},
    "c_baby": {"en": "*potato.", "ja": "*おいも。", "ko": "*감자.", "zh": "*小土豆。", "es": "*papita.", "pt": "*batatinha.",
               "fr": "*patate.", "de": "*Kartoffel.", "ar": "*بطاطس."},
    "c_child": {"en": "gremlin *era.", "ja": "*いたずら期。", "ko": "*말썽쟁이 시절.", "zh": "*捣蛋鬼|时期。", "es": "era *traviesa.",
                "pt": "fase *pestinha.", "fr": "ère *petit monstre.", "de": "*Gremlin-Phase.", "ar": "مرحلة *الشقاوة."},
    "c_teen": {"en": "emo *phase.", "ja": "*反抗期。", "ko": "*사춘기.", "zh": "*叛逆期。", "es": "fase *emo.", "pt": "fase *emo.",
               "fr": "phase *emo.", "de": "*Emo-Phase.", "ar": "مرحلة *الإيمو."},
    "c_adult": {"en": "main *character.", "ja": "*主人公。", "ko": "*주인공.", "zh": "*主角|登场。", "es": "*protagonista.",
                "pt": "*protagonista.", "fr": "*perso principal.", "de": "*Hauptfigur.", "ar": "*البطل."},
    "c_senior": {"en": "*legend.", "ja": "*伝説。", "ko": "*전설.", "zh": "*传奇。", "es": "*leyenda.", "pt": "*lenda.", "fr": "*légende.",
                 "de": "*Legende.", "ar": "*أسطورة."},
    "zero": {"en": "(zero care mistakes)", "ja": "（お世話ミスゼロ）", "ko": "(돌봄 실수 0번)", "zh": "（零照顾失误）",
             "es": "(cero errores de cuidado)", "pt": "(zero erros de cuidado)", "fr": "(zéro erreur de soin)",
             "de": "(null Pflegefehler)", "ar": "(صفر أخطاء رعاية)"},
    "line": {"en": "same bunny. *glow up.", "ja": "全部|同じ|うさぎ。|*大変身。", "ko": "같은 토끼. *대변신.", "zh": "同一只兔子。|*大变身。",
             "es": "el mismo conejo. *glow up.", "pt": "mesmo coelho. *glow up.", "fr": "même lapin. *glow up.",
             "de": "derselbe Hase. *Glow-up.", "ar": "نفس الأرنب. *تحوّل."},
    "end1": {"en": "Hatch it. Raise it. Watch it grow.", "ja": "かえして、育てて、見守ろう。", "ko": "부화시키고, 키우고, 지켜보세요.",
             "zh": "孵化、养育、看它长大。", "es": "Incúbala. Críala. Mírala crecer.", "pt": "Choque. Crie. Veja crescer.",
             "fr": "Fais-le éclore. Élève-le. Regarde-le grandir.", "de": "Ausbrüten. Großziehen. Wachsen sehen.",
             "ar": "فقّسه. ربّه. شاهده يكبر."},
    "end2": {"en": "5 life stages in real time.", "ja": "リアルタイムで5つの成長段階。", "ko": "실시간으로 5단계 성장.", "zh": "实时经历5个成长阶段。",
             "es": "5 etapas de vida en tiempo real.", "pt": "5 fases da vida em tempo real.", "fr": "5 étapes de vie en temps réel.",
             "de": "5 Lebensphasen in Echtzeit.", "ar": "5 مراحل حياة بالوقت الحقيقي."},
}

SP = "rabbit"
# (key, stage, mood, hat, background colour)
SNAPS = [("egg", None, None, None, (220, 236, 250)), ("baby", "baby", "happy", None, (255, 228, 236)),
         ("child", "child", "happy", None, (255, 240, 200)), ("teen", "teen", "idle", None, (210, 200, 240)),
         ("adult", "adult", "happy", "hat_bow", (205, 240, 225)), ("senior", "senior", "happy", "hat_sage", (255, 236, 180))]
T0, STEP = 0.5, 1.45
LINEUP = T0 + STEP * len(SNAPS) + 0.6     # 9.8
END_AT = LINEUP + 2.6
LENGTH = END_AT + 3.0
SHEET = [0.2, 0.6, 1.2, 2.1, 2.6, 3.6, 4.1, 5.0, 5.6, 6.4, 7.1, 7.6, 8.3, 9.0, 9.9, 10.6, 11.6, 13.5]
_cache = {}


def setup():
    _cache.clear()


def snap_time(n):
    return T0 + n * STEP + (0.3 if n == 5 else 0)


def polaroid(n):
    if n in _cache:
        return _cache[n]
    key, stage, mood, hat, bg = SNAPS[n]
    pw, ph = 720, 860
    im = Image.new("RGBA", (pw + 24, ph + 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((12, 24, pw + 12, ph + 24), 26, fill=(20, 26, 50, 90))
    d.rounded_rectangle((0, 0, pw, ph), 26, fill=(255, 252, 244), outline=INK, width=8)
    d.rectangle((50, 50, pw - 50, 690), fill=bg)
    for y in range(70, 690, 40):                       # pixel dots
        for x in range(70, pw - 50, 40):
            d.rectangle((x, y, x + 6, y + 6), fill=tuple(max(0, c - 14) for c in bg))
    if stage:
        p = kit.pet(SP, mood, hat, 26, stage)
        im.paste(p, (int(pw / 2 - p.width / 2), int(670 - p.height)), p)
    else:
        e = kit.icon("egg", 26)
        im.paste(e, (int(pw / 2 - e.width / 2), int(660 - e.height)), e)
    label = loc.tr(S, key)
    f = kit.font(76)
    tw = d.textlength(label, font=f)
    d.text((pw / 2 - tw / 2, 715), label, font=f, fill=INK)
    _cache[n] = im
    return im


def rotated(n, ang):
    k = (n, round(ang, 1))
    if k not in _cache:
        _cache[k] = polaroid(n).rotate(ang, Image.BICUBIC, expand=True)
    return _cache[k]


def frame(i):
    t = i / FPS
    if t >= END_AT:
        return kit.end_card(t - END_AT, loc.tr(S, "end1"), loc.tr(S, "end2"), free=loc.free(),
                            pets=[("rabbit", "hat_bow"), ("unicorn", None), ("fox", "hat_witch"), ("chick", "hat_flower"),
                                  ("dog", "hat_cap")])
    if t >= LINEUP:
        return lineup(t)
    im = kit.sky((255, 226, 236), (255, 238, 244))
    cur = max([n for n in range(len(SNAPS)) if snap_time(n) <= t] or [-1])
    if cur == 5:
        fx.rays(im, t, W / 2, 1100, clamp((t - snap_time(5)) / 0.3), ((255, 230, 150), (255, 250, 220)))
    for n in range(cur + 1):
        a = t - snap_time(n)
        ang = [-7, 6, -4, 8, -6, 0][n]
        p = rotated(n, ang)
        if n == cur:
            s = lerp(1.6, 1.0, ease(clamp(a / 0.22)))
            ox = lerp(0, 0, 1)
            if s != 1:
                p = p.resize((int(p.width * s), int(p.height * s)), Image.BILINEAR)
            im.paste(p, (int(W / 2 - p.width / 2), int(1110 - p.height / 2)), p)
        elif n >= cur - 2:
            off = (cur - n) * 40
            im.paste(p, (int(W / 2 - p.width / 2 + (off if n % 2 else -off)), int(1110 - p.height / 2 - off)), p)
    if cur >= 0:
        key = SNAPS[cur][0]
        ws, strong = loc.words(S, "c_" + key)
        kit.words(im, t, snap_time(cur) + 0.15, ws, 420, kit.fit(" ".join(ws), 130, 1900), strong, 0.16)
        if cur == 5 and t >= snap_time(5) + 0.5:
            z = loc.tr(S, "zero")
            kit.pill(im, loc.app("sage"), W / 2, 1620, 54, fill=YELLOW)
            kit.outlined(im, z, W / 2, 1740, kit.fit(z, 52, 900), WHITE)
            cozy_sparkle(im, t)
    if t < T0 + STEP * 1.6:
        kit.tiktok_box(im, [loc.tr(S, "hook")], 150, 54)
    for n in range(len(SNAPS)):
        if 0 <= t - snap_time(n) < 0.12:
            im = Image.blend(im, Image.new("RGB", (W, H), WHITE), 0.8 * (1 - (t - snap_time(n)) / 0.12))
    return im


def cozy_sparkle(im, t):
    for k, (x, y) in enumerate([(150, 700), (880, 760), (120, 1400), (920, 1450), (500, 560)]):
        if (int(t * 6) + k) % 3:
            fx.icon_at(im, "sparkle", x, y, 10)


def lineup(t):
    k = t - LINEUP
    im = kit.sky()
    d = ImageDraw.Draw(im)
    kit.grass(d, 1400)
    sizes = [(None, 7), ("baby", 9), ("child", 11), ("teen", 12), ("adult", 13), ("senior", 13)]
    widths = [16 * c for _, c in sizes]
    x, xs = (W - sum(widths) - 50) / 2, []
    for w_ in widths:
        xs.append(x + w_ / 2)
        x += w_ + 10
    for n, (stage, cell) in enumerate(sizes):
        a = back(clamp((k - n * 0.1) / 0.25), 2)
        if a <= 0:
            continue
        hop = abs(math.sin((k * 2.2 - n * 0.2) * math.pi)) * 26 if k > 0.8 else 0
        if stage:
            hat = SNAPS[n][3]
            p = kit.pet(SP, "happy", hat, cell, stage)
        else:
            p = kit.icon("egg_crack", cell)
        kit.paste_c(im, p, xs[n], 1410 - hop, a, a)
    ws, strong = loc.words(S, "line")
    kit.words(im, t, LINEUP + 0.3, ws, 560, kit.fit(" ".join(ws), 110, 1900), strong, 0.18)
    return im


def audio():
    m = kit.Mix(LENGTH)
    prog = [(60, [72, 76, 79]), (55, [71, 74, 79]), (57, [72, 76, 81]), (53, [72, 77, 81])]
    m.music(0, LENGTH - 3, 124, prog, 0.9)
    for n in range(len(SNAPS)):
        at = snap_time(n)
        m.add(at, kit.tone(1800, 0.05, 0.14, kind="noise"))          # shutter
        m.add(at + 0.04, kit.tone(600, 0.05, 0.1, kind="noise"))
        m.pop(at + 0.15, 72 + n * 3)
    m.fanfare(snap_time(5) + 0.05, 0.16)
    m.arp(LINEUP, [72, 76, 79, 84, 88, 91], 0.1, 0.1, dur=0.15)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)
