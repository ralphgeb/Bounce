#!/usr/bin/env python3
"""One polished TikTok ad for Kibi: "you forgot me for 3 days" (1080 x 1920, 30 fps, ~17 s, with sound).

  python3 tools/tiktok/reel_hungry.py OUT.mp4

Built the way TikTok's own advice for game ads says: something moves in the first half second and
the hook line is up from the first frame; big word-by-word captions in the middle of the screen
(the way creators caption their videos), real gameplay from the app in the middle, and a clear
ending ("Free on the App Store"). The pet keeps one face per moment (sad, then hungry, then happy)
and talks by squashing and bobbing, blinks now and then, paces, hops and eats from its bowl.
Uses the pixel sprites from make_sprites.py and the app's real screenshots in tools/appstore/shots.
"""
import importlib.util, math, os, subprocess, sys, wave
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("ms", os.path.join(HERE, "..", "make_sprites.py"))
ms = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ms)
SHOTS = os.path.join(HERE, "..", "appstore", "shots")
FONTS = os.path.join(HERE, "fonts")

W, H, FPS, SR = 1080, 1920, 30, 44100
INK = (30, 42, 71)
SKY = (221, 231, 199)
SKYGRID = (206, 219, 178)
MINT = (92, 202, 182)
YELLOW = (255, 190, 69)
CORAL = (255, 140, 110)
WHITE = (255, 255, 255)
PAPER = (248, 242, 231)
ICON_PAL = {"k": INK, "w": WHITE, "p": (244, 163, 184), "a": (247, 160, 77), "m": (130, 200, 255),
            "g": (170, 168, 190), "y": (255, 212, 92), "r": (238, 107, 110), "n": (168, 113, 74), "e": (124, 203, 122),
            "l": (157, 140, 245), "b": WHITE, "s": (232, 226, 240)}
GROUND = 1480
SPECIES, HAT = "cat", "hat_crown"
END_AT = 14.3      # the closing card
LENGTH = 17.3


def font(size, weight=b"Black", name="nunito.ttf"):
    f = ImageFont.truetype(os.path.join(FONTS, name), size)
    f.set_variation_by_name(weight)
    return f


