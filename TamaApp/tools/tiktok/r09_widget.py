"""Reel 9: "POV: your pet lives on your home screen". A drawn pixel home screen (no real brands) with a
Kibi widget; the dog gets hungry, escapes the widget, hops over the apps, and gets fed straight from
the widget's Feed button. Then lights out, also from the widget."""
import math
from PIL import Image, ImageDraw
import kit, loc, fx
from kit import W, H, FPS, INK, YELLOW, WHITE, PINK, MINT, LILAC, CORAL, BLUE, ease, back, lerp, clamp

S = {
    "hook": {"en": "POV: your pet lives\non your home screen", "ja": "ペットがホーム画面に\n住んでる", "ko": "내 펫이\n홈 화면에 살아요", "zh": "我的宠物\n住在主屏幕上",
             "es": "POV: tu mascota vive\nen tu pantalla de inicio", "pt": "POV: seu pet mora\nna sua tela inicial", "fr": "POV : ton animal vit\nsur ton écran d'accueil",
             "de": "POV: dein Tier wohnt\nauf deinem Homescreen", "ar": "حيوانك يعيش\nعلى شاشتك الرئيسية"},
    "notif": {"en": "I'm hungry. come back.", "ja": "おなかすいた。もどってきて。", "ko": "배고파. 빨리 와.", "zh": "我饿了，快回来。",
              "es": "tengo hambre. vuelve.", "pt": "tô com fome. volta.", "fr": "j'ai faim. reviens.", "de": "ich hab Hunger. komm zurück.",
              "ar": "أنا جوعان. ارجع."},
    "now": {"en": "now", "ja": "今", "ko": "지금", "zh": "现在", "es": "ahora", "pt": "agora", "fr": "maintenant", "de": "jetzt", "ar": "الآن"},
    "ignored": {"en": "*ignored?", "ja": "*無視？", "ko": "*읽씹?", "zh": "*已读不回？", "es": "¿me *ignoras?", "pt": "*vácuo?",
                "fr": "*ignoré ?", "de": "*ignoriert?", "ar": "*تتجاهلني؟"},
    "coming": {"en": "fine. *i'm coming to you.", "ja": "じゃあ|*こっちから|行く。", "ko": "좋아. *내가 갈게.", "zh": "好吧，|*我自己来。",
               "es": "vale. *voy yo.", "pt": "tá. *eu vou até você.", "fr": "ok. *j'arrive.", "de": "na gut. *ich komm zu dir.",
               "ar": "طيب. *أنا جاي لك."},
    "feedit": {"en": "feed it without opening the app", "ja": "アプリを開かずにごはん", "ko": "앱을 열지 않고 밥 주기", "zh": "不用打开App就能喂食",
               "es": "dale de comer sin abrir la app", "pt": "alimente sem abrir o app", "fr": "nourris-le sans ouvrir l'app",
               "de": "füttern, ohne die App zu öffnen", "ar": "أطعمه بدون فتح التطبيق"},
    "rent": {"en": "living *rent free.", "ja": "*家賃タダで|住んでる。", "ko": "*월세도 안 내고 삶.", "zh": "*免费|住在|你屏幕上。",
             "es": "viviendo *sin pagar alquiler.", "pt": "morando *de graça.", "fr": "logé *gratuitement.", "de": "wohnt *mietfrei.",
             "ar": "ساكن *ببلاش."},
    "status_h": {"en": "Hungry!", "ja": "おなかぺこぺこ", "ko": "배고파요!", "zh": "饿了！", "es": "¡Hambre!", "pt": "Com fome!",
                 "fr": "Faim !", "de": "Hunger!", "ar": "جوعان!"},
    "status_ok": {"en": "Happy", "ja": "ごきげん", "ko": "행복해요", "zh": "开心", "es": "Feliz", "pt": "Feliz", "fr": "Heureux",
                  "de": "Glücklich", "ar": "سعيد"},
    "status_z": {"en": "Sleeping", "ja": "おやすみ中", "ko": "자는 중", "zh": "睡觉中", "es": "Durmiendo", "pt": "Dormindo",
                 "fr": "Dort", "de": "Schläft", "ar": "نائم"},
    "end1": {"en": "Your pixel pet, right on your home screen.", "ja": "ホーム画面にドットペット。", "ko": "홈 화면에 픽셀 펫을.",
             "zh": "像素宠物就在你的主屏幕上。", "es": "Tu mascota pixel, en tu pantalla de inicio.", "pt": "Seu pet em pixel na tela inicial.",
             "fr": "Ton animal pixel, sur ton écran d'accueil.", "de": "Dein Pixel-Tier direkt auf dem Homescreen.",
             "ar": "حيوانك البكسل على شاشتك الرئيسية."},
    "end2": {"en": "Feed, clean, pat and lights, from the widget.", "ja": "ウィジェットからお世話できる。", "ko": "위젯에서 바로 돌봐요.",
             "zh": "在小组件上就能照顾它。", "es": "Cuídala desde el widget.", "pt": "Cuide direto do widget.",
             "fr": "Occupe-t'en depuis le widget.", "de": "Pflege direkt im Widget.", "ar": "اعتنِ به من الأداة."},
}

