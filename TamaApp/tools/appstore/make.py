#!/usr/bin/env python3
"""App Store screenshots for Kibi: 8 pages per language (en, ja, ko, zh-Hans, es, pt-BR,
fr, de, ar), for the
6.9" (1320 x 2868), 6.5" (1284 x 2778) and 6.3" (1206 x 2622, required by App Store Connect) iPhone sizes.

  python3 tools/appstore/make.py OUT_DIR [langs]

The app screens come from tools/appstore/shots (real iPhone screenshots, 1206 x 2622, with the
status bar wiped: this draws a clean one and the Dynamic Island on top). Writes
OUT_DIR/<lang>/<size>/01.png … 08.png. Needs Playwright (node) for rendering.
"""
import json, os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SHOTS = os.path.join(HERE, "shots")
SIZES = {"6.9": (1320, 2868), "6.5": (1284, 2778), "6.3": (1206, 2622)}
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
    {"kind": "fan", "shots": ["bounce", "arcade"], "bg": "#E9DDFB", "bg2": "#D9C8F7"},
    {"kind": "shop", "bg": "#FFD6CC", "bg2": "#FFC2B3"},
    {"kind": "tablet", "shots": ["teach"], "bg": "#CDEFE8", "bg2": "#B5E5DA", "pets": ["rabbit_hat", "fox_adult"]},
    {"kind": "tablet", "shots": ["pets"], "bg": "#FFF0B8", "bg2": "#FFE58A", "pets": ["fox_hat", "unicorn_adult"]},
    {"kind": "charms", "bg": "#22304F", "bg2": "#2C3B5F", "dark": True},
]

# The iPad shop page: hats on pets and treats and toys, each with its price in coins.
SHOP_TILES = [("cat_hat", 2500), ("parfait", 110), ("penguin_hat", 850), ("kite", 450),
              ("sushi", 70), ("fox_hat", 900), ("plush", 1000), ("rabbit_hat", 250)]
# The iPad charms page: the charms, by name.
CHARM_TILES = ["p_shield", "p_belly", "p_soap", "p_sun", "p_youth", "clover"]
_L10N = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "l10n")


def item_name(key, lang):
    """An item's name in the app's own words (tools/l10n)."""
    import json
    if lang in ("en", "ja"):
        return json.load(open(os.path.join(_L10N, "source.json")))["item." + key][0 if lang == "en" else 1]
    f = {"pt-BR": "pt"}.get(lang, lang)
    for line in open(os.path.join(_L10N, f + ".tsv"), encoding="utf-8"):
        k, _, v = line.rstrip("\n").partition("\t")
        if k == "item." + key:
            return v
    return item_name(key, "en")
