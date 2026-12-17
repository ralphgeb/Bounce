#!/usr/bin/env python3
"""TikTok ad for Kibi: "you forgot me for 3 days" (1080 x 1920, 30 fps, ~17 s, with sound).

  python3 tools/tiktok/reel_hungry.py OUT.mp4 [--lang en|ja|ko|zh] [--sheet SHEET.png]

Something moves in the first half second and the hook line is up from the first frame; big
word-by-word captions (the way creators caption their videos); the real app in the middle (tap Feed);
and Apple's official badge at the end. The pet lives in a cosy pixel room: a window with curtains
where days and nights fly past while it says "3 days", a clock that spins, a calendar that gets
crossed off, a plant, a rug, and an empty bowl. It keeps one face per moment, talks by squashing,
blinks, paces, dreams of food, hops to the bowl and eats.
"""
import math, sys
from PIL import Image, ImageDraw
import kit
from kit import W, H, FPS, INK, YELLOW, CORAL, WHITE, MINT, ease, lerp, clamp, icon

GROUND = 1482
SPECIES, HAT = "cat", "hat_crown"
END_AT = 14.3
LENGTH = 17.3
S = 6                       # the room is drawn 180 x 320 and scaled up 6 times

WALL = (250, 238, 216)
STRIPE = (244, 226, 198)
PANEL = (196, 226, 200)
PANEL2 = (176, 212, 182)
TRIM = (168, 113, 74)
WOOD = (226, 176, 126)
WOOD2 = (206, 154, 106)
WOOD3 = (190, 138, 94)
RUG = (190, 176, 248)
RUG2 = (157, 140, 245)
CURTAIN = (244, 163, 184)
CURTAIN2 = (226, 136, 160)


def pet(mood, cell=30):
    return kit.pet(SPECIES, mood, HAT, cell)


# ------------------------------------------------------------------ the story

# What the pet says, in each language: chunks pop in one at a time; the starred ones are yellow.
TIMES = [(0.35, "sad"), (1.55, "sad"), (2.75, "sad"), (4.15, "idle"), (5.45, "sad"), (6.55, "sad"),
         (10.55, "happy"), (11.55, "happy"), (13.15, "idle")]
TEXT = {
    "en": dict(lines=["*you.", "*3 days.", "i counted.", "i'm not mad.", "i'm just...", "*HUNGRY.", "...ok.",
                      "you're *forgiven.", "for *now."],
               hook=["POV: you didn't open", "Kibi for 3 days"], tap="just tap Feed", feed=None,
               end=("Raise a tiny pixel pet.", "Feed it. Play. Dress it up.", "Free to play")),
    "ja": dict(lines=["*きみ。", "*3日。", "かぞえて|たよ。", "おこって|ないよ。", "ただ…", "*おなかすいた！", "…いいよ。",
                      "*ゆるして|あげる。", "*いまは|ね。"],
               hook=["POV：Kibiを3日間", "ひらかなかったら"], tap="Feedをタップするだけ", feed=None,
               end=("ちいさなドットのペットをそだてよう。", "ごはん、あそび、きせかえ。", "無料であそべる")),
    "ko": dict(lines=["*너.", "*3일.", "다 세고 있었어.", "화난 거 아냐.", "그냥...", "*배고파!", "...알았어.",
                      "*용서해 줄게.", "*지금은."],
               hook=["POV: Kibi를 3일 동안", "안 열었을 때"], tap="'밥'만 누르면 돼", feed="밥",
               end=("작은 픽셀 펫을 키워 보세요.", "밥 주고, 놀고, 꾸며 주세요.", "무료로 플레이")),
    "zh": dict(lines=["*你。", "*3天。", "我|数着呢。", "我|没生气。", "我只是…", "*好饿！", "…好吧。",
                      "*原谅你|了。", "*暂时|而已。"],
               hook=["POV：你3天没打开Kibi"], tap="点一下「喂食」就好", feed="喂食",
               end=("养一只小小的像素宠物。", "喂它、陪它玩、给它打扮。", "免费畅玩")),
}
LANG = "en"
LINES = []


