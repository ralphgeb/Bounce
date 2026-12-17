"""Reel 1: "ranking every Kibi pet (no hate)": a tier list. Each pet pops up with a one-line roast and
flies into its row; then the unicorn shows up and gets a tier of its own above S."""
import math
from PIL import Image, ImageDraw
import kit, loc
from kit import W, H, FPS, INK, YELLOW, WHITE, CORAL, ease, back, lerp, clamp

S = {
    "hook": {"en": "ranking every Kibi pet\n(no hate)", "ja": "Kibiのペットを\nランク付けしてみた（悪気なし）",
             "ko": "Kibi 펫 전부\n순위 매겨봄 (악플 아님)", "zh": "给Kibi所有宠物排个名\n（没有恶意）",
             "es": "clasificando cada mascota de Kibi\n(sin odio)", "pt": "ranqueando todos os pets do Kibi\n(sem ódio)",
             "fr": "je classe tous les animaux de Kibi\n(sans haine)", "de": "ich ranke jedes Kibi-Tier\n(kein Hate)",
             "ar": "ترتيب كل حيوانات Kibi\n(بدون كراهية)"},
    "penguin": {"en": "dresses formal *for no reason", "ja": "なぜか|いつも|*正装。", "ko": "이유 없이 *정장 차림.",
                "zh": "莫名其妙|总穿|*正装。", "es": "se viste formal *porque sí.", "pt": "anda de terno *do nada.",
                "fr": "en smoking *sans raison.", "de": "trägt Anzug *ohne Grund.", "ar": "يلبس رسمي *بدون سبب."},
    "dog": {"en": "loves you. *unconditionally.", "ja": "あなたが|*大好き。|無条件で。", "ko": "널 사랑해. *무조건.",
            "zh": "无条件|*爱你。", "es": "te ama. *sin condiciones.", "pt": "te ama. *incondicionalmente.",
            "fr": "t'aime. *sans condition.", "de": "liebt dich. *bedingungslos.", "ar": "يحبك. *بلا شروط."},
    "cat": {"en": "ignores you. *respectfully.", "ja": "無視してくる。|*丁寧に。", "ko": "널 무시해. *정중하게.",
            "zh": "无视你。|*很有礼貌地。", "es": "te ignora. *con respeto.", "pt": "te ignora. *com respeito.",
            "fr": "t'ignore. *poliment.", "de": "ignoriert dich. *respektvoll.", "ar": "يتجاهلك. *باحترام."},
    "bear": {"en": "naps 14 hours. *relatable.", "ja": "14時間|昼寝。|*わかる。", "ko": "14시간 낮잠. *공감.",
             "zh": "一睡|14小时。|*懂的都懂。", "es": "siesta de 14 horas. *mood.", "pt": "cochila 14 horas. *me identifico.",
             "fr": "sieste de 14 heures. *tellement moi.", "de": "14 Stunden Nickerchen. *relatable.",
             "ar": "قيلولة 14 ساعة. *مثلي تمامًا."},
    "chick": {"en": "small. that's it. *that's the tier.", "ja": "ちっちゃい。|以上。|*それが理由。", "ko": "작아. 끝. *그게 이유야.",
              "zh": "小小一只。|就这样。|*理由充分。", "es": "pequeñito. y ya. *eso es todo.",
              "pt": "pequenininho. só isso. *motivo suficiente.", "fr": "tout petit. c'est tout. *voilà.",
              "de": "winzig. mehr nicht. *reicht.", "ar": "صغير. هذا كل شيء. *يكفي."},
    "rabbit": {"en": "overthinks *everything.", "ja": "なんでも|*考えすぎ。", "ko": "모든 걸 *과하게 생각해.",
               "zh": "什么都|*想太多。", "es": "lo piensa *todo demasiado.", "pt": "pensa demais *em tudo.",
               "fr": "réfléchit *beaucoup trop.", "de": "denkt *viel zu viel nach.", "ar": "يفكر *أكثر من اللازم."},
    "fox": {"en": "D for *drama.", "ja": "Dは|*ドラマのD。", "ko": "D는 *드라마의 D.", "zh": "D代表|*戏精。",
            "es": "D de *drama.", "pt": "D de *drama.", "fr": "D comme *drama.", "de": "D wie *Drama.", "ar": "D يعني *دراما."},
    "wait": {"en": "wait...", "ja": "ちょっと待って…", "ko": "잠깐...", "zh": "等一下…", "es": "espera...", "pt": "pera...",
             "fr": "attends...", "de": "Moment...", "ar": "انتظر..."},
    "rare": {"en": "*1 in 1000 eggs.", "ja": "*1000個に1個の|タマゴ。", "ko": "*1000개 중 1개의 알.", "zh": "*千分之一的|蛋。",
             "es": "*1 de cada 1000 huevos.", "pt": "*1 a cada 1000 ovos.", "fr": "*1 œuf sur 1000.",
             "de": "*1 von 1000 Eiern.", "ar": "بيضة *واحدة من كل 1000."},
    "own": {"en": "it gets its *own tier.", "ja": "*専用ランク|あり。", "ko": "*전용 티어 받음.", "zh": "直接|*独占一档。",
            "es": "tiene su *propio nivel.", "pt": "ganha um *tier só dele.", "fr": "il a *son propre rang.",
            "de": "kriegt *einen eigenen Rang.", "ar": "له *فئة خاصة."},
    "outro": {"en": "comment your *tier list", "ja": "あなたの|*ランキングは？", "ko": "너의 *티어표는?",
              "zh": "评论区|*晒出你的排名", "es": "comenta tu *tier list", "pt": "comenta seu *ranking",
              "fr": "ton *classement en commentaire", "de": "dein *Ranking in die Kommentare",
              "ar": "اكتب *ترتيبك في التعليقات"},
    "end1": {"en": "Raise all 8 pixel pets.", "ja": "8種類のドットペットを育てよう。", "ko": "8가지 픽셀 펫을 키워 보세요.",
             "zh": "养齐8种像素宠物。", "es": "Cría las 8 mascotas pixel.", "pt": "Crie os 8 pets em pixel.",
             "fr": "Élève les 8 animaux en pixels.", "de": "Zieh alle 8 Pixel-Tiere groß.", "ar": "ربِّ الحيوانات الثمانية."},
    "end2": {"en": "Which one will you hatch?", "ja": "どの子が生まれるかな？", "ko": "어떤 펫이 나올까?", "zh": "你会孵出哪一只？",
             "es": "¿Cuál te saldrá?", "pt": "Qual vai nascer pra você?", "fr": "Lequel va éclore ?", "de": "Wer schlüpft bei dir?",
             "ar": "أيهم سيفقس لك؟"},
}