IPAD_WORDS = {
    "en": {5: ("Teach it good manners", "Discipline grows a little every day"),
           7: ("Magic charms", "Powers that help every pet, for good")},
    "ja": {5: ("おぎょうぎを おしえよう", "しつけは まいにち すこしずつ"),
           7: ("まほうのおまもり", "すべてのペットに ずっときくパワー")},
    "zh-Hans": {5: ("教它好礼貌", "每天一点点，越来越乖"),
           7: ("魔法护身符", "永久帮助每一只宠物的魔力")},
    "ko": {5: ("예절을 가르쳐요", "예절은 매일 조금씩 자라요"),
           7: ("마법 부적", "모든 펫을 영원히 돕는 파워")},
    "es": {5: ("Enséñale buenos modales", "La disciplina crece un poco cada día"),
           7: ("Amuletos mágicos", "Poderes que ayudan a cada mascota, para siempre")},
    "pt-BR": {5: ("Ensine boas maneiras", "A disciplina cresce um pouco a cada dia"),
           7: ("Amuletos mágicos", "Poderes que ajudam todos os bichinhos, pra sempre")},
    "fr": {5: ("Apprends-lui les bonnes manières", "La discipline grandit un peu chaque jour"),
           7: ("Porte-bonheur magiques", "Des pouvoirs qui aident chaque animal, pour de bon")},
    "de": {5: ("Bring ihm gute Manieren bei", "Die Erziehung wächst jeden Tag ein bisschen"),
           7: ("Magische Glücksbringer", "Kräfte, die jedem Tier für immer helfen")},
    "ar": {5: ("علّمه الأدب", "يزداد أدبه قليلًا كل يوم"),
           7: ("تمائم سحرية", "قوى تساعد كل حيوان، للأبد")},
    "zh-Hant": {5: ("教它好禮貌", "每天一點點，越來越乖"),
           7: ("魔法護身符", "永久幫助每一隻寵物的魔力")},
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
    "zh-Hans": [
        ("养一只\n像素小宠物", "它在你的手机里实时生活"),
        ("孵化8种动物", "还有一只神秘动物等你发现"),
        ("和朋友\n一起养", "最多可与5位朋友共养一只宠物"),
        ("8款小游戏", "宠物当主角，赢取金币！"),
        ("尽情宠爱它", "零食、玩具、帽子和魔力"),
        ("放上主屏幕", "在小组件里直接喂食和玩耍"),
        ("最多养4只", "孵化更多蛋，或加入朋友的宠物"),
        ("成为\n长寿贤者", "最稀有的荣誉，你能做到吗？"),
    ],
    "ko": [
        ("작은 픽셀 펫을\n키워요", "휴대폰 속에서 실시간으로 살아요"),
        ("8가지 동물", "비밀 동물도 하나 있어요. 찾을 수 있을까요?"),
        ("친구와\n함께 키워요", "친구 최대 5명과 펫 하나를 함께 돌봐요"),
        ("미니게임 8개", "펫이 주인공! 코인을 모아요"),
        ("듬뿍\n사랑해 주세요", "간식, 장난감, 모자, 파워"),
        ("홈 화면에서도", "위젯에서 바로 밥 주고 놀아요"),
        ("펫은\n4마리까지", "알을 더 부화하거나 친구 펫과 함께해요"),
        ("현자가\n되어 보세요", "가장 희귀한 영예. 해낼 수 있을까요?"),
    ],
    "es": [
        ("Cría una\nmascota pixel", "Vive en tu móvil, en tiempo real"),
        ("Haz nacer\n8 animales", "…y uno es secreto. ¿Lo encontrarás?"),
        ("Críala con\ntus amigos", "Comparte una mascota con hasta 5 amigos"),
        ("8 minijuegos", "Tu mascota es la estrella. ¡Gana monedas!"),
        ("Mímala\nmuchísimo", "Golosinas, juguetes, gorros y poderes"),
        ("En tu pantalla\nde inicio", "Dale de comer y juega desde el widget"),
        ("Hasta\n4 mascotas", "Incuba más huevos o únete a la de un amigo"),
        ("Conviértete en\nSabio Anciano", "El honor más raro. ¿Lo lograrás?"),
    ],
    "pt-BR": [
        ("Crie um\nbichinho pixel", "Ele vive no seu celular, em tempo real"),
        ("Choque\n8 animais", "…e um é secreto. Você consegue achar?"),
        ("Crie com\nos amigos", "Compartilhe um bichinho com até 5 amigos"),
        ("8 minijogos", "Estrelando seu bichinho. Ganhe moedas!"),
        ("Encha de\nmimos", "Guloseimas, brinquedos, chapéus e poderes"),
        ("Na sua\ntela inicial", "Dê comida e brinque direto no widget"),
        ("Até\n4 bichinhos", "Choque mais ovos ou entre no bichinho de um amigo"),
        ("Vire um\nSábio Ancião", "A honra mais rara. Você consegue?"),
    ],
    "fr": [
        ("Élève un petit\nanimal pixel", "Il vit dans ton téléphone, en temps réel"),
        ("8 animaux\nà faire éclore", "…dont un secret. Sauras-tu le trouver ?"),
        ("Élève-le avec\ntes amis", "Partage un animal avec jusqu'à 5 amis"),
        ("8 mini-jeux", "Avec ton animal en vedette. Gagne des pièces !"),
        ("Gâte-le\nà fond", "Friandises, jouets, chapeaux et pouvoirs"),
        ("Sur ton écran\nd'accueil", "Nourris-le et joue depuis le widget"),
        ("Jusqu'à\n4 animaux", "Fais éclore plus d'œufs ou rejoins l'animal d'un ami"),
        ("Deviens un\nSage Ancien", "L'honneur le plus rare. Y arriveras-tu ?"),
    ],
    "de": [
        ("Zieh ein kleines\nPixeltier groß", "Es lebt in Echtzeit auf deinem Handy"),
        ("8 Tiere\nausbrüten", "…und eins ist geheim. Findest du es?"),
        ("Gemeinsam mit\nFreunden", "Teile ein Tier mit bis zu 5 Freunden"),
        ("8 Minispiele", "Mit deinem Tier als Star. Gewinne Münzen!"),
        ("Richtig\nverwöhnen", "Leckereien, Spielzeug, Hüte und Kräfte"),
        ("Auf deinem\nHome-Bildschirm", "Füttern und spielen direkt im Widget"),
        ("Bis zu\n4 Tiere", "Brüte mehr Eier aus oder hilf beim Tier eines Freundes"),
        ("Werde ein\nAlter Weiser", "Die seltenste Ehre. Schaffst du das?"),
    ],
    "ar": [
        ("ربِّ حيوانًا\nبكسليًا صغيرًا", "يعيش في هاتفك بالوقت الحقيقي"),
        ("افقس 8 حيوانات", "…وواحد منها سرّي. هل ستجده؟"),
        ("ربِّه مع\nأصدقائك", "شارك حيوانًا واحدًا مع حتى 5 أصدقاء"),
        ("8 ألعاب صغيرة", "بطولة حيوانك. اربح العملات!"),
        ("دلّله\nكثيرًا", "حلويات وألعاب وقبعات وقوى"),
        ("على شاشتك\nالرئيسية", "أطعمه والعب معه من الأداة مباشرة"),
        ("حتى\n4 حيوانات", "افقس بيضًا أكثر أو انضم إلى حيوان صديق"),
        ("كن\nحكيمًا معمّرًا", "أندر لقب. هل تستطيع؟"),
    ],
    "zh-Hant": [
        ("養一隻\n畫素小寵物", "它在你的手機裡實時生活"),
        ("孵化8種動物", "還有一隻神秘動物等你發現"),
        ("和朋友\n一起養", "最多可與5位朋友共養一隻寵物"),
        ("8款小遊戲", "寵物當主角，贏取金幣！"),
        ("盡情寵愛它", "零食、玩具、帽子和魔力"),
        ("放上主螢幕", "在小元件裡直接餵食和玩耍"),
        ("最多養4只", "孵化更多蛋，或加入朋友的寵物"),
        ("成為\n長壽賢者", "最稀有的榮譽，你能做到嗎？"),
    ],
}

