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
           "family=Pixelify+Sans:wght@700&family=Nunito:wght@800;900&family=Inter:wght@600"),
    "ja": ("'DotGothic16', sans-serif", "'M PLUS Rounded 1c', sans-serif",
           "family=DotGothic16&family=M+PLUS+Rounded+1c:wght@800&family=Pixelify+Sans:wght@700&family=Inter:wght@600"),
    "zh": ("'ZCOOL QingKe HuangYou', 'Noto Sans SC', sans-serif", "'Noto Sans SC', sans-serif",
           "family=ZCOOL+QingKe+HuangYou&family=Noto+Sans+SC:wght@700;900&family=Pixelify+Sans:wght@700&family=Inter:wght@600"),
}

ANIMALS = ["cat", "rabbit", "dog", "bear", "chick", "fox", "penguin"]
NAMES = {
    "en": ["Cat", "Rabbit", "Dog", "Bear", "Chick", "Fox", "Penguin", "???"],
    "ja": ["ねこ", "うさぎ", "いぬ", "くま", "ひよこ", "きつね", "ペンギン", "？？？"],
    "zh": ["小猫", "兔子", "小狗", "小熊", "小鸡", "狐狸", "企鹅", "？？？"],
}

# The status bar drawn over each screen (signal, Wi-Fi, a full battery).
STATUS_ICONS = """<svg viewBox="0 0 98 18" width="98" height="18"><g fill="currentColor">
<rect x="0" y="12" width="4" height="6" rx="1"/><rect x="6" y="9" width="4" height="9" rx="1"/>
<rect x="12" y="5" width="4" height="13" rx="1"/><rect x="18" y="1" width="4" height="17" rx="1"/>
<path d="M38 4.6c3.6 0 6.8 1.4 9.2 3.6l1.8-1.9C46.1 3.6 42.2 2 38 2s-8.1 1.6-11 4.3l1.8 1.9c2.4-2.2 5.6-3.6 9.2-3.6zm0 5c2.2 0 4.2.8 5.7 2.2l1.8-1.9C43.5 8 40.9 7 38 7s-5.5 1-7.5 2.9l1.8 1.9c1.5-1.4 3.5-2.2 5.7-2.2zm0 5c-.9 0-1.7.3-2.3.9L38 18l2.3-2.5c-.6-.6-1.4-.9-2.3-.9z"/>
<rect x="58" y="2" width="34" height="15" rx="4.5" fill="none" stroke="currentColor" stroke-width="1.6" opacity=".45"/>
<rect x="60.5" y="4.5" width="29" height="10" rx="2.6"/><rect x="93.5" y="7" width="2.6" height="5" rx="1.3" opacity=".45"/>
</g></svg>"""


def phone(shot, width, dark_status=False, inner=None):
    """A phone `width` px wide: frame, the screen, a clean status bar and the Dynamic Island."""
    border = round(width * 0.028)
    screen = width - 2 * border
    k = screen / 1206                     # screenshot pixels to page pixels
    color = "#FFFFFF" if dark_status else INK
    content = inner if inner is not None else f'<img src="file://{os.path.join(SHOTS, shot + ".png")}">'
    return f'''<div class="phone" style="width:{width}px;border-width:{border}px;border-radius:{round(width * .15)}px">
  <div class="screen" style="border-radius:{round(width * .122)}px">{content}
    <div class="status" style="height:{round(160 * k)}px;padding:0 {round(140 * k)}px 0 {round(170 * k)}px;color:{color}">
      <span style="font-size:{round(52 * k)}px">9:41</span><span class="icons" style="zoom:{k * 2.5:.3f}">{STATUS_ICONS}</span></div>
    <div class="island" style="width:{round(372 * k)}px;height:{round(110 * k)}px;top:{round(34 * k)}px"></div>
  </div></div>'''


