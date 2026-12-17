#!/usr/bin/env python3
"""TikTok ad for Kibi: "fit check" (1080 x 1920, 30 fps, ~17 s, with sound).

  python3 tools/tiktok/reel_outfits.py OUT.mp4 [--sheet SHEET.png]

The chick in the cosy room does a fit check: a new hat for every day of the week, snapped on the
beat with a camera flash and a pose, then the crown "for special days", then the real Shop with a
finger tapping the Hats tab, then a new hat ("new era") and "never the same hat twice. iconic."
"""
import math, sys
from PIL import Image, ImageDraw
import kit, cozy
from kit import W, H, FPS, INK, YELLOW, WHITE, PINK, LILAC, ease, back, lerp, clamp

SP = "chick"
END_AT = 14.3
LENGTH = 17.3
WEEK = (1.3, 4.8)
DAYS = [("monday", "hat_tophat"), ("tuesday", "hat_chef"), ("wednesday", "hat_cowboy"), ("thursday", "hat_pirate"),
        ("friday", "hat_party"), ("saturday", "hat_wizard"), ("sunday", "hat_sunhat")]
STEP = (WEEK[1] - WEEK[0]) / len(DAYS)
CROWN = (6.0, 7.3)
GAME = (7.3, 9.5)
NEW = "hat_viking"
TALK = cozy.Talk([
    (0.35, ["fit", "*check."], "happy"),
    (4.9, ["and", "for", "*special", "*days..."], "idle"),
    (6.1, ["*royalty."], "happy"),
    (9.75, ["viking", "*era."], "happy"),
    (11.0, ["never", "the", "same", "hat", "*twice."], "idle"),
    (12.75, ["*iconic."], "happy"),
], END_AT, hide=lambda t: WEEK[0] <= t < WEEK[1] or GAME[0] <= t < GAME[1])


def hat_at(t):
    if t < WEEK[0]:
        return None
    if t < WEEK[1]:
        return DAYS[int((t - WEEK[0]) / STEP)][1]
    if t < CROWN[0]:
        return DAYS[-1][1]
    if t < GAME[0]:
        return "hat_crown"
    return NEW


def change_times():
    return [WEEK[0] + i * STEP for i in range(len(DAYS))] + [CROWN[0], GAME[1]]


def since_change(t):
    past = [c for c in change_times() if c <= t]
    return t - past[-1] if past else 99


def frame(i, base):
    t = i / FPS
    if t >= END_AT:
        return kit.end_card(t - END_AT, "Dress up your pixel pet.", "Hats, treats, games and more.",
                            pets=[("cat", "hat_wizard"), ("bear", "hat_viking"), ("chick", "hat_crown"),
                                  ("penguin", "hat_tophat"), ("fox", "hat_cowboy")])
    if GAME[0] <= t < GAME[1]:
        # The Shop, tapping the Hats tab (at 604, 609 in the screenshot).
        return cozy.phone(t, *GAME, kit.shot("shop"), (604, 609), "new hats in the Shop")
    im = cozy.room(t, base)
    d = ImageDraw.Draw(im)
    x = W / 2
    lift, sx, sy = cozy.drop_in(t)
    mood = TALK.mood(t, "happy")
    flip = False
    sc = since_change(t)
    if WEEK[0] <= t < WEEK[1]:
        # Strike a pose on every snap: a pop, and facing left or right in turn.
        n = int((t - WEEK[0]) / STEP)
        p = back(sc / 0.18, 2.5)
        sx = sy = 0.85 + 0.15 * p
        flip = n % 2 == 1
        x = W / 2 + (-90 if n % 2 else 90)
        mood = "happy" if n != 6 else "blink"
    elif CROWN[0] <= t < CROWN[1]:
        p = back(sc / 0.25, 2.5)
        sx = sy = 0.8 + 0.2 * p
        lift = abs(math.sin((t - CROWN[0]) * math.pi * 2.4)) * 40 if sc > 0.3 else 0
    elif t >= GAME[1]:
        k = t - GAME[1]
        if k < 1.3:
            # A twirl to show it off.
            sx = abs(math.cos(k * math.pi * 2.2)) * 0.9 + 0.1 if k < 0.9 else 1.0
            flip = math.cos(k * math.pi * 2.2) < 0
        else:
            hop = abs(math.sin((k - 1.3) * math.pi * 2.4))
            lift = hop * 70
            x = W / 2 + math.sin((k - 1.3) * 2) * 110
    if lift < 5:
        tx, ty = TALK.squash(t)
        sx, sy = sx * tx, sy * ty
    if CROWN[0] <= t < CROWN[1] or t >= GAME[1] + 1.3:
        cozy.sparkles(im, t, [(W / 2 - 330, 780), (W / 2 + 300, 720), (W / 2 - 220, 1080), (W / 2 + 330, 1100)])
    cozy.put_pet(im, kit.pet(SP, mood, hat_at(t), 30), x, lift, sx, sy, flip=flip)
    cozy.dust(im, t, x)
    # Little hearts and "ooh" lines around the pet after each snap.
    if WEEK[0] <= t < WEEK[1] and sc < 0.3:
        for k, (dx, dy) in enumerate([(-290, -560), (280, -600), (310, -300)]):
            h = kit.icon("heart", 9)
            im.paste(h, (int(x + dx), int(cozy.GROUND + dy - sc * 200)), h)
    im = zoom(im, t)
    if t < GAME[0]:
        kit.tiktok_box(im, ["POV: your pet has a", "better wardrobe than you"])
    if WEEK[0] <= t < WEEK[1]:
        day = DAYS[int((t - WEEK[0]) / STEP)][0]
        kit.outlined(im, day, W / 2, 560, 130, YELLOW, scale=1 + 0.35 * max(0, 1 - sc / 0.12))
        kit.pill(im, "OOTD", W / 2, 720, 40, fill=PINK)
    TALK.draw(im, t, 560)
    for c in change_times():
        if 0 <= t - c < 0.12:
            im = cozy.flash(im, (t - c) / 0.12, 0.75)
    return im


