"""Draws Tama's pixel art and writes it as Swift (TamaApp/Sources/Art/Sprites.swift), plus a preview sheet.

Every pet is a simple animal head, as on the old toys: cat, rabbit, dog, bear, chick, and the secret
unicorn. Each grows through five stages (baby, child, teen, adult, senior) and has expressions:
idle, blink, happy, sad, sleep, eat, sick, dead. Sprites are 16 x 16 cells; each character is a colour:

  .  clear          k  outline (dark ink)    w  white / eye shine
  b  body           s  body shade            p  pink (blush, inner ears)
  a  accent         m  second accent         g  grey (senior brows)

Run from anywhere:  python3 TamaApp/tools/make_sprites.py
"""
import os
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_SWIFT = os.path.join(HERE, "..", "Sources", "Art", "Sprites.swift")
OUT_PNG = os.environ.get("SPRITE_PREVIEW", "/tmp/tama-sprites.png")
N = 16

SPECIES = ["cat", "rabbit", "dog", "bear", "chick", "fox", "penguin", "unicorn"]
STAGES = ["baby", "child", "teen", "adult", "senior"]
MOODS = ["idle", "blink", "happy", "sad", "sleep", "eat", "sick", "dead"]

# Head silhouettes: the width of each row, top to bottom (rounded, a little flat at the bottom).
PROFILE = {
    "baby":   [4, 6, 8, 8, 8, 8, 6],
    "child":  [6, 8, 10, 10, 10, 10, 10, 8],
    "teen":   [6, 10, 12, 12, 12, 12, 12, 11, 9],
    "adult":  [8, 12, 14, 14, 14, 14, 14, 14, 13, 10],
    "senior": [7, 11, 13, 13, 13, 13, 13, 12, 9],
}
SIZE_CLASS = {"baby": "S", "child": "M", "teen": "M", "adult": "L", "senior": "L"}

# Left ears, drawn by hand: (sprite rows, x from the head's left edge, rows sticking up above the head).
# The right ear is the mirror image.
EARS = {
    "cat": {
        "S": (["k..", "kk.", "kpk"], 1, 2),
        "M": (["k...", "kk..", "kpk.", "kppk"], 1, 3),
        "L": (["k....", "kk...", "kpk..", "kppk.", "kpppk"], 1, 4),
    },
    "rabbit": {
        "S": ([".k.", "kpk", "kpk", "kbk"], 0, 3),
        "M": ([".k.", "kpk", "kpk", "kpk", "kpk", "kbk"], 2, 5),
        "L": ([".kk.", "kppk", "kppk", "kppk", "kppk", "kppk", "kbbk"], 2, 6),
    },
    "dog": {
        "S": (["kk.", "kss", "kss", "kk."], -1, 1),
        "M": (["kkk.", "ksss", "ksss", "ksss", ".kk."], -1, 1),
        "L": (["kkk..", "kssk.", "kssss", "kssss", "kssss", ".kss.", "..kk."], -1, 1),
    },
    "bear": {
        "S": (["kk", "kp"], 1, 1),
        "M": ([".kk.", "kppk", "kpb."], 1, 2),
        "L": ([".kkk.", "kpppk", "kppb.", ".k..."], 1, 2),
    },
    "chick": {
        "S": ([".k", "kb"], 3, 2),
        "M": (["..k", ".kb", "kb."], 3, 2),
        "L": (["..k.", ".kbk", "kbk."], 4, 2),
    },
    "fox": {
        "S": (["k..", "kk.", "kwk"], 0, 2),
        "M": (["k...", "kk..", "kwk.", "kwwk"], 0, 3),
        "L": (["k....", "kk...", "kwk..", "kwwk.", "kwwwk"], 0, 4),
    },
    "penguin": {
        "S": (["."], 0, 0),
        "M": (["."], 0, 0),
        "L": (["."], 0, 0),
    },
    "unicorn": {
        "S": (["k.", "kk"], 1, 1),
        "M": (["k..", "kk.", "kpk"], 1, 2),
        "L": (["k...", "kk..", "kpk.", "kppk"], 1, 3),
    },
}


def blank():
    return [["."] * N for _ in range(N)]


def put(g, x, y, c):
    if 0 <= x < N and 0 <= y < N:
        g[y][x] = c