TIERS = [("S", (255, 127, 127)), ("A", (255, 190, 69)), ("B", (255, 223, 110)), ("C", (130, 214, 160)), ("D", (120, 170, 250))]
ORDER = [("penguin", "hat_tophat", "A"), ("dog", "hat_cap", "S"), ("cat", "hat_crown", "B"), ("bear", "hat_beanie", "A"),
         ("chick", "hat_flower", "S"), ("rabbit", "hat_bow", "C"), ("fox", "hat_witch", "D")]
START, EACH = 0.6, 1.2
UNI = START + EACH * len(ORDER)        # 9.0
SHIFT = UNI + 1.7                       # the board makes room for a new row
OUTRO = UNI + 2.9
END_AT = OUTRO + 1.4
LENGTH = END_AT + 3.0
SHEET = [0.2, 0.9, 1.4, 1.75, 2.6, 4.0, 5.2, 6.4, 7.6, 8.8, 9.3, 9.9, 10.5, 11.0, 11.5, 12.3, 13.0, 15.0]
ROW, X0, Y0, LBL = 150, 50, 640, 150
BG = (236, 228, 250)
BGDOT = (224, 214, 246)


def setup():
    pass


def board_y(t):
    return Y0 + ROW * ease((t - SHIFT) / 0.35) if t >= SHIFT else Y0


def slot(tier, k, t):
    r = [x[0] for x in TIERS].index(tier) if tier != "?" else -1
    y = board_y(t) + r * ROW
    return X0 + LBL + 75 + k * 120, y + ROW - 14


