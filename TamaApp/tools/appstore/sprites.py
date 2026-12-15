"""Pet and icon sprites as small PNGs for the App Store art (drawn big with pixelated scaling)."""
import importlib.util, os, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("ms", os.path.join(HERE, "..", "make_sprites.py"))
ms = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ms)

ICON_PAL = {"k": (30, 42, 71), "w": (255, 255, 255), "p": (244, 163, 184), "a": (247, 160, 77), "m": (130, 200, 255),
            "g": (170, 168, 190), "y": (255, 212, 92), "r": (238, 107, 110), "n": (168, 113, 74), "e": (124, 203, 122),
            "l": (157, 140, 245), "b": (255, 255, 255), "s": (232, 226, 240)}


def save(rows, color, path, hat=None):
    h = len(rows); w = max(len(r) for r in rows)
    top = 0
    hat_rows = ms.ICONS[hat] if hat else []
    if hat:
        top = len(hat_rows) - 3   # the hat sits on the head, overlapping its top rows
    im = Image.new("RGBA", (w, h + max(0, top)), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            c = color(ch)
            if ch != "." and c:
                im.putpixel((x, y + max(0, top)), c + (255,))
    if hat:
        # find the head's top row
        head_top = next(y for y, r in enumerate(rows) if r.strip("."))
        hw = max(len(r) for r in hat_rows)
        ox = (w - hw) // 2
        oy = head_top + max(0, top) - len(hat_rows) + 2
        for y, row in enumerate(hat_rows):
            for x, ch in enumerate(row):
                if ch != "." and 0 <= oy + y < im.height:
                    im.putpixel((ox + x, oy + y), ICON_PAL[ch] + (255,))
    im.save(path)


def main(out):
    os.makedirs(out, exist_ok=True)
    for sp in ms.SPECIES:
        for st in ["baby", "adult"]:
            save(ms.sprite(sp, st, "happy"), lambda ch, sp=sp: ms.color(ch, sp), f"{out}/{sp}_{st}.png")
    hats = {"cat": "hat_crown", "rabbit": "hat_bow", "dog": "hat_cap", "bear": "hat_beanie", "chick": "hat_flower",
            "fox": "hat_witch", "penguin": "hat_santa", "unicorn": "hat_party"}
    for sp, hat in hats.items():
        save(ms.sprite(sp, "adult", "happy"), lambda ch, sp=sp: ms.color(ch, sp), f"{out}/{sp}_hat.png", hat=hat)
    # The secret one, as a shadow.
    rows = ms.sprite("unicorn", "adult", "idle")
    save(rows, lambda ch: (96, 112, 160) if ch != "." else None, f"{out}/secret.png")
    for name in ["egg", "egg_crack", "heart", "star", "coin", "sparkle", "friends", "onigiri", "ball", "hat_sage", "moon", "cake",
                 "parfait", "sushi", "kite", "plush", "pizza", "robot",
                 "p_shield", "p_belly", "p_soap", "p_sun", "p_youth", "p_mend", "clover"]:
        rows = ms.ICONS[name]
        save(rows, lambda ch: ICON_PAL.get(ch), f"{out}/i_{name}.png")


if __name__ == "__main__":
    main(sys.argv[1])
