"""Reel 2: "POV: the Kibi group chat at 3am". A night-mode pixel chat: every pet texts in character,
then the unicorn joins and the chat loses it."""
import math
from PIL import Image, ImageDraw
import kit, loc
from kit import W, H, FPS, INK, YELLOW, WHITE, ease, back, clamp

S = {
    "hook": {"en": "POV: the Kibi group chat at 3am", "ja": "Kibiのグループチャット、深夜3時", "ko": "새벽 3시 Kibi 단톡방",
             "zh": "凌晨3点的Kibi群聊", "es": "POV: el grupo de Kibi a las 3am", "pt": "POV: o grupo do Kibi às 3h",
             "fr": "POV : le groupe Kibi à 3h du mat", "de": "POV: der Kibi-Gruppenchat um 3 Uhr nachts",
             "ar": "مجموعة Kibi الساعة 3 فجرًا"},
    "group": {"en": "kibi besties", "ja": "kibi なかよし組", "ko": "kibi 베프들", "zh": "kibi 好闺蜜", "es": "kibi besties",
              "pt": "kibi besties", "fr": "kibi besties", "de": "kibi besties", "ar": "أصحاب kibi"},
    "members": {"en": "8 members", "ja": "8人", "ko": "멤버 8명", "zh": "8位成员", "es": "8 miembros", "pt": "8 membros",
                "fr": "8 membres", "de": "8 Mitglieder", "ar": "8 أعضاء"},
    "guys": {"en": "GUYS", "ja": "みんな", "ko": "얘들아", "zh": "大家", "es": "CHICOS", "pt": "GENTE", "fr": "LES GENS",
             "de": "LEUTE", "ar": "يا جماعة"},
    "hi": {"en": "hi!!!", "ja": "やっほー！！", "ko": "안녕!!!", "zh": "嗨！！！", "es": "¡¡hola!!", "pt": "oiii!!!",
           "fr": "coucou !!!", "de": "hiii!!!", "ar": "هاي!!!"},
    "k": {"en": "k.", "ja": "ふーん。", "ko": "ㅇㅇ.", "zh": "哦。", "es": "ok.", "pt": "ok.", "fr": "ok.", "de": "k.", "ar": "اوك."},
    "mad": {"en": "is everyone mad at me??", "ja": "みんな怒ってる？？", "ko": "다들 나한테 화났어??", "zh": "大家是不是生我气了？？",
            "es": "¿están enojados conmigo??", "pt": "vcs tão bravos comigo??", "fr": "vous m'en voulez ??",
            "de": "seid ihr sauer auf mich??", "ar": "انتو زعلانين مني؟؟"},
    "zzz": {"en": "zzz", "ja": "zzz", "ko": "zzz", "zh": "zzz", "es": "zzz", "pt": "zzz", "fr": "zzz", "de": "zzz", "ar": "zzz"},
    "per": {"en": "per my last message,", "ja": "前回のメッセージの通り、", "ko": "지난번에 말씀드린 대로,", "zh": "如上条消息所述，",
            "es": "según mi último mensaje,", "pt": "conforme minha última mensagem,", "fr": "suite à mon dernier message,",
            "de": "wie in meiner letzten Nachricht,", "ar": "كما ذكرت في رسالتي السابقة،"},
    "cup": {"en": "i just pushed a cup off the table", "ja": "今コップをテーブルから落とした", "ko": "방금 컵을 테이블에서 떨어뜨림",
            "zh": "我刚把杯子推下桌了", "es": "acabo de tirar un vaso de la mesa", "pt": "acabei de derrubar um copo da mesa",
            "fr": "je viens de pousser un verre de la table", "de": "hab grad eine Tasse vom Tisch geschubst",
            "ar": "رميت كوب من على الطاولة"},
    "fun": {"en": "for fun", "ja": "なんとなく", "ko": "그냥 재밌어서", "zh": "纯属好玩", "es": "por diversión", "pt": "por diversão",
            "fr": "pour le fun", "de": "einfach so", "ar": "للمتعة"},
    "nvm": {"en": "nvm", "ja": "やっぱいい", "ko": "아냐 됐어", "zh": "算了", "es": "olvídenlo", "pt": "deixa pra lá", "fr": "laissez tomber",
            "de": "egal", "ar": "انسوا"},
    "joined": {"en": "Unicorn joined the chat", "ja": "ユニコーンが参加しました", "ko": "유니콘님이 입장했습니다", "zh": "独角兽加入了群聊",
               "es": "Unicornio se unió al chat", "pt": "Unicórnio entrou no grupo", "fr": "Licorne a rejoint la discussion",
               "de": "Einhorn ist dem Chat beigetreten", "ar": "انضم يونيكورن إلى المحادثة"},
    "omg": {"en": "OMG", "ja": "えっ！？", "ko": "헐", "zh": "我的天", "es": "NO PUEDE SER", "pt": "MDS", "fr": "OMG", "de": "OMG",
            "ar": "يا إلهي"},
    "real": {"en": "she's REAL??", "ja": "実在したの！？", "ko": "진짜 있었어??", "zh": "真的存在？？", "es": "¿¿es REAL??",
             "pt": "ela EXISTE??", "fr": "elle EXISTE ??", "de": "die gibt's WIRKLICH??", "ar": "هي حقيقية؟؟"},
    "cool": {"en": "...ok that's kinda cool", "ja": "…まあ、ちょっとすごい", "ko": "...ㅇㅋ 좀 멋있네", "zh": "…好吧有点酷",
             "es": "...ok eso está genial", "pt": "...tá, isso é meio daora", "fr": "...ok c'est stylé", "de": "...ok das ist schon cool",
             "ar": "...طيب هذا رهيب شوي"},
    "besties": {"en": "hi besties", "ja": "やっほー、みんな", "ko": "안녕 베프들", "zh": "嗨，姐妹们", "es": "hola besties",
                "pt": "oi besties", "fr": "coucou les besties", "de": "hi besties", "ar": "هاي يا أصحاب"},
    "rare": {"en": "1 in 1000 eggs", "ja": "1000個に1個のタマゴ", "ko": "1000개 중 1개의 알", "zh": "千分之一的蛋",
             "es": "1 de cada 1000 huevos", "pt": "1 a cada 1000 ovos", "fr": "1 œuf sur 1000", "de": "1 von 1000 Eiern",
             "ar": "واحدة من كل 1000 بيضة"},
    "type": {"en": "message...", "ja": "メッセージ…", "ko": "메시지...", "zh": "发消息…", "es": "mensaje...", "pt": "mensagem...",
             "fr": "message...", "de": "Nachricht...", "ar": "رسالة..."},
    "end1": {"en": "8 pets. 8 personalities.", "ja": "8匹、8つの性格。", "ko": "8마리, 8가지 성격.", "zh": "8只宠物，8种性格。",
             "es": "8 mascotas. 8 personalidades.", "pt": "8 pets. 8 personalidades.", "fr": "8 animaux. 8 caractères.",
             "de": "8 Tiere. 8 Persönlichkeiten.", "ar": "8 حيوانات. 8 شخصيات."},
    "end2": {"en": "Which one is you?", "ja": "あなたはどの子？", "ko": "넌 어떤 펫이야?", "zh": "你是哪一只？", "es": "¿Cuál eres tú?",
             "pt": "Qual é você?", "fr": "Lequel es-tu ?", "de": "Wer bist du?", "ar": "أيهم أنت؟"},
}