def rainbow(d, box):
    x0, y0, x1, y1 = box
    cols = [(255, 127, 127), (255, 190, 69), (255, 223, 110), (130, 214, 160), (120, 170, 250), (180, 150, 250)]
    h = (y1 - y0) / len(cols)
    for i, c in enumerate(cols):
        d.rectangle((x0, y0 + i * h, x1, y0 + (i + 1) * h), fill=c)


def board(im, t):
    d = ImageDraw.Draw(im)
    by = board_y(t)
    rows = list(TIERS)
    if t >= SHIFT:
        rows = [("?", None)] + rows
        by -= ROW
    for i, (name, col) in enumerate(rows):
        y = by + i * ROW
        d.rectangle((X0, y, W - X0, y + ROW), fill=(250, 246, 236), outline=INK, width=6)
        box = (X0, y, X0 + LBL, y + ROW)
        if col:
            d.rectangle(box, fill=col)
        else:
            rainbow(d, box)
        d.rectangle(box, outline=INK, width=6)
        label = name if col else "???"
        kit.outlined(im, label, X0 + LBL / 2, y + ROW / 2, 96 if col else 58, WHITE, f=kit.pixel_font(96 if col else 58))


def placed(t):
    """Pets already in their rows: (species, hat, tier, index in row)."""
    out, count = [], {}
    for n, (sp, hat, tier) in enumerate(ORDER):
        k = count.get(tier, 0)
        count[tier] = k + 1
        land = START + n * EACH + 1.15
        out.append((sp, hat, tier, k, START + n * EACH, land))
    return out


