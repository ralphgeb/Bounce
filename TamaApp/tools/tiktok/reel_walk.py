#!/usr/bin/env python3
"""TikTok ad for Kibi: "your pet found out your steps count" (1080 x 1920, 30 fps, ~17 s, with sound).

  python3 tools/tiktok/reel_walk.py OUT.mp4 [--sheet SHEET.png]

The dog in the cosy room has news: it's sunny, and that means WALK. Then it's outside, hopping
along a park path while a step counter (your real steps, from Apple Health) races up and the
app's real rewards pop: 2,000 steps is a walk together (+15 happiness), 5,000 earns 10 coins,
10,000 is the big walk (+25 health). Back home: "same time tomorrow? it's not a question."
"""
import math, sys
from PIL import Image, ImageDraw
import kit, cozy
from kit import W, H, FPS, INK, INK2, YELLOW, WHITE, CORAL, PINK, MINT, MINT2, ease, back, lerp, clamp

SP, HAT = "dog", "hat_cap"
END_AT = 14.3
LENGTH = 17.3
OUT = (4.75, 9.7)          # outside
COUNT = (4.95, 9.25)       # the counter runs 0 -> 10,000
TALK = cozy.Talk([
    (0.35, ["*psst."], "idle"),
    (1.35, ["it's", "*sunny."], "happy"),
    (2.55, ["you", "know", "what", "that", "*means."], "idle"),
    (4.0, ["*WALK."], "happy"),
    (10.0, ["that", "was", "*nice."], "happy"),
    (11.3, ["same", "time", "*tomorrow?"], "happy"),
    (12.85, ["not", "a", "*question."], "idle"),
], END_AT, hide=lambda t: OUT[0] <= t < OUT[1])
REWARDS = [(2000, "heart", "a walk together!", "+15 happy"),
           (5000, "coin", "+10 coins", "for your steps"),
           (10000, "sparkle", "the big walk!", "+25 health")]


def steps(t):
    return int(10000 * ease(clamp((t - COUNT[0]) / (COUNT[1] - COUNT[0]))) ** 1.15)


def reward_time(n):
    lo, hi = COUNT
    for _ in range(40):
        mid = (lo + hi) / 2
        if steps(mid) < n:
            lo = mid
        else:
            hi = mid
    return hi


# ------------------------------------------------------------------ outside