def page_html(i, lang, size, sprites):
    W, H = SIZES[size]
    p = PAGES[i]
    head, sub = WORDS[lang][i]
    hfont, bfont, gf = FONTS[lang]
    s = W / 1320  # everything is designed at 1320 wide
    dark = p.get("dark", False)
    fg = "#FFFFFF" if dark else INK
    sp = lambda n: "file://" + os.path.abspath(os.path.join(sprites, n + ".png"))
    head_html = head.replace("\n", "<br>")
    hsize = 150 if lang == "en" else 140
    if lang == "en" and max(len(x) for x in head.split("\n")) > 13:
        hsize = 128
    if lang != "en" and max(len(x) for x in head.split("\n")) > 7:
        hsize = 120

    deco = "".join(
        f'<img class="px" src="{sp("i_sparkle")}" style="left:{x}px;top:{y}px;width:{w}px">'
        for x, y, w in [(90, 120, 56), (1180, 210, 42), (1140, 640, 70), (70, 560, 40), (620, 70, 34)]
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
    elif p["kind"] == "fan":
        a, b, c = p["shots"]
        body = f'''<div class="fan">
          <div class="side left">{phone(a, 700)}</div>
          <div class="side right">{phone(c, 700)}</div>
          <div class="mid">{phone(b, 880)}</div></div>'''
    elif p["kind"] == "widget":
        home = f'''<div class="wall">
          <img class="wcard" src="file://{os.path.join(SHOTS, "widget_card.png")}">
          <img class="px wpet" src="{sp("cat_hat")}"><img class="px wpet2" src="{sp("penguin_baby")}">
          <div class="dock"></div></div>'''
        body = f'<div class="phonewrap">{pets}{phone(None, 1000, dark_status=True, inner=home)}</div>'
    else:
        body = f'<div class="phonewrap">{pets}{phone(p["shots"][0], 1000)}</div>'

    return f'''<!doctype html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?{gf}&display=block" rel="stylesheet">
<style>
  * {{ box-sizing: border-box; margin: 0; }}
  html, body {{ width: {W}px; height: {H}px; overflow: hidden; }}
  body {{ background: {p["bg"]}; position: relative; color: {fg}; }}
  .stage {{ position: absolute; left: 0; top: 0; width: 1320px; height: {H / s}px; transform: scale({s}); transform-origin: 0 0; }}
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
  .status {{ position: absolute; left: 0; right: 0; top: 0; display: flex; align-items: center; justify-content: space-between;
             font-family: 'Inter', sans-serif; font-weight: 600; letter-spacing: -.01em; z-index: 2; }}
  .status svg {{ display: block; }}
  .island {{ position: absolute; left: 50%; transform: translateX(-50%); background: #000; border-radius: 999px; z-index: 3; }}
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
  .wall {{ position: relative; width: 100%; aspect-ratio: 1206 / 2622; background: linear-gradient(170deg, #3B4C7A 0%, #6E5FB8 55%, #F2A9C4 100%); overflow: hidden; }}
  .wall::before {{ content: ""; position: absolute; inset: 0; background-image: radial-gradient(rgba(255,255,255,.18) 4px, transparent 4.5px); background-size: 46px 46px; }}
  .wcard {{ position: absolute; left: 4%; width: 92%; top: 9%; border-radius: 52px; box-shadow: 0 18px 40px rgba(0,0,0,.25); }}
  .wpet {{ width: 300px; left: 50%; transform: translateX(-50%); top: 52%; filter: drop-shadow(0 14px 0 rgba(0,0,0,.2)); }}
  .wpet2 {{ width: 150px; left: 18%; top: 63%; }}
  .dock {{ position: absolute; left: 4%; right: 4%; bottom: 2.2%; height: 9%; border-radius: 70px; background: rgba(255,255,255,.22); }}
</style></head><body><div class="stage">
  <div class="dots"></div>
  {deco}
  <div class="col">{logo}<h1>{head_html}</h1><div class="sub">{sub}</div>{body}</div>
</div></body></html>'''


def main():
    out = sys.argv[1]
    langs = sys.argv[2].split(",") if len(sys.argv) > 2 else list(WORDS)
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


if __name__ == "__main__":
    main()
