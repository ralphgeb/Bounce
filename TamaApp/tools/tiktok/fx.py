"""Effects the talking-pet reels share: night lighting, a phone glow, a big pixel app button with a
finger tapping it, a tantrum scribble, a CRT switch-off and light rays."""
import math, random
from PIL import Image, ImageDraw
import kit
from kit import W, H, INK, YELLOW, WHITE, ease, back, lerp, clamp

_c = {}


def night(im, k=0.62, tint=(18, 20, 52)):
    return Image.blend(im, Image.new("RGB", (W, H), tint), k)


def glow(im, cx, cy, r, color=(150, 200, 255), strength=0.55):
    """A soft light added on top: a phone screen in the dark."""
    key = ("glow", r, color)
    if key not in _c:
        g = Image.new("L", (r * 2, r * 2), 0)
        gd = ImageDraw.Draw(g)
        for j in range(40, 0, -1):
            rr = r * j / 40
            gd.ellipse((r - rr, r - rr, r + rr, r + rr), fill=int(255 * (1 - j / 40) ** 1.6))
        _c[key] = g
    g = _c[key]
    layer = Image.new("RGB", g.size, color)
    box = (int(cx - r), int(cy - r))
    region = im.crop((box[0], box[1], box[0] + 2 * r, box[1] + 2 * r))
    lit = Image.blend(region, layer, strength)
    im.paste(lit, box, g)
    return im


def finger(im, x, y, pressed=False):
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    rr = 40 if pressed else 46
    od.ellipse((x - rr, y - rr, x + rr, y + rr), fill=(255, 255, 255, 215), outline=INK + (255,), width=8)
    im.paste(ov, (0, 0), ov)


def app_button(im, t, t0, label, icon, cx=W / 2, cy=1690, tap=0.55, color=YELLOW):
    """The app's round-cornered action button popping up; a finger taps it at t0 + tap. Returns True once tapped."""
    a = t - t0
    if a < 0:
        return False
    s = back(a / 0.25, 2)
    d = ImageDraw.Draw(im)
    f = kit.font(64)
    tw = d.textlength(label, font=f)
    ic = kit.icon(icon, 9)
    bw, bh = tw + ic.width + 150, 190
    pressed = tap <= a < tap + 0.15
    layer = Image.new("RGBA", (int(bw) + 20, bh + 30), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    dy = 12 if pressed else 0
    ld.rounded_rectangle((4, 18, bw + 4, bh + 18), 60, fill=INK)
    ld.rounded_rectangle((4, 4 + dy, bw + 4, bh + 4 + dy), 60, fill=color, outline=INK, width=10)
    ix = 50 if not kit.RTL else bw - 50 - ic.width
    layer.paste(ic, (int(ix), int(4 + dy + bh / 2 - ic.height / 2)), ic)
    tx = ix + ic.width + 30 if not kit.RTL else ix - 30 - tw
    ld.text((tx, 4 + dy + bh / 2 - 46), label, font=f, fill=INK)
    if s != 1:
        layer = layer.resize((max(1, int(layer.width * s)), max(1, int(layer.height * s))), Image.BILINEAR)
    im.paste(layer, (int(cx - layer.width / 2), int(cy - layer.height / 2)), layer)
    fx, fy = cx + bw * 0.22, cy + 30
    if 0.15 <= a < tap:
        k = ease((a - 0.15) / (tap - 0.15))
        finger(im, lerp(fx + 220, fx, k), lerp(fy + 260, fy, k))
    elif a >= tap:
        finger(im, fx, fy, pressed)
        if a < tap + 0.5:
            r = 60 + (a - tap) * 500
            ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            ImageDraw.Draw(ov).ellipse((fx - r, fy - r, fx + r, fy + r), outline=(255, 255, 255, int(255 * (1 - (a - tap) / 0.5))),
                                       width=12)
            im.paste(ov, (0, 0), ov)
    return a >= tap


def scribble(im, cx, cy, t, r=150):
    """The app's tantrum sign: a scribble cloud."""
    d = ImageDraw.Draw(im)
    d.ellipse((cx - r - 10, cy - r * 0.7 - 10, cx + r + 10, cy + r * 0.7 + 10), fill=INK)
    d.ellipse((cx - r, cy - r * 0.7, cx + r, cy + r * 0.7), fill=WHITE)
    rnd = random.Random(int(t * 12))
    pts = [(cx + rnd.uniform(-r * 0.7, r * 0.7), cy + rnd.uniform(-r * 0.4, r * 0.4)) for _ in range(14)]
    d.line(pts, fill=INK, width=12, joint="curve")
    tail = [(cx - r * 0.4, cy + r * 0.75), (cx - r * 0.55, cy + r * 1.05)]
    for j, (x, y) in enumerate(tail):
        rr = 22 - j * 8
        d.ellipse((x - rr, y - rr, x + rr, y + rr), fill=WHITE, outline=INK, width=6)


def crt_off(im, k):
    """The old-TV switch-off: squash to a line, then a dot, then black. k 0..1."""
    out = Image.new("RGB", (W, H), (6, 6, 12))
    if k < 0.55:
        h = max(6, int(H * (1 - ease(k / 0.55)) ** 2))
        part = im.resize((W, h), Image.BILINEAR)
        part = Image.blend(part, Image.new("RGB", part.size, WHITE), min(1, k / 0.55))
        out.paste(part, (0, H // 2 - h // 2))
    elif k < 0.9:
        w = max(8, int(W * (1 - ease((k - 0.55) / 0.35))))
        ImageDraw.Draw(out).rectangle((W / 2 - w / 2, H / 2 - 4, W / 2 + w / 2, H / 2 + 4), fill=WHITE)
    elif k < 1:
        ImageDraw.Draw(out).ellipse((W / 2 - 8, H / 2 - 8, W / 2 + 8, H / 2 + 8), fill=WHITE)
    return out


def rays(im, t, cx, cy, a=1.0, cols=((255, 230, 150), (190, 170, 255)), n=14):
    ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for j in range(n):
        a0 = t * 0.8 + j * math.tau / n
        pts = [(cx, cy)] + [(cx + math.cos(a0 + s) * 1800, cy + math.sin(a0 + s) * 1800) for s in (-0.1, 0.1)]
        od.polygon(pts, fill=cols[j % 2] + (int(90 * a),))
    im.paste(ov, (0, 0), ov)


def icon_at(im, name, x, y, cell=9, s=1.0):
    ic = kit.icon(name, cell)
    if s != 1:
        ic = ic.resize((max(1, int(ic.width * s)), max(1, int(ic.height * s))), Image.NEAREST)
    im.paste(ic, (int(x - ic.width / 2), int(y - ic.height / 2)), ic)
