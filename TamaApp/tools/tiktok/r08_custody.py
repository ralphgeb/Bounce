"""Reel 8: "POV: you and your bestie share custody of a pixel chick". Two phones, one chick: whatever
one of you does shows up on both. Then five friends join: up to 5 can share a pet in Kibi."""
import math
from PIL import Image, ImageDraw
import kit, loc, fx
from kit import W, H, FPS, INK, INK2, YELLOW, WHITE, PINK, MINT, LILAC, CORAL, BLUE, ease, back, lerp, clamp

S = {
    "hook": {"en": "POV: you and your bestie\nshare custody of a pixel chick", "ja": "親友とドットのひよこを\n共同で育ててる",
             "ko": "베프랑 픽셀 병아리\n공동 육아 중", "zh": "和闺蜜\n共同抚养一只像素小鸡", "es": "POV: tú y tu bestie\ncomparten la custodia de un pollito",
             "pt": "POV: você e seu bestie\ndividem a guarda de um pintinho", "fr": "POV : toi et ton bestie\nen garde partagée d'un poussin",
             "de": "POV: du und dein Bestie\nteilt euch ein Pixel-Küken", "ar": "أنت وصديقك المقرّب\nتربّون كتكوت بكسل معًا"},
    "you": {"en": "you", "ja": "わたし", "ko": "나", "zh": "我", "es": "tú", "pt": "você", "fr": "toi", "de": "du", "ar": "أنت"},
    "bestie": {"en": "bestie", "ja": "親友", "ko": "베프", "zh": "闺蜜", "es": "bestie", "pt": "bestie", "fr": "bestie", "de": "Bestie",
               "ar": "صديقك"},
    "a_feed": {"en": "you: breakfast", "ja": "わたし：朝ごはん", "ko": "나: 아침밥", "zh": "我：早饭", "es": "tú: desayuno",
               "pt": "você: café da manhã", "fr": "toi : petit-déj", "de": "du: Frühstück", "ar": "أنت: الفطور"},
    "a_play": {"en": "bestie: playtime", "ja": "親友：あそび", "ko": "베프: 놀이 시간", "zh": "闺蜜：玩耍时间", "es": "bestie: a jugar",
               "pt": "bestie: hora de brincar", "fr": "bestie : récré", "de": "Bestie: Spielzeit", "ar": "صديقك: وقت اللعب"},
    "a_clean": {"en": "you: cleanup duty", "ja": "わたし：おそうじ当番", "ko": "나: 청소 당번", "zh": "我：打扫值日", "es": "tú: toca limpiar",
                "pt": "você: faxina", "fr": "toi : corvée ménage", "de": "du: Putzdienst", "ar": "أنت: التنظيف"},
    "a_light": {"en": "bestie: lights out", "ja": "親友：消灯", "ko": "베프: 불 끄기", "zh": "闺蜜：关灯", "es": "bestie: luces fuera",
                "pt": "bestie: apaga a luz", "fr": "bestie : extinction des feux", "de": "Bestie: Licht aus", "ar": "صديقك: إطفاء الضوء"},
    "sync": {"en": "same chick. *both phones.", "ja": "同じ|ひよこ。|*両方の|スマホ。", "ko": "같은 병아리. *두 폰에서.", "zh": "同一只小鸡。|*两部手机。",
             "es": "el mismo pollito. *dos móviles.", "pt": "mesmo pintinho. *dois celulares.", "fr": "même poussin. *deux téléphones.",
             "de": "ein Küken. *zwei Handys.", "ar": "نفس الكتكوت. *جوالين."},
    "co": {"en": "co-parenting > *situationships", "ja": "*共同子育て|＞|あいまいな関係", "ko": "공동 육아 > *썸", "zh": "共同育儿|>|*暧昧关系",
           "es": "co-crianza > *situationships", "pt": "criar juntos > *contatinhos", "fr": "co-parentalité > *situationships",
           "de": "Co-Parenting > *Situationships", "ar": "التربية المشتركة > *العلاقات المعلّقة"},
    "five": {"en": "share it with up to 5 friends", "ja": "最大5人の友だちとシェア", "ko": "친구 최대 5명과 함께 키우기", "zh": "最多可与5位好友共享",
             "es": "compártela con hasta 5 amigos", "pt": "compartilhe com até 5 amigos", "fr": "partage-le avec 5 amis max",
             "de": "teile es mit bis zu 5 Freunden", "ar": "شاركه مع حتى 5 أصدقاء"},
    "village": {"en": "it takes a *village.", "ja": "*みんなで|育てよう。", "ko": "*온 마을이 함께 키워요.", "zh": "*众人|一起养。",
                "es": "hace falta una *tribu.", "pt": "é preciso uma *vila.", "fr": "il faut tout un *village.", "de": "es braucht ein *Dorf.",
                "ar": "تحتاج *قرية كاملة."},
    "end1": {"en": "Raise a pixel pet together.", "ja": "友だちと一緒にドットペットを育てよう。", "ko": "친구와 함께 픽셀 펫을 키워요.",
             "zh": "和朋友一起养像素宠物。", "es": "Cría una mascota pixel en equipo.", "pt": "Crie um pet em pixel junto.",
             "fr": "Élevez un animal pixel ensemble.", "de": "Zieht gemeinsam ein Pixel-Tier groß.", "ar": "ربّوا حيوان بكسل معًا."},
    "end2": {"en": "Scan a QR code and you're in.", "ja": "QRコードを読むだけで参加。", "ko": "QR 코드만 찍으면 참여 완료.", "zh": "扫一下二维码就能加入。",
             "es": "Escanea un QR y listo.", "pt": "Escaneie um QR e pronto.", "fr": "Scanne un QR code et c'est parti.",
             "de": "QR-Code scannen, fertig.", "ar": "امسح رمز QR وانضم."},
}