def ease(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def lerp(a, b, x):
    return a + (b - a) * x


# ------------------------------------------------------------------ sprites

_c = {}


def pet(mood, cell=30):
    key = ("pet", mood, cell)
    if key not in _c:
        rows = ms.sprite(SPECIES, "adult", mood)
        hat = ms.ICONS[HAT]
        top = max(0, len(hat) - 3)
        im = Image.new("RGBA", (16, 16 + top), (0, 0, 0, 0))
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                c = ms.color(ch, SPECIES) if ch != "." else None
                if c:
                    im.putpixel((x, y + top), tuple(c) + (255,))
        head_top = next(y for y, r in enumerate(rows) if r.strip("."))
        hw = max(len(r) for r in hat)
        ox, oy = (16 - hw) // 2, head_top + top - len(hat) + 2
        for y, row in enumerate(hat):
            for x, ch in enumerate(row):
                if ch != "." and 0 <= oy + y < im.height:
                    im.putpixel((ox + x, oy + y), ICON_PAL[ch] + (255,))
        _c[key] = im.resize((im.width * cell, im.height * cell), Image.NEAREST)
    return _c[key]


def icon(name, cell):
    key = ("icon", name, cell)
    if key not in _c:
        rows = ms.ICONS[name]
        w = max(len(r) for r in rows)
        im = Image.new("RGBA", (w, len(rows)), (0, 0, 0, 0))
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch != "." and ch in ICON_PAL:
                    im.putpixel((x, y), ICON_PAL[ch] + (255,))
        _c[key] = im.resize((w * cell, len(rows) * cell), Image.NEAREST)
    return _c[key]


def other_pet(sp, hat, cell):
    key = ("other", sp, hat, cell)
    if key not in _c:
        global SPECIES, HAT
        s, h = SPECIES, HAT
        SPECIES, HAT = sp, hat
        _c[key] = pet("happy", cell)
        _c.pop(("pet", "happy", cell), None)
        SPECIES, HAT = s, h
    return _c[key]


# ------------------------------------------------------------------ the story

# What the pet says: (start, words, face, emphasised words). Words appear one at a time.
LINES = [
    (0.35, ["you."], "sad", {"you."}),
    (1.55, ["3", "days."], "sad", {"3"}),
    (2.75, ["i", "counted."], "sad", set()),
    (4.15, ["i'm", "not", "mad."], "idle", set()),
    (5.45, ["i'm", "just..."], "sad", set()),
    (6.55, ["HUNGRY."], "sad", {"HUNGRY."}),
    (10.55, ["...ok."], "happy", set()),
    (11.55, ["you're", "forgiven."], "happy", {"forgiven."}),
    (13.15, ["for", "now."], "idle", {"now."}),
]
WORD = 0.26          # seconds between words
GAME = (7.6, 9.7)    # the app on a phone: tap Feed
EAT = (9.7, 10.9)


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
    # A blink now and then (not while eating or mid-word).
    if mood in ("idle", "sad", "happy") and (t % 2.7) < 0.1 and not talking(t):
        return "blink" if mood != "sad" else "sad"
    return mood


def pet_place(t):
    """Where the pet is (x of its middle, lift off the ground) and how it's squashed (sx, sy)."""
    x, lift, sx, sy = W / 2, 0.0, 1.0, 1.0
    if t < 0.35:
        # Falls in from above the screen and lands.
        k = t / 0.35
        lift = (1 - k * k) * 1500
        sy, sx = 1.15, 0.9
    elif t < 0.6:
        k = (t - 0.35) / 0.25
        sq = math.sin(k * math.pi) * 0.22
        sx, sy = 1 + sq, 1 - sq
    elif t < 4.1:
        # Pacing: hop to the left, then across to the right, then back to the middle.
        path = [(1.4, W / 2), (2.3, 330), (3.3, 760), (4.1, W / 2)]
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
        # Hops over to the bowl, eats, and stays there a moment.
        k = ease((t - GAME[1]) / 0.35)
        x = lerp(W / 2, W / 2 + 10, k)
        if t < GAME[1] + 0.35:
            lift = abs(math.sin(k * math.pi)) * 60
    elif 11.5 <= t < END_AT:
        # Happy: hops in place, bigger and bouncier.
        hop = abs(math.sin((t - 11.5) * math.pi * 2.6))
        lift = hop * 90
        sq = (1 - hop) * 0.12
        sx, sy = 1 + sq, 1 - sq
        x = W / 2 + math.sin((t - 11.5) * 2.1) * 120
    if talking(t) and lift < 5:
        # Talking: a little squash on every syllable.
        s = abs(math.sin(t * math.pi * 7.5)) * 0.06
        sx, sy = 1 + s * 0.6, 1 - s
    return x, lift, sx, sy


def camera(t):
    """Zoom and the point it zooms on, plus a shake offset."""
    z, cx, cy, shake = 1.0, W / 2, H / 2, 0
    if 0.35 <= t < 0.7:
        shake = 26 * (1 - (t - 0.35) / 0.35)
    if 0.35 <= t < 1.4:
        z = lerp(1.0, 1.35, ease((t - 0.35) / 0.25)) if t < 1.1 else lerp(1.35, 1.0, ease((t - 1.1) / 0.3))
        cx, cy = W / 2, GROUND - 260
    if 4.1 <= t < 6.5:
        z = lerp(1.0, 1.22, ease((t - 4.1) / 2.2))
        cx, cy = W / 2, GROUND - 300
    if 6.5 <= t < 7.6:
        z = 1.55 if t < 7.1 else lerp(1.55, 1.0, ease((t - 7.1) / 0.5))
        cx, cy = W / 2, GROUND - 330
        if t < 6.95:
            shake = 18
    if 13.15 <= t < 14.0:
        z = lerp(1.0, 1.3, ease((t - 13.15) / 0.15))
        cx, cy = W / 2, GROUND - 330
    return z, cx, cy, shake


# ------------------------------------------------------------------ drawing

def world_base():
    im = Image.new("RGB", (W, H), SKY)
    d = ImageDraw.Draw(im)
    for y in range(24, GROUND, 40):
        for x in range(24, W, 40):
            d.rectangle((x - 3, y - 3, x + 3, y + 3), fill=SKYGRID)
    d.rectangle((0, GROUND, W, H), fill=MINT)
    d.rectangle((0, GROUND - 8, W, GROUND), fill=INK)
    for x in range(0, W, 80):
        d.rectangle((x, GROUND + 40, x + 40, GROUND + 52), fill=(76, 180, 162))
    # A window with the sun, for a sense of a room.
    d.rounded_rectangle((70, 820, 290, 1040), 14, fill=(199, 227, 246), outline=INK, width=8)
    d.line((180, 820, 180, 1040), fill=INK, width=8)
    d.line((70, 930, 290, 930), fill=INK, width=8)
    return im


def bowl(d, x, full):
    y = GROUND
    d.rounded_rectangle((x - 95, y - 70, x + 95, y + 6), 20, fill=CORAL, outline=INK, width=8)
    d.rectangle((x - 80, y - 70, x + 80, y - 54), fill=(255, 196, 176))
    if full:
        pass


def draw_world(t, base):
    im = base.copy()
    d = ImageDraw.Draw(im)
    bx = W / 2 + 300
    # Crumbs and hearts after eating.
    if EAT[0] + 0.4 <= t < 12.6:
        for k in range(5):
            ph = ((t - EAT[0]) * 0.9 + k * 0.2) % 1
            h = icon("heart", 10)
            hx = W / 2 - 280 + k * 140 + math.sin(t * 3 + k) * 20
            hy = GROUND - 620 - ph * 380
            im.paste(h, (int(hx), int(hy)), h)
    # Sweat drop when it's sad and talking about being hungry.
    x, lift, sx, sy = pet_place(t)
    p = pet(face(t))
    pw, ph = int(p.width * sx), int(p.height * sy)
    p2 = p.resize((pw, ph), Image.NEAREST)
    # Shadow on the floor.
    sw = int(300 * (1 - min(lift, 600) / 900))
    d.ellipse((x - sw / 2, GROUND - 14, x + sw / 2, GROUND + 10), fill=(70, 170, 150))
    im.paste(p2, (int(x - pw / 2), int(GROUND - ph - lift + 10)), p2)
    # The food bowl (empty until you feed).
    bowl(d, bx, False)
    if EAT[0] <= t < EAT[1] + 0.2:
        k = (t - EAT[0]) / 0.35
        oni = icon("onigiri", 17)
        y = lerp(-200, GROUND - 70 - oni.height + 20, ease(k)) if k < 1 else GROUND - 70 - oni.height + 20
        # Bites taken: the onigiri shrinks as the pet eats.
        bites = max(0.0, min(1.0, (t - EAT[0] - 0.4) / 0.7))
        if bites < 1:
            o2 = oni.resize((max(1, int(oni.width * (1 - bites * 0.8))), max(1, int(oni.height * (1 - bites * 0.8)))), Image.NEAREST)
            im.paste(o2, (int(bx - o2.width / 2), int(y + oni.height - o2.height)), o2)
    if 6.55 <= t < 7.6:
        # Anger/hunger marks.
        for k, (dx, dy) in enumerate([(-250, -520), (230, -560), (260, -380)]):
            if int(t * 10 + k) % 2:
                d.rectangle((x + dx, GROUND + dy, x + dx + 22, GROUND + dy + 60), fill=CORAL)
    if 0.35 <= t < 0.9:
        # Dust puffs from the landing.
        k = (t - 0.35) / 0.55
        for side in (-1, 1):
            for j in range(3):
                r = 18 + 26 * k
                cx = x + side * (200 + 160 * k + j * 40)
                cy = GROUND - 20 - j * 30 * k
                d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(250, 250, 240))
    if 11.5 <= t < END_AT:
        for k, (dx, dy) in enumerate([(-330, -700), (300, -760), (-200, -420), (360, -380), (0, -900)]):
            if (int(t * 6) + k) % 3:
                s = icon("sparkle", 11)
                im.paste(s, (int(W / 2 + dx), int(GROUND + dy)), s)
    return im


