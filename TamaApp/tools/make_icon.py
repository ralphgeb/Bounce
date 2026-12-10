"""Kibi's app icon: a happy pixel cat on the dotted sage sky, with a ground strip. 1024 x 1024.

Run:  python3 TamaApp/tools/make_icon.py
"""
import importlib.util, os
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("ms", os.path.join(HERE, "make_sprites.py"))
ms = importlib.util.module_from_spec(spec); spec.loader.exec_module(ms)
OUT = os.path.join(HERE, "..", "Sources", "Assets.xcassets", "AppIcon.appiconset", "icon-1024.png")

S = 1024
SKY, GRID, INK, MINT, YEL = (221, 231, 199), (204, 217, 175), (30, 42, 71), (92, 202, 182), (255, 190, 69)
img = Image.new("RGB", (S, S), SKY)
d = ImageDraw.Draw(img)
cell = 64
for x in range(cell // 2, S, cell):
    for y in range(cell // 2, S, cell):
        d.rectangle([x - 6, y - 6, x + 6, y + 6], fill=GRID)
# ground
d.rectangle([0, 840, S, S], fill=MINT)
d.rectangle([0, 840, S, 852], fill=INK)
# the pet: adult cat, happy, big pixels, standing on the ground
rows = ms.sprite("cat", "teen", "happy")
px = 50
top = min(y for y, r in enumerate(rows) if r.strip("."))
bottom = max(y for y, r in enumerate(rows) if r.strip("."))
ox = (S - 16 * px) // 2
oy = 846 - (bottom + 1) * px
for y, r in enumerate(rows):
    for x, ch in enumerate(r):
        c = ms.color(ch, "cat")
        if c:
            d.rectangle([ox + x * px, oy + y * px, ox + (x + 1) * px - 1, oy + (y + 1) * px - 1], fill=c)
# a little sparkle
for (sx, sy, sz) in ((150, 170, 36), (840, 230, 28), (190, 330, 20)):
    d.rectangle([sx, sy, sx + sz, sy + sz], fill=YEL)
img.save(OUT)
print("wrote", OUT)
