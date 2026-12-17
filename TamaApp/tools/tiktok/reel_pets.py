#!/usr/bin/env python3
"""TikTok ad for Kibi: "1 in 1000 eggs hatches this" (1080 x 1920, 30 fps, ~17 s, with sound).

  python3 tools/tiktok/reel_pets.py OUT.mp4 [--lang en|ja|ko|zh] [--sheet SHEET.png]

The hook is a mystery: a dark silhouette with a "?" and the line "only 1 in 1000 eggs hatches this
pet" (true: the app hatches a unicorn 1 time in 1000). Then eggs hatch one after another, faster and
faster, each pet filling a slot in a collection row at the top; the counter races to egg #999; a gold
egg shakes, cracks, and out comes the unicorn. It grows from baby to elder, all 8 line up, and the
question "which one will YOU get?" leads into the end card with Apple's badge.
"""
import math, random, sys
from PIL import Image, ImageDraw
import kit
from kit import W, H, FPS, INK, YELLOW, WHITE, CORAL, PINK, LILAC, MINT, ease, back, lerp, clamp, icon

GROUND = 1440
END_AT = 14.3
LENGTH = 17.3
COMMON = [p for p in kit.PETS if p[0] != "unicorn"]
UNI = ("unicorn", None)          # no hat: the horn is the point
INTRO = 1.9                                  # the mystery
SLOTS = [1.25, 1.0, 0.85, 0.75, 0.65, 0.6, 0.6]   # one hatch each, getting quicker
FAST = 0.9                                   # the counter races to 999
GOLD = 0.8                                   # the gold egg shakes
starts = [INTRO]
for s in SLOTS:
    starts.append(starts[-1] + s)
FAST_AT = starts[-1]                         # 7.6
GOLD_AT = FAST_AT + FAST                     # 8.5
REVEAL = GOLD_AT + GOLD                      # 9.3
GROW = (REVEAL + 1.6, REVEAL + 3.2)          # 10.9 - 12.5
LINEUP = GROW[1]


TEXT = {
    "en": dict(hook=["only 1 in 1000 eggs", "hatches this pet"], go=["let's", "*hatch", "some."], egg="egg #{n}",
               found="{n}/8 found", odds="1 in 1000", grow=["*raise", "it", "up"],
               stages=["baby", "child", "teen", "adult", "wise elder"], ask1=["which", "one"], ask2=["will", "*YOU", "get?"],
               names=None, end=("Hatch your own pixel pet.", "8 kinds. One is super rare.", "Free to play")),
    "ja": dict(hook=["1000個に1個のタマゴからしか", "生まれないペット"], go=["さあ、", "*かえそう！"], egg="タマゴ #{n}",
               found="{n}/8 みつけた", odds="1000分の1", grow=["*そだてよう"],
               stages=["あかちゃん", "こども", "ティーン", "おとな", "ちょうろう"], ask1=["きみは"], ask2=["*どれが", "でるかな？"],
               names=["ねこ", "うさぎ", "いぬ", "くま", "ひよこ", "きつね", "ペンギン", "ユニコーン"],
               end=("ドットのペットをかえそう。", "8しゅるい。1ぴきは超レア。", "無料であそべる")),
    "ko": dict(hook=["1000개 중 1개의 알에서만", "나오는 펫"], go=["알을", "*부화시켜", "보자!"], egg="알 #{n}",
               found="{n}/8 발견", odds="1000분의 1", grow=["*키워", "보자"],
               stages=["아기", "어린이", "청소년", "어른", "현자"], ask1=["너는"], ask2=["*뭐가", "나올까?"],
               names=["고양이", "토끼", "강아지", "곰", "병아리", "여우", "펭귄", "유니콘"],
               end=("나만의 픽셀 펫을 부화시켜요.", "8종류. 하나는 엄청 희귀해요.", "무료로 플레이")),
    "zh": dict(hook=["只有千分之一的蛋", "能孵出这只宠物"], go=["来", "*孵蛋", "吧！"], egg="第{n}颗蛋",
               found="已找到 {n}/8", odds="千分之一", grow=["*养大", "它"],
               stages=["宝宝", "儿童", "少年", "成年", "智慧长者"], ask1=["你会"], ask2=["*抽到", "哪只？"],
               names=["小猫", "兔子", "小狗", "小熊", "小鸡", "狐狸", "企鹅", "独角兽"],
               end=("孵一只你自己的像素宠物。", "8种宠物，其中一种超稀有。", "免费畅玩")),
}
TX = TEXT["en"]


