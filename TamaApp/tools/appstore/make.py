#!/usr/bin/env python3
"""App Store screenshots for Kibi: 8 pages per language (English, Japanese, Chinese), for the
6.9" (1320 x 2868) and 6.5" (1284 x 2778) iPhone sizes.

  python3 tools/appstore/make.py OUT_DIR [langs]

The app screens come from tools/appstore/shots (real iPhone screenshots, 1206 x 2622, with the
status bar wiped: this draws a clean one and the Dynamic Island on top). Writes
OUT_DIR/<lang>/<size>/01.png … 08.png. Needs Playwright (node) for rendering.
"""
import json, os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SHOTS = os.path.join(HERE, "shots")
SIZES = {"6.9": (1320, 2868), "6.5": (1284, 2778)}
IPAD = (2752, 2064)          # 13" iPad, landscape
IPAD_SHOTS = os.path.join(HERE, "ipad_shots")
INK = "#1E2A47"

# Each page: its layout, the app screens it shows, and its colours.
PAGES = [
    {"kind": "hero", "shots": ["home"], "bg": "#DDE7C7", "bg2": "#C9DBAA", "pets": ["cat_hat", "rabbit_adult"]},
    {"kind": "animals", "bg": "#FFE3B8", "bg2": "#F7D3A6"},
    {"kind": "phone", "shots": ["friends"], "bg": "#D6E6FA", "bg2": "#BFD5F3", "pets": ["dog_adult", "bear_adult"]},
    {"kind": "fan", "shots": ["flutter", "arcade", "bounce"], "bg": "#E9DDFB", "bg2": "#D9C8F7"},
    {"kind": "phone", "shots": ["shop"], "bg": "#FFD6CC", "bg2": "#FFC2B3", "pets": ["chick_hat", "penguin_hat"]},
    {"kind": "widget", "bg": "#CDEFE8", "bg2": "#B5E5DA", "pets": ["rabbit_hat"]},
    {"kind": "phone", "shots": ["pets"], "bg": "#FFF0B8", "bg2": "#FFE58A", "pets": ["fox_hat", "unicorn_adult"]},
    {"kind": "phone", "shots": ["sage"], "bg": "#22304F", "bg2": "#2C3B5F", "dark": True},
]

# iPad: landscape pages around real iPad screenshots (2732 x 2048, status bar wiped; drawn again here).
IPAD_PAGES = [
    {"kind": "hero", "shots": ["home"], "bg": "#DDE7C7", "bg2": "#C9DBAA", "pets": ["cat_hat", "rabbit_adult"]},
    {"kind": "animals", "bg": "#FFE3B8", "bg2": "#F7D3A6"},
    {"kind": "tablet", "shots": ["friends"], "bg": "#D6E6FA", "bg2": "#BFD5F3", "pets": ["dog_adult", "bear_adult"]},
    {"kind": "fan", "shots": ["memory", "arcade"], "bg": "#E9DDFB", "bg2": "#D9C8F7"},
    {"kind": "tablet", "shots": ["food"], "bg": "#FFD6CC", "bg2": "#FFC2B3", "pets": ["chick_hat", "penguin_hat"]},
    {"kind": "tablet", "shots": ["teach"], "bg": "#CDEFE8", "bg2": "#B5E5DA", "pets": ["rabbit_hat", "fox_adult"]},
    {"kind": "tablet", "shots": ["pets"], "bg": "#FFF0B8", "bg2": "#FFE58A", "pets": ["fox_hat", "unicorn_adult"]},
    {"kind": "tablet", "shots": ["powers"], "bg": "#22304F", "bg2": "#2C3B5F", "dark": True},
]
IPAD_WORDS = {
    "en": {5: ("Teach it good manners", "Discipline grows a little every day"),
           7: ("Magic charms", "Powers that help every pet, for good")},
    "ja": {5: ("おぎょうぎを おしえよう", "しつけは まいにち すこしずつ"),
           7: ("まほうのおまもり", "すべてのペットに ずっときくパワー")},
    "zh": {5: ("教它好礼貌", "每天一点点，越来越乖"),
           7: ("魔法护身符", "永久帮助每一只宠物的能力")},
}