def apply_camera(im, t):
    z, cx, cy, shake = camera(t)
    if shake:
        sx = int(math.sin(t * 90) * shake)
        sy = int(math.cos(t * 77) * shake)
    else:
        sx = sy = 0
    if z == 1 and not shake:
        return im
    cw, ch = W / z, H / z
    x0 = min(max(cx - cw / 2, 0), W - cw) - sx / z
    y0 = min(max(cy - ch / 2, 0), H - ch) - sy / z
    return im.transform((W, H), Image.EXTENT, (x0, y0, x0 + cw, y0 + ch), Image.NEAREST)


F_CAP = None


def captions(im, t):
    ln = line_at(t)
    if not ln:
        return
    start, words, _, strong = ln
    shown = [w for i, w in enumerate(words) if t >= start + i * WORD]
    if not shown:
        return
    f = F_CAP
    d = ImageDraw.Draw(im)
    space = 30
    widths = [d.textlength(w, font=f) for w in words]
    total = sum(widths) + space * (len(words) - 1)
    x = W / 2 - total / 2
    y = 420
    for i, w in enumerate(words):
        if w not in shown:
            break
        age = t - (start + i * WORD)
        s = 1.0 + 0.35 * max(0, 1 - age / 0.12)
        fill = YELLOW if w in strong else WHITE
        layer = Image.new("RGBA", (int(widths[i] + 60), f.size + 70), (0, 0, 0, 0))
        ImageDraw.Draw(layer).text((30, 20), w, font=f, fill=fill, stroke_width=12, stroke_fill=INK)
        if s != 1:
            layer = layer.resize((int(layer.width * s), int(layer.height * s)), Image.BILINEAR)
        cx = x + widths[i] / 2
        im.paste(layer, (int(cx - layer.width / 2), int(y + f.size / 2 + 35 - layer.height / 2 - 20)), layer)
        x += widths[i] + space


