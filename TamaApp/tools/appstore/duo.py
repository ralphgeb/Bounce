#!/usr/bin/env python3
"""iPhone Duo App Store pages for Kibi (English): 2853 x 2007, the unfolded Duo held sideways.

  python3 tools/appstore/duo.py OUT_DIR

Fun pages in the same look as make.py: pixel pets around a Duo frame. The open Duo's screen comes
from real iPhone Duo screenshots in duo_shots/ (care, bounce, flutter, shop); the folded Duo's from
duo_shots/outer.png. Needs Playwright (node) for rendering.
"""
import json, os, subprocess, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
DUO = os.path.join(HERE, "duo_shots")
W, H = 2853, 2007
INK = "#1E2A47"


def shot(name):
    return os.path.join(DUO, name + ".png")


def inner(path, width, tilt=0):
    """The open Duo, sideways: a slim bezel, the screen's own rounded corners and the hinge."""
    bez = round(width * 0.018)
    r = round(width * 0.052)
    return f'''<div class="duo" style="width:{width}px;padding:{bez}px;border-radius:{r + bez}px;transform:rotate({tilt}deg)">
  <div class="screen" style="border-radius:{r}px"><img src="file://{path}"><div class="fold"></div></div></div>'''


def outer(width, tilt=0):
    """The folded Duo: its outside screen is a D (square-ish on the hinge side, round on the
    other) with the camera punched through near the top right."""
    bez = round(width * 0.035)
    small, big = round(width * 0.05), round(width * 0.16)
    cam = round(width * 0.075)
    return f'''<div class="duo" style="width:{width}px;padding:{bez}px;border-radius:{small + bez}px {big + bez}px {big + bez}px {small + bez}px;transform:rotate({tilt}deg)">
  <div class="screen" style="border-radius:{small}px {big}px {big}px {small}px"><img src="file://{shot("outer")}">
  <div class="cam" style="width:{cam}px;height:{cam}px;right:{round(width * 0.055)}px;top:{round(width * 0.04)}px"></div></div></div>'''


def px(sprites, name, x, y, w, extra=""):
    return f'<img class="px" src="file://{os.path.join(sprites, name + ".png")}" style="left:{x}px;top:{y}px;width:{w}px;{extra}">'


PAGES = [
    {"head": "Unfold the fun", "sub": "Open your iPhone Duo: your pet on one side, everything else on the other.",
     "bg": "#DDE7C7", "bg2": "#C9DBAA"},
    {"head": "Twice the room to play", "sub": "Eight pixel games starring your pet, with the whole screen to play in.",
     "bg": "#E9DDFB", "bg2": "#D9C8F7"},
    {"head": "Treats on the side", "sub": "Shop for snacks, toys and hats while your pet watches next door.",
     "bg": "#D6E6FA", "bg2": "#BFD5F3"},
]