WORDS = {
    "en": {5: ("Every pet has\na story", "A journal of everything you did together")},
    "ja": {5: ("ペットごとの\nものがたり", "いっしょにすごした日々を、にっきに")},
    "zh": {5: ("每只宠物\n都有故事", "记录你们一起度过的每一天")},
}

WORDS = {
    "en": [
        ("Raise a tiny\npixel pet", "It lives on your phone, in real time"),
        ("Hatch 8 animals", "…and one is a secret. Can you find it?"),
        ("Raise it with\nfriends", "Share one pet with up to 5 friends"),
        ("8 mini games", "Starring your pet. Win coins!"),
        ("Spoil it\nrotten", "Treats, toys, hats and powers"),
        ("On your\nHome Screen", "Feed it and play right from the widget"),
        ("Up to 4 pets", "Hatch more eggs or join a friend's pet"),
        ("Become a\nWise Elder", "The rarest honour. Can you do it?"),
    ],
    "ja": [
        ("ちいさな\nドットペット", "スマホのなかで、リアルタイムにくらすよ"),
        ("8しゅるいの\nどうぶつ", "ひみつのどうぶつも、いるかも…？"),
        ("ともだちと\nいっしょに", "1ぴきを5人までのともだちとそだてよう"),
        ("8つの\nミニゲーム", "ペットがしゅやく。コインをゲット！"),
        ("たっぷり\nかわいがろう", "おやつ、おもちゃ、ぼうし、パワー"),
        ("ホーム画面にも", "ウィジェットからごはんやあそび"),
        ("ペットは\n4ひきまで", "たまごをふやしたり、ともだちのペットに参加"),
        ("ちょうろうを\nめざせ", "いちばんレアなしょうごう。できるかな？"),
    ],
    "zh": [
        ("养一只\n像素小宠物", "它在你的手机里实时生活"),
        ("孵化8种动物", "还有一只神秘动物等你发现"),
        ("和朋友\n一起养", "最多可与5位朋友共养一只宠物"),
        ("8款小游戏", "宠物当主角，赢取金币！"),
        ("尽情宠爱它", "零食、玩具、帽子和超能力"),
        ("放上主屏幕", "在小组件里直接喂食和玩耍"),
        ("最多养4只", "孵化更多蛋，或加入朋友的宠物"),
        ("成为\n智慧长老", "最稀有的荣誉，你能做到吗？"),
    ],
}

FONTS = {
    "en": ("'Pixelify Sans', sans-serif", "'Nunito', sans-serif",
           "family=Pixelify+Sans:wght@700&family=Nunito:wght@800;900&family=Inter:wght@500..700"),
    "ja": ("'DotGothic16', sans-serif", "'M PLUS Rounded 1c', sans-serif",
           "family=DotGothic16&family=M+PLUS+Rounded+1c:wght@800&family=Pixelify+Sans:wght@700&family=Inter:wght@500..700"),
    "zh": ("'ZCOOL QingKe HuangYou', 'Noto Sans SC', sans-serif", "'Noto Sans SC', sans-serif",
           "family=ZCOOL+QingKe+HuangYou&family=Noto+Sans+SC:wght@700;900&family=Pixelify+Sans:wght@700&family=Inter:wght@500..700"),
}

ANIMALS = ["cat", "rabbit", "dog", "bear", "chick", "fox", "penguin"]
NAMES = {
    "en": ["Cat", "Rabbit", "Dog", "Bear", "Chick", "Fox", "Penguin", "???"],
    "ja": ["ねこ", "うさぎ", "いぬ", "くま", "ひよこ", "きつね", "ペンギン", "？？？"],
    "zh": ["小猫", "兔子", "小狗", "小熊", "小鸡", "狐狸", "企鹅", "？？？"],
}

# The status bar drawn over each screen, in iOS's own proportions (points; the screenshots are @3x):
# cellular bars, the Wi-Fi fan, and a full battery with its cap.
SIGNAL = """<svg viewBox="0 0 18 12" width="54" height="36"><g fill="currentColor">
<rect x="0" y="7.5" width="3.2" height="4.5" rx="0.9"/><rect x="4.8" y="5.2" width="3.2" height="6.8" rx="0.9"/>
<rect x="9.6" y="2.7" width="3.2" height="9.3" rx="0.9"/><rect x="14.4" y="0" width="3.2" height="12" rx="0.9"/></g></svg>"""