def hook(im, t):
    """TikTok's own text style: black text on a white rounded box, up from the first frame."""
    if t >= GAME[0]:
        return
    d = ImageDraw.Draw(im)
    f = font(54)
    lines = ["POV: you didn't open", "Kibi for 3 days"]
    y = 170
    for ln in lines:
        tw = d.textlength(ln, font=f)
        d.rounded_rectangle((W / 2 - tw / 2 - 26, y - 6, W / 2 + tw / 2 + 26, y + 74), 18, fill=WHITE)
        y += 74
    y = 170
    for ln in lines:
        tw = d.textlength(ln, font=f)
        d.text((W / 2 - tw / 2, y + 2), ln, font=f, fill=(20, 20, 24))
        y += 74


HOME = None


def phone(t):
    """The real app on a phone, a finger taps Feed."""
    k = (t - GAME[0]) / (GAME[1] - GAME[0])
    im = Image.new("RGB", (W, H), (199, 227, 246))
    d = ImageDraw.Draw(im)
    for y in range(18, H, 44):
        for x in range(18, W, 44):
            d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=(226, 240, 250))
    # Slides up into place, then the screen pushes in on the Feed button.
    slide = ease(min(1, k / 0.18))
    sw = 700
    scale = sw / HOME.width
    sh = int(HOME.height * scale)
    px = W / 2 - sw / 2
    py = lerp(H, 290, slide)
    d.rounded_rectangle((px - 26, py - 26, px + sw + 26, py + sh + 26), 90, fill=INK)
    scr = HOME.resize((sw, sh), Image.LANCZOS)
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw, sh), 70, fill=255)
    im.paste(scr, (int(px), int(py)), mask)
    d.rounded_rectangle((W / 2 - 90, py + 22, W / 2 + 90, py + 66), 22, fill=(10, 10, 14))
    # Feed button in the screenshot: (173, 1749) of 1206 x 2622.
    fx, fy = px + 173 * scale, py + 1749 * scale
    if k > 0.3:
        kk = (k - 0.3) / 0.7
        tap = kk > 0.35
        r = 46 if not tap else 46 + (kk - 0.35) * 260
        a = 230 if not tap else int(max(0, 230 * (1 - (kk - 0.35) / 0.5)))
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        od.ellipse((fx - r, fy - r, fx + r, fy + r), outline=(30, 42, 71, a), width=12)
        if not tap or kk < 0.5:
            od.ellipse((fx - 44, fy - 44, fx + 44, fy + 44), fill=(255, 255, 255, 200), outline=(30, 42, 71, 255), width=8)
        im.paste(ov, (0, 0), ov)
    d = ImageDraw.Draw(im)
    cap = font(104)
    txt = "just tap Feed"
    tw = d.textlength(txt, font=cap)
    d.text((W / 2 - tw / 2, 110), txt, font=cap, fill=YELLOW, stroke_width=13, stroke_fill=INK)
    return im