SP, HAT = "dog", "hat_cap"
NOTIF = 1.3
IGNORED = 2.6
ESCAPE = 3.6                  # jumps out of the widget
HOPS = [(140, 1080), (400, 1300), (660, 1080), (920, 1300), (660, 1520)]
HOP = 0.42
BACKIN = ESCAPE + 0.6 + HOP * len(HOPS)          # ~6.3
FEED = BACKIN + 0.5
RENT = FEED + 1.8
LIGHT = RENT + 1.4
END_AT = LIGHT + 1.8
LENGTH = END_AT + 3.0
SHEET = [0.3, 1.0, 1.6, 2.8, 3.4, 3.8, 4.4, 5.0, 5.6, 6.2, 6.9, 7.3, 7.8, 8.6, 9.4, 10.2, 11.0, 13.0]
WX, WY, WW, WH = 60, 560, 960, 440          # the widget
BTN = ["onigiri", "sponge", "heart", "bulb"]
APPS = [("note", CORAL), ("gear", (170, 168, 190)), ("star", YELLOW), ("house", MINT), ("book", BLUE), ("heart", PINK),
        ("coin", (255, 212, 92)), ("drum", LILAC), ("ball", (130, 200, 255)), ("kite", CORAL), ("milk", WHITE), ("musicbox", PINK),
        ("bubble", (130, 200, 255)), ("clover", MINT), ("robot", (170, 168, 190)), ("cake", PINK)]
DOCK = [("friends", MINT), ("note", CORAL), ("bubble", BLUE), ("star", YELLOW)]


def setup():
    pass