def _arc(r, w):
    import math
    a0, a1 = math.radians(-135), math.radians(-45)
    cx, cy = 8.5, 11.6
    x0, y0 = cx + r * math.cos(a0), cy + r * math.sin(a0)
    x1, y1 = cx + r * math.cos(a1), cy + r * math.sin(a1)
    return f'<path d="M{x0:.2f} {y0:.2f} A{r} {r} 0 0 1 {x1:.2f} {y1:.2f}" fill="none" stroke="currentColor" stroke-width="{w}" stroke-linecap="round"/>'

WIFI = ('<svg viewBox="0 0 17 12.4" width="51" height="37">'
        '<path d="M8.5 11.6 L5.6 8.7 A4.1 4.1 0 0 1 11.4 8.7 Z" fill="currentColor" stroke="currentColor" stroke-width="1.2" stroke-linejoin="round"/>'
        + _arc(6.9, 2.1) + _arc(10.3, 2.1) + '</svg>')

BATTERY = """<svg viewBox="0 0 27.5 13" width="82" height="39">
<rect x="0.6" y="0.6" width="24.2" height="11.8" rx="3.8" fill="none" stroke="currentColor" stroke-opacity=".35" stroke-width="1.1"/>
<rect x="2.3" y="2.3" width="20.8" height="8.4" rx="2.3" fill="currentColor"/>
<path d="M25.9 4.4 v4.2 a2.1 2.1 0 0 0 0 -4.2z" fill="currentColor" fill-opacity=".4"/></svg>"""


def phone(shot, width, light_status=False):
    """A phone `width` px wide: frame, the screen, a clean status bar and the Dynamic Island."""
    border = round(width * 0.028)
    screen = width - 2 * border
    k = screen / 1206                     # screenshot pixels to page pixels
    color = "#FFFFFF" if light_status else "#000000"
    return f'''<div class="phone" style="width:{width}px;border-width:{border}px;border-radius:{round(width * .15)}px">
  <div class="screen" style="border-radius:{round(width * .122)}px"><img src="file://{os.path.join(SHOTS, shot + ".png")}">
    <div class="status" style="color:{color};transform:scale({k:.4f})">
      <span class="time">9:41</span>
      <span class="icons">{SIGNAL}{WIFI}{BATTERY}</span></div>
    <div class="island" style="width:{round(318 * k)}px;height:{round(104 * k)}px;top:{round(33 * k)}px"></div>
  </div></div>'''


def tablet(shot, width):
    """An iPad `width` px wide (landscape): thin navy frame, the screen, and a clean status bar."""
    border = round(width * 0.022)
    k = (width - 2 * border) / 2732
    return f'''<div class="phone tab" style="width:{width}px;border-width:{border}px;border-radius:{round(width * .045)}px">
  <div class="screen" style="border-radius:{round(width * .026)}px"><img src="file://{os.path.join(IPAD_SHOTS, shot + ".png")}">
    <div class="status ipad" style="transform:scale({k:.4f})">
      <span class="time">9:41&nbsp;&nbsp;Mon 14 Dec</span>
      <span class="icons">{WIFI}{BATTERY}</span></div></div></div>'''