def end_card(t):
    k = t - END_AT
    im = Image.new("RGB", (W, H), (199, 227, 246))
    d = ImageDraw.Draw(im)
    for y in range(18, H, 44):
        for x in range(18, W, 44):
            d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=(226, 240, 250))
    # Logo pops in.
    s = 0.6 + 0.4 * ease(k / 0.25) + 0.06 * math.sin(min(k, 0.6) * 12) * max(0, 1 - k / 0.6)
    lw, lh = int(600 * s), int(250 * s)
    lx, ly = W // 2 - lw // 2, 330 - lh // 2
    d.rounded_rectangle((lx, ly + 18, lx + lw, ly + lh + 18), 60, fill=INK)
    d.rounded_rectangle((lx, ly, lx + lw, ly + lh), 60, fill=YELLOW, outline=INK, width=14)
    f = font(int(185 * s), b"Bold", "pixelify.ttf")
    tw = d.textlength("Kibi", font=f)
    d.text((W / 2 - tw / 2, ly + lh / 2 - f.size * 0.62), "Kibi", font=f, fill=INK)
    hrt = icon("heart", 11)
    im.paste(hrt, (lx - 120, 300), hrt)
    im.paste(hrt, (lx + lw + 40, 300), hrt)
    for i, (txt, sz, col) in enumerate([("Raise a tiny pixel pet.", 66, INK), ("Feed it. Play. Dress it up.", 50, (80, 92, 125))]):
        ff = font(sz, b"Black" if i == 0 else b"Bold")
        tw = d.textlength(txt, font=ff)
        d.text((W / 2 - tw / 2, 520 + i * 90), txt, font=ff, fill=col)
    # The pets on the grass, hopping in turn.
    g = 1130
    d.rectangle((0, g, W, H), fill=MINT)
    d.rectangle((0, g - 8, W, g), fill=INK)
    for x in range(0, W, 80):
        d.rectangle((x, g + 40, x + 40, g + 52), fill=(76, 180, 162))
    pets = [("rabbit", "hat_bow"), ("dog", "hat_cap"), ("cat", "hat_crown"), ("chick", "hat_flower"), ("fox", "hat_witch")]
    for n, (sp, hat) in enumerate(pets):
        p = other_pet(sp, hat, 11)
        hop = abs(math.sin((k * 2.4 - n * 0.18) * math.pi)) * 40
        im.paste(p, (int(40 + n * 205 + (190 - p.width) / 2), int(g - p.height + 8 - hop)), p)
    # The button, gently pulsing.
    pulse = 1 + 0.04 * math.sin(k * 7)
    bw, bh = int(720 * pulse), int(160 * pulse)
    by = 1300
    d.rounded_rectangle((W / 2 - bw / 2, by + 12, W / 2 + bw / 2, by + bh + 12), 60, fill=(10, 14, 30))
    d.rounded_rectangle((W / 2 - bw / 2, by, W / 2 + bw / 2, by + bh), 60, fill=INK)
    ff = font(int(60 * pulse))
    txt = "Free on the App Store"
    tw = d.textlength(txt, font=ff)
    d.text((W / 2 - tw / 2, by + bh / 2 - ff.size * 0.62), txt, font=ff, fill=WHITE)
    return im


def frame(i, base):
    t = i / FPS
    if t >= END_AT:
        return end_card(t)
    if GAME[0] <= t < GAME[1]:
        return phone(t)
    im = apply_camera(draw_world(t, base), t)
    hook(im, t)
    captions(im, t)
    # A quick white flash on the cut back from the phone.
    if GAME[1] <= t < GAME[1] + 0.12:
        im = Image.blend(im, Image.new("RGB", (W, H), WHITE), 0.6 * (1 - (t - GAME[1]) / 0.12))
    return im


# ------------------------------------------------------------------ sound

def tone(freq, dur, vol=0.2, duty=0.5, kind="square", slide=0.0):
    n = int(SR * dur)
    t = np.arange(n) / SR
    f = freq * (1 + slide * t / max(dur, 1e-6))
    ph = np.cumsum(f) / SR
    if kind == "square":
        w = np.where(ph % 1 < duty, 1.0, -1.0)
    elif kind == "tri":
        w = 2 * np.abs(2 * (ph % 1) - 1) - 1
    else:
        w = np.random.default_rng(int(freq)).uniform(-1, 1, n)
    env = np.clip(np.minimum(t / 0.004, (dur - t) / 0.03), 0, 1)
    return np.convolve(w, np.ones(5) / 5, mode="same") * env * vol


def note(m):
    return 440 * 2 ** ((m - 69) / 12)