def say(im, key, t, start, y, size, gap):
    words, strong = kit.parse(TX[key])
    kit.words(im, t, start, words, y, size, strong, gap)


def pet_name(sp):
    if TX["names"]:
        return TX["names"][[p[0] for p in kit.PETS].index(sp)]
    return kit.NAMES[sp]



def egg_img(gold=False, crack=False, cell=26):
    key = ("egg", gold, crack, cell)
    if key not in kit._c:
        rows = kit.ms.ICONS["egg_crack" if crack else "egg"]
        pal = dict(kit.ICON_PAL)
        if gold:
            pal.update({"w": (255, 212, 92), "a": (255, 240, 170), "m": (247, 160, 77)})
        im = Image.new("RGBA", (10, 11), (0, 0, 0, 0))
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch != ".":
                    im.putpixel((x, y), pal[ch] + (255,))
        kit._c[key] = im.resize((10 * cell, 11 * cell), Image.NEAREST)
    return kit._c[key]


def background(t, glow=0.0):
    im = kit.sky()
    d = ImageDraw.Draw(im)
    for i, (cx, cy, s) in enumerate([(60, 640, 1.2), (700, 760, 1.5), (300, 1040, 0.9)]):
        kit.cloud(d, (cx + t * 18 * (i + 1)) % (W + 300) - 150, cy, s)
    if glow > 0:
        # Light rays turning slowly behind the stage.
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(ov)
        cx, cy = W / 2, GROUND - 260
        for k in range(12):
            a0 = t * 0.6 + k * math.tau / 12
            pts = [(cx, cy)] + [(cx + math.cos(a0 + s) * 1600, cy + math.sin(a0 + s) * 1600) for s in (-0.11, 0.11)]
            od.polygon(pts, fill=(255, 236, 150, int(120 * glow)) if k % 2 else (255, 255, 255, int(90 * glow)))
        im.paste(ov, (0, 0), ov)
        d = ImageDraw.Draw(im)
    kit.grass(d, GROUND)
    for fx, fy, c in [(70, 1520, PINK), (1000, 1560, YELLOW), (200, 1700, WHITE), (860, 1760, PINK)]:
        u = 10
        for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            d.rectangle((fx + dx * u - 5, fy + dy * u - 5, fx + dx * u + 5, fy + dy * u + 5), fill=c)
        d.rectangle((fx - 5, fy - 5, fx + 5, fy + 5), fill=YELLOW if c != YELLOW else CORAL)
    return im


def shadow(im, x, w):
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse((x - w / 2, GROUND - 12, x + w / 2, GROUND + 14), fill=(30, 90, 80, 80))
    im.paste(sh, (0, 0), sh)