def page(i, out, sprites):
    p = PAGES[i]
    sparkles = "".join(px(sprites, "i_sparkle", x, y, w) for x, y, w in
                       [(130, 120, 90), (2620, 150, 70), (2500, 420, 100), (90, 520, 60), (1980, 80, 50), (760, 90, 46)])
    if i == 0:
        body = f'''
  <div class="abs" style="left:170px;top:700px;z-index:2">{outer(500, -6)}</div>
  <div class="abs" style="left:820px;top:520px">{inner(shot("care"), 1880)}</div>
  {px(sprites, "cat_hat", 330, 1600, 270, "z-index:4")}
  {px(sprites, "i_heart", 2680, 420, 110, "z-index:4")}
  {px(sprites, "i_egg_crack", 90, 520, 140, "z-index:4")}'''
    elif i == 1:
        body = f'''
  <div class="abs" style="left:1660px;top:560px;z-index:1">{inner(shot("flutter"), 1060, 5)}</div>
  <div class="abs" style="left:150px;top:600px;z-index:2">{inner(shot("bounce"), 1820, -2)}</div>
  {px(sprites, "fox_hat", 2560, 1640, 240, "z-index:4")}
  {px(sprites, "i_coin", 2400, 1760, 100, "z-index:4")}
  {px(sprites, "i_star", 2660, 400, 110, "z-index:4")}
  {px(sprites, "i_ball", 120, 430, 100, "z-index:4")}'''
    else:
        pets = "".join(px(sprites, n, x, 1745, 210, "z-index:4;position:absolute") for n, x in
                       [("dog_hat", 90), ("bear_hat", 2560)])
        body = f'''
  <div class="abs" style="left:487px;top:500px;z-index:2">{inner(shot("shop"), 1880)}</div>
  {px(sprites, "i_onigiri", 200, 760, 140, "z-index:4")}
  {px(sprites, "i_heart", 2550, 760, 130, "z-index:4")}
  <div class="foot"></div>{pets}'''
    return f'''<!doctype html><html lang="en"><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=Pixelify+Sans:wght@700&family=Nunito:wght@800;900&display=block" rel="stylesheet">
<style>
  * {{ box-sizing: border-box; margin: 0; }}
  html, body {{ width: {W}px; height: {H}px; overflow: hidden; }}
  body {{ background: {p["bg"]}; position: relative; color: {INK}; }}
  .dots {{ position: absolute; inset: 0; background-image: radial-gradient({p["bg2"]} 5px, transparent 5.5px); background-size: 44px 44px; background-position: 22px 22px; }}
  .px {{ image-rendering: pixelated; position: absolute; filter: drop-shadow(0 10px 0 rgba(30,42,71,.2)); }}
  .abs {{ position: absolute; }}
  .col {{ position: absolute; left: 0; right: 0; top: 120px; display: flex; flex-direction: column; align-items: center; z-index: 5; }}
  h1 {{ font-family: 'Pixelify Sans', sans-serif; font-weight: 700; font-size: 160px; line-height: 1.05; letter-spacing: .01em;
        text-shadow: 0 10px 0 rgba(30,42,71,.18); white-space: nowrap; }}
  .sub {{ font-family: 'Nunito', sans-serif; font-weight: 800; font-size: 62px; opacity: .85; margin-top: 26px; text-align: center; max-width: 2200px; }}
  .duo {{ position: relative; background: linear-gradient(160deg, #3a4660, {INK} 40%, #141c30); box-shadow: 0 30px 0 rgba(30,42,71,.22), inset 0 0 0 3px rgba(255,255,255,.12); }}
  .duo .screen {{ position: relative; overflow: hidden; }}
  .duo .screen img {{ display: block; width: 100%; }}
  .duo .fold {{ position: absolute; top: 0; bottom: 0; left: 50%; width: 26px; transform: translateX(-50%);
               background: linear-gradient(90deg, rgba(30,42,71,0), rgba(30,42,71,.10) 40%, rgba(255,255,255,.18) 50%, rgba(30,42,71,.10) 60%, rgba(30,42,71,0)); }}
  .cam {{ position: absolute; border-radius: 50%; background: #05070d; box-shadow: 0 0 0 4px rgba(0,0,0,.35); }}
  .foot {{ position: absolute; left: 0; right: 0; bottom: 0; height: 120px; background: #5CCAB6; border-top: 10px solid {INK}; z-index: 1; }}
</style></head><body>
  <div class="dots"></div>
  {sparkles}
  <div class="col"><h1>{p["head"]}</h1><div class="sub">{p["sub"]}</div></div>
  {body}
</body></html>'''


def main():
    out = os.path.abspath(sys.argv[1])
    os.makedirs(out, exist_ok=True)
    sprites = os.path.join(out, "_sprites")
    subprocess.run([sys.executable, os.path.join(HERE, "sprites.py"), sprites], check=True)
    jobs = []
    for i in range(len(PAGES)):
        html = os.path.join(out, f"_duo{i + 1}.html")
        open(html, "w").write(page(i, out, sprites))
        jobs.append({"html": "file://" + html, "png": os.path.join(out, f"duo_{i + 1:02d}.png"), "w": W, "h": H})
    json.dump(jobs, open(os.path.join(out, "_jobs.json"), "w"))
    subprocess.run(["node", os.path.join(HERE, "shoot.js"), os.path.join(out, "_jobs.json")], check=True)


if __name__ == "__main__":
    main()