def outside(t):
    k = t - OUT[0]
    run = k * 520                                           # how far the path has scrolled
    im = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im)
    for y in range(0, 1300, 6):
        c = tuple(int(lerp(a, b, y / 1300)) for a, b in zip((120, 190, 245), (214, 238, 250)))
        d.rectangle((0, y, W, y + 6), fill=c)
    d.ellipse((800, 540, 960, 700), fill=(255, 226, 120))
    d.ellipse((820, 560, 940, 680), fill=(255, 212, 92))
    for i, (cx, cy, s) in enumerate([(100, 560, 1.4), (520, 700, 1.0), (900, 620, 1.2), (300, 860, 0.8)]):
        kit.cloud(d, (cx - run * 0.05 * (i + 1)) % (W + 400) - 200, cy, s)
    # Far hills, near hills, trees, a fence, the path.
    for layer, (col, base, amp, speed, wave) in enumerate([((168, 214, 176), 1180, 90, 0.15, 520),
                                                          ((124, 203, 122), 1260, 60, 0.35, 380)]):
        pts = [(0, H)]
        for x in range(0, W + 20, 20):
            pts.append((x, base - amp * (0.5 + 0.5 * math.sin((x + run * speed) / wave * math.tau))))
        pts.append((W, H))
        d.polygon(pts, fill=col)
    for j in range(8):
        x = (j * 360 - run * 0.6) % (W + 360) - 180
        d.rectangle((x - 16, 1150, x + 16, 1330), fill=(168, 113, 74), outline=INK, width=5)
        d.ellipse((x - 120, 940, x + 120, 1190), fill=(92, 170, 110), outline=INK, width=7)
        d.ellipse((x - 70, 975, x + 10, 1045), fill=(130, 205, 140))
        for a, b in [(-50, 1080), (40, 1010), (60, 1110)]:
            d.rectangle((x + a, b, x + a + 18, b + 18), fill=(238, 107, 110), outline=INK, width=3)
    gy = cozy.GROUND
    d.rectangle((0, 1330, W, gy), fill=(124, 203, 122))
    for j in range(16):
        x = (j * 120 - run) % (W + 120) - 60
        d.rectangle((x - 10, 1300, x + 10, 1440), fill=(250, 238, 216), outline=INK, width=4)
    d.rectangle((0, 1350, W, 1366), fill=(250, 238, 216), outline=INK, width=4)
    d.rectangle((0, 1400, W, 1416), fill=(250, 238, 216), outline=INK, width=4)
    d.rectangle((0, gy, W, H), fill=(226, 196, 150))
    d.rectangle((0, gy - 6, W, gy + 4), fill=INK)
    for j in range(20):
        x = (j * 140 - run) % (W + 140) - 70
        d.rectangle((x, gy + 70, x + 60, gy + 84), fill=(206, 170, 120))
        d.rectangle((x + 40, gy + 190, x + 70, gy + 200), fill=(206, 170, 120))
    for j in range(10):
        x = (j * 230 - run) % (W + 230) - 115
        d.rectangle((x, gy + 300, x + 14, gy + 314), fill=PINK)
        d.rectangle((x + 100, gy + 380, x + 114, gy + 394), fill=YELLOW)
    # The dog trots along: a hop every step, ears bouncing.
    hop = abs(math.sin(k * math.pi * 3.4))
    sq = (1 - hop) * 0.1
    cozy.put_pet(im, kit.pet(SP, "happy", HAT, 24), W / 2 - 40, hop * 70, 1 + sq, 1 - sq)
    for j in range(3):
        a = ((k * 3.4) + j / 3) % 1
        x = W / 2 - 260 - a * 240
        r = 14 + a * 16
        d.ellipse((x - r, gy - 30 - a * 40 - r, x + r, gy - 30 - a * 40 + r), fill=(250, 244, 230))
    # The counter, and where the steps come from.
    n = steps(t)
    d.rounded_rectangle((W / 2 - 300, 230 + 10, W / 2 + 300, 380 + 10), 40, fill=INK)
    d.rounded_rectangle((W / 2 - 300, 230, W / 2 + 300, 380), 40, fill=WHITE, outline=INK, width=8)
    ic = kit.icon("steps", 9)
    im.paste(ic, (int(W / 2 - 270), int(305 - ic.height / 2)), ic)
    kit.outlined(im, f"{n:,}", W / 2 + 50, 305, 104, YELLOW if n >= 10000 else WHITE)
    kit.outlined(im, "your real steps, from Apple Health", W / 2, 450, 44, WHITE)
    for goal, name, big, small in REWARDS:
        a = t - reward_time(goal)
        if 0 <= a < 1.0:
            s = back(a / 0.22, 2.2) if a < 0.8 else 1 - (a - 0.8) / 0.2
            card = Image.new("RGBA", (720, 300), (0, 0, 0, 0))
            cd = ImageDraw.Draw(card)
            cd.rounded_rectangle((10, 22, 710, 292), 48, fill=INK)
            cd.rounded_rectangle((10, 10, 710, 280), 48, fill=WHITE, outline=INK, width=8)
            i2 = kit.icon(name, 12)
            card.paste(i2, (60, int(145 - i2.height / 2)), i2)
            kit.outlined(card, f"{goal:,} steps", 450, 70, 46, INK2, sw=0)
            kit.outlined(card, big, 450, 150, kit.fit(big, 70, 460), CORAL)
            kit.outlined(card, small, 450, 225, 50, INK, sw=0)
            card = card.resize((max(1, int(card.width * s)), max(1, int(card.height * s))), Image.BILINEAR)
            im.paste(card, (int(W / 2 - card.width / 2), int(760 - card.height / 2)), card)
            if a < 0.6:
                for j in range(6):
                    h = kit.icon("heart" if name == "heart" else name, 6)
                    ang = j / 6 * math.tau
                    im.paste(h, (int(W / 2 + math.cos(ang) * (300 + a * 500)), int(760 + math.sin(ang) * (200 + a * 300))), h)
    return im


# ------------------------------------------------------------------ inside