def page_html(i, lang, size, sprites, out_w=None):
    ipad = size == "ipad"
    W, H = IPAD if ipad else SIZES[size]
    p = (IPAD_PAGES if ipad else PAGES)[i]
    head, sub = IPAD_WORDS[lang].get(i, WORDS[lang][i]) if ipad else WORDS[lang][i]
    hfont, bfont, gf = FONTS[lang]
    D = 2752 if ipad else 1320   # design width: iPhone pages are drawn at 1320 wide, iPad at full size
    s = (out_w or W) / D
    oh = round(H * (out_w or W) / W)
    dark = p.get("dark", False)
    fg = "#FFFFFF" if dark else INK
    sp = lambda n: "file://" + os.path.abspath(os.path.join(sprites, n + ".png"))
    head_html = head.replace("\n", " " if ipad else "<br>")
    hsize = 150 if lang == "en" else 140
    if lang == "en" and max(len(x) for x in head.split("\n")) > 13:
        hsize = 128
    if lang != "en" and max(len(x) for x in head.split("\n")) > 7:
        hsize = 120

    deco = "".join(
        f'<img class="px" src="{sp("i_sparkle")}" style="left:{x}px;top:{y}px;width:{w}px">'
        for x, y, w in ([(150, 120, 80), (2500, 160, 60), (2380, 430, 90), (110, 470, 54), (1900, 70, 40)] if ipad else
                        [(90, 120, 56), (1180, 210, 42), (1140, 640, 70), (70, 560, 40), (620, 70, 34)])
    )
    if dark:
        deco += "".join(
            f'<img class="px" src="{sp("i_star")}" style="left:{x}px;top:{y}px;width:{w}px;opacity:.9">'
            for x, y, w in [(160, 330, 60), (1110, 420, 48), (1010, 120, 40)]
        )

    pets = "".join(
        f'<img class="px buddy" src="{sp(name)}" style="{"left:70px" if k == 0 else "right:70px"}">'
        for k, name in enumerate(p.get("pets", [])[:2])
    )
    logo = ""
    if p["kind"] == "hero":
        logo = f'''<div class="logo"><img class="px" src="{sp("i_heart")}" style="width:70px">
          <span>Kibi</span><img class="px" src="{sp("i_heart")}" style="width:70px"></div>'''

    if p["kind"] == "animals":
        cards = ""
        for j, a in enumerate(ANIMALS + ["secret"]):
            src = sp(f"{a}_adult") if a != "secret" else sp("secret")
            cards += f'''<div class="card{' secret' if a == 'secret' else ''}">
              <div class="sky"><img class="px pet" src="{src}"></div>
              <div class="nm">{NAMES[lang][j]}</div></div>'''
        body = f'<div class="grid">{cards}</div>'
        deco += f'''<div class="foot"><img class="px" src="{sp("i_egg")}"><img class="px" src="{sp("i_egg_crack")}"><img class="px" src="{sp("i_egg")}"></div>'''
    elif ipad and p["kind"] == "fan":
        a, b = p["shots"]
        body = f'''<div class="fan">
          <div class="side right">{tablet(a, 1500)}</div>
          <div class="mid">{tablet(b, 1640)}</div></div>'''
    elif ipad:
        body = f'<div class="phonewrap">{pets}{tablet(p["shots"][0], 1900)}</div>'
    elif p["kind"] == "fan":
        a, b, c = p["shots"]
        body = f'''<div class="fan">
          <div class="side left">{phone(a, 700)}</div>
          <div class="side right">{phone(c, 700)}</div>
          <div class="mid">{phone(b, 880)}</div></div>'''
    elif p["kind"] == "widget":
        body = f'<div class="phonewrap">{pets}{phone("widget", 1000, light_status=True)}</div>'
    else:
        body = f'<div class="phonewrap">{pets}{phone(p["shots"][0], 1000)}</div>'

    return f'''<!doctype html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?{gf}&display=block" rel="stylesheet">
<style>
  * {{ box-sizing: border-box; margin: 0; }}
  html, body {{ width: {out_w or W}px; height: {oh}px; overflow: hidden; }}
  body {{ background: {p["bg"]}; position: relative; color: {fg}; }}
  .stage {{ position: absolute; left: 0; top: 0; width: {D}px; height: {oh / s}px; transform: scale({s}); transform-origin: 0 0; }}
  .dots {{ position: absolute; inset: 0; background-image: radial-gradient({p["bg2"]} 5px, transparent 5.5px); background-size: 44px 44px; background-position: 22px 22px; }}
  .px {{ image-rendering: pixelated; position: absolute; }}
  .col {{ position: absolute; left: 0; right: 0; top: 0; padding-top: {"80" if p["kind"] == "hero" else "190"}px; display: flex; flex-direction: column; align-items: center; }}
  h1 {{ text-align: center; font-family: {hfont}; font-weight: 700; padding: 0 60px;
        font-size: {hsize}px; line-height: 1.08; letter-spacing: {"0.01em" if lang == "en" else "0.04em"};
        text-shadow: 0 10px 0 {"#000" if dark else "rgba(30,42,71,.18)"}; }}
  .sub {{ text-align: center; font-family: {bfont}; font-weight: 800; font-size: {58 if lang == "en" else 50}px; line-height: 1.3; opacity: .85; margin-top: 34px; padding: 0 110px; }}
  .phonewrap {{ position: relative; margin-top: 250px; }}
  .phone {{ position: relative; z-index: 1; border-style: solid; border-color: {INK}; background: {INK}; box-shadow: 0 34px 0 rgba(30,42,71,.22); }}
  .screen {{ position: relative; overflow: hidden; }}
  .screen > img {{ display: block; width: 100%; }}
  .status {{ position: absolute; left: 0; top: 0; width: 1206px; height: 190px; transform-origin: 0 0; z-index: 2;
             font-family: 'Inter', sans-serif; }}
  .status .time {{ position: absolute; left: 216px; top: 98px; transform: translate(-50%, -50%); font-size: 53px; font-weight: 650;
                   letter-spacing: -0.5px; font-feature-settings: "tnum" 0, "cv11"; }}
  .status .icons {{ position: absolute; right: 105px; top: 98px; transform: translateY(-50%); display: flex; align-items: center; gap: 17px; }}
  .status svg {{ display: block; }}
  .island {{ position: absolute; left: 50%; transform: translateX(-50%); background: {INK}; border-radius: 999px; z-index: 3; }}
  .buddy {{ position: absolute; top: -214px; width: 250px; filter: drop-shadow(0 12px 0 rgba(30,42,71,.22)); z-index: 3; }}
  .logo {{ display: flex; justify-content: center; align-items: center; gap: 26px; margin-bottom: 50px; }}
  .logo .px {{ position: static; }}
  .logo span {{ font-family: 'Pixelify Sans', sans-serif; font-weight: 700; font-size: 110px; color: {INK};
                background: #FFBE45; border: 9px solid {INK}; border-radius: 34px; padding: 0 44px; box-shadow: 0 12px 0 {INK}; line-height: 1.25; }}
  .grid {{ width: 1140px; margin-top: 80px; display: grid; grid-template-columns: repeat(2, 1fr); gap: 44px; }}
  .card {{ background: #fff; border: 9px solid {INK}; border-radius: 48px; box-shadow: 0 14px 0 {INK}; padding: 22px; }}
  .card .sky {{ height: 250px; border-radius: 28px; border: 6px solid {INK}; background: #DDE7C7;
               background-image: radial-gradient(#C9DBAA 4px, transparent 4.5px); background-size: 30px 30px; position: relative; overflow: hidden; }}
  .card .sky::after {{ content: ""; position: absolute; left: 0; right: 0; bottom: 0; height: 34px; background: #5CCAB6; border-top: 6px solid {INK}; }}
  .card .pet {{ position: absolute; left: 50%; bottom: 26px; width: 200px; transform: translateX(-50%); z-index: 2; }}
  .card .nm {{ font-family: {bfont}; font-weight: 900; font-size: 58px; text-align: center; margin-top: 12px; color: {INK}; }}
  .card.secret {{ background: #FFBE45; }}
  .card.secret .sky {{ background: #22304F; background-image: radial-gradient(#2C3B5F 4px, transparent 4.5px); background-size: 30px 30px; }}
  .foot {{ position: absolute; left: 0; right: 0; bottom: 0; height: 150px; background: #5CCAB6; border-top: 10px solid {INK}; display: flex; justify-content: center; gap: 60px; }}
  .foot .px {{ position: relative; width: 120px; top: -126px; height: auto; align-self: flex-start; }}
  .fan {{ position: relative; width: 1320px; height: 2000px; margin-top: 150px; }}
  .fan .mid {{ position: absolute; left: 220px; top: 60px; z-index: 2; }}
  .fan .side {{ position: absolute; top: 260px; z-index: 1; }}
  .fan .side .phone {{ box-shadow: 0 26px 0 rgba(30,42,71,.18); }}
  .fan .left {{ left: -150px; transform: rotate(-9deg); }}
  .fan .right {{ right: -150px; transform: rotate(9deg); }}
  {IPAD_CSS if ipad else ""}
  {".tab { border-color: #5B6C99 !important; background: #5B6C99 !important; box-shadow: 0 30px 0 rgba(0,0,0,.35) !important; }" if ipad and dark else ""}
</style></head><body><div class="stage">
  <div class="dots"></div>
  {deco}
  <div class="col{" hero" if p["kind"] == "hero" else ""}">{logo}<h1>{head_html}</h1><div class="sub">{sub}</div>{body}</div>
</div></body></html>'''


