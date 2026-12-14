#!/usr/bin/env python3
"""App Store screenshots for Kibi: 8 pages per language, for the 6.9" and 6.5" iPhone sizes.

  python3 tools/appstore/make.py RAW_DIR OUT_DIR
RAW_DIR holds full-size app screenshots from the "Tama – screenshots" workflow (scene.png and
scene@ja.png). Writes OUT_DIR/<lang>/<size>/01.png … 08.png. Needs Playwright (node) for rendering.
"""
import json, os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SIZES = {"6.9": (1320, 2868), "6.5": (1284, 2778)}

# Each page: the app screen it shows (None: art only), its colours, and the words.
PAGES = [
    {"shot": "adult", "bg": "#DDE7C7", "bg2": "#C9DBAA", "pets": ["cat_hat", "rabbit_adult"], "kind": "hero"},
    {"shot": None, "bg": "#FFE3B8", "bg2": "#F7D3A6", "kind": "animals"},
    {"shot": "together", "bg": "#D6E6FA", "bg2": "#BFD5F3", "pets": ["dog_adult", "bear_adult"], "kind": "phone"},
    {"shot": "play", "bg": "#E9DDFB", "bg2": "#D9C8F7", "pets": ["fox_adult"], "kind": "phone"},
    {"shot": "hats", "bg": "#FFD6CC", "bg2": "#FFC2B3", "pets": ["chick_hat", "penguin_hat"], "kind": "phone"},
    {"shot": "widget", "bg": "#CDEFE8", "bg2": "#B5E5DA", "pets": ["rabbit_hat"], "kind": "phone"},
    {"shot": "album", "bg": "#FFF0B8", "bg2": "#FFE58A", "pets": ["bear_hat"], "kind": "phone"},
    {"shot": "sage", "bg": "#22304F", "bg2": "#2C3B5F", "pets": [], "kind": "phone", "dark": True},
]

WORDS = {
    "en": [
        ("Raise a tiny\npixel pet", "It lives on your phone, in real time"),
        ("Hatch 8 animals", "…and one is a secret. Can you find it?"),
        ("Raise it with\nfriends", "Share one pet with up to 5 friends"),
        ("8 mini games", "Starring your pet. Win coins!"),
        ("Make each pet\nyour own", "Hats, toys and treats to dress it up"),
        ("On your\nHome Screen", "Feed it and play right from the widget"),
        ("Every pet has\na story", "A journal of your days together"),
        ("Become a\nWise Elder", "The rarest honour. Can you do it?"),
    ],
    "ja": [
        ("ちいさな\nドットペット", "スマホのなかで、リアルタイムにくらすよ"),
        ("8しゅるいの\nどうぶつ", "ひみつのどうぶつも、いるかも…？"),
        ("ともだちと\nいっしょに", "1ぴきを5人までのともだちとそだてよう"),
        ("8つの\nミニゲーム", "ペットがしゅやく。コインをゲット！"),
        ("じぶんだけの\nペットに", "ぼうし、おもちゃ、おやつがいっぱい"),
        ("ホーム画面にも", "ウィジェットからごはんやあそび"),
        ("ペットごとの\nものがたり", "まいにちを、にっきにのこそう"),
        ("ちょうろうを\nめざせ", "いちばんレアなしょうごう。できるかな？"),
    ],
    "zh": [
        ("养一只\n像素小宠物", "它在你的手机里实时生活"),
        ("孵化8种动物", "还有一只神秘动物等你发现"),
        ("和朋友\n一起养", "最多可与5位朋友共养一只宠物"),
        ("8款小游戏", "宠物当主角，赢取金币！"),
        ("打造专属宠物", "帽子、玩具和零食，尽情装扮"),
        ("放上主屏幕", "在小组件里直接喂食和玩耍"),
        ("每只宠物\n都有故事", "记录你们在一起的每一天"),
        ("成为\n智慧长老", "最稀有的荣誉，你能做到吗？"),
    ],
}

FONTS = {
    "en": ("'Pixelify Sans', sans-serif", "'Nunito', sans-serif",
           "family=Pixelify+Sans:wght@700&family=Nunito:wght@800;900"),
    "ja": ("'DotGothic16', sans-serif", "'M PLUS Rounded 1c', sans-serif",
           "family=DotGothic16&family=M+PLUS+Rounded+1c:wght@800"),
    "zh": ("'ZCOOL QingKe HuangYou', 'Noto Sans SC', sans-serif", "'Noto Sans SC', sans-serif",
           "family=ZCOOL+QingKe+HuangYou&family=Noto+Sans+SC:wght@700;900"),
}