SP, HAT = "chick", "hat_flower"
# (time, phone 0/1, button index, caption key)
ACTS = [(1.9, 0, 0, "a_feed"), (3.3, 1, 1, "a_play"), (4.7, 0, 2, "a_clean"), (6.1, 1, 3, "a_light")]
BTN_ICONS = ["onigiri", "ball", "sponge", "bulb"]
SYNC = 7.5
GRID = 9.2
END_AT = 12.6
LENGTH = END_AT + 3.0
SHEET = [0.3, 1.0, 2.2, 2.6, 3.6, 4.0, 5.0, 5.4, 6.4, 6.9, 7.6, 8.4, 9.3, 9.8, 10.6, 11.4, 12.2, 14.0]
PW, PH = 440, 900
SCREEN_BG = (199, 227, 246)


def setup():
    pass


def state(t):
    """What the shared chick is doing: (mood, extra icon, dark)."""
    last = None
    for a in ACTS:
        if a[0] + 0.15 <= t:
            last = a
    if last is None:
        return "idle", None, False
    k = t - last[0] - 0.15
    b = last[2]
    if b == 3:
        return "sleep", None, True
    if k > 1.0:
        return "happy", None, False
    return ["eat", "happy", "happy", "sleep"][b], [BTN_ICONS[0], "ball", "sparkle", None][b], False


