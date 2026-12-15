"""The App Store header art for Kibi: the logo over a pixel sky, every pet in a row on the grass.

  python3 tools/appstore/header.py OUT_DIR

Writes header_5244x2950.png and header_3840x1646.png. Everything is sized from the height and
centred, so the same picture fits both shapes (the wide one just shows less sky on each side).
"""
import json, os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SIZES = [(5244, 2950), (3840, 1646)]
INK = "#1E2A47"
PETS = ["cat_hat", "rabbit_adult", "dog_hat", "bear_adult", "unicorn_hat", "chick_hat", "fox_adult", "penguin_hat"]


def html(sprites, w, h):
    sp = lambda n: "file://" + os.path.join(sprites, n + ".png")
    u = h / 100   # one unit: a hundredth of the height
    pets = "".join(f'<img class="px pet" src="{sp(n)}" style="animation-delay:{i * .1}s">' for i, n in enumerate(PETS))
    # A few pixel clouds and sparkles, placed from the middle so both shapes keep them.
    clouds = ""
    for x, y, s in [(-0.62, 14, 1.0), (0.55, 10, 1.2), (-0.50, 46, 0.6), (0.36, 33, 0.8), (-0.95, 38, 0.9), (0.92, 22, 1.0)]:
        clouds += f'<div class="cloud" style="left:calc(50% + {x * 100}vh);top:{y}vh;transform:scale({s})"></div>'
    stars = ""
    for x, y in [(-0.48, 8), (0.30, 6), (0.75, 40), (-0.78, 26), (0.12, 42), (-0.12, 4)]:
        stars += f'<img class="px star" src="{sp("i_sparkle")}" style="left:calc(50% + {x * 100}vh);top:{y}vh">'
    return f"""<!doctype html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=Pixelify+Sans:wght@700&display=block" rel="stylesheet">
<style>
  html, body {{ margin: 0; width: {w}px; height: {h}px; overflow: hidden; }}
  body {{ position: relative; background: linear-gradient(#BFE3F7, #DDF0F7 55%, #EAF4E4);
         font-size: {u}px; }}
  body::before {{ content: ""; position: absolute; inset: 0;
         background-image: radial-gradient(rgba(255,255,255,.55) {0.35 * u}px, transparent {0.4 * u}px);
         background-size: {2.6 * u}px {2.6 * u}px; }}
  .px {{ image-rendering: pixelated; position: absolute; }}
  .cloud {{ position: absolute; width: {16 * u}px; height: {4 * u}px; background: #fff; transform-origin: left top;
           box-shadow: {4 * u}px {-2.6 * u}px 0 #fff, {8 * u}px {-2.6 * u}px 0 #fff, {10 * u}px {-1.3 * u}px 0 #fff; }}
  .star {{ width: {4.4 * u}px; transform: translateX(-50%); }}
  .ground {{ position: absolute; left: 0; right: 0; bottom: 0; height: {24 * u}px; background: #5CCAB6;
            border-top: {1.4 * u}px solid {INK}; }}
  .ground::after {{ content: ""; position: absolute; left: 0; right: 0; top: {2.4 * u}px; height: {1.6 * u}px;
            background: repeating-linear-gradient(90deg, #4FB9A5 0 {3 * u}px, transparent {3 * u}px {6 * u}px); }}
  .logo {{ position: absolute; left: 50%; top: {13 * u}px; transform: translateX(-50%);
          display: flex; align-items: center; gap: {3.2 * u}px; }}
  .logo .heart {{ position: static; width: {8 * u}px; }}
  .logo span {{ font-family: 'Pixelify Sans', sans-serif; font-weight: 700; font-size: {19 * u}px; color: {INK};
               background: #FFBE45; border: {1.4 * u}px solid {INK}; border-radius: {5 * u}px;
               padding: 0 {5 * u}px; line-height: 1.2; box-shadow: 0 {1.8 * u}px 0 {INK}; }}
  .row {{ position: absolute; left: 50%; bottom: {21.5 * u}px; transform: translateX(-50%);
         display: flex; align-items: flex-end; gap: {min(3 * u, w * 0.016)}px; }}
  .pet {{ position: static; height: {min(20 * u, w * 0.085)}px; }}
</style></head><body>
  {clouds}{stars}
  <div class="ground"></div>
  <div class="logo"><img class="px heart" src="{sp("i_heart")}"><span>Kibi</span><img class="px heart" src="{sp("i_heart")}"></div>
  <div class="row">{pets}</div>
</body></html>"""


def main(out):
    out = os.path.abspath(out)
    os.makedirs(out, exist_ok=True)
    sprites = os.path.join(out, "_sprites")
    subprocess.run([sys.executable, os.path.join(HERE, "sprites.py"), sprites], check=True)
    jobs = []
    for w, h in SIZES:
        page = os.path.join(out, f"header_{w}x{h}.html")
        with open(page, "w") as f:
            f.write(html(sprites, w, h))
        jobs.append({"html": "file://" + page, "png": os.path.join(out, f"header_{w}x{h}.png"), "w": w, "h": h})
    with open(os.path.join(out, "_jobs.json"), "w") as f:
        json.dump(jobs, f)
    subprocess.run(["node", os.path.join(HERE, "shoot.js"), os.path.join(out, "_jobs.json")], check=True)


if __name__ == "__main__":
    main(sys.argv[1])
