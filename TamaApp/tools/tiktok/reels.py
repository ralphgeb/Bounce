#!/usr/bin/env python3
"""TikTok / Reels ads for Kibi: short vertical videos (1080 x 1920, 30 fps) where a pet talks to you.

  python3 tools/tiktok/reels.py OUT_DIR [FONTS_DIR] [only_this_reel]

The pet "talks" in speech bubbles (typed out letter by letter, with a chiptune babble for each
letter), a hook line sits at the top for the first seconds, and every reel ends on the Kibi card.
Everything important stays inside TikTok's safe area: clear of the caption and buttons along the
bottom and the right-hand side. Fonts: Pixelify Sans and Nunito (Google Fonts, OFL), from FONTS_DIR.
Needs Pillow, numpy and ffmpeg.
"""
import importlib.util, math, os, subprocess, sys, wave
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("ms", os.path.join(HERE, "..", "make_sprites.py"))
ms = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ms)

W, H, FPS, SR = 1080, 1920, 30, 44100
INK = (30, 42, 71)
PAPER = (248, 242, 231)
SKY = (221, 231, 199)
SKYGRID = (204, 217, 175)
MINT = (92, 202, 182)
YELLOW = (255, 190, 69)
CORAL = (255, 140, 110)
BLUE = (110, 152, 240)
WHITE = (255, 255, 255)
ICON_PAL = {"k": INK, "w": WHITE, "p": (244, 163, 184), "a": (247, 160, 77), "m": (130, 200, 255),
            "g": (170, 168, 190), "y": (255, 212, 92), "r": (238, 107, 110), "n": (168, 113, 74), "e": (124, 203, 122),
            "l": (157, 140, 245), "b": WHITE, "s": (232, 226, 240)}
FONTS = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "fonts")


def font(name, size, weight):
    f = ImageFont.truetype(os.path.join(FONTS, name), size)
    f.set_variation_by_name(weight)
    return f


# ---------------------------------------------------------------- sprites

_cache = {}