def frame(i):
    t = i / FPS
    if t >= END_AT:
        return kit.end_card(t - END_AT, loc.tr(S, "end1"), loc.tr(S, "end2"), free=loc.free(),
                            pets=[("dog", "hat_cap"), ("chick", "hat_flower"), ("unicorn", None), ("penguin", "hat_tophat"),
                                  ("fox", "hat_witch")])
    im = kit.sky(BG, BGDOT)
    shake = 0
    board(im, t)
    current = None
    for sp, hat, tier, k, t0, land in placed(t):
        if t >= land:
            sx, sy = slot(tier, k, t)
            bounce = back(clamp((t - land) / 0.2), 3) if t - land < 0.2 else 1
            kit.paste_c(im, kit.pet(sp, "happy", hat, 6), sx, sy, bounce, bounce)
        elif t >= t0:
            current = (sp, hat, tier, k, t0, land)
    # The unicorn's own row.
    uland = SHIFT + 0.75
    if t >= uland:
        sx, sy = slot("?", 0, t)
        kit.paste_c(im, kit.pet("unicorn", "happy", None, 6), sx, sy)
        for j in range(5):
            if (int(t * 8) + j) % 2:
                sp_ = kit.icon("sparkle", 6)
                im.paste(sp_, (int(sx + 90 + j * 120), int(sy - 100 + (j % 2) * 40)), sp_)
    if current:
        sp, hat, tier, k, t0, land = current
        a = t - t0
        dim = Image.new("RGBA", (W, H), (30, 42, 71, int(110 * min(1, a / 0.1))))
        im.paste(dim, (0, 0), dim)
        fly = clamp((a - 0.85) / 0.3)
        sx, sy = slot(tier, k, t)
        x = lerp(W / 2, sx, ease(fly))
        y = lerp(1250, sy, ease(fly))
        s = back(a / 0.18, 2.2) if a < 0.18 else 1
        cell = lerp(18, 6, ease(fly))
        p = kit.pet(sp, "happy", hat, 18)
        p = p.resize((max(1, int(p.width * cell / 18 * s)), max(1, int(p.height * cell / 18 * s))), Image.NEAREST)
        kit.paste_c(im, p, x, y)
        if fly < 0.3:
            kit.pill(im, loc.name(sp), W / 2, 330, 56, fill=WHITE)
            ws, strong = loc.words(S, sp)
            kit.words(im, t, t0 + 0.12, ws, 460, kit.fit(" ".join(ws), 84, 1900), strong, 0.14)
        if 0 <= t - land + 0.02 < 0.1:
            shake = 10
    if UNI <= t < uland:
        a = t - UNI
        dim = Image.new("RGBA", (W, H), (20, 18, 40, int(170 * min(1, a / 0.15))))
        im.paste(dim, (0, 0), dim)
        if a < 0.6:
            ws, strong = loc.words(S, "wait")
            kit.words(im, t, UNI, ws, 700, 120, strong)
            shake = 8
        else:
            k = a - 0.6
            # Light rays and the unicorn rising in.
            ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            od = ImageDraw.Draw(ov)
            cx, cy = W / 2, 1050
            for j in range(14):
                a0 = t * 0.8 + j * math.tau / 14
                pts = [(cx, cy)] + [(cx + math.cos(a0 + s_) * 1600, cy + math.sin(a0 + s_) * 1600) for s_ in (-0.1, 0.1)]
                od.polygon(pts, fill=(255, 230, 150, 90) if j % 2 else (190, 170, 255, 80))
            im.paste(ov, (0, 0), ov)
            fly = clamp((t - SHIFT - 0.4) / 0.35)
            sx, sy = slot("?", 0, t)
            s = back(k / 0.3, 2)
            cell = lerp(20, 6, ease(fly))
            p = kit.pet("unicorn", "happy", None, 20)
            p = p.resize((max(1, int(p.width * cell / 20 * s)), max(1, int(p.height * cell / 20 * s))), Image.NEAREST)
            kit.paste_c(im, p, lerp(W / 2, sx, ease(fly)), lerp(1250, sy, ease(fly)))
            if t < SHIFT + 0.4:
                kit.pill(im, loc.name("unicorn"), W / 2, 330, 56, fill=YELLOW)
                key = "rare" if t < SHIFT else "own"
                ws, strong = loc.words(S, key)
                kit.words(im, t, UNI + 0.7 if key == "rare" else SHIFT, ws, 460, kit.fit(" ".join(ws), 92, 1900), strong, 0.14)
    if uland <= t < OUTRO:
        ws, strong = loc.words(S, "own")
        kit.words(im, t, SHIFT, ws, 400, kit.fit(" ".join(ws), 92, 1900), strong, 0.14)
    if t >= OUTRO:
        ws, strong = loc.words(S, "outro")
        kit.words(im, t, OUTRO, ws, 400, kit.fit(" ".join(ws), 100, 1900), strong, 0.16)
    if t < UNI:
        kit.tiktok_box(im, loc.tr(S, "hook").split("\n"), 90, 52)
    if shake:
        im = im.transform((W, H), Image.AFFINE, (1, 0, math.sin(t * 90) * shake, 0, 1, math.cos(t * 70) * shake))
    if SHIFT <= t < SHIFT + 0.12:
        im = Image.blend(im, Image.new("RGB", (W, H), WHITE), 0.6 * (1 - (t - SHIFT) / 0.12))
    return im


def audio():
    m = kit.Mix(LENGTH)
    groove = [(57, [69, 72, 76]), (53, [69, 72, 77]), (60, [67, 72, 76]), (55, [67, 71, 74])]
    m.music(0, UNI, 132, groove, 0.9)
    m.music(SHIFT, LENGTH, 132, [(60, [72, 76, 79]), (65, [72, 77, 81]), (57, [72, 76, 81]), (67, [71, 74, 79])], 1.0)
    for n, (sp, hat, tier, k, t0, land) in enumerate(placed(0)):
        m.pop(t0, 74 + n, 0.12)
        m.whoosh(land - 0.3, vol=0.06)
        m.thud(land, 0.22)
        m.add(land, kit.tone(kit.note(84 + "SABCD".index(tier) * -3), 0.12, 0.1, duty=0.25))
    for j in range(12):
        m.add(UNI + 0.05 + j * 0.05, kit.tone(140, 0.04, 0.06 + j * 0.008, kind="noise"))
    m.fanfare(UNI + 0.6, 0.16)
    m.whoosh(SHIFT)
    m.arp(SHIFT + 0.75, [84, 88, 91, 96, 100], 0.06, 0.1, dur=0.1)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)