IPAD_CSS = """
  .col { padding-top: 120px; }
  .col.hero { padding-top: 70px; }
  .logo { margin-bottom: 30px; }
  h1 { font-size: 150px !important; white-space: nowrap; }
  .sub { font-size: 64px !important; margin-top: 24px; }
  .phonewrap { margin-top: 110px; }
  .hero .phonewrap { margin-top: 90px; }
  .tab { box-shadow: 0 30px 0 rgba(30,42,71,.22); }
  .buddy { top: -226px; width: 260px; }
  .phonewrap .buddy[style*="left"] { left: -90px !important; }
  .phonewrap .buddy[style*="right"] { right: -90px !important; }
  .status.ipad { width: 2732px; height: 62px; }
  .status.ipad .time { left: 36px; top: 31px; transform: translateY(-50%); font-size: 33px; font-weight: 600; letter-spacing: 0; }
  .status.ipad .icons { right: 40px; top: 31px; gap: 12px; }
  .status.ipad svg { height: 30px; width: auto; }
  .grid { width: 2300px; grid-template-columns: repeat(4, 1fr); gap: 50px 60px; margin-top: 130px; }
  .card .sky { height: 300px; }
  .card .pet { width: 230px; }
  .card .nm { font-size: 66px; }
  .foot { height: 210px; }
  .foot .px { width: 150px; top: -134px; }
  .fan { width: 2752px; margin-top: 120px; height: 1500px; }
  .fan .right { left: 1080px; right: auto; top: 130px; transform: rotate(6deg); }
  .fan .mid { left: 150px; top: 10px; }
  .fan .side .phone { box-shadow: 0 26px 0 rgba(30,42,71,.18); }
"""


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    flags = [a for a in sys.argv[1:] if a.startswith("--")]
    out = args[0]
    langs = args[1].split(",") if len(args) > 1 else list(WORDS)
    if "--ipad" in flags:
        return main_ipad(out, langs, preview="--preview" in flags)
    sprites = os.path.join(out, "_sprites")
    subprocess.run([sys.executable, os.path.join(HERE, "sprites.py"), sprites], check=True)
    jobs = []
    for lang in langs:
        for size, (W, H) in SIZES.items():
            d = os.path.join(out, lang, size)
            os.makedirs(d, exist_ok=True)
            for i in range(len(PAGES)):
                html = os.path.join(out, "_html", f"{lang}_{size}_{i + 1:02d}.html")
                os.makedirs(os.path.dirname(html), exist_ok=True)
                with open(html, "w") as f:
                    f.write(page_html(i, lang, size, sprites))
                jobs.append({"html": "file://" + os.path.abspath(html), "png": os.path.join(d, f"{i + 1:02d}.png"), "w": W, "h": H})
    with open(os.path.join(out, "_jobs.json"), "w") as f:
        json.dump(jobs, f)
    subprocess.run(["node", os.path.join(HERE, "shoot.js"), os.path.join(out, "_jobs.json")], check=True)