def build_lines(lang):
    """Turn "you're *forgiven." into chunks (split on spaces, or on | for languages without them)."""
    global LANG, LINES
    LANG = lang
    LINES = []
    for (start, mood), text in zip(TIMES, TEXT[lang]["lines"]):
        parts = text.split("|") if "|" in text or lang in ("ja", "zh") else text.split(" ")
        words = [p.lstrip("*") for p in parts]
        strong = {p.lstrip("*") for p in parts if p.startswith("*")}
        LINES.append((start, words, mood, strong))


build_lines("en")
WORD = 0.26
GAME = (7.6, 9.7)
EAT = (9.7, 10.9)
DAYS = (1.55, 2.9)          # days and nights fly past in the window
BOWL_X = W / 2 + 300


def line_at(t):
    cur = None
    for ln in LINES:
        if ln[0] <= t:
            cur = ln
    if cur is None or t >= END_AT or GAME[0] <= t < GAME[1]:
        return None
    nxt = [ln[0] for ln in LINES if ln[0] > cur[0]] + [END_AT]
    if t > min(nxt[0], cur[0] + len(cur[1]) * WORD + 1.6):
        return None
    return cur


def talking(t):
    ln = line_at(t)
    return ln is not None and t < ln[0] + len(ln[1]) * WORD + 0.1


def face(t):
    if EAT[0] <= t < EAT[1]:
        return "eat" if int((t - EAT[0]) * 7) % 2 == 0 else "happy"
    mood = "sad"
    for ln in LINES:
        if ln[0] <= t + 0.05:
            mood = ln[2]
    if mood in ("idle", "happy") and (t % 2.7) < 0.1 and not talking(t):
        return "blink"
    return mood


def pet_place(t):
    """Where the pet is (x of its middle, lift off the ground) and how it's squashed (sx, sy)."""
    x, lift, sx, sy = W / 2, 0.0, 1.0, 1.0
    if t < 0.35:
        k = t / 0.35
        lift = (1 - k * k) * 1500
        sy, sx = 1.15, 0.9
    elif t < 0.6:
        k = (t - 0.35) / 0.25
        sq = math.sin(k * math.pi) * 0.22
        sx, sy = 1 + sq, 1 - sq
    elif t < 4.1:
        path = [(1.4, W / 2), (2.3, 330), (3.3, 700), (4.1, W / 2)]
        prev_t, prev_x = 1.4, W / 2
        for pt, px in path:
            if t < pt:
                k = (t - prev_t) / (pt - prev_t) if pt > prev_t else 1
                x = lerp(prev_x, px, ease(k))
                if t > 1.4:
                    hop = abs(math.sin((t - 1.4) * math.pi * 3.2))
                    lift = hop * 46
                    sq = (1 - hop) * 0.08
                    sx, sy = 1 + sq, 1 - sq
                break
            prev_t, prev_x = pt, px
        if t < 1.4:
            x = W / 2
    elif GAME[1] <= t < 11.5:
        k = ease((t - GAME[1]) / 0.35)
        x = lerp(W / 2, W / 2 + 10, k)
        if t < GAME[1] + 0.35:
            lift = abs(math.sin(k * math.pi)) * 60
    elif 11.5 <= t < END_AT:
        hop = abs(math.sin((t - 11.5) * math.pi * 2.6))
        lift = hop * 90
        sq = (1 - hop) * 0.12
        sx, sy = 1 + sq, 1 - sq
        x = W / 2 + math.sin((t - 11.5) * 2.1) * 120
    if talking(t) and lift < 5:
        s = abs(math.sin(t * math.pi * 7.5)) * 0.06
        sx, sy = 1 + s * 0.6, 1 - s
    return x, lift, sx, sy


