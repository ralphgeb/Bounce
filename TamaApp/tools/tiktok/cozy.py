"""The cosy pixel room from reel_hungry.py, plus the bits every talking-pet reel shares: what the pet
says and when, a face per line, the camera, and the real app on a phone with a finger tapping."""
import math
from PIL import Image, ImageDraw
import kit
import reel_hungry as rh
from kit import W, H, INK, YELLOW, WHITE, ease, lerp, clamp

GROUND = rh.GROUND
WORD = 0.26


def room_base():
    return rh.room_base()


NIGHT = rh.DAYS[0] + 2.97 / 3 * (rh.DAYS[1] - rh.DAYS[0])     # a moment of the hungry reel's fast days that is night


def room(t, base, calendar=False, night=False):
    """The room at time t: a normal sunny day in the window (or a moonlit night), the clock ticking."""
    small = base.copy()
    d = ImageDraw.Draw(small)
    rh.window_glass(d, NIGHT if night else t + 10)     # past the fast-days part of the hungry reel: a plain day
    rh.clock_hands(d, t + 10)
    if calendar:
        rh.calendar_marks(d, t + 10)
    return small.resize((W, H), Image.NEAREST)


class Talk:
    """Lines: (start, ["words", "*strong"], mood). Hidden while `hide(t)` is true."""

    def __init__(self, lines, end_at, hide=lambda t: False):
        self.lines = [(s, *kit.parse(ws), m) for s, ws, m in lines]
        self.end_at = end_at
        self.hide = hide

    def at(self, t):
        cur = None
        for ln in self.lines:
            if ln[0] <= t:
                cur = ln
        if cur is None or t >= self.end_at or self.hide(t):
            return None
        nxt = [ln[0] for ln in self.lines if ln[0] > cur[0]] + [self.end_at]
        if t > min(nxt[0], cur[0] + len(cur[1]) * WORD + 1.6):
            return None
        return cur

    def talking(self, t):
        ln = self.at(t)
        return ln is not None and t < ln[0] + len(ln[1]) * WORD + 0.1

    def mood(self, t, default="idle"):
        mood = default
        for ln in self.lines:
            if ln[0] <= t + 0.05:
                mood = ln[3]
        if mood in ("idle", "happy") and (t % 2.7) < 0.1 and not self.talking(t):
            return "blink"
        return mood

    def draw(self, im, t, y=520, size=118):
        ln = self.at(t)
        if ln:
            kit.words(im, t, ln[0], ln[1], y, size, ln[2], WORD)

    def voice(self, mix, base=74):
        for start, words, strong, mood in self.lines:
            mix.babble(start, words, WORD, base - (4 if mood == "sad" else 0), strong)

    def squash(self, t):
        if self.talking(t):
            s = abs(math.sin(t * math.pi * 7.5)) * 0.06
            return 1 + s * 0.6, 1 - s
        return 1.0, 1.0


def drop_in(t, land=0.35):
    """The opening: falls in from above the screen, lands with a squash. Returns lift, sx, sy."""
    if t < land:
        k = t / land
        return (1 - k * k) * 1500, 0.9, 1.15
    if t < land + 0.25:
        sq = math.sin((t - land) / 0.25 * math.pi) * 0.22
        return 0.0, 1 + sq, 1 - sq
    return 0.0, 1.0, 1.0


def dust(im, t, x, land=0.35):
    if land <= t < land + 0.55:
        d = ImageDraw.Draw(im)
        k = (t - land) / 0.55
        for side in (-1, 1):
            for j in range(3):
                r = 18 + 26 * k
                cx = x + side * (200 + 160 * k + j * 40)
                cy = GROUND - 20 - j * 30 * k
                d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(255, 250, 240))


def put_pet(im, sprite, x, lift=0.0, sx=1.0, sy=1.0, ground=GROUND, flip=False):
    sw = int(300 * (1 - min(lift, 600) / 900) * sprite.width / 480)
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse((x - sw / 2, ground - 12, x + sw / 2, ground + 14), fill=(60, 40, 90, 70))
    im.paste(sh, (0, 0), sh)
    if flip:
        sprite = sprite.transpose(Image.FLIP_LEFT_RIGHT)
    kit.paste_c(im, sprite, x, ground + 10 - lift, sx, sy)


def camera(im, t, z=1.0, cx=W / 2, cy=H / 2, shake=0.0):
    sx = int(math.sin(t * 90) * shake) if shake else 0
    sy = int(math.cos(t * 77) * shake) if shake else 0
    if z == 1 and not shake:
        return im
    cw, ch = W / z, H / z
    x0 = min(max(cx - cw / 2, 0), W - cw) - sx / z
    y0 = min(max(cy - ch / 2, 0), H - ch) - sy / z
    return im.transform((W, H), Image.EXTENT, (x0, y0, x0 + cw, y0 + ch), Image.NEAREST)


def flash(im, k, strength=0.7):
    """A white flash fading over k in 0..1."""
    if 0 <= k < 1:
        return Image.blend(im, Image.new("RGB", (W, H), WHITE), strength * (1 - k))
    return im


def phone(t, t0, t1, shot, tap, caption):
    """The real app on a phone sliding up; a finger glides in and taps `tap` (screenshot pixels)."""
    k = (t - t0) / (t1 - t0)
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
    fx, fy = px + tap[0] * scale, py + tap[1] * scale
    if k > 0.3:
        kk = (k - 0.3) / 0.7
        tapped = kk > 0.35
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        if not tapped:
            hx, hy = lerp(fx + 260, fx, ease(kk / 0.35)), lerp(fy + 300, fy, ease(kk / 0.35))
        else:
            hx, hy = fx, fy
            r = 46 + (kk - 0.35) * 300
            a = int(max(0, 255 * (1 - (kk - 0.35) / 0.5)))
            od.ellipse((fx - r, fy - r, fx + r, fy + r), outline=(255, 190, 69, a), width=14)
        rr = 40 if 0.35 < kk < 0.5 else 44
        od.ellipse((hx - rr, hy - rr, hx + rr, hy + rr), fill=(255, 255, 255, 210), outline=(30, 42, 71, 255), width=8)
        im.paste(ov, (0, 0), ov)
    kit.outlined(im, caption, W / 2, 180, kit.fit(caption, 104), YELLOW)
    return im


def tap_time(t0, t1):
    """When the finger in phone() lands, for the click sound."""
    return t0 + (t1 - t0) * (0.3 + 0.7 * 0.35)


def sparkles(im, t, spots, cell=11):
    for k, (x, y) in enumerate(spots):
        if (int(t * 6) + k) % 3:
            s = kit.icon("sparkle", cell)
            im.paste(s, (int(x), int(y)), s)