FONTS = {
    "en": ("'Pixelify Sans', sans-serif", "'Nunito', sans-serif",
           "family=Pixelify+Sans:wght@700&family=Nunito:wght@800;900&family=Inter:wght@500..700"),
    "ja": ("'DotGothic16', sans-serif", "'M PLUS Rounded 1c', sans-serif",
           "family=DotGothic16&family=M+PLUS+Rounded+1c:wght@800&family=Pixelify+Sans:wght@700&family=Inter:wght@500..700"),
    "zh-Hans": ("'ZCOOL QingKe HuangYou', 'Noto Sans SC', sans-serif", "'Noto Sans SC', sans-serif",
           "family=ZCOOL+QingKe+HuangYou&family=Noto+Sans+SC:wght@700;900&family=Pixelify+Sans:wght@700&family=Inter:wght@500..700"),
    "zh-Hant": ("'Noto Sans TC', sans-serif", "'Noto Sans TC', sans-serif",
           "family=Noto+Sans+TC:wght@700;900&family=Pixelify+Sans:wght@700&family=Inter:wght@500..700"),
    "ko": ("'Do Hyeon', sans-serif", "'Jua', sans-serif",
           "family=Do+Hyeon&family=Jua&family=Pixelify+Sans:wght@700&family=Inter:wght@500..700"),
    "ar": ("'Readex Pro', sans-serif", "'Readex Pro', sans-serif",
           "family=Readex+Pro:wght@600;700&family=Pixelify+Sans:wght@700&family=Inter:wght@500..700"),
    "es": ("'Pixelify Sans', sans-serif", "'Nunito', sans-serif", "family=Pixelify+Sans:wght@700&family=Nunito:wght@800;900&family=Inter:wght@500..700"),
    "pt-BR": ("'Pixelify Sans', sans-serif", "'Nunito', sans-serif", "family=Pixelify+Sans:wght@700&family=Nunito:wght@800;900&family=Inter:wght@500..700"),
    "fr": ("'Pixelify Sans', sans-serif", "'Nunito', sans-serif", "family=Pixelify+Sans:wght@700&family=Nunito:wght@800;900&family=Inter:wght@500..700"),
    "de": ("'Pixelify Sans', sans-serif", "'Nunito', sans-serif", "family=Pixelify+Sans:wght@700&family=Nunito:wght@800;900&family=Inter:wght@500..700"),
}