def camera(t):
    """Zoom and the point it zooms on, plus a shake offset."""
    z, cx, cy, shake = 1.0, W / 2, H / 2, 0
    if 0.35 <= t < 0.7:
        shake = 26 * (1 - (t - 0.35) / 0.35)
    if 0.35 <= t < 1.4:
        z = lerp(1.0, 1.3, ease((t - 0.35) / 0.25)) if t < 1.1 else lerp(1.3, 1.0, ease((t - 1.1) / 0.3))
        cx, cy = W / 2, GROUND - 260
    if 4.1 <= t < 6.5:
        z = lerp(1.0, 1.2, ease((t - 4.1) / 2.2))
        cx, cy = W / 2, GROUND - 320
    if 6.5 <= t < 7.6:
        z = 1.5 if t < 7.1 else lerp(1.5, 1.0, ease((t - 7.1) / 0.5))
        cx, cy = W / 2, GROUND - 330
        if t < 6.95:
            shake = 18
    if 13.15 <= t < 14.0:
        z = lerp(1.0, 1.28, ease((t - 13.15) / 0.15))
        cx, cy = W / 2, GROUND - 330
    return z, cx, cy, shake


# ------------------------------------------------------------------ the room (drawn small, scaled up)

WIN = (16, 112, 70, 182)        # window glass, in room pixels
CAL = (124, 150, 162, 190)      # calendar
CLOCK = (150, 112, 12)          # centre x, y, radius
FLOOR = GROUND // S             # 247