ANIMALS = ["cat", "rabbit", "dog", "bear", "chick", "fox", "penguin"]
NAMES = {
    "en": ["Cat", "Rabbit", "Dog", "Bear", "Chick", "Fox", "Penguin", "???"],
    "ja": ["ねこ", "うさぎ", "いぬ", "くま", "ひよこ", "きつね", "ペンギン", "？？？"],
    "zh": ["小猫", "兔子", "小狗", "小熊", "小鸡", "狐狸", "企鹅", "？？？"],
}


def page_html(i, lang, size, raw, sprites):
    W, H = SIZES[size]
    p = PAGES[i]
    head, sub = WORDS[lang][i]
    hfont, bfont, gf = FONTS[lang]
    s = W / 1320  # everything is designed at 1320 wide
    ink = "#1E2A47"
    fg = "#FFFFFF" if p.get("dark") else ink
    shot = None
    if p["shot"]:
        name = f"{p['shot']}@ja.png" if lang == "ja" else f"{p['shot']}.png"
        path = os.path.join(raw, name)
        if not os.path.exists(path):
            path = os.path.join(raw, f"{p['shot']}.png")
        shot = "file://" + os.path.abspath(path)
    sp = lambda n: "file://" + os.path.abspath(os.path.join(sprites, n + ".png"))
    head_html = head.replace("\n", "<br>")
    hsize = 150 if lang == "en" else 140
    if lang != "en" and max(len(x) for x in head.split("\n")) > 7:
        hsize = 120

    # Sparkles scattered over the background.
    sparkles = "".join(
        f'<img class="px" src="{sp("i_sparkle")}" style="left:{x}px;top:{y}px;width:{w}px">'
        for x, y, w in [(90, 120, 56), (1180, 210, 42), (1140, 640, 70), (70, 560, 40), (620, 70, 34)]
    )
    if p.get("dark"):
        sparkles += "".join(
            f'<img class="px" src="{sp("i_star")}" style="left:{x}px;top:{y}px;width:{w}px;opacity:.9">'
            for x, y, w in [(160, 330, 60), (1110, 420, 48), (1010, 120, 40)]
        )

    body = ""
    logo = ""
    if p["kind"] == "animals":
        cards = ""
        for j, a in enumerate(ANIMALS + ["secret"]):
            src = sp(f"{a}_adult") if a != "secret" else sp("secret")
            secret = a == "secret"
            cards += f'''<div class="card{' secret' if secret else ''}">
              <div class="sky"><img class="px pet" src="{src}"></div>
              <div class="nm">{NAMES[lang][j]}</div></div>'''
        eggs = "".join(f'<img class="px" src="{sp("i_egg")}" style="width:110px;margin:0 14px">' for _ in range(3))
        body = f'''<div class="grid">{cards}</div>'''
        logo = ""
        sparkles += f'''<div class="foot"><img class="px" src="{sp("i_egg")}"><img class="px" src="{sp("i_egg_crack")}"><img class="px" src="{sp("i_egg")}"></div>'''
    else:
        pets = ""
        for k, name in enumerate(p.get("pets", [])[:2]):
            side = "left:70px" if k == 0 else "right:70px"
            pets += f'<img class="px buddy" src="{sp(name)}" style="{side}">'
        logo = ""
        if p["kind"] == "hero":
            logo = f'''<div class="logo"><img class="px" src="{sp("i_heart")}" style="width:70px">
              <span>Kibi</span><img class="px" src="{sp("i_heart")}" style="width:70px"></div>'''

        body = f'''<div class="phonewrap">{pets}<div class="phone"><img src="{shot}"></div></div>'''

    if p["kind"] == "animals":
        logo = ""
    return f'''<!doctype html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?{gf}&display=block" rel="stylesheet">
<style>
  * {{ box-sizing: border-box; margin: 0; }}
  html, body {{ width: {W}px; height: {H}px; overflow: hidden; }}
  body {{ background: {p["bg"]}; position: relative; color: {fg}; }}
  .stage {{ position: absolute; left: 0; top: 0; width: 1320px; height: {H / s}px; transform: scale({s}); transform-origin: 0 0; }}
  .dots {{ position: absolute; inset: 0; background-image: radial-gradient({p["bg2"]} 5px, transparent 5.5px); background-size: 44px 44px; background-position: 22px 22px; }}
  .px {{ image-rendering: pixelated; position: absolute; }}
  .ground {{ position: absolute; left: 0; right: 0; bottom: 0; height: 140px; background: {"#2C3B5F" if p.get("dark") else "#5CCAB6"}; border-top: 10px solid {ink}; }}
  .col {{ position: absolute; left: 0; right: 0; top: 0; padding-top: {"80" if p["kind"] == "hero" else "190"}px; display: flex; flex-direction: column; align-items: center; }}
  h1 {{ text-align: center; font-family: {hfont}; font-weight: 700; padding: 0 60px;
        font-size: {hsize}px; line-height: 1.08; letter-spacing: {"0.01em" if lang == "en" else "0.04em"};
        text-shadow: 0 10px 0 {"#000" if p.get("dark") else "rgba(30,42,71,.18)"}; }}
  .sub {{ text-align: center; font-family: {bfont}; font-weight: 800; font-size: {58 if lang == "en" else 50}px; line-height: 1.3; opacity: .85; margin-top: 34px; padding: 0 110px; }}
  .phonewrap {{ position: relative; width: 1000px; margin-top: 250px; }}
  .phone {{ position: relative; z-index: 1; border: 28px solid {ink}; border-radius: 150px; background: {ink}; box-shadow: 0 34px 0 rgba(30,42,71,.22); overflow: hidden; }}
  .phone img {{ display: block; width: 100%; border-radius: 122px; }}
  .buddy {{ position: absolute; top: -214px; width: 250px; filter: drop-shadow(0 12px 0 rgba(30,42,71,.22)); z-index: 3; }}
  .logo {{ display: flex; justify-content: center; align-items: center; gap: 26px; margin-bottom: 50px; }}
  .logo .px {{ position: static; }}
  .logo span {{ font-family: 'Pixelify Sans', 'DotGothic16', sans-serif; font-weight: 700; font-size: 110px; color: {ink};
                background: #FFBE45; border: 9px solid {ink}; border-radius: 34px; padding: 0 44px; box-shadow: 0 12px 0 {ink}; line-height: 1.25; }}
  .grid {{ width: 1140px; margin-top: 80px; display: grid; grid-template-columns: repeat(2, 1fr); gap: 44px; }}
  .card {{ background: #fff; border: 9px solid {ink}; border-radius: 48px; box-shadow: 0 14px 0 {ink}; padding: 22px; }}
  .card .sky {{ height: 250px; border-radius: 28px; border: 6px solid {ink}; background: #DDE7C7;
               background-image: radial-gradient(#C9DBAA 4px, transparent 4.5px); background-size: 30px 30px; position: relative; overflow: hidden; }}
  .card .sky::after {{ content: ""; position: absolute; left: 0; right: 0; bottom: 0; height: 34px; background: #5CCAB6; border-top: 6px solid {ink}; }}
  .card .pet {{ position: absolute; left: 50%; bottom: 26px; width: 200px; transform: translateX(-50%); z-index: 2; }}
  .card .nm {{ font-family: {bfont}; font-weight: 900; font-size: 58px; text-align: center; margin-top: 12px; color: {ink}; }}
  .card.secret {{ background: #FFBE45; }}
  .card.secret .sky {{ background: #22304F; background-image: radial-gradient(#2C3B5F 4px, transparent 4.5px); background-size: 30px 30px; }}
  .card.secret .pet {{ opacity: .9; filter: drop-shadow(0 0 0 #fff) drop-shadow(0 0 12px rgba(255,255,255,.5)); }}
  .foot {{ position: absolute; left: 0; right: 0; bottom: 0; height: 150px; background: #5CCAB6; border-top: 10px solid {ink}; display: flex; justify-content: center; gap: 60px; }}
  .foot .px {{ position: relative; width: 120px; top: -126px; height: auto; align-self: flex-start; }}
  .eggs {{ position: absolute; left: 0; right: 0; bottom: 220px; display: flex; justify-content: center; }}
  .eggs .px {{ position: static; }}
</style></head><body><div class="stage">
  <div class="dots"></div>
  {sparkles}
  <div class="col">{logo}<h1>{head_html}</h1><div class="sub">{sub}</div>{body}</div>
</div></body></html>'''


def main():
    raw, out = sys.argv[1], sys.argv[2]
    sprites = os.path.join(out, "_sprites")
    subprocess.run([sys.executable, os.path.join(HERE, "sprites.py"), sprites], check=True)
    jobs = []
    langs = sys.argv[3].split(",") if len(sys.argv) > 3 else list(WORDS)
    for lang in langs:
        for size, (W, H) in SIZES.items():
            d = os.path.join(out, lang, size)
            os.makedirs(d, exist_ok=True)
            for i in range(len(PAGES)):
                html = os.path.join(out, "_html", f"{lang}_{size}_{i + 1:02d}.html")
                os.makedirs(os.path.dirname(html), exist_ok=True)
                with open(html, "w") as f:
                    f.write(page_html(i, lang, size, raw, sprites))
                jobs.append({"html": "file://" + os.path.abspath(html), "png": os.path.join(d, f"{i + 1:02d}.png"), "w": W, "h": H})
    with open(os.path.join(out, "_jobs.json"), "w") as f:
        json.dump(jobs, f)
    subprocess.run(["node", os.path.join(HERE, "shoot.js"), os.path.join(out, "_jobs.json")], check=True)


if __name__ == "__main__":
    main()