def pet_img(sp, stage, mood, hat, cell):
    key = (sp, stage, mood, hat, cell)
    if key in _cache:
        return _cache[key]
    rows = ms.sprite(sp, stage, mood)
    hat_rows = ms.ICONS[hat] if hat else []
    top = max(0, len(hat_rows) - 3)
    im = Image.new("RGBA", (16, 16 + top), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            c = ms.color(ch, sp) if ch != "." else None
            if c:
                im.putpixel((x, y + top), tuple(c) + (255,))
    if hat:
        head_top = next(y for y, r in enumerate(rows) if r.strip("."))
        hw = max(len(r) for r in hat_rows)
        ox, oy = (16 - hw) // 2, head_top + top - len(hat_rows) + 2
        for y, row in enumerate(hat_rows):
            for x, ch in enumerate(row):
                if ch != "." and 0 <= oy + y < im.height:
                    im.putpixel((ox + x, oy + y), ICON_PAL[ch] + (255,))
    im = im.resize((im.width * cell, im.height * cell), Image.NEAREST)
    _cache[key] = im
    return im


def icon_img(name, cell):
    key = ("icon", name, cell)
    if key in _cache:
        return _cache[key]
    rows = ms.ICONS[name]
    w = max(len(r) for r in rows)
    im = Image.new("RGBA", (w, len(rows)), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != "." and ch in ICON_PAL:
                im.putpixel((x, y), ICON_PAL[ch] + (255,))
    im = im.resize((w * cell, len(rows) * cell), Image.NEAREST)
    _cache[key] = im
    return im


# ---------------------------------------------------------------- the script

class Reel:
    """A reel is a list of beats; each beat changes the pet or the bubble for a while."""

    def __init__(self, name, hook, species, stage="adult", hat=None, voice=1.0, mood="idle", egg=False, cell=30):
        self.name, self.hook, self.voice, self.cell = name, hook, voice, cell
        self.beats = []
        self.t = 0.6          # the hook gets a moment on its own first
        self.start = dict(species=species, stage=stage, hat=hat, mood=mood, egg=egg)
        self.sounds = []      # (time, kind, extra)

    def say(self, text, mood="happy", hold=1.0, **change):
        dur = len(text) / 17 + hold
        self.beats.append(dict(t=self.t, dur=dur, say=text, mood=mood, **change))
        for i, ch in enumerate(text):
            if ch.isalnum():
                self.sounds.append((self.t + i / 17, "blip", ch))
        self.t += dur
        return self

    def act(self, dur, mood="happy", sound=None, **change):
        self.beats.append(dict(t=self.t, dur=dur, say=None, mood=mood, **change))
        if sound:
            self.sounds.append((self.t, sound, None))
        self.t += dur
        return self

    @property
    def length(self):
        return self.t + END


END = 2.8   # the closing card


def reels():
    r1 = Reel("01_hungry", "POV: you forgot\nto feed your pet", "cat", hat="hat_crown", mood="sad", voice=1.15)
    r1.say("hi.", "sad", 0.7).say("it's been 6 hours.", "sad").say("i'm not mad.", "sad", 0.8) \
      .say("i'm just... hungry.", "sad", 0.9) \
      .act(1.4, "eat", sound="eat", drop="onigiri") \
      .say("ok. you're forgiven.", "happy", 1.2, hearts=True)

    r2 = Reel("02_screentime", "your pet just saw\nyour screen time", "rabbit", hat="hat_bow", mood="idle", voice=1.3)
    r2.say("5 hours of scrolling??", "sad", 0.9).say("and 0 minutes with me", "sad", 0.9) \
      .say("i'm literally right here", "sad", 0.9) \
      .say("...one game? please?", "happy", 0.6) \
      .act(1.6, "happy", sound="win", game=True) \
      .say("best. day. ever.", "happy", 1.1, hearts=True)

    r3 = Reel("03_hats", "rate my hat 1-10", "dog", hat="hat_crown", mood="happy", voice=0.9)
    r3.say("crown? too royal.", "happy", 0.6, hat="hat_crown") \
      .say("witch? too spooky.", "idle", 0.6, hat="hat_witch") \
      .say("santa? too festive.", "idle", 0.6, hat="hat_santa") \
      .say("party hat?", "happy", 0.3, hat="hat_party") \
      .act(1.1, "happy", sound="win", hat="hat_party", confetti=True) \
      .say("22 hats. i need them ALL.", "happy", 1.2, hat="hat_party", confetti=True)

    r4 = Reel("04_hatch", "wait for it...", "chick", stage="child", egg=True, voice=1.5)
    r4.act(1.6, "idle", egg="wobble").act(0.9, "idle", egg="crack", sound="crack") \
      .act(0.8, "happy", egg=False, sound="pop", sparkle=True) \
      .say("...hi!", "happy", 0.6).say("are you my human?", "happy", 0.8) \
      .say("name me something cool", "idle", 0.5) \
      .act(1.6, "idle", name="Nugget") \
      .say("NUGGET. i love it.", "happy", 1.1, name="Nugget", hearts=True)

    r5 = Reel("05_shared", "when you share a pet\nwith your bestie", "fox", hat="hat_witch", voice=1.05, cell=23)
    r5.say("i have 2 humans.", "happy", 0.7, helpers=0) \
      .say("one fed me 3 times today", "happy", 0.6, helpers=1) \
      .say("the other one cleaned me twice", "idle", 0.6, helpers=2) \
      .say("you're my favorite tho", "happy", 0.5, helpers=2) \
      .say("don't tell sam.", "happy", 1.1, helpers=2, hearts=True)
    return [r1, r2, r3, r4, r5]


# ---------------------------------------------------------------- drawing

def rounded(d, box, r, fill, outline=INK, width=8, shadow=10):
    x0, y0, x1, y1 = box
    if shadow:
        d.rounded_rectangle((x0, y0 + shadow, x1, y1 + shadow), r, fill=INK)
    d.rounded_rectangle(box, r, fill=fill, outline=outline, width=width)


def background():
    im = Image.new("RGB", (W, H), PAPER)
    d = ImageDraw.Draw(im)
    for y in range(18, H, 44):
        for x in range(18, W, 44):
            d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=(236, 228, 210))
    return im


BG = None
LCD = (90, 560, 990, 1330)     # the pet's window (x0, y0, x1, y1)
GROUND = 1240


def lcd_base():
    im = Image.new("RGB", (LCD[2] - LCD[0], LCD[3] - LCD[1]), SKY)
    d = ImageDraw.Draw(im)
    for y in range(20, im.height, 36):
        for x in range(20, im.width, 36):
            d.rectangle((x - 3, y - 3, x + 3, y + 3), fill=SKYGRID)
    g = GROUND - LCD[1]
    d.rectangle((0, g, im.width, im.height), fill=MINT)
    d.rectangle((0, g - 6, im.width, g), fill=INK)
    return im


def wrap(d, text, f, width):
    words, lines, cur = text.split(" "), [], ""
    for w in words:
        test = (cur + " " + w).strip()
        if d.textlength(test, font=f) <= width:
            cur = test
        else:
            lines.append(cur)
            cur = w
    lines.append(cur)
    return lines


def text_center(d, cx, y, lines, f, fill, gap=10):
    for line in lines:
        tw = d.textlength(line, font=f)
        d.text((cx - tw / 2, y), line, font=f, fill=fill)
        y += f.size + gap
    return y


def state_at(reel, t):
    """Which beat is running, how far into it, and the pet's look."""
    s = dict(reel.start)
    s.update(mood=reel.start["mood"], say=None, typed="", talking=False, beat=None, bt=0)
    for b in reel.beats:
        if b["t"] <= t:
            for k, v in b.items():
                if k not in ("t", "dur", "say"):
                    s[k] = v
            s["beat"], s["bt"] = b, t - b["t"]
    b = s["beat"]
    if b and b["say"] and s["bt"] < b["dur"]:
        n = min(len(b["say"]), int(s["bt"] * 17) + 1)
        s["say"], s["typed"] = b["say"], b["say"][:n]
        s["talking"] = n < len(b["say"])
    elif b and b["say"] is None and s["bt"] >= b["dur"]:
        pass
    return s


def frame(reel, i, fonts):
    t = i / FPS
    if t >= reel.length - END:
        return end_card(t - (reel.length - END), fonts)
    s = state_at(reel, t)
    im = BG.copy()
    d = ImageDraw.Draw(im)
    # The hook, at the top, from the first frame.
    hook_lines = reel.hook.split("\n")
    hy = 150
    box_h = len(hook_lines) * 92 + 50
    rounded(d, (70, hy, W - 70, hy + box_h), 34, YELLOW)
    text_center(d, W / 2, hy + 22, hook_lines, fonts["hook"], INK, 18)
    # The window, with the pet.
    im.paste(LCD_IMG, (LCD[0], LCD[1]))
    d.rounded_rectangle((LCD[0] - 6, LCD[1] - 6, LCD[2] + 6, LCD[3] + 6), 44, outline=INK, width=12)
    cx = W // 2
    cell = reel.cell
    bob = 0
    if s["talking"]:
        mood = "happy" if (i // 4) % 2 == 0 else s["mood"] if s["mood"] != "happy" else "idle"
        bob = -10 if (i // 4) % 2 == 0 else 0
    else:
        mood = s["mood"]
        if mood == "eat":
            mood = "eat" if (i // 6) % 2 == 0 else "happy"
        bob = -int(6 * abs(math.sin(t * 3))) if mood == "happy" else 0
        if (i % 90) in (40, 41, 42) and mood == "idle":
            mood = "blink"
    egg = s.get("egg")
    if egg:
        name = "egg_crack" if egg == "crack" else "egg"
        e = icon_img(name, cell)
        wob = int(14 * math.sin(t * 22)) if egg in ("wobble", "crack", True) and egg != True else 0
        if egg is True:
            wob = int(6 * math.sin(t * 6))
        im.paste(e, (cx - e.width // 2 + wob, GROUND - e.height + 6), e)
    else:
        p = pet_img(s["species"], s["stage"], mood, s.get("hat"), cell)
        im.paste(p, (cx - p.width // 2, GROUND - p.height + bob + 4), p)
    # Things that happen around the pet.
    if s.get("drop") and s["beat"] and s["beat"].get("drop"):
        bt = s["bt"]
        y = min(GROUND - 260, LCD[1] + 40 + bt * 900)
        if bt < 0.9:
            o = icon_img(s["drop"], 16)
            im.paste(o, (cx + 150, int(y)), o)
    if s.get("hearts"):
        for k in range(4):
            ph = (t * 1.2 + k * 0.25) % 1
            hi = icon_img("heart", 9)
            x = cx - 300 + k * 190 + int(20 * math.sin(t * 3 + k))
            y = int(GROUND - 380 - ph * 260)
            im.paste(hi, (x, y), hi)
    if s.get("confetti"):
        rng = np.random.default_rng(int(t * 10))
        for k in range(26):
            x = int((k * 97 + t * 160 * (1 + k % 3)) % (LCD[2] - LCD[0] - 40)) + LCD[0] + 20
            y = int((k * 53 + t * 420 * (1 + k % 2)) % (GROUND - LCD[1] - 40)) + LCD[1] + 20
            c = [YELLOW, CORAL, BLUE, MINT, (157, 140, 245)][k % 5]
            d.rectangle((x, y, x + 16, y + 16), fill=c)
    if s.get("sparkle"):
        for k, (dx, dy) in enumerate([(-260, -300), (240, -340), (-180, -120), (300, -160), (0, -420)]):
            if (i // 5 + k) % 3:
                sp = icon_img("sparkle", 10)
                im.paste(sp, (cx + dx, GROUND + dy), sp)
    if s.get("game") and s["beat"] and s["beat"].get("game"):
        bt = s["bt"]
        # A little round of the bricks game over the window.
        gx0, gy0 = LCD[0] + 60, LCD[1] + 60
        for row in range(3):
            for col in range(7):
                hit = (row * 7 + col) / 21 < bt / 1.4
                if not hit:
                    c = [CORAL, YELLOW, MINT][row]
                    d.rounded_rectangle((gx0 + col * 112, gy0 + row * 56, gx0 + col * 112 + 100, gy0 + row * 56 + 44), 10, fill=c, outline=INK, width=4)
        coin = icon_img("coin", 10)
        for k in range(int(bt * 6)):
            im.paste(coin, (gx0 + 40 + (k * 131) % 700, int(gy0 + 200 + (k * 37) % 120)), coin)
    if s.get("name"):
        # The naming box, filling in letter by letter.
        nm = s["name"]
        b = s["beat"]
        n = len(nm) if b.get("say") else min(len(nm), int(s["bt"] * 6))
        rounded(d, (230, LCD[1] + 50, W - 230, LCD[1] + 170), 26, PAPER, shadow=6)
        shown = nm[:n] + ("|" if (i // 8) % 2 == 0 and n < len(nm) else "")
        f = fonts["name"]
        tw = d.textlength(shown or " ", font=f)
        d.text((W / 2 - tw / 2, LCD[1] + 70), shown, font=f, fill=INK if n else (150, 150, 160))
    if s.get("helpers") is not None:
        helpers_card(d, s["helpers"], fonts)
    # The speech bubble, under the window, pointing up at the pet.
    if s["say"]:
        f = fonts["bubble"]
        lines = wrap(d, s["say"], f, W - 260)
        bh = len(lines) * (f.size + 14) + 60
        by = LCD[3] + 46
        d.polygon([(cx - 40, by + 4), (cx + 40, by + 4), (cx, by - 46)], fill=WHITE, outline=INK)
        rounded(d, (90, by, W - 90, by + bh), 36, WHITE)
        d.polygon([(cx - 34, by + 8), (cx + 34, by + 8), (cx, by - 36)], fill=WHITE)
        d.line([(cx - 40, by + 4), (cx, by - 46), (cx + 40, by + 4)], fill=INK, width=8)
        # Type out the visible part, keeping the full layout so lines don't jump.
        shown, left = [], len(s["typed"])
        for ln in lines:
            take = min(len(ln), left)
            shown.append(ln[:take])
            left -= take + 1
        y = by + 30
        x = W / 2 - max(d.textlength(ln, font=f) for ln in lines) / 2
        for part in shown:
            d.text((x, y), part, font=f, fill=INK)
            y += f.size + 14
    return im


def helpers_card(d, step, fonts):
    """Who did what for the pet, like the app's Helpers list."""
    rows = [("You", "fed x3", YELLOW), ("Sam", "cleaned x2", MINT)][:step]
    if not rows:
        return
    x0, y0 = 130, LCD[1] + 34
    rounded(d, (x0, y0, W - 130, y0 + 50 + 86 * len(rows)), 28, WHITE, shadow=6)
    f, f2 = fonts["helper"], fonts["helper2"]
    y = y0 + 32
    for who, what, c in rows:
        d.ellipse((x0 + 30, y, x0 + 100, y + 70), fill=c, outline=INK, width=5)
        d.text((x0 + 126, y + 8), who, font=f, fill=INK)
        tw = d.textlength(what, font=f2)
        d.text((W - 130 - 40 - tw, y + 12), what, font=f2, fill=(120, 126, 150))
        y += 86


def end_card(t, fonts):
    im = Image.new("RGB", (W, H), (199, 227, 246))
    d = ImageDraw.Draw(im)
    for y in range(18, H, 44):
        for x in range(18, W, 44):
            d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=(226, 240, 250))
    # The logo, popping in.
    k = min(1, t / 0.25)
    s = 0.7 + 0.3 * k
    lw, lh = int(620 * s), int(260 * s)
    lx, ly = W // 2 - lw // 2, 420 - lh // 2
    d.rounded_rectangle((lx, ly + 18, lx + lw, ly + lh + 18), 60, fill=INK)
    d.rounded_rectangle((lx, ly, lx + lw, ly + lh), 60, fill=YELLOW, outline=INK, width=14)
    f = font("pixelify.ttf", int(190 * s), b"Bold")
    tw = d.textlength("Kibi", font=f)
    d.text((W / 2 - tw / 2, ly + lh / 2 - f.size * 0.62), "Kibi", font=f, fill=INK)
    heart = icon_img("heart", 12)
    im.paste(heart, (lx - 130, 380), heart)
    im.paste(heart, (lx + lw + 40, 380), heart)
    text_center(d, W / 2, 640, ["Raise a tiny pixel pet."], fonts["end"], INK)
    text_center(d, W / 2, 730, ["Feed it, play, dress it up."], fonts["end2"], (80, 92, 125))
    # The pets on the grass.
    g = 1150
    d.rectangle((0, g, W, H), fill=MINT)
    d.rectangle((0, g - 8, W, g), fill=INK)
    pets = [("cat", "hat_crown"), ("rabbit", "hat_bow"), ("dog", "hat_cap"), ("bear", "hat_beanie"),
            ("chick", "hat_flower"), ("fox", "hat_witch"), ("penguin", "hat_santa")]
    for n, (sp, hat) in enumerate(pets):
        p = pet_img(sp, "adult", "happy", hat, 8)
        hop = -16 if (int(t * 6) + n) % 2 == 0 else 0
        im.paste(p, (12 + n * 152, g - p.height + 6 + hop), p)
    # The button.
    by = 1260
    rounded(d, (190, by, W - 190, by + 150), 50, INK, outline=INK, shadow=0)
    text_center(d, W / 2, by + 36, ["Free on the App Store"], fonts["button"], WHITE)
    return im


# ---------------------------------------------------------------- sound

def tone(freq, dur, vol=0.25, duty=0.5, kind="square"):
    n = int(SR * dur)
    t = np.arange(n) / SR
    if kind == "square":
        w = np.where((t * freq) % 1 < duty, 1.0, -1.0)
    elif kind == "tri":
        w = 2 * np.abs(2 * ((t * freq) % 1) - 1) - 1
    else:
        w = np.random.default_rng(3).uniform(-1, 1, n)
    env = np.minimum(1, np.minimum(t / 0.005, (dur - t) / 0.03).clip(0))
    w = np.convolve(w, np.ones(5) / 5, mode="same")
    return w * env * vol


def note(m):
    return 440 * 2 ** ((m - 69) / 12)


def soundtrack(reel):
    n = int(SR * reel.length) + SR
    out = np.zeros(n)

    def add(at, x):
        a = int(at * SR)
        out[a:a + len(x)] += x[:max(0, n - a)]

    # Music: a soft loop (bass and a bell arpeggio), quiet under the voice.
    bpm, beat = 112, 60 / 112
    prog = [(57, [69, 72, 76]), (53, [65, 69, 72]), (60, [67, 72, 76]), (55, [67, 71, 74])]
    t, k = 0.0, 0
    while t < reel.length:
        root, chord = prog[(k // 4) % 4]
        add(t, tone(note(root - 12), beat * 0.9, 0.10, kind="tri"))
        for j, m in enumerate(chord + [chord[1]]):
            add(t + j * beat / 4, tone(note(m + 12), beat / 4 * 0.9, 0.035, duty=0.25))
        t += beat
        k += 1
    # The pet's babble: a short pulse per letter, pitched by the letter, in the pet's own range.
    scale = [0, 2, 4, 7, 9, 12, 14]
    base = 72 + 12 * math.log2(reel.voice)
    for at, kind, ch in reel.sounds:
        if kind == "blip":
            m = base + scale[(ord(ch.lower()) * 7) % len(scale)]
            add(at, tone(note(m), 0.05, 0.16, duty=0.25) + np.pad(tone(note(m + 12), 0.03, 0.05), (0, int(0.02 * SR))))
        elif kind == "eat":
            for j in range(4):
                add(at + j * 0.22, tone(90, 0.08, 0.25, kind="noise") * 0.6)
        elif kind == "win":
            for j, m in enumerate([72, 76, 79, 84]):
                add(at + j * 0.09, tone(note(m), 0.12, 0.18))
        elif kind == "crack":
            add(at, tone(200, 0.12, 0.3, kind="noise"))
        elif kind == "pop":
            add(at, tone(note(84), 0.06, 0.2))
            add(at + 0.06, tone(note(91), 0.08, 0.15))
    # The closing chime.
    for j, m in enumerate([72, 79, 84, 88]):
        add(reel.length - END + 0.05 + j * 0.1, tone(note(m), 0.25, 0.14, kind="tri"))
    out = np.clip(out, -1, 1)
    return (out * 32000).astype(np.int16)


# ---------------------------------------------------------------- main

def main():
    global BG, LCD_IMG
    out = os.path.abspath(sys.argv[1])
    only = sys.argv[3] if len(sys.argv) > 3 else None
    os.makedirs(out, exist_ok=True)
    BG = background()
    LCD_IMG = lcd_base()
    fonts = {
        "hook": font("nunito.ttf", 78, b"Black"),
        "bubble": font("nunito.ttf", 70, b"ExtraBold"),
        "name": font("nunito.ttf", 66, b"Black"),
        "helper": font("nunito.ttf", 54, b"Black"),
        "helper2": font("nunito.ttf", 46, b"Bold"),
        "end": font("nunito.ttf", 66, b"Black"),
        "end2": font("nunito.ttf", 50, b"Bold"),
        "button": font("nunito.ttf", 62, b"Black"),
    }
    for reel in reels():
        if only and only not in reel.name:
            continue
        frames = int(reel.length * FPS)
        wav = os.path.join(out, reel.name + ".wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes(soundtrack(reel)[: int(reel.length * SR)].tobytes())
        mp4 = os.path.join(out, f"kibi_{reel.name}.mp4")
        ff = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
                               "-r", str(FPS), "-i", "-", "-i", wav, "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "18",
                               "-preset", "medium", "-c:a", "aac", "-b:a", "160k", "-shortest", "-movflags", "+faststart", mp4],
                              stdin=subprocess.PIPE)
        for i in range(frames):
            im = frame(reel, i, fonts)
            ff.stdin.write(im.tobytes())
            if i == int(2.2 * FPS):
                im.save(os.path.join(out, f"kibi_{reel.name}_still.png"))
        ff.stdin.close()
        ff.wait()
        os.remove(wav)
        print(mp4, f"{reel.length:.1f}s")


if __name__ == "__main__":
    main()