# Languages written in the Latin alphabet share English's sizes.
LATIN = ("en", "es", "pt-BR", "fr", "de")

ANIMALS = ["cat", "rabbit", "dog", "bear", "chick", "fox", "penguin"]
NAMES = {
    "en": ["Cat", "Rabbit", "Dog", "Bear", "Chick", "Fox", "Penguin", "???"],
    "ja": ["ねこ", "うさぎ", "いぬ", "くま", "ひよこ", "きつね", "ペンギン", "？？？"],
    "zh-Hans": ["小猫", "兔子", "小狗", "小熊", "小鸡", "狐狸", "企鹅", "？？？"],
    "ko": ["고양이", "토끼", "강아지", "곰", "병아리", "여우", "펭귄", "???"],
    "zh-Hant": ["貓咪", "兔子", "小狗", "小熊", "小雞", "狐狸", "企鵝", "？？？"],
    "es": ["Gato", "Conejo", "Perro", "Oso", "Pollito", "Zorro", "Pingüino", "???"],
    "pt-BR": ["Gato", "Coelho", "Cachorro", "Urso", "Pintinho", "Raposa", "Pinguim", "???"],
    "fr": ["Chat", "Lapin", "Chien", "Ours", "Poussin", "Renard", "Manchot", "???"],
    "de": ["Katze", "Hase", "Hund", "Bär", "Küken", "Fuchs", "Pinguin", "???"],
    "ar": ["قطة", "أرنب", "كلب", "دب", "كتكوت", "ثعلب", "بطريق", "???"],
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
    head_html = head.replace("\n", ("" if lang in ("ja", "zh-Hans", "zh-Hant") else " ") if ipad else "<br>")
    latin = lang in LATIN
    rtl = ' dir="rtl"' if lang == "ar" else ""   # only the words: the screens keep their layout
    # (on iPad the subtitle stays between the two pets, wrapping if it's long)
    ssize = (64 if ipad else 58) if latin else 54 if lang == "ar" else 50
    lines = [head.replace("\n", " ")] if ipad else head.split("\n")   # (a little generous for CJK)
    longest = max(len(x) for x in head.split("\n"))
    hsize = 150 if latin else 140
    if latin and longest > 13:
        hsize = 128
    if not latin and lang != "ar" and longest > 7:
        hsize = 120
    # and never wider than the page: roughly how wide a letter is in each script, in ems
    em = 0.64 if latin else 0.62 if lang == "ar" else 1.05
    hsize = min(hsize, int((D - 200) / (em * max(len(x) for x in lines))))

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
              <div class="nm"{rtl}>{NAMES[lang][j]}</div></div>'''
        body = f'<div class="grid">{cards}</div>'
        deco += f'''<div class="foot"><img class="px" src="{sp("i_egg")}"><img class="px" src="{sp("i_egg_crack")}"><img class="px" src="{sp("i_egg")}"></div>'''
    elif p["kind"] == "shop":
        cards = ""
        for name, price in SHOP_TILES:
            pet = "_" in name and not name.startswith("p_")
            cards += f'''<div class="card"><div class="sky{"" if pet else " plain"}"><img class="px {"pet" if pet else "thing"}" src="{sp(name if pet else "i_" + name)}"></div>
              <div class="nm price"><img class="px" src="{sp("i_coin")}">{price:,}</div></div>'''
        body = f'<div class="grid shop">{cards}</div>'
    elif p["kind"] == "charms":
        cards = ""
        for name in CHARM_TILES:
            cards += f'''<div class="card charm"><div class="sky plain"><img class="px thing" src="{sp("i_" + name)}"></div>
              <div class="nm"{rtl}>{item_name(name, lang)}</div></div>'''
        body = f'<div class="grid charms">{cards}</div>'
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

    return f'''<!doctype html><html lang="{lang}"><head><meta charset="utf-8">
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
        font-size: {hsize}px; line-height: {1.35 if lang == "ar" else 1.08}; letter-spacing: {"0.01em" if latin else "0" if lang == "ar" else "0.04em"};
        text-shadow: 0 10px 0 {"#000" if dark else "rgba(30,42,71,.18)"}; }}
  .sub {{ text-align: center; font-family: {bfont}; font-weight: 800; font-size: {ssize}px; line-height: 1.3; opacity: .85; margin-top: 34px; padding: 0 110px; }}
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
  <div class="col{" hero" if p["kind"] == "hero" else ""}">{logo}<h1{rtl}>{head_html}</h1><div class="sub"{rtl}>{sub}</div>{body}</div>
