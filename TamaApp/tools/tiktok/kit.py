"""Shared parts for the Kibi TikTok reels: sprites, fonts, captions, the end card with Apple's
official "Download on the App Store" badge, chiptune sound and the encoder.

The badge (appstore_badge.svg) is Apple's own artwork, unaltered; appstore_badge.png is it rendered
at 1200 px wide. Apple's rules: don't change its colours or words, keep clear space around it, and
show it no smaller than 40 px tall on screen.
"""
import importlib.util, math, os, subprocess, wave
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("ms", os.path.join(HERE, "..", "make_sprites.py"))
ms = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(ms)
SHOTS = os.path.join(HERE, "..", "appstore", "shots")
FONTS = os.path.join(HERE, "fonts")

W, H, FPS, SR = 1080, 1920, 30, 44100
INK = (30, 42, 71)
INK2 = (80, 92, 125)
SKY = (199, 227, 246)
SKYDOT = (226, 240, 250)
MINT = (92, 202, 182)
MINT2 = (76, 180, 162)
YELLOW = (255, 190, 69)
CORAL = (255, 140, 110)
PINK = (244, 163, 184)
LILAC = (157, 140, 245)
BLUE = (91, 141, 239)
WHITE = (255, 255, 255)
CREAM = (248, 242, 231)
SAGE = (226, 232, 208)
ICON_PAL = {"k": INK, "w": WHITE, "p": PINK, "a": (247, 160, 77), "m": (130, 200, 255),
            "g": (170, 168, 190), "y": (255, 212, 92), "r": (238, 107, 110), "n": (168, 113, 74), "e": (124, 203, 122),
            "l": LILAC, "b": WHITE, "s": (232, 226, 240)}
PETS = [("cat", "hat_crown"), ("rabbit", "hat_bow"), ("dog", "hat_cap"), ("bear", "hat_beanie"),
        ("chick", "hat_flower"), ("fox", "hat_witch"), ("penguin", "hat_santa"), ("unicorn", None)]
NAMES = {"cat": "Cat", "rabbit": "Bunny", "dog": "Pup", "bear": "Bear", "chick": "Chick", "fox": "Fox",
         "penguin": "Penguin", "unicorn": "Unicorn"}


# ------------------------------------------------------------------ maths