def wallpaper():
    im = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im)
    for y in range(0, H, 8):
        k = y / H
        c = tuple(int(lerp(a, b, k)) for a, b in zip((120, 110, 230), (255, 170, 200)))
        d.rectangle((0, y, W, y + 8), fill=c)
    for j in range(40):                        # pixel stars
        x, y = (j * 263) % W, (j * 151) % (H // 2)
        d.rectangle((x, y, x + 6, y + 6), fill=(255, 255, 255))
    return im


_WP = None


def app_icon(im, d, x, y, icon, col):
    d.rounded_rectangle((x, y, x + 170, y + 170), 44, fill=col, outline=INK, width=6)
    ic = kit.icon(icon, 9 if icon != "friends" else 7)
    im.paste(ic, (int(x + 85 - ic.width / 2), int(y + 85 - ic.height / 2)), ic)


def hunger(t):
    if t < FEED + 0.2:
        return 0.08
    return lerp(0.08, 0.95, ease(clamp((t - FEED - 0.2) / 0.5)))


def widget(im, t, pet_inside, mood, dark):
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((WX, WY + 12, WX + WW, WY + WH + 12), 64, fill=(40, 30, 80))
    d.rounded_rectangle((WX, WY, WX + WW, WY + WH), 64, fill=(255, 250, 240) if not dark else (36, 40, 80))
    # The scene on the left.
    sx0, sy0, sx1, sy1 = WX + 30, WY + 30, WX + 420, WY + WH - 30
    d.rounded_rectangle((sx0, sy0, sx1, sy1), 40, fill=(199, 227, 246) if not dark else (24, 26, 56))
    d.rectangle((sx0, sy1 - 70, sx1, sy1 - 40), fill=MINT if not dark else (50, 70, 90))
    d.rounded_rectangle((sx0, sy1 - 40, sx1, sy1), 40, fill=MINT if not dark else (50, 70, 90))
    if pet_inside:
        hop = abs(math.sin(t * math.pi * 2)) * 16 if mood == "happy" else 0
        p = kit.pet(SP, mood, HAT, 14)
        im.paste(p, (int((sx0 + sx1) / 2 - p.width / 2), int(sy1 - 56 - p.height - hop)), p)
    if dark:
        for j in range(3):
            k = (t * 0.6 + j / 3) % 1
            fx.icon_at(im, "z", sx1 - 90 + k * 40, sy0 + 120 - k * 70, 5)
    # Name, status and bars on the right.
    tx = WX + 460
    f = kit.font(52)
    tc = INK if not dark else WHITE
    d.text((tx, WY + 34), loc.name(SP), font=f, fill=tc)
    st = loc.tr(S, "status_z" if dark else ("status_h" if hunger(t) < 0.5 else "status_ok"))
    d.text((tx, WY + 100), st, font=kit.font(38, b"Bold"), fill=CORAL if hunger(t) < 0.5 and not dark else (140, 150, 190))
    for j, (val, col) in enumerate([(hunger(t), YELLOW), (0.7, PINK), (0.85, MINT)]):
        y = WY + 168 + j * 40
        d.rounded_rectangle((tx, y, tx + 460, y + 24), 12, fill=(230, 226, 240) if not dark else (60, 64, 110))
        d.rounded_rectangle((tx, y, tx + max(24, 460 * val), y + 24), 12, fill=col)
    for b in range(4):
        bx = tx + b * 120
        by = WY + 300
        d.rounded_rectangle((bx, by, bx + 100, by + 100), 30, fill=(240, 236, 250) if not dark else (60, 64, 110),
                            outline=INK, width=5)
        ic = kit.icon(BTN[b], 6)
        im.paste(ic, (int(bx + 50 - ic.width / 2), int(by + 50 - ic.height / 2)), ic)


def btn_xy(b):
    return WX + 460 + b * 120 + 50, WY + 350


def notification(im, t):
    a = t - NOTIF
    if a < 0 or t >= ESCAPE:
        return
    y = lerp(-200, 90, ease(clamp(a / 0.25)))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((40, y, W - 40, y + 170), 44, fill=(250, 248, 255), outline=INK, width=6)
    d.rounded_rectangle((70, y + 30, 180, y + 140), 30, fill=YELLOW)
    p = kit.pet(SP, "sad", None, 6)
    im.paste(p, (int(125 - p.width / 2), int(y + 135 - p.height)), p)
    d.text((210, y + 28), "Kibi", font=kit.font(42), fill=INK)
    now = loc.tr(S, "now")
    nf = kit.font(34, b"Bold")
    d.text((W - 80 - d.textlength(now, font=nf), y + 34), now, font=nf, fill=(140, 140, 160))
    msg = loc.tr(S, "notif")
    d.text((210, y + 86), msg, font=kit.font(kit.fit(msg, 44, 760), b"Bold"), fill=INK)


def dog_out(t):
    """Where the escaped dog is: (x, bottom y, squash) or None while inside the widget."""
    if t < ESCAPE or t >= BACKIN:
        return None
    sx, sy = WX + 225, WY + WH - 86
    pts = [(sx, sy)] + [(x + 85, y + 20) for x, y in HOPS] + [(sx, sy)]
    k = t - ESCAPE
    if k < 0.6:
        return sx, sy - math.sin(k / 0.6 * math.pi) * 60, 1.0
    k -= 0.6
    n = min(int(k / HOP), len(pts) - 2)
    f = (k - n * HOP) / HOP
    (x0, y0), (x1, y1) = pts[n], pts[n + 1]
    return lerp(x0, x1, f), lerp(y0, y1, f) - math.sin(f * math.pi) * 200, 1.0


def frame(i):
    global _WP
    t = i / FPS
    if t >= END_AT:
        return kit.end_card(t - END_AT, loc.tr(S, "end1"), loc.tr(S, "end2"), free=loc.free(),
                            pets=[("dog", "hat_cap"), ("bear", "hat_beanie"), ("unicorn", None), ("chick", "hat_flower"),
                                  ("penguin", "hat_santa")])
    _WP = _WP or wallpaper()
    im = _WP.copy()
    d = ImageDraw.Draw(im)
    d.text((80, 40), "9:41", font=kit.font(48), fill=WHITE)
    for n, (icn, col) in enumerate(APPS):
        x, y = 70 + (n % 4) * 260, 1060 + (n // 4) * 220
        if y > 1500:
            break
        app_icon(im, d, x, y, icn, col)
    d.rounded_rectangle((40, 1640, W - 40, 1860), 70, fill=(255, 255, 255, 80))
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(ov).rounded_rectangle((40, 1640, W - 40, 1860), 70, fill=(255, 255, 255, 90))
    im.paste(ov, (0, 0), ov)
    for n, (icn, col) in enumerate(DOCK):
        app_icon(im, d, 85 + n * 245, 1665, icn, col)
    dark = t >= LIGHT + 0.6
    fed = t >= FEED + 0.6
    mood = "sad" if t < FEED + 0.2 else ("eat" if t < FEED + 0.9 else ("sleep" if dark else "happy"))
    out = dog_out(t)
    widget(im, t, out is None, mood, dark)
    if out:
        x, y, _ = out
        p = kit.pet(SP, "sad" if t < ESCAPE + 0.6 else "happy", HAT, 13)
        kit.paste_c(im, p, x, y)
    # Taps on the widget.
    for at, b in [(FEED, 0), (LIGHT, 3)]:
        a = t - at
        if -0.5 <= a < 0.6:
            bx, by = btn_xy(b)
            if a < 0:
                kk = ease((a + 0.5) / 0.5)
                fx.finger(im, lerp(bx + 150, bx, kk), lerp(by + 300, by, kk))
            else:
                fx.finger(im, bx, by, a < 0.15)
    if FEED + 0.3 <= t < FEED + 1.4:
        k = t - FEED - 0.3
        for j in range(5):
            fx.icon_at(im, "heart", WX + 225 + math.sin(j * 2 + k * 3) * 140, WY + 200 - k * 220 - j * 30, 6)
    notification(im, t)
    if t < NOTIF:
        kit.tiktok_box(im, loc.tr(S, "hook").split("\n"), 160, 50)
    if IGNORED <= t < ESCAPE:
        ws, strong = loc.words(S, "ignored")
        kit.words(im, t, IGNORED, ws, 400, 110, strong)
    if ESCAPE <= t < BACKIN:
        ws, strong = loc.words(S, "coming")
        kit.words(im, t, ESCAPE + 0.1, ws, 400, kit.fit(" ".join(ws), 96, 1900), strong, 0.16)
    if FEED <= t < RENT:
        lab = loc.tr(S, "feedit")
        kit.pill(im, lab, W / 2, 400, kit.fit(lab, 52, 900), fill=YELLOW)
    if t >= RENT:
        ws, strong = loc.words(S, "rent")
        kit.words(im, t, RENT, ws, 400, kit.fit(" ".join(ws), 110, 1900), strong, 0.18)
    if dark:
        im = Image.blend(im, Image.new("RGB", (W, H), (10, 10, 30)), 0.25)
    return im


def audio():
    m = kit.Mix(LENGTH)
    groove = [(57, [69, 72, 76]), (62, [69, 74, 77]), (55, [67, 71, 74]), (60, [67, 72, 76])]
    m.music(0, LIGHT, 120, groove, 0.85)
    m.add(NOTIF, kit.tone(kit.note(88), 0.08, 0.16, duty=0.25))
    m.add(NOTIF + 0.1, kit.tone(kit.note(84), 0.12, 0.14, duty=0.25))
    m.babble(IGNORED, ["ignored"], 0.26, 74)
    m.whoosh(ESCAPE)
    for n in range(len(HOPS) + 1):
        m.add(ESCAPE + 0.6 + n * HOP, kit.tone(kit.note(76 + n * 2), 0.1, 0.12, slide=0.7))
    m.add(FEED, kit.tone(kit.note(88), 0.06, 0.2))
    m.coin(FEED + 0.3)
    m.arp(FEED + 0.4, [84, 88, 91, 96], 0.07, 0.1)
    m.add(LIGHT, kit.tone(kit.note(80), 0.06, 0.2))
    m.music(LIGHT + 0.3, END_AT, 76, [(48, [67, 72, 76]), (53, [69, 72, 77])], 0.5, drums=False)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)