def collection(im, t, filled):
    """A row of 8 slots under the title; each hatched pet drops into its slot."""
    if t < INTRO - 0.3:
        return
    a = back((t - INTRO + 0.3) / 0.35)
    d = ImageDraw.Draw(im)
    size, gap = 108, 13
    x0 = W / 2 - (8 * size + 7 * gap) / 2
    y0 = 400 - (1 - a) * 300
    for i in range(8):
        x = x0 + i * (size + gap)
        sp = kit.PETS[i][0]
        got = i in filled
        is_uni = sp == "unicorn"
        fill = (255, 246, 214) if is_uni and got else WHITE if got else (226, 238, 248)
        d.rounded_rectangle((x, y0 + 6, x + size, y0 + size + 6), 24, fill=INK)
        d.rounded_rectangle((x, y0, x + size, y0 + size), 24, fill=fill, outline=INK, width=6)
        if got:
            age = t - filled[i]
            s = back(age / 0.3)
            p = kit.pet(sp, "happy", None, 5)
            kit.paste_c(im, p, x + size / 2, y0 + size - 12, s, s)
        else:
            p = kit.silhouette(kit.pet(sp, "idle", None, 5), (180, 200, 220))
            kit.paste_c(im, p, x + size / 2, y0 + size - 12)
            if is_uni:
                f = kit.font(54)
                d.text((x + size / 2 - d.textlength("?", font=f) / 2, y0 + 16), "?", font=f, fill=WHITE,
                       stroke_width=6, stroke_fill=INK)
    # Counter under the row.
    got = len(filled)
    pill_t = TX["found"].format(n=got)
    kit.pill(im, pill_t, W / 2, y0 + size + 80, 40, fill=YELLOW if got == 8 else WHITE)


def hatch(im, t, t0, sp, hat, gold=False, rush=False):
    """An egg wobbles, cracks and pops; the pet bursts out and bounces. Returns True once hatched."""
    k = t - t0
    cx = W / 2
    crack_at = 0.25 if rush else (0.7 if gold else 0.35)
    if k < crack_at + 0.08:
        drop = ease(k / 0.18) if not gold else 1
        wob = math.sin(k * (60 if gold else 30)) * (0.12 if gold else 0.07) * min(1, k / 0.1)
        e = egg_img(gold, k > crack_at - 0.12)
        e = e.rotate(math.degrees(wob), resample=Image.NEAREST, expand=True)
        shadow(im, cx, 230)
        kit.paste_c(im, e, cx, lerp(GROUND - 520, GROUND + 6, drop) + 10)
        return False
    kk = k - crack_at
    # Shell bits fly out.
    d = ImageDraw.Draw(im)
    for j in range(8):
        a = j / 8 * math.tau + 0.3
        r = 90 + kk * 900
        x = cx + math.cos(a) * r
        y = GROUND - 200 + math.sin(a) * r * 0.6 + kk * kk * 2000
        if kk < 0.5:
            c = (255, 212, 92) if gold else WHITE
            d.rectangle((x - 16, y - 16, x + 16, y + 16), fill=c, outline=INK, width=5)
    s = back(kk / 0.25, 2.2)
    hop = abs(math.sin(kk * math.pi * 1.6)) * 70 if kk > 0.25 else 0
    p = kit.pet(sp, "happy", hat, 26)
    shadow(im, cx, 300)
    kit.paste_c(im, p, cx, GROUND + 10 - hop, s, s)
    return True


def name_tag(im, t, t0, sp, extra=None):
    a = back((t - t0) / 0.25)
    if a <= 0:
        return
    kit.outlined(im, pet_name(sp), W / 2, 760, int(kit.fit(pet_name(sp), 110) * a), WHITE)
    if extra:
        kit.pill(im, extra, W / 2, 880, int(44 * max(0.3, a)), fill=YELLOW)