def main_ipad(out, langs, preview):
    """OUT_DIR/<lang>/ipad/01.png … 08.png at 2752 x 2064 (or a third of that with --preview)."""
    sprites = os.path.join(out, "_sprites")
    subprocess.run([sys.executable, os.path.join(HERE, "sprites.py"), sprites], check=True)
    W, H = IPAD
    ow = W // 3 if preview else W   # preview: a third of full size
    oh = round(H * ow / W)
    jobs = []
    for lang in langs:
        d = os.path.join(out, lang, "ipad")
        os.makedirs(d, exist_ok=True)
        for i in range(len(IPAD_PAGES)):
            html = os.path.join(out, "_html", f"{lang}_ipad_{i + 1:02d}.html")
            os.makedirs(os.path.dirname(html), exist_ok=True)
            with open(html, "w") as f:
                f.write(page_html(i, lang, "ipad", sprites, out_w=ow))
            jobs.append({"html": "file://" + os.path.abspath(html), "png": os.path.join(d, f"{i + 1:02d}.png"), "w": ow, "h": oh})
    with open(os.path.join(out, "_jobs.json"), "w") as f:
        json.dump(jobs, f)
    subprocess.run(["node", os.path.join(HERE, "shoot.js"), os.path.join(out, "_jobs.json")], check=True)


if __name__ == "__main__":
    main()