def soundtrack():
    n = int(SR * (LENGTH + 1))
    out = np.zeros(n)

    def add(at, x):
        a = int(at * SR)
        if a < n:
            out[a:a + len(x)] += x[:n - a]

    beat = 60 / 108
    # Sad part: slow minor bass and soft bells; happy part (after eating): major, with a beat.
    t, k = 0.0, 0
    sad = [(57, [69, 72, 76]), (53, [65, 69, 72]), (50, [65, 69, 74]), (52, [64, 68, 71])]
    happy = [(60, [72, 76, 79]), (57, [69, 72, 76]), (53, [69, 72, 77]), (55, [71, 74, 79])]
    while t < LENGTH:
        in_game = GAME[0] <= t < GAME[1]
        joyful = t >= EAT[0]
        root, chord = (happy if joyful else sad)[(k // 2) % 4]
        if not (6.4 <= t < 7.6):
            add(t, tone(note(root - 12), beat * 0.9, 0.09, kind="tri"))
            for j, m in enumerate(chord):
                add(t + j * beat / 3, tone(note(m + 12), beat / 3 * 0.9, 0.03 if not joyful else 0.045, duty=0.25))
            if joyful or in_game:
                add(t, tone(70, 0.06, 0.12, kind="noise"))
                add(t + beat / 2, tone(900, 0.03, 0.05, kind="noise"))
        t += beat
        k += 1
    # The pet's voice: a little chirp per letter, from the pet's range.
    scale = [0, 2, 4, 7, 9, 12]
    for start, words, mood, strong in LINES:
        base = 74 if mood != "sad" else 70
        for i, w in enumerate(words):
            letters = [c for c in w if c.isalnum()]
            for j, c in enumerate(letters):
                m = base + scale[(ord(c.lower()) * 5 + j) % len(scale)] + (5 if w in strong else 0)
                add(start + i * WORD + j * WORD / max(1, len(letters)), tone(note(m), 0.045, 0.14, duty=0.25))
    # Landing thud, footsteps, the HUNGRY sting, the tap, munching, the happy chime, the end.
    add(0.0, tone(note(84), 0.35, 0.1, slide=-0.6))
    add(0.35, tone(60, 0.18, 0.35, kind="noise"))
    add(0.35, tone(55, 0.2, 0.3, kind="tri"))
    for s in np.arange(1.45, 4.1, 1 / 3.2):
        add(float(s), tone(note(60), 0.04, 0.08, duty=0.5))
    add(6.55, tone(note(45), 0.5, 0.25, kind="square", duty=0.5))
    add(6.55, tone(120, 0.25, 0.2, kind="noise"))
    add(GAME[0], tone(400, 0.25, 0.08, kind="noise", slide=1.5))
    add(GAME[0] + (GAME[1] - GAME[0]) * (0.3 + 0.7 * 0.35), tone(note(88), 0.06, 0.2))
    add(GAME[1], tone(600, 0.2, 0.07, kind="noise", slide=-0.7))
    for j in range(5):
        add(EAT[0] + 0.4 + j * 0.15, tone(140 + j * 10, 0.07, 0.22, kind="noise"))
    for j, m in enumerate([72, 76, 79, 84]):
        add(10.55 + j * 0.08, tone(note(m), 0.12, 0.13))
    for j, m in enumerate([72, 79, 84, 88]):
        add(END_AT + 0.05 + j * 0.11, tone(note(m), 0.3, 0.13, kind="tri"))
    return (np.clip(out, -1, 1) * 30000).astype(np.int16)


def main():
    global F_CAP, HOME
    out = os.path.abspath(sys.argv[1])
    os.makedirs(os.path.dirname(out), exist_ok=True)
    F_CAP = font(118)
    HOME = Image.open(os.path.join(SHOTS, "home.png")).convert("RGB")
    base = world_base()
    wav = out + ".wav"
    with wave.open(wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(soundtrack()[: int(LENGTH * SR)].tobytes())
    ff = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
                           "-r", str(FPS), "-i", "-", "-i", wav, "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "17",
                           "-preset", "medium", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", out],
                          stdin=subprocess.PIPE)
    for i in range(int(LENGTH * FPS)):
        ff.stdin.write(frame(i, base).tobytes())
    ff.stdin.close()
    ff.wait()
    os.remove(wav)
    print(out)


if __name__ == "__main__":
    main()
