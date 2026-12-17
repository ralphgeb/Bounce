"""Reel 10: "the rarest flex in Kibi". A unicorn (1 in 1000 eggs) lives a whole life with a HUD
counting days and care mistakes; every close call gets saved just in time, mistakes stay at 0, and it
becomes a Wise Elder."""
import math
from PIL import Image, ImageDraw
import kit, loc, fx
from kit import W, H, FPS, INK, YELLOW, WHITE, CORAL, MINT, LILAC, ease, back, lerp, clamp

S = {
    "hook": {"en": "the rarest flex in Kibi", "ja": "Kibiでいちばんレアな自慢", "ko": "Kibi 최고 레어 자랑", "zh": "Kibi里最稀有的炫耀",
             "es": "el flex más raro de Kibi", "pt": "o flex mais raro do Kibi", "fr": "le flex le plus rare de Kibi",
             "de": "der seltenste Flex in Kibi", "ar": "أندر تفاخر في Kibi"},
    "rare": {"en": "1 in 1000 egg", "ja": "1000個に1個のタマゴ", "ko": "1000개 중 1개의 알", "zh": "千分之一的蛋", "es": "huevo 1 de 1000",
             "pt": "ovo 1 em 1000", "fr": "œuf 1 sur 1000", "de": "1-von-1000-Ei", "ar": "بيضة واحدة من 1000"},
    "day": {"en": "DAY", "ja": "日目", "ko": "일째", "zh": "天", "es": "DÍA", "pt": "DIA", "fr": "JOUR", "de": "TAG", "ar": "اليوم"},
    "mist": {"en": "mistakes", "ja": "ミス", "ko": "실수", "zh": "失误", "es": "errores", "pt": "erros", "fr": "erreurs", "de": "Fehler",
             "ar": "أخطاء"},
    "hungry": {"en": "hungry!", "ja": "おなかすいた！", "ko": "배고파!", "zh": "饿了！", "es": "¡hambre!", "pt": "fome!", "fr": "faim !",
               "de": "Hunger!", "ar": "جوعان!"},
    "poop": {"en": "uh oh", "ja": "あっ", "ko": "앗", "zh": "糟糕", "es": "ay no", "pt": "eita", "fr": "oh oh", "de": "oh oh", "ar": "أوه"},
    "sick": {"en": "sick!", "ja": "びょうき！", "ko": "아파!", "zh": "生病了！", "es": "¡enfermo!", "pt": "doente!", "fr": "malade !",
             "de": "krank!", "ar": "مريض!"},
    "saved": {"en": "saved", "ja": "セーフ", "ko": "세이프", "zh": "稳住", "es": "salvado", "pt": "salvo", "fr": "sauvé", "de": "gerettet",
              "ar": "أنقذ"},
    "body": {"en": "A whole life without a single care mistake", "ja": "一度もお世話ミスのない一生", "ko": "돌봄 실수 한 번 없는 평생",
             "zh": "一生零照顾失误", "es": "Toda una vida sin un solo error de cuidado", "pt": "Uma vida inteira sem nenhum erro de cuidado",
             "fr": "Toute une vie sans la moindre erreur de soin", "de": "Ein ganzes Leben ohne einen einzigen Pflegefehler",
             "ar": "حياة كاملة بدون أي خطأ رعاية"},
    "nobody": {"en": "almost *nobody gets here.", "ja": "*ほとんど誰も|ここまで来れない。", "ko": "*거의 아무도 못 해냄.", "zh": "*几乎没人|能做到。",
               "es": "casi *nadie llega aquí.", "pt": "quase *ninguém chega aqui.", "fr": "presque *personne n'y arrive.",
               "de": "fast *niemand schafft das.", "ar": "*تقريبًا لا أحد يصل هنا."},
    "could": {"en": "could *you?", "ja": "*あなたは|できる？", "ko": "*너는 할 수 있어?", "zh": "*你|能做到吗？", "es": "¿podrías *tú?",
              "pt": "e *você?", "fr": "et *toi ?", "de": "schaffst *du das?", "ar": "هل *تقدر أنت؟"},
    "end1": {"en": "Raise a legend.", "ja": "伝説を育てよう。", "ko": "전설을 키워 보세요.", "zh": "养出一个传奇。", "es": "Cría una leyenda.",
             "pt": "Crie uma lenda.", "fr": "Élève une légende.", "de": "Zieh eine Legende groß.", "ar": "ربِّ أسطورة."},
    "end2": {"en": "No care mistakes. No excuses.", "ja": "お世話ミスなし。言い訳なし。", "ko": "돌봄 실수 없이. 핑계 없이.", "zh": "零失误，零借口。",
             "es": "Sin errores. Sin excusas.", "pt": "Sem erros. Sem desculpas.", "fr": "Zéro erreur. Zéro excuse.",
             "de": "Keine Fehler. Keine Ausreden.", "ar": "بدون أخطاء. بدون أعذار."},
}