def ease(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def back(x, s=1.7):
    """Ease out with a little overshoot: things pop into place."""
    x = max(0.0, min(1.0, x)) - 1
    return x * x * ((s + 1) * x + s) + 1


def lerp(a, b, x):
    return a + (b - a) * x


def clamp(x, a=0.0, b=1.0):
    return max(a, min(b, x))


# ------------------------------------------------------------------ fonts and sprites

_c = {}

# Text in other languages: a rounded bold font per language, fetched from Google Fonts' GitHub on
# first use (the files are big, so they are not committed), and Apple's badge in that language.
LANG = "en"
LANG_FONTS = {
    "ja": ("mplus_rounded_black.ttf", "mplusrounded1c/MPLUSRounded1c-Black.ttf", None),
    "ko": ("jua.ttf", "jua/Jua-Regular.ttf", None),
    "zh": ("noto_sans_sc.ttf", "notosanssc/NotoSansSC%5Bwght%5D.ttf", b"Black"),
    "ar": ("readex.ttf", "readexpro/ReadexPro%5BHEXP,wght%5D.ttf", b"Bold"),
}
LANGS = ["en", "ja", "ko", "zh", "es", "pt", "fr", "de", "ar"]
RTL = False
WORD_SPACE = 0.25


def set_lang(lang):
    global LANG, WORD_SPACE, RTL
    LANG = lang
    WORD_SPACE = 0.04 if lang in ("ja", "zh") else 0.25
    RTL = lang == "ar"
    if lang in LANG_FONTS:
        name, src, _ = LANG_FONTS[lang]
        path = os.path.join(FONTS, name)
        if not os.path.exists(path):
            subprocess.run(["curl", "-sfL", "-o", path, "https://raw.githubusercontent.com/google/fonts/main/ofl/" + src],
                           check=True)


def font(size, weight=b"Black", name="nunito.ttf"):
    if name == "nunito.ttf" and LANG in LANG_FONTS:
        name, _, var = LANG_FONTS[LANG]
        weight = var
    key = ("font", size, weight, name)
    if key not in _c:
        f = ImageFont.truetype(os.path.join(FONTS, name), size)
        if weight:
            f.set_variation_by_name(weight)
        _c[key] = f
    return _c[key]


def pixel_font(size):
    return font(size, b"Bold", "pixelify.ttf")


def pet(sp, mood="idle", hat=None, cell=30, stage="adult"):
    """A pet sprite (16 x 16 cells, plus room for a hat), scaled up with hard pixel edges."""
    key = ("pet", sp, mood, hat, cell, stage)
    if key not in _c:
        rows = ms.sprite(sp, stage, mood)
        hrows = ms.ICONS[hat] if hat else []
        top = max(0, len(hrows) - 3)
        im = Image.new("RGBA", (16, 16 + top), (0, 0, 0, 0))
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                c = ms.color(ch, sp) if ch != "." else None
                if c:
                    im.putpixel((x, y + top), tuple(c) + (255,))
        if hrows:
            head_top = next(y for y, r in enumerate(rows) if r.strip("."))
            hw = max(len(r) for r in hrows)
            ox, oy = (16 - hw) // 2, head_top + top - len(hrows) + 2
            for y, row in enumerate(hrows):
                for x, ch in enumerate(row):
                    if ch != "." and 0 <= oy + y < im.height:
                        im.putpixel((ox + x, oy + y), ICON_PAL[ch] + (255,))
        _c[key] = im.resize((im.width * cell, im.height * cell), Image.NEAREST)
    return _c[key]


def silhouette(img, color=INK):
    a = img.split()[3]
    s = Image.new("RGBA", img.size, color + (255,))
    s.putalpha(a)
    return s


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


def paste_c(im, sprite, cx, bottom, sx=1.0, sy=1.0):
    """Paste a sprite centred on cx with its bottom at `bottom`, squashed by sx, sy."""
    if sx != 1 or sy != 1:
        sprite = sprite.resize((max(1, int(sprite.width * sx)), max(1, int(sprite.height * sy))), Image.NEAREST)
    im.paste(sprite, (int(cx - sprite.width / 2), int(bottom - sprite.height)), sprite)


def shot(name):
    key = ("shot", name)
    if key not in _c:
        _c[key] = Image.open(os.path.join(SHOTS, name + ".png")).convert("RGB")
    return _c[key]


def badge(width):
    key = ("badge", width, LANG)
    if key not in _c:
        name = "appstore_badge.png" if LANG == "en" else f"appstore_badge_{LANG}.png"
        b = Image.open(os.path.join(HERE, name)).convert("RGBA")
        _c[key] = b.resize((width, round(b.height * width / b.width)), Image.LANCZOS)
    return _c[key]


# ------------------------------------------------------------------ scenery

def sky(color=SKY, dot=SKYDOT, step=44):
    key = ("sky", color, dot, step)
    if key not in _c:
        im = Image.new("RGB", (W, H), color)
        d = ImageDraw.Draw(im)
        for y in range(step // 2, H, step):
            for x in range(step // 2, W, step):
                d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=dot)
        _c[key] = im
    return _c[key].copy()


def grass(d, y, top=MINT, dash=MINT2):
    d.rectangle((0, y, W, H), fill=top)
    d.rectangle((0, y - 8, W, y), fill=INK)
    for x in range(0, W, 80):
        d.rectangle((x, y + 40, x + 40, y + 52), fill=dash)


def cloud(d, x, y, s=1.0, fill=WHITE):
    u = 14 * s
    d.rectangle((x, y + 2 * u, x + 10 * u, y + 4 * u), fill=fill)
    d.rectangle((x + 2 * u, y + u, x + 7 * u, y + 2 * u), fill=fill)
    d.rectangle((x + 3 * u, y, x + 6 * u, y + u), fill=fill)


def logo(im, cx, cy, s=1.0):
    """The Kibi word mark on its yellow tile, with hearts either side."""
    d = ImageDraw.Draw(im)
    lw, lh = int(600 * s), int(250 * s)
    lx, ly = int(cx - lw / 2), int(cy - lh / 2)
    d.rounded_rectangle((lx, ly + int(18 * s), lx + lw, ly + lh + int(18 * s)), int(60 * s), fill=INK)
    d.rounded_rectangle((lx, ly, lx + lw, ly + lh), int(60 * s), fill=YELLOW, outline=INK, width=max(2, int(14 * s)))
    f = pixel_font(max(8, int(185 * s)))
    tw = d.textlength("Kibi", font=f)
    d.text((cx - tw / 2, cy - f.size * 0.62), "Kibi", font=f, fill=INK)
    hrt = icon("heart", max(1, int(11 * s)))
    im.paste(hrt, (int(lx - 120 * s), int(cy - 30 * s)), hrt)
    im.paste(hrt, (int(lx + lw + 40 * s), int(cy - 30 * s)), hrt)


# ------------------------------------------------------------------ text

def outlined(im, text, cx, cy, size, fill=WHITE, stroke=INK, sw=None, scale=1.0, f=None):
    """Big outlined caption text centred on (cx, cy), optionally popped bigger."""
    f = f or font(size)
    sw = sw if sw is not None else max(4, size // 9)
    probe = ImageDraw.Draw(im)
    tw = probe.textlength(text, font=f)
    layer = Image.new("RGBA", (int(tw + sw * 2 + 40), int(f.size * 1.5 + sw * 2)), (0, 0, 0, 0))
    ImageDraw.Draw(layer).text((sw + 20, sw), text, font=f, fill=fill, stroke_width=sw, stroke_fill=stroke)
    if scale != 1:
        layer = layer.resize((max(1, int(layer.width * scale)), max(1, int(layer.height * scale))), Image.BILINEAR)
    im.paste(layer, (int(cx - layer.width / 2), int(cy - layer.height / 2)), layer)


def words(im, t, start, ws, y, size=118, strong=(), gap=0.26, max_w=980):
    """Creator-style captions: each word pops in on its beat, strong words in yellow. Wraps to lines."""
    d = ImageDraw.Draw(im)
    f = font(size)
    space = size * WORD_SPACE
    rows, row, rw = [], [], 0
    for i, w in enumerate(ws):
        tw = d.textlength(w, font=f)
        if row and rw + space + tw > max_w:
            rows.append(row)
            row, rw = [], 0
        row.append((i, w, tw))
        rw += (space if rw else 0) + tw
    rows.append(row)
    for r, row in enumerate(rows):
        total = sum(tw for _, _, tw in row) + space * (len(row) - 1)
        x = W / 2 - total / 2
        if RTL:
            x = W / 2 + total / 2          # right to left: the first word sits on the right
        for i, w, tw in row:
            age = t - (start + i * gap)
            if age < 0:
                return
            s = 1.0 + 0.35 * max(0, 1 - age / 0.12)
            cx = x - tw / 2 if RTL else x + tw / 2
            outlined(im, w, cx, y + r * size * 1.15, size, YELLOW if w in strong else WHITE, scale=s, f=f)
            x += -(tw + space) if RTL else tw + space


def parse(items):
    """["you're", "*forgiven."] -> the words, and the set of starred (yellow) ones."""
    return [w.lstrip("*") for w in items], {w.lstrip("*") for w in items if w.startswith("*")}


def fit(text, size, width=960):
    """The biggest font size up to `size` at which `text` fits in `width`."""
    probe = ImageDraw.Draw(Image.new("RGB", (1, 1)))
    while size > 30 and probe.textlength(text, font=font(size)) > width:
        size -= 4
    return size


def tiktok_box(im, lines, y=170, size=54):
    """TikTok's own text style: black text on white rounded boxes."""
    d = ImageDraw.Draw(im)
    f = font(size)
    lh = int(size * 1.37)
    for k, ln in enumerate(lines):
        tw = d.textlength(ln, font=f)
        d.rounded_rectangle((W / 2 - tw / 2 - 26, y + k * lh - 6, W / 2 + tw / 2 + 26, y + (k + 1) * lh), 18, fill=WHITE)
    for k, ln in enumerate(lines):
        tw = d.textlength(ln, font=f)
        d.text((W / 2 - tw / 2, y + k * lh + 2), ln, font=f, fill=(20, 20, 24))


def pill(im, text, cx, cy, size=48, fill=WHITE, color=INK, border=INK, pad=30):
    d = ImageDraw.Draw(im)
    f = font(size)
    tw = d.textlength(text, font=f)
    h = size * 1.5
    box = (cx - tw / 2 - pad, cy - h / 2, cx + tw / 2 + pad, cy + h / 2)
    d.rounded_rectangle((box[0], box[1] + 8, box[2], box[3] + 8), int(h / 2), fill=INK)
    d.rounded_rectangle(box, int(h / 2), fill=fill, outline=border, width=6)
    d.text((cx - tw / 2, cy - size * 0.68), text, font=f, fill=color)


# ------------------------------------------------------------------ the closing card

def end_card(k, line1="Raise a tiny pixel pet.", line2="Feed it. Play. Dress it up.", pets=None, free="Free to play"):
    """The last ~3 s: logo, tagline, pets on the grass, and Apple's badge with a tap hint."""
    im = sky()
    d = ImageDraw.Draw(im)
    for i, (cx, cy, s) in enumerate([(70, 120, 1.0), (720, 210, 1.3), (380, 880, 0.8)]):
        cloud(d, (cx + k * 30 * (i + 1)) % (W + 300) - 150, cy, s)
    s = 0.6 + 0.4 * back(k / 0.3)
    logo(im, W / 2, 330, s)
    for i, (txt, sz, col) in enumerate([(line1, 66, INK), (line2, 50, INK2)]):
        a = clamp((k - 0.15 - i * 0.12) / 0.2)
        if a <= 0:
            continue
        while True:
            ff = font(sz, b"Black" if i == 0 else b"Bold")
            tw = d.textlength(txt, font=ff)
            if tw < 960 or sz < 30:
                break
            sz -= 2
        d.text((W / 2 - tw / 2, 560 + i * 90 + (1 - ease(a)) * 30), txt, font=ff, fill=col)
    g = 1170
    grass(d, g)
    for fx, fy, c in [(80, 1290, PINK), (990, 1320, YELLOW), (120, 1620, WHITE), (960, 1660, PINK), (300, 1780, YELLOW),
                      (780, 1800, WHITE)]:
        u = 10
        d.rectangle((fx - u // 2, fy + u, fx + u // 2, fy + 4 * u), fill=MINT2)
        for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            d.rectangle((fx + dx * u - u // 2, fy + dy * u - u // 2, fx + dx * u + u // 2, fy + dy * u + u // 2), fill=c)
        d.rectangle((fx - u // 2, fy - u // 2, fx + u // 2, fy + u // 2), fill=YELLOW if c != YELLOW else CORAL)
    pets = pets or [PETS[1], PETS[2], PETS[0], PETS[4], PETS[5]]
    n = len(pets)
    slot = (W - 80) / n
    for i, (sp, hat) in enumerate(pets):
        p = pet(sp, "happy", hat, 12 if n <= 5 else 8)
        hop = abs(math.sin((k * 2.4 - i * 0.18) * math.pi)) * 40
        appear = back((k - 0.1 - i * 0.06) / 0.25)
        if appear <= 0:
            continue
        paste_c(im, p, 40 + slot * (i + 0.5), g + 8 - hop, appear, appear)
    # "Free" tag and the official badge, gently rising in; a soft ring pulses behind it.
    a = clamp((k - 0.35) / 0.3)
    bw = 660 if LANG == "en" else 560
    b = badge(bw)
    by = 1340 + (1 - ease(a)) * 120
    if a > 0:
        ring = (k * 1.1) % 1
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        grow = 14 + ring * 50
        od.rounded_rectangle((W / 2 - bw / 2 - grow, by - grow, W / 2 + bw / 2 + grow, by + b.height + grow),
                             int(60 + grow), outline=(255, 255, 255, int(200 * (1 - ring) * a)), width=10)
        im.paste(ov, (0, 0), ov)
        im.paste(b, (int(W / 2 - bw / 2), int(by)), b)
        ff = font(56, b"Black")
        txt = free
        tw = d.textlength(txt, font=ff)
        d = ImageDraw.Draw(im)
        d.text((W / 2 - tw / 2, by - 112), txt, font=ff, fill=WHITE, stroke_width=8, stroke_fill=INK)
    return im


# ------------------------------------------------------------------ sound

def tone(freq, dur, vol=0.2, duty=0.5, kind="square", slide=0.0):
    n = max(1, int(SR * dur))
    t = np.arange(n) / SR
    f = freq * (1 + slide * t / max(dur, 1e-6))
    ph = np.cumsum(f) / SR
    if kind == "square":
        w = np.where(ph % 1 < duty, 1.0, -1.0)
    elif kind == "tri":
        w = 2 * np.abs(2 * (ph % 1) - 1) - 1
    elif kind == "sine":
        w = np.sin(2 * np.pi * ph)
    else:
        w = np.random.default_rng(int(freq * 7 + dur * 1000)).uniform(-1, 1, n)
    env = np.clip(np.minimum(t / 0.004, (dur - t) / 0.03), 0, 1)
    return np.convolve(w, np.ones(5) / 5, mode="same") * env * vol


def note(m):
    return 440 * 2 ** ((m - 69) / 12)


class Mix:
    def __init__(self, length):
        self.n = int(SR * (length + 1))
        self.out = np.zeros(self.n)

    def add(self, at, x):
        a = int(at * SR)
        if 0 <= a < self.n:
            self.out[a:a + len(x)] += x[:self.n - a]

    def arp(self, at, notes, step, vol=0.12, kind="square", duty=0.25, dur=None):
        for j, m in enumerate(notes):
            self.add(at + j * step, tone(note(m), dur or step * 1.6, vol, duty=duty, kind=kind))

    def music(self, t0, t1, bpm, chords, vol=1.0, drums=True, skip=()):
        """Chiptune: triangle bass, a square arpeggio per chord, kick and hat."""
        beat = 60 / bpm
        t, k = t0, 0
        while t < t1 - 0.01:
            if not any(a <= t < b for a, b in skip):
                root, chord = chords[(k // 2) % len(chords)]
                self.add(t, tone(note(root - 12), beat * 0.9, 0.1 * vol, kind="tri"))
                for j, m in enumerate(chord):
                    self.add(t + j * beat / 3, tone(note(m + 12), beat / 3 * 0.9, 0.04 * vol, duty=0.25))
                if drums:
                    self.add(t, tone(70, 0.07, 0.16 * vol, kind="noise"))
                    self.add(t + beat / 2, tone(900, 0.03, 0.06 * vol, kind="noise"))
            t += beat
            k += 1

    def babble(self, start, ws, gap=0.26, base=74, strong=()):
        """The pet's voice: a chirp per letter."""
        scale = [0, 2, 4, 7, 9, 12]
        for i, w in enumerate(ws):
            letters = [c for c in w if c.isalnum()] or ["a"]
            for j, c in enumerate(letters):
                m = base + scale[(ord(c.lower()) * 5 + j) % len(scale)] + (5 if w in strong else 0)
                self.add(start + i * gap + j * gap / len(letters), tone(note(m), 0.045, 0.14, duty=0.25))

    def pop(self, at, pitch=80, vol=0.14):
        self.add(at, tone(note(pitch), 0.08, vol, duty=0.5, slide=0.8))

    def whoosh(self, at, up=True, vol=0.08):
        self.add(at, tone(400 if up else 700, 0.22, vol, kind="noise", slide=1.4 if up else -0.6))

    def thud(self, at, vol=0.3):
        self.add(at, tone(60, 0.18, vol, kind="noise"))
        self.add(at, tone(55, 0.2, vol * 0.9, kind="tri"))

    def coin(self, at, vol=0.12):
        self.add(at, tone(note(88), 0.05, vol))
        self.add(at + 0.05, tone(note(95), 0.12, vol))

    def fanfare(self, at, vol=0.14):
        for j, m in enumerate([72, 76, 79, 84]):
            self.add(at + j * 0.1, tone(note(m), 0.3, vol, kind="tri"))
            self.add(at + j * 0.1, tone(note(m + 12), 0.12, vol * 0.5, duty=0.25))

    def pcm(self, length):
        return (np.clip(self.out[: int(length * SR)], -1, 1) * 30000).astype(np.int16)


# ------------------------------------------------------------------ output

def render(out, length, frame, audio):
    """Pipe frames into ffmpeg: H.264, yuv420p, AAC. `frame(i)` returns a W x H RGB image."""
    out = os.path.abspath(out)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    wav = out + ".wav"
    with wave.open(wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(audio.tobytes())
    ff = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
                           "-r", str(FPS), "-i", "-", "-i", wav, "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "17",
                           "-preset", "medium", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", out],
                          stdin=subprocess.PIPE)
    for i in range(int(length * FPS)):
        ff.stdin.write(frame(i).convert("RGB").tobytes())
    ff.stdin.close()
    ff.wait()
    os.remove(wav)
    return out


def contact(frame, times, path, cols=6, w=270):
    """A sheet of stills at the given times, for checking a reel by eye."""
    h = int(w * H / W)
    rows = (len(times) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (w + 10) + 10, rows * (h + 40) + 10), WHITE)
    d = ImageDraw.Draw(sheet)
    for n, t in enumerate(times):
        im = frame(int(t * FPS)).convert("RGB").resize((w, h), Image.LANCZOS)
        x, y = 10 + (n % cols) * (w + 10), 10 + (n // cols) * (h + 40)
        sheet.paste(im, (x, y))
        d.text((x, y + h + 6), f"{t:.2f}s", fill=INK, font=font(24, b"Bold"))
    sheet.save(path)
