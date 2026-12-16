#!/usr/bin/env python3
"""iPhone Duo App Store pages for Kibi (English): 2853 x 2007, the unfolded Duo held sideways.

  python3 tools/appstore/duo.py OUT_DIR

Fun pages in the same look as make.py: pixel pets around a Duo frame. The open Duo's screen comes
from the iPad shots (the same two-pane layout, trimmed to the Duo's shape); the folded Duo's from
duo_shots/outer.png. Needs Playwright (node) for rendering.
"""
import json, os, subprocess, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
IPAD = os.path.join(HERE, "ipad_shots")
DUO = os.path.join(HERE, "duo_shots")
W, H = 2853, 2007
INK = "#1E2A47"
RATIO = 951 / 669   # the open Duo, sideways


def trimmed(name, out):
    """An iPad shot cut to the open Duo's shape (a little off the top and bottom)."""
    im = Image.open(os.path.join(IPAD, name + ".png")).convert("RGB")
    h = round(im.width / RATIO)
    top = (im.height - h) // 2
    path = os.path.join(out, "_duo_" + name + ".png")
    im.crop((0, top, im.width, top + h)).save(path)
    return path


def inner(path, width, tilt=0):
    """The open Duo: a book-like frame with the fold down the middle."""
    border = round(width * 0.02)
    return f'''<div class="duo" style="width:{width}px;border-width:{border}px;border-radius:{round(width * .05)}px;transform:rotate({tilt}deg)">
  <div class="screen" style="border-radius:{round(width * .032)}px"><img src="file://{path}"><div class="fold"></div></div></div>'''


def outer(width, tilt=0):
    """The folded Duo: its small outside screen."""
    border = round(width * 0.045)
    return f'''<div class="duo out" style="width:{width}px;border-width:{border}px;border-radius:{round(width * .13)}px;transform:rotate({tilt}deg)">
  <div class="screen" style="border-radius:{round(width * .09)}px"><img src="file://{os.path.join(DUO, "outer.png")}"></div></div>'''


def px(sprites, name, x, y, w, extra=""):
    return f'<img class="px" src="file://{os.path.join(sprites, name + ".png")}" style="left:{x}px;top:{y}px;width:{w}px;{extra}">'


PAGES = [
    {"head": "Unfold the fun", "sub": "Open your iPhone Duo: your pet on one side, everything else on the other.",
     "bg": "#DDE7C7", "bg2": "#C9DBAA"},
    {"head": "Twice the room to play", "sub": "Eight pixel games starring your pet, with the whole screen to play in.",
     "bg": "#E9DDFB", "bg2": "#D9C8F7"},
    {"head": "Dress them up", "sub": "22 hats to collect, and friends to look after your pet with you.",
     "bg": "#D6E6FA", "bg2": "#BFD5F3"},
]


def page(i, out, sprites):
    p = PAGES[i]
    sparkles = "".join(px(sprites, "i_sparkle", x, y, w) for x, y, w in
                       [(130, 120, 90), (2620, 150, 70), (2500, 420, 100), (90, 520, 60), (1980, 80, 50), (760, 90, 46)])
    if i == 0:
        body = f'''
  <div class="abs" style="left:300px;top:640px;z-index:2">{outer(560, -7)}</div>
  <div class="abs" style="left:1020px;top:560px">{inner(trimmed("teach", out), 1560, 0)}</div>
  {px(sprites, "cat_hat", 640, 1640, 300, "z-index:4")}
  {px(sprites, "rabbit_hat", 2600, 1620, 230, "z-index:4")}
  {px(sprites, "i_heart", 2660, 1400, 110, "z-index:4")}
  {px(sprites, "i_egg_crack", 160, 1500, 150, "z-index:4")}'''
    elif i == 1:
        body = f'''
  <div class="abs" style="left:300px;top:560px">{inner(trimmed("bounce", out), 1500, -3)}</div>
  <div class="abs" style="left:1900px;top:700px;z-index:2">{inner(trimmed("arcade", out), 860, 5)}</div>
  {px(sprites, "chick_hat", 120, 1580, 280, "z-index:4")}
  {px(sprites, "fox_hat", 2560, 1500, 260, "z-index:4")}
  {px(sprites, "i_coin", 1750, 520, 110, "z-index:4")}
  {px(sprites, "i_coin", 1860, 600, 80, "z-index:4")}
  {px(sprites, "i_star", 2650, 580, 120, "z-index:4")}
  {px(sprites, "i_ball", 220, 520, 110, "z-index:4")}'''
    else:
        pets = "".join(px(sprites, n, x, 1745, 210, "z-index:4;position:absolute") for n, x in
                       [("dog_hat", 140), ("bear_hat", 420), ("penguin_hat", 2240), ("unicorn_hat", 2520)])
        body = f'''
  <div class="abs" style="left:646px;top:560px">{inner(trimmed("hats", out), 1560, 0)}</div>
  {px(sprites, "i_friends", 330, 760, 190, "z-index:4")}
  {px(sprites, "i_heart", 2380, 720, 150, "z-index:4")}
  {px(sprites, "i_onigiri", 300, 1180, 130, "z-index:4")}
  {px(sprites, "i_ball", 2420, 1160, 120, "z-index:4")}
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
  .duo {{ position: relative; border-style: solid; border-color: {INK}; background: {INK}; box-shadow: 0 34px 0 rgba(30,42,71,.22); }}
  .duo .screen {{ position: relative; overflow: hidden; }}
  .duo .screen img {{ display: block; width: 100%; }}
  .duo .fold {{ position: absolute; top: 0; bottom: 0; left: 50%; width: 6px; transform: translateX(-50%);
               background: linear-gradient(90deg, rgba(30,42,71,0), rgba(30,42,71,.12), rgba(30,42,71,0)); }}
  .foot {{ position: absolute; left: 0; right: 0; bottom: 0; height: 120px; background: #5CCAB6; border-top: 10px solid {INK}; z-index: 3; }}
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