SP = "unicorn"
HATCH = 1.2
LIFE = (HATCH + 0.5, 9.4)            # the day counter runs 1 -> 16
DAYS = 16
# (time, problem key, icon, fix icon, mood)
CALLS = [(2.6, "hungry", "onigiri", "onigiri", "sad"), (4.5, "poop", "poop", "sponge", "idle"),
         (6.4, "sick", "thermo", "pill", "sick")]
ELDER = LIFE[1]
CARD = ELDER + 1.4
COULD = CARD + 1.9
END_AT = COULD + 1.6
LENGTH = END_AT + 3.0
SHEET = [0.3, 1.0, 1.5, 2.2, 2.8, 3.2, 4.0, 4.7, 5.2, 6.0, 6.6, 7.1, 8.6, 9.6, 10.4, 11.2, 13.0, 15.5]
GROUND = 1500


def setup():
    pass


def stage_at(t):
    if t < LIFE[0]:
        return "baby"
    k = (t - LIFE[0]) / (LIFE[1] - LIFE[0])
    return ["baby", "child", "teen", "adult", "adult", "senior"][min(5, int(k * 6))]


def hud(im, t):
    d = ImageDraw.Draw(im)
    day = 1 + int((DAYS - 1) * clamp((t - LIFE[0]) / (LIFE[1] - LIFE[0])))
    f = kit.font(60)
    pf = kit.pixel_font(84)
    for j, (lab, val, col) in enumerate([(loc.tr(S, "day"), str(day), WHITE), (loc.tr(S, "mist"), "0", MINT)]):
        x0 = 80 + j * 480
        d.rounded_rectangle((x0, 300, x0 + 440, 470), 36, fill=(40, 34, 80), outline=INK, width=8)
        d.text((x0 + 40, 318), lab, font=kit.font(44, b"Bold"), fill=(190, 180, 240))
        d.text((x0 + 40, 360), val, font=pf, fill=col)
    if t >= LIFE[0]:
        c = kit.icon("heart", 6)
        im.paste(c, (80 + 480 + 330, 370), c)


def frame(i):
    t = i / FPS
    if t >= END_AT:
        return kit.end_card(t - END_AT, loc.tr(S, "end1"), loc.tr(S, "end2"), free=loc.free(),
                            pets=[("unicorn", None), ("cat", "hat_sage"), ("penguin", "hat_santa"), ("bear", "hat_beanie"),
                                  ("rabbit", "hat_bow")])
    im = kit.sky((52, 42, 102), (64, 54, 120), 52)
    d = ImageDraw.Draw(im)
    if t >= ELDER:
        fx.rays(im, t, W / 2, GROUND - 300, clamp((t - ELDER) / 0.4), ((255, 220, 120), (200, 180, 255)), 16)
    kit.grass(d, GROUND, (120, 110, 200), (100, 92, 180))
    # The egg, then the hatch.
    if t < HATCH:
        wob = math.sin(t * 30) * (6 if t > 0.5 else 0)
        e = kit.icon("egg_crack" if t > 0.8 else "egg", 22)
        e = e.rotate(wob, Image.NEAREST)
        kit.paste_c(im, e, W / 2, GROUND + 10)
        fx.icon_at(im, "sparkle", W / 2 + 250, GROUND - 400 + math.sin(t * 6) * 20, 10)
        kit.pill(im, loc.tr(S, "rare"), W / 2, GROUND - 560, 52, fill=YELLOW)
    else:
        stage = stage_at(t) if t < ELDER else "senior"
        mood = "happy"
        call = None
        for c in CALLS:
            if c[0] <= t < c[0] + 1.3:
                call = c
        lift = 0
        if call and t < call[0] + 0.7:
            mood = call[4]
        elif t >= LIFE[0]:
            lift = abs(math.sin(t * math.pi * 2.1)) * 40
        hat = "hat_sage" if t >= ELDER else None
        cell = {"baby": 22, "child": 26, "teen": 30, "adult": 32, "senior": 25}[stage]
        s = back(clamp((t - HATCH) / 0.25), 2) if t < HATCH + 0.3 else 1
        sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(sh).ellipse((W / 2 - 200, GROUND - 14, W / 2 + 200, GROUND + 16), fill=(20, 10, 50, 90))
        im.paste(sh, (0, 0), sh)
        kit.paste_c(im, kit.pet(SP, mood, hat, cell, stage), W / 2, GROUND + 10 - lift, s, s)
        if call:
            a = t - call[0]
            if a < 0.7:                                       # the alert
                fx.icon_at(im, call[2], W / 2 + 300, GROUND - 520, 11, back(a / 0.15, 2))
                kit.outlined(im, loc.tr(S, call[1]), W / 2, 640, 96, CORAL, scale=1 + 0.3 * max(0, 1 - a / 0.1))
            else:                                             # fixed in time
                fx.icon_at(im, call[3], W / 2 + 300, GROUND - 520 - (a - 0.7) * 200, 11)
                kit.pill(im, loc.tr(S, "saved"), W / 2, 640, 56,
                         fill=MINT)
    if t < ELDER:
        hud(im, t)
    if t >= ELDER:
        k = t - ELDER
        if k >= 0.3:
            card(im, t, k - 0.3)
    if t < 2.4:
        kit.tiktok_box(im, [loc.tr(S, "hook")], 150, 54)
    if CARD <= t < COULD:
        ws, strong = loc.words(S, "nobody")
        kit.words(im, t, CARD, ws, 300, kit.fit(" ".join(ws), 104, 1900), strong, 0.16)
    if t >= COULD:
        ws, strong = loc.words(S, "could")
        kit.words(im, t, COULD, ws, 300, 140, strong, 0.2)
    if ELDER <= t < ELDER + 0.2:
        im = Image.blend(im, Image.new("RGB", (W, H), (255, 240, 200)), 0.9 * (1 - (t - ELDER) / 0.2))
    if HATCH <= t < HATCH + 0.15:
        im = Image.blend(im, Image.new("RGB", (W, H), WHITE), 0.8 * (1 - (t - HATCH) / 0.15))
    return im