def phone(t, owner, s=1.0, label=True, tap=None):
    """One phone with the mini app: name, the chick, 4 buttons. Returns an RGBA image."""
    im = Image.new("RGBA", (PW + 40, PH + 40), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((10, 26, PW + 30, PH + 30), 70, fill=(20, 26, 50, 120))
    d.rounded_rectangle((0, 0, PW + 20, PH + 20), 70, fill=INK)
    mood, extra, dark = state(t)
    bg = SCREEN_BG if not dark else (40, 44, 90)
    d.rounded_rectangle((18, 18, PW + 2, PH + 2), 54, fill=bg)
    d.rounded_rectangle((PW / 2 - 50, 34, PW / 2 + 70, 62), 14, fill=(10, 10, 14))
    f = kit.font(40)
    name = loc.name(SP)
    d.text((PW / 2 + 10 - d.textlength(name, font=f) / 2, 90), name, font=f, fill=INK if not dark else WHITE)
    # Ground and the chick.
    gy = 620
    d.rectangle((18, gy, PW + 2, gy + 40), fill=MINT if not dark else (50, 70, 90))
    hop = abs(math.sin(t * math.pi * 2)) * 20 if mood == "happy" else 0
    p = kit.pet(SP, mood, HAT, 15)
    im.paste(p, (int(PW / 2 + 10 - p.width / 2), int(gy + 6 - p.height - hop)), p)
    if extra:
        ic = kit.icon(extra, 7)
        im.paste(ic, (int(PW / 2 + 130), int(gy - 300)), ic)
    if dark:
        for j in range(3):
            k = (t * 0.6 + j / 3) % 1
            z = kit.icon("z", 5)
            im.paste(z, (int(PW / 2 + 110 + k * 60), int(gy - 260 - k * 120)), z)
    # Buttons.
    for b in range(4):
        bx = 40 + b * (PW - 40) / 4
        by = 700
        col = [YELLOW, PINK, (140, 220, 255), LILAC][b]
        pressed = tap is not None and tap[0] == b and tap[1]
        dy = 6 if pressed else 0
        d.rounded_rectangle((bx, by + 10, bx + 90, by + 100), 26, fill=INK)
        d.rounded_rectangle((bx, by + dy, bx + 90, by + 90 + dy), 26, fill=col, outline=INK, width=5)
        ic = kit.icon(BTN_ICONS[b], 5)
        im.paste(ic, (int(bx + 45 - ic.width / 2), int(by + 45 + dy - ic.height / 2)), ic)
    # Who holds it.
    if label:
        lab = loc.tr(S, "you" if owner == 0 else "bestie")
        lf = kit.font(44)
        lw = d.textlength(lab, font=lf)
        d.rounded_rectangle((PW / 2 + 10 - lw / 2 - 26, 820, PW / 2 + 10 + lw / 2 + 26, 880), 30,
                            fill=[CORAL, BLUE][owner])
        d.text((PW / 2 + 10 - lw / 2, 822), lab, font=lf, fill=WHITE)
    if s != 1:
        im = im.resize((max(1, int(im.width * s)), max(1, int(im.height * s))), Image.BILINEAR)
    return im


def btn_center(owner, b, ox, oy, s=1.0):
    return ox + (40 + b * (PW - 40) / 4 + 45) * s, oy + (745) * s


def frame(i):
    t = i / FPS
    if t >= END_AT:
        return kit.end_card(t - END_AT, loc.tr(S, "end1"), loc.tr(S, "end2"), free=loc.free(),
                            pets=[("chick", "hat_flower"), ("dog", "hat_cap"), ("penguin", "hat_santa"), ("fox", "hat_witch"),
                                  ("cat", "hat_crown")])
    im = kit.sky((255, 236, 214), (255, 245, 232))
    d = ImageDraw.Draw(im)
    if t < GRID:
        # The two phones swing in, then tilt toward whoever is acting.
        cur = None
        for a in ACTS:
            if a[0] - 0.6 <= t < a[0] + 0.9:
                cur = a
        for owner in (0, 1):
            k = back(clamp((t - 0.2 - owner * 0.15) / 0.35), 1.6)
            x0 = [60, W - 60 - PW - 40][owner]
            y0 = 520 + (1 - k) * 1400
            tap = None
            fxp = None
            if cur and cur[1] == owner:
                y0 -= 40 * ease(clamp((t - cur[0] + 0.6) / 0.2))
                tap = (cur[2], cur[0] <= t < cur[0] + 0.15)
            ph = phone(t, owner, 1.0, True, tap)
            im.paste(ph, (int(x0), int(y0)), ph)
            if cur and cur[1] == owner:
                bx, by = btn_center(owner, cur[2], x0, y0)
                a = t - cur[0]
                if a < 0:
                    kk = ease(clamp((a + 0.6) / 0.6))
                    fx.finger(im, lerp(bx + 150, bx, kk), lerp(by + 250, by, kk))
                else:
                    fx.finger(im, bx, by, a < 0.15)
        # The link between the phones.
        if t > 1.0:
            for j in range(8):
                x = W / 2 - 70 + j * 20
                y = 960 + math.sin(t * 6 + j) * 16
                if (int(t * 10) + j) % 4:
                    d.rectangle((x - 5, y - 5, x + 5, y + 5), fill=CORAL)
            fx.icon_at(im, "heart", W / 2, 900, 8, 1 + 0.15 * abs(math.sin(t * 5)))
        if cur and t >= cur[0] + 0.1:
            txt = loc.tr(S, cur[3])
            kit.outlined(im, txt, W / 2, 1600, kit.fit(txt, 80, 980), YELLOW)
        if SYNC <= t:
            ws, strong = loc.words(S, "sync")
            kit.words(im, t, SYNC, ws, 1600, kit.fit(" ".join(ws), 92, 1900), strong, 0.16)
        if t < ACTS[0][0] - 0.3:
            kit.tiktok_box(im, loc.tr(S, "hook").split("\n"), 160, 50)
        if 8.3 <= t:
            ws, strong = loc.words(S, "co")
            kit.words(im, t, 8.3, ws, 300, kit.fit(" ".join(ws), 84, 1900), strong, 0.16)
    else:
        # Six phones: you and up to 5 friends.
        k = t - GRID
        s = 0.5
        cols = [CORAL, BLUE, MINT, LILAC, PINK, YELLOW]
        for n in range(6):
            a = back(clamp((k - n * 0.08) / 0.3), 1.8)
            if a <= 0:
                continue
            ph = phone(t + n * 0.13, min(n, 1), s * a, False)
            cx = 60 + (n % 3) * 330
            cy = 560 + (n // 3) * 520
            im.paste(ph, (int(cx + (PW + 40) * s * (1 - a) / 2), int(cy)), ph)
            d.ellipse((cx + 95, cy + 480, cx + 135, cy + 520), fill=cols[n])
        lab = loc.tr(S, "five")
        kit.pill(im, lab, W / 2, 420, kit.fit(lab, 54, 900), fill=YELLOW)
        ws, strong = loc.words(S, "village")
        kit.words(im, t, GRID + 1.0, ws, 1680, kit.fit(" ".join(ws), 100, 1900), strong, 0.18)
    if GRID <= t < GRID + 0.12:
        im = Image.blend(im, Image.new("RGB", (W, H), WHITE), 0.7 * (1 - (t - GRID) / 0.12))
    return im


def audio():
    m = kit.Mix(LENGTH)
    groove = [(60, [72, 76, 79]), (57, [72, 76, 81]), (65, [72, 77, 81]), (67, [71, 74, 79])]
    m.music(0, LENGTH - 3, 118, groove, 0.85)
    for at, owner, b, key in ACTS:
        m.add(at, kit.tone(kit.note(88 if owner == 0 else 84), 0.06, 0.2))
        m.add(at + 0.15, kit.tone(kit.note(84), 0.05, 0.12, duty=0.25))
        m.add(at + 0.22, kit.tone(kit.note(91), 0.08, 0.12, duty=0.25))      # sync ping on the other phone
    m.fanfare(SYNC, 0.12)
    for n in range(6):
        m.pop(GRID + n * 0.08, 76 + n * 2, 0.12)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)