</div></body></html>'''


IPAD_CSS = """
  .col { padding-top: 120px; }
  .col.hero { padding-top: 70px; }
  .logo { margin-bottom: 30px; }
  h1 { font-size: 150px !important; white-space: nowrap; }
  .sub { margin-top: 24px; max-width: 1400px; padding: 0 !important; }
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
  .card .sky.plain { background: #FFF4D6; background-image: radial-gradient(#F3E6C0 5px, transparent 5.5px); background-size: 34px 34px; }
  .card .sky.plain::after { display: none; }
  .card .thing { position: absolute; left: 50%; top: 50%; width: 250px; transform: translate(-50%, -50%); }
  .grid.shop { margin-top: 150px; }
  .grid.shop .card .sky { height: 420px; }
  .grid.shop .card .pet { width: 300px; }
  .card .nm.price { display: flex; align-items: center; justify-content: center; gap: 18px; }
  .card .nm.price img { position: static; width: 60px; height: auto; }
  .grid.charms { width: 2200px; grid-template-columns: repeat(3, 1fr); gap: 60px 80px; margin-top: 150px; }
  .card.charm .sky { height: 400px; background: #EDE6FF; background-image: radial-gradient(#DDD2FB 5px, transparent 5.5px); background-size: 34px 34px; }
  .card.charm .thing { width: 270px; }
  .card.charm .nm { font-size: 58px; line-height: 1.15; min-height: 140px; display: flex; align-items: center; justify-content: center; }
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