def card(im, t, k):
    """The badge card, like the one the app shares."""
    a = back(clamp(k / 0.3), 1.8)
    cw, ch = 900, 340
    layer = Image.new("RGBA", (cw + 20, ch + 30), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    ld.rounded_rectangle((6, 22, cw + 6, ch + 22), 50, fill=INK)
    ld.rounded_rectangle((0, 0, cw, ch), 50, fill=(255, 246, 220), outline=INK, width=10)
    hat = kit.icon("hat_sage", 12)
    hx = 50 if not kit.RTL else cw - 50 - hat.width
    layer.paste(hat, (hx, int(ch / 2 - hat.height / 2)), hat)
    title = loc.app("sage")
    f = kit.font(kit.fit(title, 84, cw - 300))
    tw = ld.textlength(title, font=f)
    tx = (cw + hat.width + 60) / 2
    ld.text((tx - tw / 2, 50), title, font=f, fill=INK)
    body = loc.tr(S, "body")
    bf = kit.font(44, b"Bold")
    units = list(body) if kit.LANG in ("ja", "zh") else body.split(" ")
    join = "" if kit.LANG in ("ja", "zh") else " "
    lines, cur = [], ""
    for u in units:
        nxt = cur + join + u if cur else u
        if ld.textlength(nxt, font=bf) > cw - 280 and cur:
            lines.append(cur)
            cur = u
        else:
            cur = nxt
    lines.append(cur)
    for j, ln in enumerate(lines[:3]):
        bw = ld.textlength(ln, font=bf)
        ld.text((tx - bw / 2, 160 + j * 56), ln, font=bf, fill=(110, 96, 70))
    if a != 1:
        layer = layer.resize((max(1, int(layer.width * a)), max(1, int(layer.height * a))), Image.BILINEAR)
    im.paste(layer, (int(W / 2 - layer.width / 2), int(820 - layer.height / 2)), layer)
    for j, (x, y) in enumerate([(90, 640), (980, 660), (120, 1000), (950, 1010)]):
        if (int(t * 6) + j) % 3:
            fx.icon_at(im, "sparkle", x, y, 9)


def audio():
    m = kit.Mix(LENGTH)
    for j in range(8):
        m.add(0.5 + j * 0.08, kit.tone(160, 0.05, 0.06 + j * 0.01, kind="noise"))
    m.add(HATCH, kit.tone(kit.note(84), 0.12, 0.16, slide=0.6))
    m.arp(HATCH, [84, 88, 91, 96], 0.05, 0.1, dur=0.1)
    tense = [(57, [69, 72, 76]), (53, [69, 72, 77]), (55, [67, 71, 74]), (52, [68, 71, 76])]
    m.music(LIFE[0], ELDER, 140, tense, 0.85)
    for at, *_ in CALLS:
        m.add(at, kit.tone(kit.note(76), 0.1, 0.16))
        m.add(at + 0.12, kit.tone(kit.note(76), 0.1, 0.16))
        m.coin(at + 0.7, 0.14)
    for j in range(14):
        m.add(ELDER - 0.7 + j * 0.05, kit.tone(160, 0.04, 0.06 + j * 0.008, kind="noise"))
    m.fanfare(ELDER, 0.2)
    m.music(ELDER + 0.4, END_AT, 110, [(60, [72, 76, 79]), (65, [72, 77, 81]), (67, [71, 74, 79]), (60, [72, 76, 84])], 0.9)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)
