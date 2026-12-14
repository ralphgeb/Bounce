#!/usr/bin/env python3
"""Avatar parts for Kibi: faces, hair, hats and the rest, drawn on a 20 x 20 grid.

Writes Sources/Art/AvatarArt.swift (the layers as strings) and a preview PNG.
Run from TamaApp:  python3 tools/make_avatars.py   (AVATAR_PREVIEW=path to choose the PNG)

Letters in a layer:
  k ink   s skin   d skin shade   h hair   H hair light   c shirt   C shirt shade
  w white p pink   r red  y yellow  o orange  b blue  n brown  e green  l lilac  g grey  m mint  z dark
  . nothing (what's underneath shows)
Symmetric parts are written as the left half (10 letters) and mirrored.
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_SWIFT = os.path.join(HERE, "..", "Sources", "Art", "AvatarArt.swift")
OUT_PNG = os.environ.get("AVATAR_PREVIEW", "/tmp/kibi-avatars.png")
N = 20


def mirror(rows):
    out = []
    for r in rows:
        if len(r) == N:
            out.append(r)
        else:
            assert len(r) == 10, r
            out.append(r + r[::-1])
    return out


def layer(top, rows):
    """A layer that starts at row `top`."""
    g = ["." * N] * top + mirror(rows)
    g += ["." * N] * (N - len(g))
    assert len(g) == N, len(g)
    return g


# Shoulders and neck: the same for everyone (the shirt colour changes).
BODY = layer(15, [
    "........kd",
    "......kkdd",
    "....kkccCd",
    "...kccccCc",
    "..kccccccc",
])

# Face shapes, rows 3 to 15.
def face(rows):
    return layer(3, rows)


FACES = [
    face([  # round
        "......kkkk",
        "....kkssss",
        "...kssssss",
        "..ksssssss",
        "..ksssssss",
        "..ksssssss",
        "..ksssssss",
        "..ksssssss",
        "..ksssssss",
        "...kssssss",
        "...kdsssss",
        "....kkdddd",
        "......kkkk",
    ]),
    face([  # soft square
        "...kkkkkkk",
        "..kkssssss",
        "..ksssssss",
        "..ksssssss",
        "..ksssssss",
        "..ksssssss",
        "..ksssssss",
        "..ksssssss",
        "..ksssssss",
        "..ksssssss",
        "..kdssssss",
        "...kkddddd",
        ".....kkkkk",
    ]),
    face([  # chubby, with ears
        ".....kkkkk",
        "...kkkssss",
        "..ksssssss",
        "..ksssssss",
        ".kksssssss",
        "kdksssssss",
        "kdksssssss",
        ".kksssssss",
        ".kssssssss",
        ".kssssssss",
        "..kdssssss",
        "...kkddddd",
        ".....kkkkk",
    ]),
]

EYES = [
    layer(9, ["......wk..", "......kk.."]),                       # shiny
    layer(9, [".......k..", ".......k.."]),                       # dots
    layer(9, ["......kk..", ".....k..k."]),                       # happy
    layer(9, ["..........", "......kk.."]),                       # sleepy
    layer(9, ["......wk......k.....",
              "......kk.....k.k...."]),                           # wink
    layer(8, ["....kkkk..", "....kwkkkk", "....k.kk..", "....kkkk.."]),  # glasses
    layer(8, [".......y..", "......yyy.", ".......y.."]),          # stars
    layer(8, ["......k...", "......kk..", "......kk.."]),          # lashes
]

MOUTHS = [
    layer(12, ["........k.", ".........k"]),                      # smile
    layer(12, ["........kk", "........kr"]),                      # open
    layer(12, [".........k", "..........", ]),                    # small
    layer(12, ["........kk", ".........p"]),                      # tongue
    layer(12, [".......k.k", "........k."]),                      # cat
    layer(12, ["........kk", "........kk"]),                      # o
]

CHEEKS = layer(11, ["....pp...."])

HAIR = [
    None,  # none
    layer(2, [  # short with a fringe
        "......kkkk",
        "....kkhhhh",
        "...khhHhhh",
        "..khhhhhhh",
        "..khhhhhhh",
        "..khkhhhkh",
        "..kh.kh.k.",
        "..kk......",
    ]),
    layer(2, [  # long
        "......kkkk",
        "....kkhhhh",
        "...khhHhhh",
        "..khhhhhhh",
        ".khhhhhhhh",
        ".khhkhhhhh",
        ".khk.kkkkk",
        ".khk......",
        ".khk......",
        ".khk......",
        ".khk......",
        ".khk......",
        ".khhk.....",
        "..kk......",
    ]),
    layer(0, [  # spiky
        "....k...k.",
        "...khk.khk",
        "..khhkkhhh",
        "..khhhhhhh",
        "..khHhhhhh",
        "..khhhhhhh",
        "..khhhhhhh",
        "..kkhkkhkh",
        "..k.k..k.k",
    ]),
    layer(1, [  # buns
        "..kkk.....",
        ".khhhk....",
        ".khHhkkkkk",
        ".khhkhhhhh",
        "..khhhhhhh",
        "..khhhhhhh",
        "..khhhhhhh",
        "..khkkhkkk",
        "..kk......",
    ]),
    layer(0, [  # curly
        "....kk.kk.",
        "..kkhhkhhk",
        ".khhhhhhhh",
        "khhhHhhhhh",
        "khhhhhhhhh",
        "khhhhhhhhh",
        "khhhkkkkkk",
        "khhk......",
        "khhk......",
        ".khk......",
        ".khk......",
        "..k.......",
    ]),
    layer(2, [  # side swoop (not mirrored)
        "......kkkkkkkk......",
        "....kkhhhhhhhhkk....",
        "...khhhHhhhhhhhhk...",
        "..khhhhhhhhhhhhhhk..",
        "..khhhhhhhhhhhhhhk..",
        "..khhhhhhhhkkhhhhk..",
        "..khhhkkkkk..khhhk..",
        "..khhk........kkhk..",
        "..kkk...........kk..",
    ]),
    layer(0, [  # mohawk
        ".........k",
        "........kh",
        "........kh",
        "........kh",
        "......kkkh",
        "....kk..kh",
        "........kh",
    ]),
    layer(1, [  # pigtails
        ".......kkk",
        ".....kkhhh",
        "....khhHhh",
        "...khhhhhh",
        "kk.khhhhhh",
        "khkkhhhhhh",
        "khhkhkhhkh",
        "khhkk.k..k",
        "khk.......",
        ".kk.......",
    ]),
    layer(2, [  # bob
        "......kkkk",
        "....kkhhhh",
        "...khhHhhh",
        "..khhhhhhh",
        ".khhhhhhhh",
        ".khhkkkkkk",
        ".khk......",
        ".khk......",
        ".khk......",
        ".khk......",
        "..kk......",
    ]),
]

HATS = [
    None,
    layer(1, [  # cap
        "......kkkkkk........",
        "....kkbbbbbbkk......",
        "...kbbbbbbwwbbk.....",
        "..kbbbbbbbbbbbbk....",
        "..kkkkkkkkkkkkkkkkk.",
        "...........kkkkkkk..",
    ]),
    layer(1, [  # beanie
        ".........k",
        "........kr",
        "......kkkk",
        "....kkrrrr",
        "...krrrrrr",
        "..krrrrrrr",
        "..kwwwwwww",
        "..kkkkkkkk",
    ]),
    layer(1, [  # crown
        "....k...kk",
        "....kk.kyy",
        "....kykkyy",
        "....kyyyyy",
        "....kyryyy",
        "....kkkkkk",
    ]),
    layer(2, [  # bow (side)
        "..........kk...kk...",
        "..........kpk.kpk...",
        "..........kppkppk...",
        "..........kpk.kpk...",
        "..........kk...kk...",
    ]),
    layer(0, [  # cat-ear headband
        "...k......",
        "..kkk.....",
        "..kpkk....",
        "..kppkk...",
        "..kzzzzzzz",
        "..........",
    ]),
    layer(0, [  # bunny ears
        "....kk....",
        "...kwwk...",
        "...kwpk...",
        "...kwpk...",
        "...kwwk...",
        "....kk....",
    ]),
    layer(0, [  # wizard
        "..........k.........",
        ".........klk........",
        "........klllk.......",
        ".......kllyllk......",
        "......kllllllk......",
        ".....kllllllllk.....",
        "..kkkkkkkkkkkkkkkk..",
    ]),
    layer(2, [  # flower
        ".............kk.....",
        "............kyyk....",
        "...........kyokyk...",
        "............kyyk....",
        ".............kk.....",
    ]),
    layer(4, [  # headphones
        "....kkkkkk",
        "...k......",
        "..k.......",
        "..k.......",
        "kkk.......",
        "krk.......",
        "krk.......",
        "kkk.......",
    ]),
    layer(0, [  # party hat
        ".........k",
        "........ky",
        "........kb",
        ".......kby",
        ".......kyb",
        "......kbyy",
        "......kkkk",
    ]),
    layer(0, [  # top hat
        "......kkkk",
        "......kzzz",
        "......kzzz",
        "......krrr",
        "...kkkkkkk",
    ]),
]

# name, free count
SKINS = [0xFFDDBF, 0xF2C29A, 0xD99A6C, 0xA86B45, 0x6E4630,       # free
         0xFFE066, 0x9BE08F, 0x9CC7FF, 0xD5B8FF, 0xFFB3C7]       # Plus
HAIR_COLORS = [0x2B2B3A, 0x6B4226, 0xB5763C, 0xF2C94C, 0xE36B3A,  # free
               0xFF8FB1, 0x6E9BF5, 0xA97CF2, 0x5CCAB6, 0xF4F4F0]  # Plus
SHIRTS = [0x6E9BF5, 0xFF8C6E, 0x5CCAB6, 0xFFBE45,
          0xB79CF2, 0x1E2A47, 0xF4F4F0, 0xE5484D]
BACKS = [0xDDE7C7, 0xD6E6FA, 0xF7D3A6, 0xFFD6CC,
         0xCDEFE8, 0xE9DDFB, 0xFFF0B8, 0x22304F]
FIXED = {"k": 0x1E2A47, "w": 0xFFFFFF, "p": 0xF4A3B8, "r": 0xEE6B6E, "y": 0xFFD45C, "o": 0xF7A04D,
         "b": 0x6E9BF5, "n": 0xA8714A, "e": 0x7CCB7A, "l": 0x9D8CF5, "g": 0xAAA8BE, "m": 0x5CCAB6, "z": 0x2B2B3A}
FREE = {"skin": 5, "hair": 6, "hairColor": 5, "eyes": 4, "mouth": 3, "hat": 6, "back": 4, "shirt": 4, "face": 2}


def shade(c, f):
    r, g, b = (c >> 16) & 255, (c >> 8) & 255, c & 255
    return (int(r * f), int(g * f), int(b * f))


def rgb(c):
    return ((c >> 16) & 255, (c >> 8) & 255, c & 255)


def light(c):
    r, g, b = rgb(c)
    return (min(255, r + 60), min(255, g + 60), min(255, b + 60))


def compose(a):
    face_i, skin, hair, hcol, eyes, mouth, hat, back, shirt = a
    layers = [BODY, FACES[face_i], CHEEKS, EYES[eyes], MOUTHS[mouth]]
    if HAIR[hair]:
        layers.append(HAIR[hair])
    if HATS[hat]:
        layers.append(HATS[hat])
    pal = {"s": rgb(SKINS[skin]), "d": shade(SKINS[skin], 0.85), "h": rgb(HAIR_COLORS[hcol]),
           "H": light(HAIR_COLORS[hcol]), "c": rgb(SHIRTS[shirt]), "C": shade(SHIRTS[shirt], 0.8)}
    pal.update({k: rgb(v) for k, v in FIXED.items()})
    grid = [[rgb(BACKS[back])] * N for _ in range(N)]
    for L in layers:
        for y, row in enumerate(L):
            for x, ch in enumerate(row):
                if ch != ".":
                    grid[y][x] = pal[ch]
    return grid


def preview():
    from PIL import Image, ImageDraw
    import random
    random.seed(3)
    S = 6
    samples = []
    # Every hair and every hat, then random mixes.
    for i in range(len(HAIR)):
        samples.append((i % 3, i % 5, i, i % 10, i % len(EYES), i % len(MOUTHS), 0, i % 8, i % 8))
    for i in range(len(HATS)):
        samples.append((i % 3, (i + 2) % 10, (i + 1) % len(HAIR), (i + 3) % 10, i % len(EYES), i % len(MOUTHS), i, (i + 3) % 8, (i + 1) % 8))
    for i in range(len(EYES)):
        samples.append((0, 1, 1, 1, i, 0, 0, 1, 0))
    for i in range(len(MOUTHS)):
        samples.append((1, 2, 9, 0, 0, i, 0, 2, 2))
    for _ in range(16):
        samples.append((random.randrange(3), random.randrange(10), random.randrange(len(HAIR)), random.randrange(10),
                        random.randrange(len(EYES)), random.randrange(len(MOUTHS)), random.randrange(len(HATS)),
                        random.randrange(8), random.randrange(8)))
    cols = 10
    rows = (len(samples) + cols - 1) // cols
    im = Image.new("RGB", (cols * (N * S + 8), rows * (N * S + 8)), (250, 246, 238))
    d = ImageDraw.Draw(im)
    for i, a in enumerate(samples):
        g = compose(a)
        ox, oy = (i % cols) * (N * S + 8) + 4, (i // cols) * (N * S + 8) + 4
        for y in range(N):
            for x in range(N):
                d.rectangle([ox + x * S, oy + y * S, ox + x * S + S - 1, oy + y * S + S - 1], fill=g[y][x])
    im.save(OUT_PNG)


def swift_list(name, layers):
    out = [f"    static let {name}: [[String]] = ["]
    for L in layers:
        if L is None:
            out.append("        [],")
        else:
            out.append("        [" + ", ".join(f'"{r}"' for r in L) + "],")
    out.append("    ]")
    return out


def hexes(name, cs):
    return [f"    static let {name}: [UInt32] = [" + ", ".join(f"0x{c:06X}" for c in cs) + "]"]


def main():
    for group in (FACES, EYES, MOUTHS, HAIR, HATS, [BODY, CHEEKS]):
        for L in group:
            if L is None:
                continue
            assert len(L) == N and all(len(r) == N for r in L), L
            for r in L:
                for ch in r:
                    assert ch == "." or ch in "sdhHcC" or ch in FIXED, (ch, r)
    lines = [
        "// Generated by TamaApp/tools/make_avatars.py: don't edit by hand.",
        "// Each layer is 20 rows of 20 cells; see Avatar.swift for the letters.",
        "",
        "enum AvatarArt {",
        "    static let body: [String] = [" + ", ".join(f'"{r}"' for r in BODY) + "]",
        "    static let cheeks: [String] = [" + ", ".join(f'"{r}"' for r in CHEEKS) + "]",
    ]
    lines += swift_list("faces", FACES) + swift_list("eyes", EYES) + swift_list("mouths", MOUTHS)
    lines += swift_list("hair", HAIR) + swift_list("hats", HATS)
    lines += hexes("skins", SKINS) + hexes("hairColors", HAIR_COLORS) + hexes("shirts", SHIRTS) + hexes("backs", BACKS)
    lines += ["    static let fixed: [Character: UInt32] = [" + ", ".join(f'"{k}": 0x{v:06X}' for k, v in FIXED.items()) + "]"]
    lines += ["    /// How many of each are free; the rest come with Kibi Plus."]
    lines += ["    static let free: [String: Int] = [" + ", ".join(f'"{k}": {v}' for k, v in FREE.items()) + "]"]
    lines += ["}", ""]
    with open(OUT_SWIFT, "w") as f:
        f.write("\n".join(lines))
    preview()
    print("wrote", OUT_SWIFT, "and", OUT_PNG)


if __name__ == "__main__":
    main()