def head(g, stage):
    rows = PROFILE[stage]
    w, h = max(rows), len(rows)
    x0 = (N - w) // 2
    y0 = N - h - 1
    cells = set()
    for i, rw in enumerate(rows):
        start = x0 + (w - rw) // 2
        for x in range(start, start + rw):
            cells.add((x, y0 + i))
    for (x, y) in cells:
        edge = any((x + ox, y + oy) not in cells for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        g[y][x] = "k" if edge else "b"
    # shade along the bottom
    for (x, y) in cells:
        if g[y][x] == "b" and (x, y + 2) not in cells and (x, y + 1) in cells:
            g[y][x] = "s"
    return x0, y0, w, h, cells


def ears(g, sp, stage, x0, y0, w, cells):
    rows, ox, up = EARS[sp][SIZE_CLASS[stage]]
    ew = len(rows[0])
    for side in (0, 1):
        for i, r in enumerate(rows):
            for j, c in enumerate(r):
                if c == ".":
                    continue
                x = x0 + ox + j if side == 0 else x0 + w - 1 - ox - j
                y = y0 - up + i
                if (x, y) in cells and g[y][x] in "bs":
                    continue          # inside the head: keep the head
                put(g, x, y, c)


def horn_and_mane(g, sp, stage, x0, y0, w, h, cells):
    if sp == "unicorn":
        cx = x0 + w // 2 - (0 if w % 2 else 1)
        hgt = {"S": 2, "M": 3, "L": 4}[SIZE_CLASS[stage]]
        for j in range(hgt):
            put(g, cx, y0 - 1 - j, "a"); put(g, cx + 1, y0 - 1 - j, "a" if j < hgt - 1 else "k")
            put(g, cx - 1, y0 - 1 - j, "k"); put(g, cx + 2, y0 - 1 - j, "k")
        put(g, cx, y0 - 1 - hgt, "k")
        if stage != "baby":
            # a pastel mane falling down the left side
            for i in range(min(h - 3, 6)):
                put(g, x0 - 1 if i > 0 else x0, y0 + 1 + i, "m" if i % 2 else "a")
                put(g, x0, y0 + 1 + i, "a" if i % 2 else "m")
    if sp == "chick":
        cx = x0 + w // 2
        # a small tuft in the middle
        put(g, cx, y0 - 1, "k"); put(g, cx - 1, y0 - 2, "k"); put(g, cx + 1, y0 - 2, "k")


def face(g, sp, stage, mood, x0, y0, w, h):
    small = stage == "baby"
    ey = y0 + (2 if small else 3 if stage in ("child",) else 4)
    inset = 2 if small else 2 if stage == "child" else 3
    lx, rx = x0 + inset, x0 + w - 1 - inset
    cx = x0 + w // 2
    mx = cx - 1 if w % 2 == 0 else cx

    def eye(x, left):
        if mood in ("blink",):
            put(g, x, ey + 1, "k")
        elif mood == "sleep":
            put(g, x, ey + 1, "k"); put(g, x + (1 if left else -1), ey + 1, "k")
        elif mood == "happy":
            put(g, x, ey, "k"); put(g, x - 1, ey + 1, "k"); put(g, x + 1, ey + 1, "k")
        elif mood == "dead":
            put(g, x - 1, ey, "k"); put(g, x + 1, ey, "k"); put(g, x, ey + 1, "k")
            put(g, x - 1, ey + 2, "k"); put(g, x + 1, ey + 2, "k")
        elif mood == "sick":
            # tired, droopy eyes with grey bags under them: unwell, not gone
            put(g, x, ey + 1, "k"); put(g, x + (1 if left else -1), ey + 1, "k")
            for gx in (x, x + (1 if left else -1)):
                if g[ey + 2][gx] in "bs":
                    g[ey + 2][gx] = "g"
        else:
            put(g, x, ey, "k"); put(g, x, ey + 1, "k")

    eye(lx, True); eye(rx, False)
    by = ey + 2
    if mood not in ("sick", "dead"):
        for x in (lx - 1, lx, rx, rx + 1):
            if g[by][x] in "bs" or (sp == "penguin" and g[by][x] == "w"):
                g[by][x] = "p"
    if mood == "sad":
        put(g, lx, ey + 2, "a" if sp not in ("chick", "cat") else "m")
    my = ey + (2 if small else 3)
    if sp in ("chick", "penguin"):
        put(g, mx, my - 1, "a"); put(g, mx + 1, my - 1, "a")
        if mood == "eat":
            put(g, mx, my, "a"); put(g, mx + 1, my, "a")
        return
    if sp in ("dog", "bear") and not small:
        # a snout: a lighter patch with a black nose
        for x in range(mx - 1, mx + 3):
            put(g, x, my, "w"); put(g, x, my + 1, "w")
        put(g, mx, my - 1, "k"); put(g, mx + 1, my - 1, "k")
        my += 1
    if mood == "eat":
        put(g, mx, my, "k"); put(g, mx + 1, my, "k"); put(g, mx, my + 1, "p"); put(g, mx + 1, my + 1, "p")
    elif mood == "sad":
        put(g, mx, my, "k"); put(g, mx + 1, my, "k"); put(g, mx - 1, my + 1, "k"); put(g, mx + 2, my + 1, "k")
    elif mood == "happy":
        put(g, mx - 1, my, "k"); put(g, mx, my + 1, "k"); put(g, mx + 1, my + 1, "k"); put(g, mx + 2, my, "k")
    elif mood == "sleep":
        put(g, mx, my, "k")
    elif mood == "dead":
        put(g, mx, my, "k"); put(g, mx + 1, my + 1, "k"); put(g, mx - 1, my + 1, "k")
    elif mood == "sick":
        # a wobbly mouth, and a cold sweat drop by the right eye
        put(g, mx - 1, my + 1, "k"); put(g, mx, my, "k"); put(g, mx + 1, my + 1, "k"); put(g, mx + 2, my, "k")
        dx = min(N - 2, x0 + w + 2)
        put(g, dx, ey - 2, "k")
        put(g, dx - 1, ey - 1, "k"); put(g, dx, ey - 1, "w"); put(g, dx + 1, ey - 1, "k")
        put(g, dx - 1, ey, "k"); put(g, dx, ey, "w"); put(g, dx + 1, ey, "k")
        put(g, dx, ey + 1, "k")
    else:
        put(g, mx, my, "k"); put(g, mx + 1, my, "k")


def marks(g, sp, stage, x0, y0, w, h, cells):
    """What changes as it grows: stripes, patches, crests, a collar, and grey fur when it's old."""
    order = STAGES.index(stage)
    teen, adult = order >= 2, order >= 3
    cx = x0 + w // 2 - (0 if w % 2 else 1)
    ey = y0 + (2 if stage == "baby" else 3 if stage == "child" else 4)
    inset = 2 if stage in ("baby", "child") else 3
    lx, rx = x0 + inset, x0 + w - 1 - inset

    def inside(x, y):
        return (x, y) in cells and g[y][x] in "bs"

    if sp == "penguin":
        # a white face under a dark cap; grown-ups get yellow brows like a rockhopper
        for yy in range(ey, y0 + h - 1):
            edge = 1
            for xx in range(x0 + edge, x0 + w - edge):
                if inside(xx, yy):
                    g[yy][xx] = "w"
        if teen:
            for xx in (lx - 1, lx, rx, rx + 1):
                put(g, xx, ey - 2, "m")
            if adult:
                put(g, lx - 2, ey - 3, "m"); put(g, rx + 2, ey - 3, "m")
    if sp == "fox":
        # white cheeks and chin; a dark-tipped tuft on the forehead when grown
        for yy in range(ey + 2, y0 + h - 1):
            for xx in range(x0 + 1, x0 + w - 1):
                if inside(xx, yy):
                    g[yy][xx] = "w"
        if teen:
            put(g, cx, y0 + 1, "s"); put(g, cx + 1, y0 + 1, "s")
            if adult:
                put(g, cx, y0 + 2, "s"); put(g, cx + 1, y0 + 2, "s")
    if sp == "cat" and order >= 1:
        # tabby stripes on the forehead: one, then three
        put(g, cx, y0 + 1, "a"); put(g, cx + 1, y0 + 1, "a")
        if teen:
            put(g, cx - 2, y0 + 1, "a"); put(g, cx + 3, y0 + 1, "a")
            put(g, cx, y0 + 2, "a"); put(g, cx + 1, y0 + 2, "a")
    if sp == "dog" and order >= 1:
        # a patch round one eye
        for yy in range(ey - 1, ey + 3):
            for xx in range(lx - 1, lx + 2):
                if inside(xx, yy):
                    g[yy][xx] = "s"
    if sp == "bear" and teen:
        # a pale crescent on the forehead, like a moon bear
        for xx in range(cx - 2, cx + 4):
            if inside(xx, y0 + 2):
                g[y0 + 2][xx] = "w"
        put(g, cx - 3, y0 + 1, "w") if inside(cx - 3, y0 + 1) else None
        put(g, cx + 4, y0 + 1, "w") if inside(cx + 4, y0 + 1) else None
    if sp == "rabbit" and teen:
        # two front teeth
        my = ey + 4
        put(g, cx, my, "w"); put(g, cx + 1, my, "w")
    if sp == "chick" and teen:
        # a crest that turns into a red comb
        top = y0 - 1
        col = "p" if adult else "a"
        for dx, hh in ((-1, 2), (0, 3), (1, 3), (2, 2)) if adult else ((0, 2), (1, 2)):
            for j in range(hh):
                put(g, cx + dx, top - j, col)
            put(g, cx + dx, top - hh, "k")
        for dx in ((-2, 3) if adult else (-1, 2)):
            put(g, cx + dx, top, "k")
    if sp == "unicorn" and adult:
        # a star on the cheek
        put(g, rx + 1, ey + 3, "m") if inside(rx + 1, ey + 3) else None

    # Grown-ups wear a collar (the cat's has a bell, the bear has a bow tie).
    if adult and sp in ("cat", "dog"):
        row = y0 + h - 1
        span = [x for x in range(N) if (x, row) in cells]
        if span:
            a, b = min(span), max(span)
            for x in range(a + 1, b):
                g[row][x] = "a" if sp != "bear" else "k"
            put(g, a, row, "k"); put(g, b, row, "k")
            for x in range(a + 1, b):
                put(g, x, row + 1, "k")
            if sp == "cat":
                put(g, cx, row + 1, "m"); put(g, cx + 1, row + 1, "m")
            elif sp == "dog":
                put(g, cx, row + 1, "m")
            else:
                for dx in (-1, 0, 1, 2):
                    put(g, cx + dx, row, "m")
                put(g, cx - 2, row, "m"); put(g, cx + 3, row, "m")
    if sp == "rabbit" and adult:
        # a bow at the bottom of one ear
        for dx, dy in ((0, 0), (1, 0), (-1, 0), (1, -1), (-1, -1), (1, 1), (-1, 1)):
            put(g, x0 + 3 + dx, y0 - 1 + dy, "m")
        put(g, x0 + 3, y0 - 1, "k")
    if stage == "senior":
        # a grey tuft on top
        for xx in (cx - 1, cx, cx + 1, cx + 2):
            if inside(xx, y0 + 1) or g[y0 + 1][xx] in "aw":
                g[y0 + 1][xx] = "g"


def senior(g, stage, x0, y0, w):
    if stage != "senior":
        return
    ey = y0 + 4
    for x in (x0 + 2, x0 + 3, x0 + w - 4, x0 + w - 3):
        put(g, x, ey - 1, "g")
    # a few grey whiskers
    for x in (x0 + 1, x0 + w - 2):
        put(g, x, ey + 3, "g")


def sprite(sp, stage, mood):
    g = blank()
    x0, y0, w, h, cells = head(g, stage)
    ears(g, sp, stage, x0, y0, w, cells)
    horn_and_mane(g, sp, stage, x0, y0, w, h, cells)
    marks(g, sp, stage, x0, y0, w, h, cells)
    face(g, sp, stage, mood, x0, y0, w, h)
    senior(g, stage, x0, y0, w)
    return ["".join(r) for r in g]



def top_view(sp):
    """The pet seen from above, facing up (for the maze and the other games): a round head with its ears."""
    n = 14
    g = [["."] * n for _ in range(n)]
    cx, cy, r = 6.5, 8.0, 5.0
    cells = set()
    for y in range(n):
        for x in range(n):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + 0.5:
                cells.add((x, y))

    def P(x, y, c):
        if 0 <= x < n and 0 <= y < n:
            g[y][x] = c

    # ears first, so the head outline sits over them
    if sp in ("cat", "fox", "unicorn"):
        inner = "w" if sp == "fox" else "p"
        for (x, y, c) in ((2, 1, "k"), (2, 2, "k"), (3, 2, "k"), (2, 3, "k"), (3, 3, inner), (4, 3, "k"),
                          (2, 4, "k"), (3, 4, inner), (4, 4, inner), (5, 4, "k")):
            P(x, y, c); P(n - 1 - x, y, c)
    elif sp == "rabbit":
        for y in range(0, 5):
            for x, c in ((3, "k"), (4, "p" if 0 < y < 4 else "k"), (5, "k")):
                P(x, y, c); P(n - 1 - x, y, c)
        P(4, 0, "k")
    elif sp == "bear":
        for (x, y, c) in ((2, 2, "k"), (3, 2, "k"), (1, 3, "k"), (2, 3, "p"), (3, 3, "b"), (4, 3, "k"), (1, 4, "k"), (2, 4, "b")):
            P(x, y, c); P(n - 1 - x, y, c)
    for (x, y) in cells:
        edge = any((x + ox, y + oy) not in cells for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
        g[y][x] = "k" if edge else "b"
    for (x, y) in cells:
        if g[y][x] == "b" and (x + 1, y + 1) not in cells:
            g[y][x] = "s"
    if sp == "dog":
        # floppy ears lying on the sides
        for y in range(5, 10):
            for x, c in ((0, "k"), (1, "s"), (2, "s")):
                P(x, y, c if 5 < y < 9 or x == 0 else "k"); P(n - 1 - x, y, c if 5 < y < 9 or x == 0 else "k")
    if sp == "cat":
        P(6, 5, "a"); P(7, 5, "a"); P(5, 7, "a"); P(8, 7, "a"); P(6, 9, "a"); P(7, 9, "a")
    if sp == "fox":
        P(6, 4, "w"); P(7, 4, "w"); P(6, 3, "k"); P(7, 3, "k")
    if sp in ("chick", "penguin"):
        P(6, 2, "a"); P(7, 2, "a"); P(6, 1, "k"); P(7, 1, "k"); P(5, 2, "k"); P(8, 2, "k")
    if sp == "chick":
        P(6, 6, "k"); P(7, 7, "k"); P(5, 7, "k")
    if sp == "penguin":
        for x in range(5, 9):
            P(x, 4, "w")
    if sp == "unicorn":
        for y in range(0, 4):
            P(6, y, "a"); P(7, y, "a" if y > 0 else "k")
        for y in range(5, 11):
            P(6 + (y % 2), y, "m")
    return ["".join(r) for r in g]


# Small things around the pet, 8 x 8.
ICONS = {
    "egg": [
        "...kkkk...", "..kwwwwk..", ".kwwawwwk.", ".kwwwwmwk.", "kwawwwwwwk", "kwwwwwawwk",
        "kwwmwwwwwk", "kwwwwwmwwk", ".kwwawwwk.", ".kkwwwwkk.", "...kkkk...",
    ],
    "egg_crack": [
        "...kkkk...", "..kwwwwk..", ".kwwkwwwk.", ".kwwwkwwk.", "kwawkwwwwk", "kwwwwkkwwk",
        "kwwmwwwwwk", "kwwwwwmwwk", ".kwwawwwk.", ".kkwwwwkk.", "...kkkk...",
    ],
    "ghost": [
        "..k.k.k...", "...kkk....", "..kwwwk...", ".kwwwwwk..", "kwkwwkwwk.", "kwwwwwwwk.",
        "kwwpwwpwk.", "kwwwwwwwk.", "kwkwkwkwk.", ".k.k.k.k..",
    ],
    "poop": [
        "...k....", "..kak...", ".kaaak..", ".kkkkk..", "kaaaaak.", "kkkkkkk.", "kaaaaaak", "kkkkkkkk",
    ],
    "heart": [
        ".kk.kk..", "kppkppk.", "kpppppk.", "kpppppk.", ".kpppk..", "..kpk...", "...k....",
    ],
    "heart_empty": [
        ".kk.kk..", "k..k..k.", "k.....k.", "k.....k.", ".k...k..", "..k.k...", "...k....",
    ],
    "onigiri": [
        "...kk...", "..kwwk..", ".kwwwwk.", ".kwwwwk.", "kwwwwwwk", "kwkkkkwk", "kwkkkkwk", "kkkkkkkk",
    ],
    "cake": [
        "...a....", "...k....", ".kkkkkk.", "kppppppk", "kwwwwwwk", "kppppppk", "kwwwwwwk", "kkkkkkkk",
    ],
    "pill": [
        "....kkk.", "...kpppk", "..kpppwk", ".kwkppk.", "kwwwkk..", "kwwwk...", ".kkk....",
    ],
    "z": [
        "kkkk", "...k", "..k.", ".k..", "kkkk",
    ],
    "rock": [
        "........", "..kkkk..", ".kwggsk.", "kwgggssk", "kggggssk", "kgggsssk", "kgsssssk", "kkkkkkkk",
    ],
    "skull": [
        ".kkkkk.", "kwwwwwk", "kwkwkwk", "kwwwwwk", ".kwkwk.", ".kkkkk.",
    ],
    # A graduation cap, for Teach.
    "teach": [
        ".....kk.....", "...kkmmkk...", ".kkmmmmmmkk.", "kmmmmmmmmmmk", ".kkmmmmmmkka", "..kkkkkkkk.a",
        "..kmmmmmmk.a", "..kmmmmmmk.k", "...kkkkkk...",
    ],
    # A thermometer, for a pet that has a cold.
    "thermo": [
        "..k..", ".kwk.", ".kwk.", ".kwk.", ".kpk.", ".kpk.", "kpppk", "kpppk", ".kkk.",
    ],
    "note": [
        "...kk", "...kk", "...k.", "...k.", ".kkk.", "kkkk.", ".kk..",
    ],
    "sparkle": [
        "...k...", "...a...", ".kaaak.", "kaawaak", ".kaaak.", "...a...", "...k...",
    ],
    "ball": [
        "..kkkk..", ".kaawwk.", "kaawwwwk", "kawwwaak", "kwwwaaak", "kwwaaawk", ".kwaawk.", "..kkkk..",
    ],
    "foot": [
        ".kk..kk.", ".kk..kk.", "........", "kk.kk.kk", "kk.kk.kk", "..kkkk..", ".kkkkkk.", ".kkkkkk.", "..kkkk..",
    ],
    # A sneaker, for walking and steps.
    "steps": [
        ".kkkk.......", ".kmmmk......", ".kmwmmkk....", ".kmmwmmmkk..", "kmmmmmmmmmkk", "kmmmmmmmmmmk",
        "kwwwwwwwwwwk", ".kkkkkkkkkk.",
    ],
    "bubble": [
        ".kkkkkkkkkk.", "kwwwwwwwwwwk", "kwwwwwwwwwwk", "kwwwwwwwwwwk", "kwwwwwwwwwwk",
        "kwwwwwwwwwwk", "kwwwwwwwwwwk", ".kkkkkwkkkk.", ".....kk.....",
    ],
    "tantrum": [
        "k...k", ".k.k.", "..k..", ".k.k.", "k...k",
    ],
    "star": [
        "....k....", "...kak...", "...kak...", "kkkaaakkk", "kawaaaaak", ".kaaaaak.",
        "..kaaak..", ".kaaaaak.", ".kaakaak.", "kaak.kaak", "kkk...kkk",
    ],
    "apple": [
        "....k...", "...k.kk.", ".kkkkk..", "krrwrrrk", "krwrrrrk", "krrrrrrk", ".krrrrk.", "..kkkk..",
    ],
    "fish": [
        "..kkkk...k", ".kmmmmk.kk", "kmwkmmmkmk", "kmmmmmmmmk", ".kmmmmk.kk", "..kkkk...k",
    ],
    "parfait": [
        "...pp...", "kkkkkkkk", "kwwwwwwk", ".kppppk.", ".kwwwwk.", "..kaak..", "...kk...", "..kkkk..",
    ],
    "vitamin": [
        "..kkk...", ".kmmmk..", "kmmmmmk.", "kmmmmwmk", ".kmmwwwk", "..kwwwk.", "...kkk..",
    ],
    "musicbox": [
        "....kk..", "....kk..", "....k...", "kkkkkkkk", "kaaaaaak", "kawawawk", "kaaaaaak", "kkkkkkkk",
    ],
    "bulb": [
        "..kkkk..", ".kwwwwk.", "kwwaawwk", "kwwaawwk", ".kwwwwk.", "..kwwk..", "..kkkk..", "..kggk..", "...kk...",
    ],
    "coin": [
        "..kkkk..", ".kaaaak.", "kaawwaak", "kaawaaak", "kaawaaak", "kaawwaak", ".kaaaak.", "..kkkk..",
    ],
    "bang": [
        "kk", "kk", "kk", "kk", "..", "kk",
    ],
    "book": [
        "kkkk.kkkk", "kwwwkwwwk", "kwkwkwkwk", "kwwwkwwwk", "kwkwkwkwk", "kwwwkwwwk", "kkkkkkkkk",
    ],
    "gear": [
        "...kk...", ".k.kk.k.", "..kkkk..", "kkk..kkk", "kkk..kkk", "..kkkk..", ".k.kk.k.", "...kk...",
    ],
    "friends": [
        ".kk.kk.....", "kppkppk....", "kpppppk.kk.", ".kpppkk.kk.", "..kpkmmkmmk", "...kkmmmmmk", ".....kmmmk.", "......kmk..", ".......k...",
    ],
    "fries": ["..y.y.y.", ".yy.yyy.", ".yyyyyy.", "krrrrrrk", "krrwwrrk", "krrrrrrk", ".krrrrk.", ".kkkkkk."],
    "burger": ["..kkkk..", ".kaaaak.", "kawaawak", "keeeeeek", "knnnnnnk", "kyyyyyyk", "kaaaaaak", ".kkkkkk."],
    "donut": ["..kkkk..", ".kppppk.", "kpwkkppk", "kpk..kpk", "kpk..kpk", "kppkkppk", ".kppppk.", "..kkkk.."],
    "icecream": ["..kkkk..", ".kppppk.", "kpwppppk", "kppppppk", ".kkkkkk.", ".kaaaak.", "..kaak..", "...kk..."],
    "sushi": ["..kkkk..", ".kaaaak.", "kawaaaak", "kwwwwwwk", "kwwwwwwk", ".kkkkkk."],
    "pizza": ["kkkkkkkk", "kaaaaaak", ".kyryyk.", ".kyyyrk.", "..kryk..", "..kyyk..", "...kk..."],
    "cookie": ["..kkkk..", ".kaaank.", "kanaaaak", "kaaanaak", "kanaaaak", ".kaanak.", "..kkkk.."],
    "milk": ["..kkk..", "..kwk..", ".kwwwk.", "kwmmmwk", "kwmwmwk", "kwwwwwk", "kkkkkkk"],
    "strawberry": ["..kek..", ".keeek.", "krrrrrk", "krwrrrk", "krrrwrk", ".krrrk.", "..kkk.."],
    "candy": ["kk.kkk.kk", "kpkpppkpk", "kppwppppk", "kpkpppkpk", "kk.kkk.kk"],
    "cupcake": ["...rk...", "..kppk..", ".kppppk.", "kppwpppk", "kkkkkkkk", ".klklkk.", ".kllllk.", "..kkkk.."],
    "ramen": [".k.k....", ".k.k....", "kkkkkkkk", "kyyyyyyk", "kwyeyywk", "kaaaaaak", ".kaaaak.", "..kkkk.."],
    "taiyaki": ["...kkk...", ".kkaaak.k", "kaawaaakk", "kaaaaaaak", ".kkaaak.k", "...kkk..."],
    "yarn": ["..kkkk..", ".klllkk.", "kllkllk.", "kkllkllk", "klkllkk.", ".kllllk.", "..kkkkkk"],
    "kite": ["...k...", "..kyk..", ".kyyrk.", "kyyrrrk", ".krrrk.", "..krk..", "...k...", "...k...", "..k...."],
    "robot": ["...k...", "..kkk..", "kkkkkkk", "kmwmwmk", "kmmmmmk", "kmkmkmk", "kkkkkkk", ".k...k."],
    "plush": [".kk.kk.", "knnknnk", "knnnnnk", "knknknk", "knnwnnk", ".knnnk.", "..kkk.."],
    "hat_beanie": ["...k....", "..kek...", ".keeeek.", "keeeeeek", "kmmmmmmk", "kkkkkkkk"],
    "hat_witch": ["....k...", "...klk..", "...kllk.", "..klllk.", "..kyyyk.", "kkkkkkkkk"],
    "hat_chef": [".kk.kk.", "kwwkwwk", "kwwwwwk", ".kwwwk.", ".kwwwk.", ".kkkkk."],
    "hat_tiara": ["k..k..k", "kmkykmk", "kyyyyyk", "kkkkkkk"],
    "hat_party": [
        "...a...", "...k...", "..kak..", "..kmk..", ".kaaak.", ".kmmmk.", "kkkkkkk",
    ],
    "hat_crown": [
        "k..k..k", "kakakak", "kaaaaak", "kmaaamk", "kkkkkkk",
    ],
    "hat_bow": [
        "kk...kk", "kpk.kpk", "kppkppk", "kpk.kpk", "kk...kk",
    ],
    "hat_flower": [
        ".kak.", "kamak", ".kak.", "..k..",
    ],
    "hat_cap": [
        "..kkkk..", ".kaaaak.", "kaaaaaak", "kkkkkkkkkk",
    ],
    "p_shield": ["kkkkkkkkk", "keeeweeek", "keewwweek", "keeeweeek", "keeeeeeek", ".keeeeek.", "..keeek..", "...kek...", "....k...."],
    "p_belly": ["..k.k.k..", "...k.k...", "..kkkkk..", ".kwwwwwk.", "kwwwwwwwk", "kkkkkkkkk", "krrrrrrrk", ".krrrrrk.", "..kkkkk.."],
    "p_soap": ["......kk.", ".kk..kwwk", "kwwk.kwwk", "kwwk..kk.", ".kk......", "kkkkkkkkk", "kllllllwk", "klllllllk", "kkkkkkkkk"],
    "p_sun": [".....k.....", ".k.......k.", "....kkk....", "...kywyk...", "kk.kyyyk.kk", "...kyyyk...", "....kkk....", ".k.......k.", ".....k....."],
    "p_youth": ["...kkk...", "...kwk...", "...kwk...", "..kkkkk..", ".klllllk.", "klwlllllk", "klwllllak", "klllllllk", ".kkkkkkk."],
    "p_mend": ["...kkk...", "...knk...", "..kkkkk..", ".keeeewk.", "keepepewk", "keepppeek", "keeepeeek", ".keeeeek.", "..kkkkk.."],
    "bolt": ["....kkk", "...kyyk", "..kyyk.", ".kyyyyk", "kkkyyk.", "..kyk..", ".kyk...", ".kk...."],
    "drink": ["..kkk..", "..kwk..", ".kmmmk.", "kmwmmmk", "kmwmmmk", "kwwwwwk", "kmmmmmk", "kmmmmmk", "kkkkkkk"],
    "clover": ["..kk.kk.", ".keekeek", ".keeeeek", "..keeek.", ".keeeeek", ".keekeek", "..kkkkk.", "..k.....", ".k......"],
    "drum": ["k.....k", ".k...k.", "kkkkkkk", "kwwwwwk", "krrrrrk", "krwrwrk", "krrrrrk", "kkkkkkk"],
    "balloon": ["..kkk..", ".krrrk.", "krwrrrk", "krrrrrk", "krrrrrk", ".krrrk.", "..kkk..", "...k...", "..k....", "...k..."],
    "hat_santa": ["....kk.", "...kwwk", "..krrk.", ".krrrk.", "krrrrrk", "kwwwwwk", "kkkkkkk"],
    "hat_pirate": ["...kk...", ".kkkkkk.", "kkkwwkkk", "kkkwwkkk", "kkkkkkkk"],
    "hat_cowboy": ["...kkkk...", "..knnnnk..", "..knnnnk..", "..kaaaak..", "kknnnnnnkk", ".kkkkkkkk."],
    "hat_halo": [".kkkkk.", "ka...ak", ".kkkkk."],
    "hat_propeller": ["rr.k.ee", "..kkk..", ".kmamk.", "kmmammk", "kkkkkkk"],
    "hat_tophat": [".kkkkk.", ".kkkkk.", ".kkkkk.", ".krrrk.", "kkkkkkk"],
    "hat_viking": ["k.......k", "kwk...kwk", ".kwkkkwk.", "..kgggk..", ".kgggggk.", "kkkkkkkkk"],
    "hat_bunny": ["kk...kk", "kwk.kwk", "kpk.kpk", "kpk.kpk", "kwkkkwk", "kkkkkkk"],
    "hat_sunhat": ["...kkk...", "..kyyyk..", "..krrrk..", "kkyyyyykk", "kkkkkkkkk"],
    "hat_wizard": ["....k...", "...kmk..", "...kmmk.", "..kmamk.", "..kmmmk.", ".kmmmmmk", "kkkkkkkkk"],
    "hat_sprout": ["..ke", ".kek", "kek.", ".k.."],
    "hat_mushroom": ["..kkkk..", ".krwrrk.", "krrrrwrk", "kwrrrrrk", "kkkkkkkk"],
    "hat_beret": ["...k....", ".krrrrk.", "krrrrrrk", "kkkkkkkk"],
    # Journal and helper icons (instead of emoji).
    "tag": ["..kkkkkk.", ".kyyyyyyk", "kyykyyyyk", "kyyyyyyyk", ".kyyyyyyk", "..kkkkkk."],
    "house": ["....kk....", "...krrk...", "..krrrrk..", ".krrrrrrk.", "kkkkkkkkkk", ".kwwwwwwk.", ".kwmwnnwk.", ".kwwwnnwk.", ".kkkkkkkk."],
    "sponge": [".kkkkkkk.", "kyyyyyyyk", "kynyyynyk", "kyyyynyyk", "kkkkkkkkk", "keeeeeeek", ".kkkkkkk."],
    "moon": ["..kkk...", ".kyyk...", "kyyk....", "kyyk....", "kyyyk..k", ".kyyykkk", "..kkkkk."],
    "calm": ["..kkkkk..", ".kyyyyyk.", "kyyyyyyyk", "kykkykkyk", "kyyyyyyyk", "kpkyyykpk", "kyykkkyyk", ".kyyyyyk.", "..kkkkk.."],
    "party": ["k..k..k", ".k.k.k.", "...a...", "..kak..", "..kmk..", ".kaaak.", ".kmmmk.", "kkkkkkk"],
    "hat_sage": ["....k....", "...kyk...", "..kyyyk..", "k..kyk..k", "kek.k.kek", ".keekeek.", "..kkkkk.."],
}

# Preview colours (the app uses its own palette per species).
PAL = {
    "k": (30, 42, 71), "w": (255, 255, 255), "p": (244, 163, 184), "g": (170, 168, 190),
}
BODY = {
    "cat": ((255, 236, 205), (238, 208, 168), (247, 160, 77), (255, 200, 120)),
    "rabbit": ((255, 255, 255), (232, 226, 240), (130, 200, 255), (244, 163, 184)),
    "dog": ((232, 182, 128), (205, 148, 96), (110, 190, 255), (244, 163, 184)),
    "bear": ((196, 150, 112), (168, 122, 88), (110, 190, 255), (244, 163, 184)),
    "chick": ((255, 224, 102), (240, 196, 72), (247, 140, 60), (255, 180, 80)),
    "fox": ((247, 150, 70), (222, 120, 50), (255, 255, 255), (255, 210, 120)),
    "penguin": ((84, 96, 130), (64, 74, 106), (247, 160, 77), (255, 212, 92)),
    "unicorn": ((255, 255, 255), (236, 230, 248), (255, 205, 90), (180, 160, 255)),
}


def color(ch, sp):
    b, s, a, m = BODY[sp]
    return {"b": b, "s": s, "a": a, "m": m}.get(ch, PAL.get(ch))


def swift_strings(rows):
    return "[" + ", ".join('"%s"' % r for r in rows) + "]"


def main():
    os.makedirs(os.path.dirname(OUT_SWIFT), exist_ok=True)
    lines = [
        "// Generated by TamaApp/tools/make_sprites.py: don't edit by hand.",
        "// Each sprite is 16 rows of 16 cells; see Sprite.swift for the colour letters.",
        "",
        "enum SpriteData {",
        "    /// sprites[species][stage][mood]",
        "    static let pets: [String: [String: [String: [String]]]] = [",
    ]
    sheet = Image.new("RGB", (len(MOODS) * 20 * 4 + 20, len(SPECIES) * len(STAGES) * 20 * 4 // 1 + 20), (240, 238, 246))
    for si, sp in enumerate(SPECIES):
        lines.append(f'        "{sp}": [')
        for ti, st in enumerate(STAGES):
            lines.append(f'            "{st}": [')
            for mi, mood in enumerate(MOODS):
                rows = sprite(sp, st, mood)
                lines.append(f'                "{mood}": {swift_strings(rows)},')
                ox, oy = 10 + mi * 80, 10 + (si * len(STAGES) + ti) * 80
                for y, r in enumerate(rows):
                    for x, ch in enumerate(r):
                        c = color(ch, sp)
                        if c:
                            for dy in range(4):
                                for dx in range(4):
                                    sheet.putpixel((ox + x * 4 + dx, oy + y * 4 + dy), c)
            lines.append("            ],")
        lines.append("        ],")
    lines.append("    ]")
    lines.append("")
    lines.append("    /// Seen from above, facing up (for the games).")
    lines.append("    static let tops: [String: [String]] = [")
    for sp in SPECIES:
        lines.append(f'        "{sp}": {swift_strings(top_view(sp))},')
    lines.append("    ]")
    lines.append("")
    lines.append("    /// Small things: food, poop, hearts, the egg, the ghost, hats…")
    lines.append("    static let icons: [String: [String]] = [")
    for name, rows in ICONS.items():
        lines.append(f'        "{name}": {swift_strings(rows)},')
    lines.append("    ]")
    lines.append("}")
    with open(OUT_SWIFT, "w") as f:
        f.write("\n".join(lines) + "\n")
    os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)
    sheet.save(OUT_PNG)
    print("wrote", OUT_SWIFT, "and", OUT_PNG)


if __name__ == "__main__":
    main()