def frame(i):
    t = i / FPS
    if t >= END_AT:
        return kit.end_card(t - END_AT, TX["end"][0], TX["end"][1], free=TX["end"][2], pets=
                            [kit.PETS[1], kit.PETS[5], UNI, kit.PETS[0], kit.PETS[6]])
    glow = 0.0
    if GOLD_AT <= t < LINEUP:
        glow = clamp((t - GOLD_AT) / 0.5) if t < REVEAL else 1.0
    im = background(t, glow)
    filled = {}
    for n in range(7):
        if t >= starts[n] + (0.35 if n < 3 else 0.25) + 0.35:
            filled[n] = starts[n] + (0.35 if n < 3 else 0.25) + 0.35
    if t >= REVEAL + 0.6:
        filled[7] = REVEAL + 0.6
    if t < INTRO:
        # The mystery pet: a dark silhouette with a "?" over it, hovering, sparkles around.
        bob = math.sin(t * 4) * 20
        s = kit.silhouette(kit.pet("unicorn", "idle", None, 28), INK)
        shadow(im, W / 2, 300)
        kit.paste_c(im, s, W / 2, GROUND + 10 - 30 - bob)
        kit.outlined(im, "?", W / 2, GROUND - 290 - bob, 220, YELLOW, f=kit.font(220))
        for k, (dx, dy) in enumerate([(-330, -560), (320, -620), (-260, -260), (300, -300)]):
            if (int(t * 6) + k) % 3:
                sp = icon("sparkle", 12)
                im.paste(sp, (int(W / 2 + dx), int(GROUND + dy)), sp)
        kit.tiktok_box(im, TX["hook"], 180, 60 if kit.LANG == "en" else 52)
        if t > 1.0:
            say(im, "go", t, 1.0, 760, 100, 0.2)
    elif t < FAST_AT:
        n = max(j for j in range(7) if starts[j] <= t)
        sp, hat = COMMON[n]
        out = hatch(im, t, starts[n], sp, hat, rush=n >= 3)
        kit.outlined(im, TX["egg"].format(n=n + 1), W / 2, 230, 96, WHITE)
        if out:
            name_tag(im, t, starts[n] + (0.35 if n < 3 else 0.25), sp)
    elif t < GOLD_AT:
        # Fast forward: eggs pop all over, the counter races to 999.
        k = (t - FAST_AT) / FAST
        num = int(8 + (999 - 8) * ease(k) ** 1.5)
        rnd = random.Random(int(t * 12))
        for j in range(9):
            sp, hat = rnd.choice(COMMON)
            x = 120 + (j % 5) * 210 + rnd.randint(-40, 40)
            p = kit.pet(sp, "happy", hat, 11)
            kit.paste_c(im, p, x, GROUND + 6 - (j // 5) * 260 - rnd.randint(0, 120))
        kit.outlined(im, TX["egg"].format(n=num), W / 2, 230, 96, WHITE)
        kit.outlined(im, ">> >>", W / 2, 760, 110, YELLOW)
        collection(im, t, filled)
        return im
    elif t < REVEAL + 1.6:
        out = hatch(im, t, GOLD_AT, *UNI, gold=True)
        kit.outlined(im, TX["egg"].format(n=1000), W / 2, 230, 96, YELLOW)
        if out:
            name_tag(im, t, REVEAL, "unicorn", TX["odds"])
            d = ImageDraw.Draw(im)
            rnd = random.Random(7)
            kk = t - REVEAL
            for j in range(40):
                x = rnd.uniform(0, W)
                y = -50 + (kk * rnd.uniform(500, 900) + rnd.uniform(0, 600)) % 1500
                c = rnd.choice([PINK, YELLOW, LILAC, MINT, CORAL])
                d.rectangle((x, y, x + 18, y + 26), fill=c)
    elif t < GROW[1]:
        # It grows up: baby, child, teen, adult, elder.
        stages = [("baby", "baby"), ("child", "child"), ("teen", "teen"), ("adult", "adult"), ("senior", "wise elder")]
        k = (t - GROW[0]) / (GROW[1] - GROW[0])
        n = min(4, int(k * 5))
        local = (k * 5) % 1
        s = back(local / 0.3) if n > 0 else 1
        p = kit.pet("unicorn", "happy", None, 26, stages[n][0])
        shadow(im, W / 2, 300)
        kit.paste_c(im, p, W / 2, GROUND + 10, s, s)
        kit.outlined(im, TX["stages"][n], W / 2, 760, 110, YELLOW)
        say(im, "grow", t, GROW[0], 230, 96, 0.15)
    else:
        # All 8 line up; the question.
        k = t - LINEUP
        for j, (sp, hat) in enumerate(COMMON + [UNI]):
            row = j // 4
            x = 160 + (j % 4) * 253
            y = GROUND + 6 - row * 330
            hop = abs(math.sin((k * 2.4 - j * 0.15) * math.pi)) * 30
            a = back((k - j * 0.05) / 0.25)
            if a > 0:
                kit.paste_c(im, kit.pet(sp, "happy", hat, 13), x, y - hop, a, a)
        say(im, "ask1", t, LINEUP + 0.1, 230, 112, 0.18)
        say(im, "ask2", t, LINEUP + 0.46, 370, 112, 0.18)
        return im
    collection(im, t, filled)
    if REVEAL <= t < REVEAL + 0.15:
        im = Image.blend(im, Image.new("RGB", (W, H), WHITE), 0.8 * (1 - (t - REVEAL) / 0.15))
    return im


def soundtrack():
    m = kit.Mix(LENGTH)
    myst = [(57, [69, 72, 76]), (55, [67, 71, 74])]
    bright = [(60, [72, 76, 79]), (55, [71, 74, 79]), (57, [72, 76, 81]), (53, [69, 72, 77])]
    m.music(0, INTRO, 100, myst, 0.7, drums=False)
    m.music(INTRO, GOLD_AT, 132, bright, 0.9)
    m.music(REVEAL, LENGTH, 132, bright, 1.0)
    for j in range(4):
        m.add(0.1 + j * 0.45, kit.tone(kit.note(84 + (j % 2) * 3), 0.25, 0.05, kind="tri"))
    m.babble(1.0, *kit.parse(TX["go"])[:1], 0.2, 76)
    for n in range(7):
        c = 0.35 if n < 3 else 0.25
        m.add(starts[n], kit.tone(kit.note(70), 0.05, 0.08))
        m.add(starts[n] + c - 0.1, kit.tone(300, 0.06, 0.16, kind="noise"))
        m.pop(starts[n] + c, 76 + n * 2, 0.16)
        m.add(starts[n] + c + 0.05, kit.tone(kit.note(84 + n * 2), 0.12, 0.1, duty=0.25))
    for j in range(14):
        m.add(FAST_AT + j * FAST / 14, kit.tone(kit.note(72 + j * 2), 0.04, 0.08))
    # The gold egg: a rising roll, then the reveal fanfare.
    for j in range(16):
        m.add(GOLD_AT + j * GOLD / 16, kit.tone(kit.note(60 + j), 0.05, 0.1 + j * 0.006, duty=0.25))
    m.add(GOLD_AT, kit.tone(200, GOLD, 0.05, kind="noise", slide=2))
    m.add(REVEAL, kit.tone(120, 0.3, 0.25, kind="noise"))
    m.fanfare(REVEAL + 0.02, 0.18)
    m.arp(REVEAL + 0.5, [84, 88, 91, 96, 100], 0.06, 0.08, dur=0.1)
    for j in range(5):
        m.pop(GROW[0] + j * (GROW[1] - GROW[0]) / 5, 72 + j * 3, 0.12)
    m.babble(LINEUP + 0.1, kit.parse(TX["ask1"] + TX["ask2"])[0], 0.18, 76)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)


def main():
    global TX
    out = sys.argv[1]
    if "--lang" in sys.argv:
        lang = sys.argv[sys.argv.index("--lang") + 1]
        kit.set_lang(lang)
        TX = TEXT[lang]
    if "--sheet" in sys.argv:
        kit.contact(frame, [0.1, 1.3, 2.0, 2.5, 3.0, 4.2, 5.4, 6.8, 8.3, 9.0, 9.5, 9.9, 10.6, 11.4, 12.3, 13.3,
                            14.0, 16.0], sys.argv[sys.argv.index("--sheet") + 1])
        return
    kit.render(out, LENGTH, frame, soundtrack())
    print(out)


if __name__ == "__main__":
    main()