def room_base():
    im = Image.new("RGB", (180, 320), WALL)
    d = ImageDraw.Draw(im)
    for x in range(0, 180, 12):
        d.rectangle((x, 0, x + 5, FLOOR), fill=STRIPE)
    for y in range(8, 200, 16):
        for x in range(9 + (y // 16 % 2) * 6, 180, 12):
            d.point((x, y), fill=(236, 200, 186))
    # The wainscot panel and its trim.
    d.rectangle((0, 200, 180, FLOOR), fill=PANEL)
    for x in range(4, 180, 22):
        d.rectangle((x, 207, x + 16, FLOOR - 7), outline=PANEL2)
    d.rectangle((0, 197, 180, 200), fill=TRIM)
    d.line((0, 197, 180, 197), fill=(196, 140, 98))
    # Wooden floor.
    d.rectangle((0, FLOOR, 180, 320), fill=WOOD)
    for y in range(FLOOR + 10, 320, 11):
        d.line((0, y, 180, y), fill=WOOD2)
        off = (y * 7) % 40
        for x in range(off, 180, 40):
            d.line((x, y - 10, x, y), fill=WOOD2)
    d.rectangle((0, FLOOR - 1, 180, FLOOR), fill=INK)
    # A round rug under the pet.
    d.ellipse((30, FLOOR + 14, 150, FLOOR + 50), fill=RUG2)
    d.ellipse((36, FLOOR + 17, 144, FLOOR + 47), fill=RUG)
    d.ellipse((60, FLOOR + 24, 120, FLOOR + 40), outline=WHITE)
    # Window frame and sill; the glass is drawn every frame.
    x0, y0, x1, y1 = WIN
    d.rectangle((x0 - 3, y0 - 3, x1 + 3, y1 + 3), fill=WHITE, outline=INK)
    d.rectangle((x0 - 6, y1 + 3, x1 + 6, y1 + 7), fill=WHITE, outline=INK)
    d.rectangle((x0 - 9, y0 - 9, x1 + 9, y0 - 7), fill=TRIM)
    d.rectangle((x0 - 11, y0 - 10, x0 - 8, y0 - 6), fill=INK)
    d.rectangle((x1 + 8, y0 - 10, x1 + 11, y0 - 6), fill=INK)
    # A shelf with a little picture frame and a book stack.
    d.rectangle((92, 72, 128, 74), fill=TRIM)
    d.rectangle((96, 56, 110, 71), fill=WHITE, outline=INK)
    d.rectangle((98, 58, 108, 69), fill=(199, 227, 246))
    d.rectangle((100, 64, 106, 69), fill=MINT)
    for i, c in enumerate([(238, 107, 110), (255, 212, 92), (91, 141, 239)]):
        d.rectangle((114 + i * 4, 60 + i, 117 + i * 4, 71), fill=c, outline=INK)
    # Calendar.
    cx0, cy0, cx1, cy1 = CAL
    d.rectangle((cx0, cy0, cx1, cy1), fill=WHITE, outline=INK)
    d.rectangle((cx0 + 1, cy0 + 1, cx1 - 1, cy0 + 9), fill=(238, 107, 110))
    d.rectangle((cx0 + 12, cy0 - 3, cx0 + 14, cy0 + 2), fill=INK)
    d.rectangle((cx1 - 14, cy0 - 3, cx1 - 12, cy0 + 2), fill=INK)
    for r in range(3):
        for c in range(4):
            bx, by = cx0 + 4 + c * 9, cy0 + 13 + r * 10
            d.rectangle((bx, by, bx + 6, by + 7), fill=(240, 236, 230))
    # Clock body.
    x, y, r = CLOCK
    d.ellipse((x - r - 2, y - r - 2, x + r + 2, y + r + 2), fill=INK)
    d.ellipse((x - r, y - r, x + r, y + r), fill=WHITE)
    for k in range(12):
        a = k / 12 * math.tau
        d.point((round(x + math.sin(a) * (r - 2)), round(y - math.cos(a) * (r - 2))), fill=INK)
    # Plant in a pot, in the corner.
    px = 10
    d.polygon([(px - 9, FLOOR - 22), (px + 9, FLOOR - 22), (px + 7, FLOOR), (px - 7, FLOOR)], fill=CORAL, outline=INK)
    d.rectangle((px - 10, FLOOR - 25, px + 10, FLOOR - 21), fill=(255, 170, 140), outline=INK)
    for lx, ly, w, h in [(-10, -48, 8, 18), (2, -54, 8, 22), (-4, -40, 7, 14), (6, -42, 10, 12), (-16, -38, 10, 10)]:
        d.ellipse((px + lx, FLOOR + ly, px + lx + w, FLOOR + ly + h), fill=(124, 203, 122), outline=(60, 140, 90))
    return im


def window_glass(d, t):
    """The view outside: a normal day, or days and nights flying past while it counts."""
    x0, y0, x1, y1 = WIN
    if DAYS[0] <= t < DAYS[1]:
        ph = (t - DAYS[0]) / (DAYS[1] - DAYS[0]) * 3          # three days
        day = math.sin((ph % 1) * math.pi)
    else:
        ph, day = 0.45, 1.0
    top = tuple(int(lerp(a, b, day)) for a, b in zip((34, 40, 84), (150, 205, 245)))
    bot = tuple(int(lerp(a, b, day)) for a, b in zip((70, 66, 120), (210, 236, 250)))
    for y in range(y0, y1 + 1):
        k = (y - y0) / (y1 - y0)
        d.line((x0, y, x1, y), fill=tuple(int(lerp(a, b, k)) for a, b in zip(top, bot)))
    arc = ph % 1
    sx = x0 + 4 + arc * (x1 - x0 - 8)
    sy = y1 - 18 - math.sin(arc * math.pi) * (y1 - y0 - 30)
    if day > 0.35:
        d.ellipse((sx - 6, sy - 6, sx + 6, sy + 6), fill=(255, 212, 92))
    else:
        d.ellipse((sx - 5, sy - 5, sx + 5, sy + 5), fill=(250, 246, 220))
        d.ellipse((sx - 2, sy - 6, sx + 7, sy + 3), fill=top)
        for k, (ax, ay) in enumerate([(8, 8), (40, 14), (24, 30), (48, 40), (14, 46)]):
            if (int(t * 12) + k) % 3:
                d.point((x0 + ax, y0 + ay), fill=WHITE)
    speed = 60 if DAYS[0] <= t < DAYS[1] else 6
    for k, (cx, cy) in enumerate([(0, 18), (30, 36)]):
        cxx = x0 + ((cx + t * speed) % (x1 - x0 + 30)) - 15
        c = (255, 255, 255) if day > 0.4 else (120, 120, 160)
        d.rectangle((cxx, y0 + cy, cxx + 14, y0 + cy + 3), fill=c)
        d.rectangle((cxx + 3, y0 + cy - 2, cxx + 10, y0 + cy), fill=c)
    hill = tuple(int(lerp(a, b, day)) for a, b in zip((40, 70, 70), (124, 203, 122)))
    d.ellipse((x0 - 20, y1 - 14, x0 + 34, y1 + 20), fill=hill)
    d.ellipse((x0 + 20, y1 - 10, x1 + 20, y1 + 24), fill=hill)
    # Tidy the glass edges back to the frame, then the bars and curtains.
    d.rectangle((x0 - 3, y1 + 1, x1 + 3, y1 + 3), fill=WHITE)
    d.rectangle(((x0 + x1) // 2 - 1, y0, (x0 + x1) // 2 + 1, y1), fill=WHITE)
    d.rectangle((x0, (y0 + y1) // 2 - 1, x1, (y0 + y1) // 2 + 1), fill=WHITE)
    for side in (-1, 1):
        edge = x0 - 8 if side < 0 else x1 + 8
        inner = x0 + 8 if side < 0 else x1 - 8
        sway = math.sin(t * 2 + side) * 1.2
        pts = [(edge, y0 - 7), (inner + sway, y0 - 7), (inner + sway - side * 6, y0 + 34),
               (inner + side * 2, y1 + 16), (edge, y1 + 16)]
        d.polygon(pts, fill=CURTAIN, outline=INK)
        for f in range(1, 3):
            fx = edge + (inner - edge) * f / 3
            d.line((fx, y0 - 6, fx + side, y1 + 14), fill=CURTAIN2)
        a, b = sorted((edge, inner - side * 6))
        d.rectangle((a, y0 + 32, b, y0 + 35), fill=YELLOW, outline=INK)


def clock_hands(d, t):
    x, y, r = CLOCK
    if DAYS[0] <= t < DAYS[1]:
        spin = (t - DAYS[0]) / (DAYS[1] - DAYS[0]) * 6          # 3 days = 6 turns of the hour hand
    elif t >= DAYS[1]:
        spin = 6 + (t - DAYS[1]) * 0.02
    else:
        spin = t * 0.02
    h = (0.3 + spin) * math.tau
    m = (0.3 + spin) * 12 * math.tau
    d.line((x, y, x + math.sin(h) * (r - 6), y - math.cos(h) * (r - 6)), fill=INK, width=2)
    d.line((x, y, x + math.sin(m) * (r - 3), y - math.cos(m) * (r - 3)), fill=(238, 107, 110), width=1)


def calendar_marks(d, t):
    cx0, cy0, _, _ = CAL
    days = 0 if t < DAYS[0] else min(3, 1 + int((t - DAYS[0]) / ((DAYS[1] - DAYS[0]) / 3)))
    for n in range(days):
        bx, by = cx0 + 4 + n * 9, cy0 + 13
        d.line((bx, by, bx + 6, by + 7), fill=(238, 107, 110), width=2)
        d.line((bx + 6, by, bx, by + 7), fill=(238, 107, 110), width=2)


def room(t, base):
    small = base.copy()
    d = ImageDraw.Draw(small)
    window_glass(d, t)
    clock_hands(d, t)
    calendar_marks(d, t)
    return small.resize((W, H), Image.NEAREST)


def bowl(im, x):
    d = ImageDraw.Draw(im)
    y = GROUND
    d.rounded_rectangle((x - 100, y - 76, x + 100, y + 8), 22, fill=CORAL, outline=INK, width=8)
    d.rectangle((x - 84, y - 76, x + 84, y - 58), fill=(255, 196, 176))
    for dx, dy, r in [(0, 0, 14), (-22, -16, 8), (0, -24, 8), (22, -16, 8)]:
        d.ellipse((x + dx - r, y - 22 + dy - r, x + dx + r, y - 22 + dy + r), fill=(255, 214, 200))


def draw_world(t, base):
    im = room(t, base)
    d = ImageDraw.Draw(im)
    if EAT[0] + 0.4 <= t < 12.6:
        for k in range(5):
            ph = ((t - EAT[0]) * 0.9 + k * 0.2) % 1
            h = icon("heart", 10)
            hx = W / 2 - 280 + k * 140 + math.sin(t * 3 + k) * 20
            hy = GROUND - 620 - ph * 380
            im.paste(h, (int(hx), int(hy)), h)
    x, lift, sx, sy = pet_place(t)
    sw = int(300 * (1 - min(lift, 600) / 900))
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse((x - sw / 2, GROUND - 12, x + sw / 2, GROUND + 14), fill=(60, 40, 90, 70))
    im.paste(sh, (0, 0), sh)
    kit.paste_c(im, pet(face(t)), x, GROUND + 10 - lift, sx, sy)
    bowl(im, BOWL_X)
    d = ImageDraw.Draw(im)
    if EAT[0] <= t < EAT[1] + 0.2:
        k = (t - EAT[0]) / 0.35
        oni = icon("onigiri", 17)
        rest = GROUND - 76 - oni.height + 26
        y = lerp(-200, rest, ease(k)) if k < 1 else rest
        bites = clamp((t - EAT[0] - 0.4) / 0.7)
        if bites < 1:
            o2 = oni.resize((max(1, int(oni.width * (1 - bites * 0.8))), max(1, int(oni.height * (1 - bites * 0.8)))), Image.NEAREST)
            im.paste(o2, (int(BOWL_X - o2.width / 2), int(y + oni.height - o2.height)), o2)
        if 0 < bites:
            for j in range(4):
                cx = BOWL_X - 60 + j * 40 + math.sin(t * 20 + j) * 10
                cy = GROUND - 120 - ((t * 3 + j * 0.3) % 1) * 90
                d.rectangle((cx, cy, cx + 12, cy + 12), fill=WHITE, outline=INK, width=3)
    if 5.45 <= t < 6.55:
        # It dreams of food: a thought bubble with snacks cycling through it.
        a = clamp((t - 5.45) / 0.25)
        bx, by = x + 250, GROUND - 900
        for k, (dx, dy, r) in enumerate([(-150, 230, 16), (-110, 175, 26)]):
            if a > k * 0.4:
                d.ellipse((bx + dx - r, by + dy - r, bx + dx + r, by + dy + r), fill=WHITE, outline=INK, width=6)
        if a >= 1:
            d.rounded_rectangle((bx - 120, by - 110, bx + 120, by + 110), 70, fill=WHITE, outline=INK, width=8)
            food = ["onigiri", "burger", "cake", "sushi"][int((t - 5.45) * 5) % 4]
            f = icon(food, 10)
            im.paste(f, (int(bx - f.width / 2), int(by - f.height / 2)), f)
    if 6.55 <= t < 7.6:
        for k, (dx, dy) in enumerate([(-250, -520), (230, -560), (260, -380)]):
            if int(t * 10 + k) % 2:
                d.rectangle((x + dx, GROUND + dy, x + dx + 22, GROUND + dy + 60), fill=CORAL)
    if 0.35 <= t < 0.9:
        k = (t - 0.35) / 0.55
        for side in (-1, 1):
            for j in range(3):
                r = 18 + 26 * k
                cx = x + side * (200 + 160 * k + j * 40)
                cy = GROUND - 20 - j * 30 * k
                d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(255, 250, 240))
    if 11.5 <= t < END_AT:
        for k, (dx, dy) in enumerate([(-330, -700), (300, -760), (-200, -420), (360, -380), (0, -900)]):
            if (int(t * 6) + k) % 3:
                s = icon("sparkle", 11)
                im.paste(s, (int(W / 2 + dx), int(GROUND + dy)), s)
    return im


def apply_camera(im, t):
    z, cx, cy, shake = camera(t)
    sx = int(math.sin(t * 90) * shake) if shake else 0
    sy = int(math.cos(t * 77) * shake) if shake else 0
    if z == 1 and not shake:
        return im
    cw, ch = W / z, H / z
    x0 = min(max(cx - cw / 2, 0), W - cw) - sx / z
    y0 = min(max(cy - ch / 2, 0), H - ch) - sy / z
    return im.transform((W, H), Image.EXTENT, (x0, y0, x0 + cw, y0 + ch), Image.NEAREST)


def home_shot():
    """The app's home screen; in a language the app speaks, the Feed button shows its own label."""
    key = ("home", LANG)
    if key not in kit._c:
        im = kit.shot("home").copy()
        label = TEXT[LANG]["feed"]
        if label:
            d = ImageDraw.Draw(im)
            d.rectangle((84, 1762, 262, 1824), fill=YELLOW)
            f = kit.font(50)
            tw = d.textlength(label, font=f)
            d.text((173 - tw / 2, 1790 - f.size * 0.62), label, font=f, fill=INK)
        kit._c[key] = im
    return kit._c[key]


def phone(t):
    """The real app on a phone, a finger taps Feed."""
    shot = home_shot()
    k = (t - GAME[0]) / (GAME[1] - GAME[0])
    im = kit.sky()
    d = ImageDraw.Draw(im)
    slide = ease(min(1, k / 0.18))
    sw = 700
    scale = sw / shot.width
    sh = int(shot.height * scale)
    px = W / 2 - sw / 2
    py = lerp(H, 300, slide)
    d.rounded_rectangle((px - 30, py - 16, px + sw + 30, py + sh + 44), 96, fill=(150, 180, 205))
    d.rounded_rectangle((px - 30, py - 30, px + sw + 30, py + sh + 30), 96, fill=INK)
    d.rounded_rectangle((px - 22, py - 22, px + sw + 22, py + sh + 22), 90, fill=(52, 64, 96))
    scr = shot.resize((sw, sh), Image.LANCZOS)
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw, sh), 70, fill=255)
    im.paste(scr, (int(px), int(py)), mask)
    d.rounded_rectangle((W / 2 - 90, py + 22, W / 2 + 90, py + 66), 22, fill=(10, 10, 14))
    fx, fy = px + 173 * scale, py + 1749 * scale
    if k > 0.3:
        kk = (k - 0.3) / 0.7
        tap = kk > 0.35
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        if not tap:
            hx = lerp(fx + 260, fx, ease(kk / 0.35))
            hy = lerp(fy + 300, fy, ease(kk / 0.35))
        else:
            hx, hy = fx, fy
            r = 46 + (kk - 0.35) * 300
            a = int(max(0, 255 * (1 - (kk - 0.35) / 0.5)))
            od.ellipse((fx - r, fy - r, fx + r, fy + r), outline=(255, 190, 69, a), width=14)
        rr = 40 if 0.35 < kk < 0.5 else 44
        od.ellipse((hx - rr, hy - rr, hx + rr, hy + rr), fill=(255, 255, 255, 210), outline=(30, 42, 71, 255), width=8)
        im.paste(ov, (0, 0), ov)
    tap = TEXT[LANG]["tap"]
    size = 104
    while ImageDraw.Draw(im).textlength(tap, font=kit.font(size)) > 960:
        size -= 4
    kit.outlined(im, tap, W / 2, 180, size, YELLOW)
    return im


def frame(i, base):
    t = i / FPS
    if t >= END_AT:
        l1, l2, free = TEXT[LANG]["end"]
        return kit.end_card(t - END_AT, l1, l2, free=free)
    if GAME[0] <= t < GAME[1]:
        return phone(t)
    im = apply_camera(draw_world(t, base), t)
    if t < GAME[0]:
        kit.tiktok_box(im, TEXT[LANG]["hook"])
    ln = line_at(t)
    if ln:
        kit.words(im, t, ln[0], ln[1], 520, 118, ln[3], WORD)
    if GAME[1] <= t < GAME[1] + 0.12:
        im = Image.blend(im, Image.new("RGB", (W, H), WHITE), 0.6 * (1 - (t - GAME[1]) / 0.12))
    return im


def soundtrack():
    m = kit.Mix(LENGTH)
    sad = [(57, [69, 72, 76]), (53, [65, 69, 72]), (50, [65, 69, 74]), (52, [64, 68, 71])]
    happy = [(60, [72, 76, 79]), (57, [69, 72, 76]), (53, [69, 72, 77]), (55, [71, 74, 79])]
    m.music(0, 6.4, 108, sad, 0.8, drums=False)
    m.music(GAME[0], EAT[0], 108, sad, 0.8)
    m.music(EAT[0], LENGTH, 120, happy, 1.0)
    for start, ws, mood, strong in LINES:
        m.babble(start, ws, WORD, 74 if mood != "sad" else 70, strong)
    m.add(0.0, kit.tone(kit.note(84), 0.35, 0.1, slide=-0.6))
    m.thud(0.35)
    for s in range(9):
        m.add(1.45 + s / 3.2, kit.tone(kit.note(60), 0.04, 0.08))
    for j in range(3):                       # tick-tock while the days fly
        m.add(DAYS[0] + j * 0.45, kit.tone(kit.note(96), 0.03, 0.08))
        m.add(DAYS[0] + j * 0.45 + 0.22, kit.tone(kit.note(91), 0.03, 0.08))
    for j in range(3):                       # the dreamy food bubble
        m.add(5.5 + j * 0.2, kit.tone(kit.note(86 + j * 3), 0.08, 0.06, kind="tri"))
    m.add(6.55, kit.tone(kit.note(45), 0.5, 0.25))
    m.add(6.55, kit.tone(80, 0.6, 0.2, kind="noise", slide=-0.3))
    m.whoosh(GAME[0])
    m.add(GAME[0] + (GAME[1] - GAME[0]) * (0.3 + 0.7 * 0.35), kit.tone(kit.note(88), 0.06, 0.2))
    m.whoosh(GAME[1], up=False)
    for j in range(5):
        m.add(EAT[0] + 0.4 + j * 0.15, kit.tone(140 + j * 10, 0.07, 0.22, kind="noise"))
    m.arp(10.55, [72, 76, 79, 84], 0.08, 0.13, dur=0.12)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)


def main():
    base = room_base()
    out = sys.argv[1]
    if "--lang" in sys.argv:
        lang = sys.argv[sys.argv.index("--lang") + 1]
        kit.set_lang(lang)
        build_lines(lang)
    if "--sheet" in sys.argv:
        kit.contact(lambda i: frame(i, base), [0.1, 0.5, 1.2, 1.9, 2.4, 3.2, 4.4, 5.8, 6.7, 8.2, 9.3, 10.2, 11.0,
                                               12.0, 13.4, 14.6, 15.3, 16.5], sys.argv[sys.argv.index("--sheet") + 1])
        return
    kit.render(out, LENGTH, lambda i: frame(i, base), soundtrack())
    print(out)


if __name__ == "__main__":
    main()