HATS = dict(kit.PETS)
HATS["penguin"] = "hat_tophat"
COLS = {"cat": (255, 196, 140), "rabbit": (244, 180, 200), "dog": (255, 210, 120), "bear": (205, 170, 135),
        "chick": (255, 228, 110), "fox": (255, 150, 100), "penguin": (170, 190, 230), "unicorn": (200, 180, 255)}
# (time, who, key). who "sys" is a system line in the middle.
MSGS = [(0.7, "dog", "guys"), (1.05, "dog", "guys"), (1.4, "dog", "hi"), (2.4, "cat", "k"), (3.4, "chick", "mad"),
        (4.4, "bear", "zzz"), (5.3, "penguin", "per"), (6.4, "fox", "cup"), (7.2, "fox", "fun"), (8.9, "rabbit", "nvm"),
        (10.0, "sys", "joined"), (10.8, "dog", "omg"), (11.3, "chick", "real"), (12.0, "cat", "cool"),
        (13.0, "unicorn", "besties")]
TYPING = 0.45                       # typing dots show this long before a message
RABBIT_TYPING = (7.6, 8.9)          # the rabbit types... for ages
END_AT = 15.2
LENGTH = END_AT + 3.0
SHEET = [0.3, 1.2, 2.5, 3.6, 4.6, 5.6, 6.7, 7.4, 8.5, 9.2, 10.1, 10.5, 11.0, 11.6, 12.3, 13.4, 14.5, 16.0]
BG, BG2, BAR = (24, 26, 48), (34, 37, 66), (42, 46, 80)
INPUT_Y = 1700
X_AV, X_BUB = 70, 150
MAX_TW = 660