def frame(i, base):
    t = i / FPS
    if t >= END_AT:
        return kit.end_card(t - END_AT, "Walk with your pixel pet.", "Your real steps earn coins.",
                            pets=[("cat", "hat_crown"), ("bear", "hat_beanie"), ("dog", "hat_cap"),
                                  ("chick", "hat_flower"), ("fox", "hat_witch")])
    if OUT[0] <= t < OUT[1]:
        im = outside(t)
        im = cozy.flash(im, (t - OUT[0]) / 0.15)
        return im
    im = cozy.room(t, base)
    x = W / 2
    lift, sx, sy = cozy.drop_in(t)
    mood = TALK.mood(t)
    flip = False
    if 1.35 <= t < 2.5:
        # Hops over to look out of the window.
        k = ease((t - 1.35) / 0.5)
        x = lerp(W / 2, 470, k)
        if t < 1.85:
            lift = math.sin(k * math.pi) * 80
        flip = True
    elif 2.5 <= t < 3.0:
        x = lerp(470, W / 2, ease((t - 2.5) / 0.4))
    elif 4.0 <= t < OUT[0]:
        # Can't keep still: big excited bounces.
        hop = abs(math.sin((t - 4.0) * math.pi * 4))
        lift = hop * 120
        sx, sy = 1 + (1 - hop) * 0.15, 1 - (1 - hop) * 0.15
    elif OUT[1] <= t < END_AT:
        k = t - OUT[1]
        if k < 0.35:
            lift = (1 - k / 0.35) * 600
        elif t > 11.3 and t < 12.8:
            hop = abs(math.sin((t - 11.3) * math.pi * 2.6))
            lift = hop * 70
    if lift < 5:
        tx, ty = TALK.squash(t)
        sx, sy = sx * tx, sy * ty
    if OUT[1] <= t < 12.5:
        cozy.sparkles(im, t, [(W / 2 - 330, 800), (W / 2 + 300, 740), (W / 2 - 240, 1100)])
    cozy.put_pet(im, kit.pet(SP, mood, HAT, 30), x, lift, sx, sy, flip=flip)
    cozy.dust(im, t, x)
    if OUT[1] <= t < 11.3:
        # Back from the walk: the counter, small, as a souvenir.
        kit.pill(im, "10,000 steps", W / 2, 760, 50, fill=YELLOW)
    if 4.0 <= t < OUT[0]:
        im = cozy.camera(im, t, 1.4, W / 2, cozy.GROUND - 320, 16)
    elif 2.55 <= t < 4.0:
        im = cozy.camera(im, t, lerp(1.0, 1.2, ease((t - 2.55) / 1.4)), W / 2, cozy.GROUND - 320)
    elif 12.85 <= t < 13.7:
        im = cozy.camera(im, t, lerp(1.0, 1.28, ease((t - 12.85) / 0.15)), W / 2, cozy.GROUND - 330)
    if t < OUT[0]:
        kit.tiktok_box(im, ["POV: your pet found out", "your steps count"])
    TALK.draw(im, t, 560)
    if OUT[1] <= t < OUT[1] + 0.15:
        im = cozy.flash(im, (t - OUT[1]) / 0.15)
    return im


def soundtrack():
    m = kit.Mix(LENGTH)
    calm = [(60, [67, 72, 76]), (57, [64, 69, 72]), (53, [65, 69, 72]), (55, [67, 71, 74])]
    walk = [(60, [72, 76, 79]), (65, [72, 77, 81]), (57, [72, 76, 81]), (67, [71, 74, 79])]
    m.music(0, 3.95, 110, calm, 0.8, drums=False)
    m.music(OUT[0], OUT[1], 150, walk, 1.0)
    m.music(OUT[1], LENGTH, 118, calm, 0.9)
    TALK.voice(m, 72)
    m.add(0.0, kit.tone(kit.note(84), 0.35, 0.1, slide=-0.6))
    m.thud(0.35)
    m.add(4.0, kit.tone(kit.note(57), 0.4, 0.2))
    for j in range(6):
        m.add(4.05 + j * 0.12, kit.tone(kit.note(76 + j * 2), 0.06, 0.08))
    m.whoosh(OUT[0] - 0.05)
    k = OUT[0]
    while k < OUT[1]:                           # footsteps
        m.add(k, kit.tone(kit.note(48), 0.05, 0.1, kind="tri"))
        k += 1 / 3.4
    for j in range(30):                         # the counter ticking
        m.add(COUNT[0] + j * (COUNT[1] - COUNT[0]) / 30, kit.tone(2400, 0.015, 0.03, kind="noise"))
    for goal, name, _, _ in REWARDS:
        at = reward_time(goal)
        if name == "coin":
            m.coin(at, 0.14)
        else:
            m.arp(at, [79, 84, 88] if name == "heart" else [84, 88, 91, 96], 0.06, 0.12, dur=0.1)
    m.whoosh(OUT[1], up=False)
    m.thud(OUT[1] + 0.35, 0.2)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)


def main():
    base = cozy.room_base()
    out = sys.argv[1]
    if "--sheet" in sys.argv:
        kit.contact(lambda i: frame(i, base), [0.1, 0.6, 1.6, 2.2, 3.2, 4.2, 5.0, 5.9, 6.6, 7.5, 8.4, 9.4,
                                               10.2, 11.0, 12.0, 13.2, 14.0, 15.5], sys.argv[sys.argv.index("--sheet") + 1])
        return
    kit.render(out, LENGTH, lambda i: frame(i, base), soundtrack())
    print(out)


if __name__ == "__main__":
    main()