def zoom(im, t):
    if CROWN[0] <= t < CROWN[1]:
        k = t - CROWN[0]
        z = lerp(1.0, 1.35, ease(k / 0.2)) if k < 1.0 else lerp(1.35, 1.0, ease((k - 1.0) / 0.3))
        return cozy.camera(im, t, z, W / 2, cozy.GROUND - 330, 14 if k < 0.2 else 0)
    if 4.9 <= t < CROWN[0]:
        return cozy.camera(im, t, lerp(1.0, 1.2, ease((t - 4.9) / 1.1)), W / 2, cozy.GROUND - 320)
    if 12.75 <= t < 13.6:
        return cozy.camera(im, t, lerp(1.0, 1.28, ease((t - 12.75) / 0.15)), W / 2, cozy.GROUND - 330)
    return im


def soundtrack():
    m = kit.Mix(LENGTH)
    groove = [(57, [69, 72, 76]), (62, [69, 74, 77]), (55, [67, 71, 74]), (60, [67, 72, 76])]
    m.music(0, 4.85, 128, groove, 0.9)
    m.music(GAME[0], END_AT, 128, groove, 0.9)
    m.music(END_AT, LENGTH, 128, [(60, [72, 76, 79])], 1.0)
    TALK.voice(m, 78)
    m.add(0.0, kit.tone(kit.note(84), 0.35, 0.1, slide=-0.6))
    m.thud(0.35)
    for c in change_times():
        m.add(c, kit.tone(1800, 0.05, 0.12, kind="noise"))          # camera click
        m.add(c + 0.04, kit.tone(600, 0.04, 0.08, kind="noise"))
    for i in range(len(DAYS)):
        m.pop(WEEK[0] + i * STEP + 0.02, 76 + i * 2, 0.1)
    for j in range(10):                                               # drum roll into the crown
        m.add(5.0 + j * 0.1, kit.tone(160, 0.05, 0.08 + j * 0.01, kind="noise"))
    m.fanfare(CROWN[0] + 0.02, 0.15)
    m.whoosh(GAME[0])
    m.add(cozy.tap_time(*GAME), kit.tone(kit.note(88), 0.06, 0.2))
    m.whoosh(GAME[1], up=False)
    m.arp(GAME[1] + 0.05, [84, 88, 91, 96], 0.07, 0.1, dur=0.12)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)


def main():
    base = cozy.room_base()
    out = sys.argv[1]
    if "--sheet" in sys.argv:
        kit.contact(lambda i: frame(i, base), [0.1, 0.6, 1.4, 1.9, 2.4, 2.9, 3.4, 3.9, 4.5, 5.4, 6.2, 6.9,
                                               8.3, 9.2, 10.0, 11.6, 13.0, 15.5], sys.argv[sys.argv.index("--sheet") + 1])
        return
    kit.render(out, LENGTH, lambda i: frame(i, base), soundtrack())
    print(out)


if __name__ == "__main__":
    main()