def setup():
    pass


def wrap(d, text, f, width):
    """Lines of text that fit `width`: by words, or by characters for Japanese and Chinese."""
    units = list(text) if kit.LANG in ("ja", "zh") else text.split(" ")
    join = "" if kit.LANG in ("ja", "zh") else " "
    lines, cur = [], ""
    for u in units:
        nxt = cur + join + u if cur else u
        if d.textlength(nxt, font=f) > width and cur:
            lines.append(cur)
            cur = u
        else:
            cur = nxt
    return lines + [cur]


def bubble_h(d, who, key):
    if who == "sys":
        return 110
    lines = wrap(d, loc.tr(S, key), kit.font(54, b"Bold"), MAX_TW)
    return 46 + len(lines) * 68 + 44 + 26


def mx(x, w=0):
    """Mirror x for right-to-left."""
    return W - x - w if kit.RTL else x


def draw_msg(im, d, who, key, y, s, t):
    """A message whose top-left is at y, scaled by s (pop-in)."""
    if who == "sys":
        txt = loc.tr(S, key)
        f = kit.font(40, b"Bold")
        tw = d.textlength(txt, font=f)
        d.rounded_rectangle((W / 2 - tw / 2 - 70, y + 20, W / 2 + tw / 2 + 30, y + 90), 35, fill=(70, 60, 120))
        sp = kit.icon("sparkle", 5)
        im.paste(sp, (int(W / 2 - tw / 2 - 60), int(y + 30)), sp)
        d.text((W / 2 - tw / 2 + 4, y + 30), txt, font=f, fill=YELLOW)
        return
    f = kit.font(54, b"Bold")
    nf = kit.font(36, b"Black")
    lines = wrap(d, loc.tr(S, key), f, MAX_TW)
    tw = max(d.textlength(ln, font=f) for ln in lines)
    bw, bh = tw + 64, len(lines) * 68 + 44
    av = kit.pet(who, "happy" if who != "bear" else "sleep", HATS[who], 4)
    ox = mx(X_AV - 10, av.width)
    tile = (mx(X_AV - 50, 100), y + 46 + bh - 100)
    d.rounded_rectangle((tile[0], tile[1], tile[0] + 100, tile[1] + 100), 24, fill=COLS[who])
    im.paste(av, (int(tile[0] + 50 - av.width / 2), int(tile[1] + 96 - av.height)), av)
    name = loc.name(who)
    nw = d.textlength(name, font=nf)
    d.text((mx(X_BUB + 12, nw), y), name, font=nf, fill=COLS[who])
    x0 = mx(X_BUB, bw)
    by = y + 46
    # Pop: grow from the avatar corner.
    if s < 1:
        layer = Image.new("RGBA", (int(bw) + 8, int(bh) + 8), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.rounded_rectangle((0, 0, bw, bh), 34, fill=BAR)
        layer = layer.resize((max(1, int(layer.width * s)), max(1, int(layer.height * s))), Image.BILINEAR)
        im.paste(layer, (int(x0 if not kit.RTL else x0 + bw - layer.width), int(by + bh - layer.height)), layer)
        return
    d.rounded_rectangle((x0, by, x0 + bw, by + bh), 34, fill=BAR)
    d.rectangle((mx(X_BUB, 30), by + bh - 30, mx(X_BUB, 30) + 30, by + bh), fill=BAR)
    for k, ln in enumerate(lines):
        lw = d.textlength(ln, font=f)
        d.text((x0 + 32 if not kit.RTL else x0 + bw - 32 - lw, by + 16 + k * 68), ln, font=f, fill=WHITE)
    if who == "unicorn":
        for j in range(3):
            sp = kit.icon("sparkle", 6)
            if (int(t * 6) + j) % 3:
                im.paste(sp, (int(x0 + bw + 20 + j * 60 if not kit.RTL else x0 - 80 - j * 60), int(by - 10 + j * 30)), sp)


def typing(im, d, who, y, t):
    """"... is typing": three bouncing dots in a bubble."""
    av = kit.pet(who, "idle", HATS[who], 4)
    tile = (mx(X_AV - 50, 100), y)
    d.rounded_rectangle((tile[0], tile[1], tile[0] + 100, tile[1] + 100), 24, fill=COLS[who])
    im.paste(av, (int(tile[0] + 50 - av.width / 2), int(tile[1] + 96 - av.height)), av)
    x0 = mx(X_BUB, 170)
    d.rounded_rectangle((x0, y + 10, x0 + 170, y + 100), 34, fill=BAR)
    for j in range(3):
        hop = max(0, math.sin(t * 10 - j * 0.9)) * 14
        cx = x0 + 45 + j * 40
        d.rectangle((cx - 10, y + 55 - 10 - hop, cx + 10, y + 55 + 10 - hop), fill=(170, 175, 210))


def chrome(im, d, t):
    """Status bar, the group header and the input bar."""
    d.rectangle((0, 0, W, 330), fill=BAR)
    pf = kit.font(52)
    d.text((70, 60), "3:00", font=pf, fill=WHITE)
    moon = kit.icon("moon", 5)
    im.paste(moon, (W - 150, 62), moon)
    # Group avatar: a pixel cluster of 4 pets.
    gx, gy = mx(70, 150), 160
    d.rounded_rectangle((gx, gy, gx + 150, gy + 150), 40, fill=(70, 60, 120))
    for j, sp in enumerate(["dog", "cat", "chick", "fox"]):
        p = kit.pet(sp, "idle", None, 3)
        im.paste(p, (int(gx + 12 + (j % 2) * 66), int(gy + 8 + (j // 2) * 66)), p)
    f = kit.font(60)
    g = loc.tr(S, "group")
    gw = d.textlength(g, font=f)
    d.text((mx(250, gw), 170), g, font=f, fill=WHITE)
    m = loc.tr(S, "members")
    mf = kit.font(38, b"Bold")
    d.text((mx(252, d.textlength(m, font=mf)), 250), m, font=mf, fill=(170, 175, 210))
    d.rectangle((0, INPUT_Y + 30, W, H), fill=BAR)
    d.rounded_rectangle((60, INPUT_Y + 70, W - 200, INPUT_Y + 170), 50, fill=BG)
    ph = loc.tr(S, "type")
    d.text((mx(110, d.textlength(ph, font=mf)), INPUT_Y + 96), ph, font=mf, fill=(110, 115, 150))
    d.ellipse((W - 170, INPUT_Y + 70, W - 70, INPUT_Y + 170), fill=YELLOW)
    hrt = kit.icon("heart", 5)
    im.paste(hrt, (int(W - 120 - hrt.width / 2), int(INPUT_Y + 120 - hrt.height / 2)), hrt)


def floaters(im, t, t0):
    """Hearts, stars and sparkles rising after the unicorn joins."""
    if t < t0:
        return
    for j in range(22):
        k = (t - t0) * 0.55 + j * 0.37
        y = H - (k % 1.0) * (H + 300)
        x = (j * 197) % W
        ic = kit.icon(["heart", "star", "sparkle"][j % 3], 7)
        im.paste(ic, (int(x + math.sin(t * 2 + j) * 30), int(y)), ic)


def frame(i):
    t = i / FPS
    if t >= END_AT:
        return kit.end_card(t - END_AT, loc.tr(S, "end1"), loc.tr(S, "end2"), free=loc.free(),
                            pets=[("cat", "hat_crown"), ("fox", "hat_witch"), ("unicorn", None), ("dog", "hat_cap"),
                                  ("penguin", "hat_tophat")])
    joined = MSGS[10][0]
    bg = BG if t < joined else (36, 28, 66)
    im = kit.sky(bg, BG2, 60)
    d = ImageDraw.Draw(im)
    floaters(im, t, joined + 0.2)
    # Who is typing right now?
    typer = None
    for tm, who, key in MSGS:
        if who != "sys" and tm - TYPING <= t < tm and not (MSGS[0][0] < tm < MSGS[2][0] + 0.01):
            typer = who
    if RABBIT_TYPING[0] <= t < RABBIT_TYPING[1]:
        typer = "rabbit"
    shown = [(tm, who, key) for tm, who, key in MSGS if tm <= t]
    # Stack from the bottom: newest lowest; the stack slides up as each one arrives.
    y = INPUT_Y
    if typer:
        y -= 120
        typing(im, d, typer, y, t)
    for tm, who, key in reversed(shown):
        h = bubble_h(d, who, key)
        a = clamp((t - tm) / 0.16)
        y -= h * ease(a)
        if y + h < 330:
            break
        draw_msg(im, d, who, key, y, back(a, 2.5) if a < 1 else 1, t)
    chrome(im, d, t)
    if t < 4.2:
        kit.tiktok_box(im, [loc.tr(S, "hook")], 420, 50)
    if joined + 0.3 <= t < joined + 1.6:
        kit.pill(im, loc.tr(S, "rare"), W / 2, 420, 48, fill=YELLOW)
    if joined <= t < joined + 0.15:
        im = Image.blend(im, Image.new("RGB", (W, H), WHITE), 0.7 * (1 - (t - joined) / 0.15))
    if joined <= t < joined + 0.4:
        sh = 12 * (1 - (t - joined) / 0.4)
        im = im.transform((W, H), Image.AFFINE, (1, 0, math.sin(t * 90) * sh, 0, 1, math.cos(t * 70) * sh))
    return im


def audio():
    m = kit.Mix(LENGTH)
    m.music(0, MSGS[10][0], 92, [(57, [69, 72, 76]), (53, [65, 69, 72]), (48, [64, 67, 72]), (55, [62, 67, 71])], 0.6,
            drums=True)
    m.music(MSGS[10][0], END_AT, 128, [(60, [72, 76, 79]), (65, [72, 77, 81]), (57, [72, 76, 81]), (67, [71, 74, 79])], 0.9)
    for tm, who, key in MSGS:
        if who == "sys":
            m.fanfare(tm, 0.16)
            m.whoosh(tm)
        else:
            m.add(tm, kit.tone(kit.note(84 if who != "unicorn" else 91), 0.06, 0.14, duty=0.25))
            m.add(tm + 0.06, kit.tone(kit.note(91 if who != "unicorn" else 96), 0.1, 0.12, duty=0.25))
    m.arp(MSGS[-1][0], [84, 88, 91, 96, 100, 103], 0.05, 0.1)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)
