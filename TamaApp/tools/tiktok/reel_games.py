#!/usr/bin/env python3
"""TikTok ad for Kibi: "my pet has its own arcade" (1080 x 1920, 30 fps, ~17 s, with sound).

  python3 tools/tiktok/reel_games.py OUT.mp4 [--lang en|ja|ko|zh] [--sheet SHEET.png]

Opens on gameplay from the first frame (Bounce, where the pet is the ball) under the hook line,
then cuts quickly through all 8 arcade games, each played by a different pet and drawn the way the
app draws it (cream panel, sage grid, chunky ink outlines): Bounce, Flutter, Catch, Hop, Maze,
Snack Match, Memory, Left or Right. A "game 3 of 8" counter keeps people watching to the end;
then the 8 tiles of the arcade pop in, and the end card with Apple's badge.
"""
import math, random, sys
from PIL import Image, ImageDraw
import kit
from kit import W, H, FPS, INK, YELLOW, WHITE, CORAL, PINK, LILAC, MINT, BLUE, ease, back, lerp, clamp, icon

END_AT = 14.3
LENGTH = 17.3
P = 900                      # the game panel is P x P
PX, PY = (W - P) // 2, 560
BG = (226, 232, 208)
GRID = (214, 222, 192)
PEACH = (245, 200, 150)
SAGE = (190, 214, 170)

# (title, line, seconds, pet, tile colour)
GAMES = [
    ("Bounce", ["your", "pet", "IS", "the", "ball"], 2.4, ("cat", None), CORAL),
    ("Flutter", ["flap", "through", "the", "hedges"], 1.8, ("chick", None), SAGE),
    ("Catch", ["catch", "stars,", "dodge", "skulls"], 1.7, ("bear", None), YELLOW),
    ("Hop", ["jump", "the", "poops", "(yes)"], 1.6, ("dog", None), PINK),
    ("Maze", ["find", "the", "star", "in", "the", "dark"], 1.5, ("fox", None), MINT),
    ("Snack Match", ["match", "3", "snacks"], 1.4, ("rabbit", None), PEACH),
    ("Memory", ["find", "the", "pairs"], 1.0, ("penguin", None), LILAC),
    ("Left or Right", ["guess", "where", "it", "hops"], 0.9, ("unicorn", None), BLUE),
]
TEXT = {
    "en": dict(titles=None, lines=None, hook=["POV: your pet has", "its own arcade"], game="game {n} of 8", coin="+coin",
               found="found it!", right="right!", win="Win +coins", g1=["*8", "games."], g2=["1", "tiny", "*pet."],
               end=("Play with your pixel pet.", "8 arcade games inside.", "Free to play")),
    "ja": dict(titles=["バウンス", "パタパタ", "キャッチ", "ジャンプ", "めいろ", "おやつそろえ", "メモリー", "みぎかひだり"],
               lines=[["ペットが", "*ボールに", "なる"], ["しげみの", "すきまを", "とびぬけろ"],
                      ["ほしを", "キャッチ、", "ドクロは", "よけて"], ["うんちを", "とびこえろ", "(ほんとに)"],
                      ["くらやみで", "ほしを", "さがせ"], ["おやつを", "3つ", "そろえよう"], ["ペアを", "さがせ"],
                      ["どっちに", "とぶか", "あてよう"]],
               hook=["POV：ペットが", "自分のゲーセンをもってる"], game="ゲーム {n}/8", coin="+コイン", found="みつけた！",
               right="せいかい！", win="コインゲット", g1=["*8つの", "ゲーム。"], g2=["ちいさな", "*ペット", "1ぴき。"],
               end=("ペットとゲームであそぼう。", "8つのアーケードゲーム。", "無料であそべる")),
    "ko": dict(titles=["통통", "파닥파닥", "받기", "점프", "미로", "간식 맞추기", "기억력", "왼쪽 오른쪽"],
               lines=[["펫이", "바로", "*공!"], ["덤불", "사이로", "날아가"], ["별은", "잡고,", "해골은", "피해"],
                      ["똥을", "뛰어넘어", "(진짜로)"], ["어둠", "속에서", "별을", "찾아"], ["간식", "3개", "맞추기"],
                      ["짝을", "찾아"], ["어디로", "뛸지", "맞혀"]],
               hook=["POV: 내 펫에게", "오락실이 생겼다"], game="게임 {n}/8", coin="+코인", found="찾았다!", right="정답!",
               win="코인 획득", g1=["*8개의", "게임."], g2=["작은", "*펫", "하나."],
               end=("펫과 함께 게임해요.", "오락실 게임 8개.", "무료로 플레이")),
    "zh": dict(titles=["弹弹球", "拍拍飞", "接接乐", "跳跳跳", "迷宫", "零食三消", "记忆翻牌", "左还是右"],
               lines=[["宠物", "*就是", "球"], ["飞过", "树篱", "缝隙"], ["接星星，", "躲骷髅"], ["跳过", "便便", "（真的）"],
                      ["在黑暗中", "找星星"], ["三个", "零食", "连成一排"], ["找出", "一对"], ["猜猜", "它往", "哪跳"]],
               hook=["POV：你的宠物", "有自己的游戏厅"], game="第 {n}/8 款", coin="+金币", found="找到了！", right="猜对了！",
               win="赢金币", g1=["*8款", "游戏。"], g2=["一只", "小小", "*宠物。"],
               end=("和你的像素宠物一起玩。", "内含8款街机游戏。", "免费畅玩")),
}
TX = TEXT["en"]


def title_of(n):
    return TX["titles"][n] if TX["titles"] else GAMES[n][0]


def line_of(n):
    return kit.parse(TX["lines"][n]) if TX["lines"] else (GAMES[n][1], set())


T0 = []
_t = 0.0
for g in GAMES:
    T0.append(_t)
    _t += g[2]
GRID_AT = _t                 # 12.3: the arcade, all 8 tiles


def player(n, cell, mood="happy"):
    sp, hat = GAMES[n][3]
    return kit.pet(sp, mood, hat, cell)


def panel_base():
    im = Image.new("RGB", (P, P), BG)
    d = ImageDraw.Draw(im)
    for x in range(0, P, 36):
        d.line((x, 0, x, P), fill=GRID, width=2)
    for y in range(0, P, 36):
        d.line((0, y, P, y), fill=GRID, width=2)
    return im


def chip(d, x, y, text, size=40, fill=YELLOW):
    f = kit.font(size)
    tw = d.textlength(text, font=f)
    d.rounded_rectangle((x, y, x + tw + 36, y + size * 1.4), 14, fill=fill, outline=INK, width=5)
    d.text((x + 18, y + size * 0.12), text, font=f, fill=INK)


# ------------------------------------------------------------------ Bounce: the pet is the ball

BR_COLS = [(206, 206, 214), CORAL, (255, 180, 150), YELLOW, MINT, BLUE, LILAC]


def sim_bounce():
    bw, bh, gap = 125, 44, 14
    bricks = {(r, c): (40 + c * (bw + gap), 60 + r * (bh + gap), bw, bh) for r in range(7) for c in range(6)}
    x, y, vx, vy = 450.0, 700.0, 560.0, -1150.0
    states, gone, events = [], set(), []
    n = int(GAMES[0][2] * FPS) + 2
    for f in range(n):
        for _ in range(4):
            dt = 1 / FPS / 4
            x += vx * dt
            y += vy * dt
            if x < 36 or x > P - 36:
                vx = -vx
                x = min(max(x, 36), P - 36)
            if y < 36:
                vy = abs(vy)
            if y > 800 and vy > 0:
                vy = -abs(vy)
                vx = (x - 450) * 2.2 + (240 if f % 2 else -240)
            for key, (bx, by, w, h) in bricks.items():
                if key not in gone and bx - 30 < x < bx + w + 30 and by - 30 < y < by + h + 30:
                    gone.add(key)
                    vy = -vy
                    events.append((f / FPS, bx + w / 2, by + h / 2, BR_COLS[key[0]], key[0] == 3))
                    break
        states.append((x, y, set(gone)))
    return bricks, states, events


BOUNCE = None


def g_bounce(im, k):
    bricks, states, events = BOUNCE
    x, y, gone = states[min(len(states) - 1, int(k * FPS))]
    d = ImageDraw.Draw(im)
    for key, (bx, by, w, h) in bricks.items():
        if key in gone:
            continue
        c = BR_COLS[key[0]]
        d.rounded_rectangle((bx, by + 5, bx + w, by + h + 5), 12, fill=INK)
        d.rounded_rectangle((bx, by, bx + w, by + h), 12, fill=c, outline=INK, width=5)
        d.rectangle((bx + 16, by + 10, bx + 40, by + 16), fill=WHITE)
        if key[0] == 3:
            d.ellipse((bx + w / 2 - 13, by + h / 2 - 13, bx + w / 2 + 13, by + h / 2 + 13), fill=(255, 212, 92), outline=INK, width=4)
    for et, ex, ey, c, coin in events:
        a = k - et
        if 0 <= a < 0.35:
            for j in range(6):
                ang = j / 6 * math.tau
                sx, sy = ex + math.cos(ang) * a * 600, ey + math.sin(ang) * a * 500 + a * a * 1500
                d.rectangle((sx - 10, sy - 10, sx + 10, sy + 10), fill=c, outline=INK, width=3)
        if coin and 0 <= a < 0.6:
            kit.outlined(im, TX["coin"], ex, ey - a * 200, 44, YELLOW)
    px = clamp(x, 120, P - 120)
    d.rounded_rectangle((px - 110, 830, px + 110, 860), 14, fill=YELLOW, outline=INK, width=6)
    p = player(0, 5)
    spin = (k * 720) % 360
    p = p.rotate(spin, resample=Image.NEAREST, expand=True)
    im.paste(p, (int(x - p.width / 2), int(y - p.height / 2)), p)
    chip(d, 20, P - 70, f"SCORE {len(gone) * 10}", 34, WHITE)


# ------------------------------------------------------------------ Flutter

FL_GAPS = [430, 300, 560, 380, 520, 340]


def sim_flutter():
    y, vy, out = 420.0, 0.0, []
    for f in range(int(GAMES[1][2] * FPS) + 2):
        t = f / FPS
        for _ in range(4):
            dt = 1 / FPS / 4
            vy += 2600 * dt
            y += vy * dt
            nxt = next((g for j, g in enumerate(FL_GAPS) if 640 + j * 400 - t * 460 + 70 > 200), FL_GAPS[-1])
            if y > nxt + 40 and vy > 0:
                vy = -860
        out.append((y, vy))
    return out


FLUTTER = None


def g_flutter(im, k):
    d = ImageDraw.Draw(im)
    for j, gy in enumerate(FL_GAPS):
        x = 640 + j * 400 - k * 460
        if -140 < x < P + 40:
            for top, bot in ((0, gy - 170), (gy + 170, P - 70)):
                d.rectangle((x, top, x + 90, bot), fill=MINT, outline=INK, width=6)
                d.rectangle((x + 14, top, x + 26, bot), fill=(150, 225, 205))
            d.rectangle((x - 14, gy - 200, x + 104, gy - 170), fill=MINT, outline=INK, width=6)
            d.rectangle((x - 14, gy + 170, x + 104, gy + 200), fill=MINT, outline=INK, width=6)
    d.rectangle((0, P - 70, P, P), fill=(222, 190, 140))
    d.rectangle((0, P - 76, P, P - 64), fill=(124, 203, 122))
    for x in range(int(-k * 460) % 60 - 60, P, 60):
        d.rectangle((x, P - 40, x + 20, P - 30), fill=(200, 165, 115))
    y, vy = FLUTTER[min(len(FLUTTER) - 1, int(k * FPS))]
    p = player(1, 6)
    p = p.rotate(max(-30, min(40, -vy / 25)), resample=Image.NEAREST, expand=True)
    im.paste(p, (int(220 - p.width / 2), int(y - p.height / 2)), p)
    passed = sum(1 for j in range(len(FL_GAPS)) if 640 + j * 400 - k * 460 + 90 < 220)
    chip(d, 20, 20, f"{passed + 3}/10", 38, WHITE)


# ------------------------------------------------------------------ Catch

def sim_catch():
    rnd = random.Random(4)
    items = []
    t = -0.6
    while t < GAMES[2][2]:
        kind = rnd.choice(["star", "heart", "star", "coin", "skull", "skull"])
        items.append([t, rnd.randint(90, P - 90), kind])
        t += 0.17
    px, frames, caught = 450.0, [], []
    for f in range(int(GAMES[2][2] * FPS) + 2):
        t = f / FPS
        goods = [it for it in items if it[2] != "skull" and (760 - (t - it[0]) * 950) > 0 and id(it) not in caught]
        if goods:
            target = min(goods, key=lambda it: (760 - (t - it[0]) * 950) / 950 + abs(it[1] - px) / 2500)[1]
            px += clamp(target - px, -1500 / FPS, 1500 / FPS)
        for it in items:
            yy = (t - it[0]) * 950
            if it[2] != "skull" and id(it) not in caught and 740 < yy < 800 and abs(it[1] - px) < 110:
                caught.append(id(it))
                it.append(t)
        frames.append(px)
    return items, frames


CATCH = None


def g_catch(im, k):
    items, frames = CATCH
    px = frames[min(len(frames) - 1, int(k * FPS))]
    d = ImageDraw.Draw(im)
    names = {"star": "star", "heart": "heart", "coin": "coin", "skull": "skull"}
    score = 5
    for it in items:
        yy = (k - it[0]) * 950
        if len(it) > 3 and k >= it[3]:
            score += 2 if it[2] == "coin" else 1
            a = k - it[3]
            if a < 0.4:
                kit.outlined(im, "+2" if it[2] == "coin" else "+1", it[1], 700 - a * 260, 54, YELLOW)
            continue
        if -80 < yy < P:
            ic = icon(names[it[2]], 7)
            im.paste(ic, (int(it[1] - ic.width / 2), int(yy - ic.height / 2)), ic)
    d.rectangle((0, 860, P, P), fill=(124, 203, 122))
    d.line((0, 860, P, 860), fill=INK, width=6)
    p = player(2, 7)
    im.paste(p, (int(px - p.width / 2), 862 - p.height), p)
    chip(d, 20, 20, f"{score}/12", 38, WHITE)
    chip(d, P - 150, 20, "0:14", 38, WHITE)


# ------------------------------------------------------------------ Hop

HOP_OBS = [(600, "poop"), (1000, "rock"), (1330, "poop"), (1700, "poop"), (2050, "rock")]


def g_hop(im, k):
    d = ImageDraw.Draw(im)
    ground = 720
    speed = 640
    for j, (cx, cy) in enumerate([(100, 120), (520, 220), (800, 90)]):
        x = (cx - k * 80 * (j + 1)) % (P + 200) - 100
        kit.cloud(d, x, cy, 1.1)
    d.rectangle((0, ground, P, P), fill=(222, 190, 140))
    d.rectangle((0, ground - 6, P, ground + 14), fill=(124, 203, 122))
    d.line((0, ground - 6, P, ground - 6), fill=INK, width=6)
    for x in range(int(-k * speed) % 90 - 90, P, 90):
        d.rectangle((x, ground + 60, x + 30, ground + 72), fill=(200, 165, 115))
    px = 230
    lift, jumped = 0.0, 0
    for ox, kind in HOP_OBS:
        x = ox - k * speed
        # Jump starts when the obstacle is 190 px ahead; 0.5 s of air.
        t_jump = (ox - px - 190) / speed
        a = k - t_jump
        if 0 <= a < 0.5:
            lift = math.sin(a / 0.5 * math.pi) * 250
        if a >= 0.5:
            jumped += 1
        if -100 < x < P + 100:
            ic = icon(kind, 9)
            im.paste(ic, (int(x - ic.width / 2), ground - ic.height + 4), ic)
    p = player(3, 7)
    sq = 1.0 if lift > 0 else 1 + abs(math.sin(k * 20)) * 0.04
    kit.paste_c(im, p, px, ground + 4 - lift, sq, 2 - sq)
    chip(d, 20, 20, f"SCORE {jumped * 10 + 40}", 38, WHITE)


# ------------------------------------------------------------------ Maze

MAZE = ["#########",
        "#S..#...#",
        "#.#.#.#.#",
        "#.#...#.#",
        "#.#####.#",
        "#...#...#",
        "###.#.#.#",
        "#.....#*#",
        "#########"]
PATH = [(1, 1), (1, 2), (1, 3), (1, 4), (1, 5), (2, 5), (3, 5), (3, 6), (3, 7), (4, 7), (5, 7), (5, 6), (5, 5),
        (6, 5), (7, 5), (7, 6), (7, 7)]


def g_maze(im, k):
    cs = P / 9
    lit = Image.new("RGB", (P, P), (238, 232, 210))
    d = ImageDraw.Draw(lit)
    for r, row in enumerate(MAZE):
        for c, ch in enumerate(row):
            x, y = c * cs, r * cs
            if ch == "#":
                d.rectangle((x, y, x + cs, y + cs), fill=(64, 78, 118))
                d.rectangle((x, y, x + cs, y + 10), fill=(96, 112, 156))
    st = icon("star", 7)
    lit.paste(st, (int(7.5 * cs - st.width / 2), int(7.5 * cs - st.height / 2)), st)
    pos = clamp(k / (GAMES[4][2] * 0.92)) * (len(PATH) - 1)
    i = int(pos)
    a, b = PATH[i], PATH[min(i + 1, len(PATH) - 1)]
    f = pos - i
    cx, cy = (lerp(a[0], b[0], f) + 0.5) * cs, (lerp(a[1], b[1], f) + 0.5) * cs
    dark = Image.new("RGB", (P, P), (14, 18, 34))
    dd = ImageDraw.Draw(dark)
    for (c, r) in PATH[:i + 1]:
        dd.rectangle((c * cs, r * cs, (c + 1) * cs, (r + 1) * cs), fill=(40, 46, 72))
    mask = Image.new("L", (P, P), 0)
    md = ImageDraw.Draw(mask)
    for rr, v in [(300, 70), (250, 140), (200, 210), (160, 255)]:
        md.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=v)
    view = Image.composite(lit, dark, mask)
    im.paste(view, (0, 0))
    p = player(4, 5)
    im.paste(p, (int(cx - p.width / 2), int(cy - p.height / 2 - 6)), p)
    if pos >= len(PATH) - 1:
        kit.outlined(im, TX["found"], P / 2, P / 2, 90, YELLOW)
    chip(ImageDraw.Draw(im), 20, 20, "0:21", 38, WHITE)


# ------------------------------------------------------------------ Snack Match

FOODS = ["apple", "fish", "cookie", "candy", "onigiri", "strawberry"]


def matches(g):
    found = set()
    for r in range(7):
        for c in range(7):
            if c <= 4 and g[r][c] == g[r][c + 1] == g[r][c + 2]:
                found |= {(r, c), (r, c + 1), (r, c + 2)}
            if r <= 4 and g[r][c] == g[r + 1][c] == g[r + 2][c]:
                found |= {(r, c), (r + 1, c), (r + 2, c)}
    return found


def collapse(g, gone, rnd):
    g = [row[:] for row in g]
    for c in range(7):
        col = [g[r][c] for r in range(7) if (r, c) not in gone]
        new = [rnd.choice(FOODS) for _ in range(7 - len(col))]
        for r, v in enumerate(new + col):
            g[r][c] = v
    return g


def build_match():
    for seed in range(500):
        rnd = random.Random(seed)
        g = [[rnd.choice(FOODS) for _ in range(7)] for _ in range(7)]
        # Move 1: swap (2,3) down into row 3, making three in a row at (3,1..3).
        g[3][1] = g[3][2] = g[2][3] = "fish"
        g[3][3] = "apple"
        # Move 2: swap (6,4) right into column 5, making three down at (4..6, 5).
        g[4][5] = g[5][5] = g[6][4] = "candy"
        g[6][5] = "cookie"
        if matches(g):
            continue
        g1 = [row[:] for row in g]
        g1[2][3], g1[3][3] = g1[3][3], g1[2][3]
        if matches(g1) != {(3, 1), (3, 2), (3, 3)}:
            continue
        g2 = collapse(g1, matches(g1), rnd)
        g3 = [row[:] for row in g2]
        g3[6][4], g3[6][5] = g3[6][5], g3[6][4]
        if matches(g3) != {(4, 5), (5, 5), (6, 5)}:
            continue
        g4 = collapse(g3, matches(g3), rnd)
        if matches(g2) or matches(g4):
            continue
        return [g, g1, g2, g3, g4]
    raise SystemExit("no snack grid")


SNACK = None


def g_snack(im, k):
    cs, off = 120, 30
    g0, g1, g2, g3, g4 = SNACK
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((off - 10, off - 10, off + 7 * cs + 10, off + 7 * cs + 10), 24, fill=(250, 246, 236), outline=INK, width=6)
    # Phases: swap 1 (0-0.2), clear (0.2-0.4), drop (0.4-0.55), swap 2 (0.6-0.8), clear (0.8-1.0), drop (1.0-1.15).
    if k < 0.2:
        grid, swap, clear, drop = g0, ((2, 3), (3, 3), k / 0.2), None, None
    elif k < 0.4:
        grid, swap, clear, drop = g1, None, ({(3, 1), (3, 2), (3, 3)}, (k - 0.2) / 0.2), None
    elif k < 0.6:
        grid, swap, clear, drop = g2, None, None, ({1, 2, 3}, 1, clamp((k - 0.4) / 0.15))
    elif k < 0.8:
        grid, swap, clear, drop = g2, ((6, 4), (6, 5), (k - 0.6) / 0.2), None, None
    elif k < 1.0:
        grid, swap, clear, drop = g3, None, ({(4, 5), (5, 5), (6, 5)}, (k - 0.8) / 0.2), None
    else:
        grid, swap, clear, drop = g4, None, None, ({5}, 3, clamp((k - 1.0) / 0.15))
    for r in range(7):
        for c in range(7):
            x, y = off + c * cs + cs / 2, off + r * cs + cs / 2
            s = 1.0
            if swap:
                (ar, ac), (br, bc), f = swap
                f = ease(f)
                if (r, c) == (ar, ac):
                    x, y = lerp(x, off + bc * cs + cs / 2, f), lerp(y, off + br * cs + cs / 2, f)
                elif (r, c) == (br, bc):
                    x, y = lerp(x, off + ac * cs + cs / 2, f), lerp(y, off + ar * cs + cs / 2, f)
            if clear and (r, c) in clear[0]:
                f = clear[1]
                s = 1 + 0.3 * math.sin(min(f, 0.5) * 2 * math.pi) if f < 0.5 else max(0.01, 1 - (f - 0.5) * 2)
                d.rounded_rectangle((x - 56, y - 56, x + 56, y + 56), 18, fill=(255, 236, 150))
            if drop and c in drop[0] and r < (3 if drop[1] == 1 else 7):
                fall = drop[1] * cs * (1 - ease(drop[2]))
                if drop[1] == 1 and r < 4:
                    y -= fall
                if drop[1] == 3 and r < 7:
                    y -= fall
            ic = icon(grid[r][c], 8)
            if s != 1:
                ic = ic.resize((max(1, int(ic.width * s)), max(1, int(ic.height * s))), Image.NEAREST)
            im.paste(ic, (int(x - ic.width / 2), int(y - ic.height / 2)), ic)
    for at, (x, y) in [(0.2, (off + 2.5 * cs, off + 3.5 * cs)), (0.8, (off + 5.5 * cs, off + 5.5 * cs))]:
        a = k - at
        if 0 <= a < 0.45:
            kit.outlined(im, "+60", x, y - a * 260, 70, YELLOW)
    p = player(5, 4)
    im.paste(p, (P - p.width - 10, P - p.height + 10), p)


# ------------------------------------------------------------------ Memory

MEM = ["cake", "fish", "star", "heart", "sushi", "donut", "apple", "candy", "cake", "fish", "star", "heart",
       "sushi", "donut", "apple", "candy"]
random.Random(3).shuffle(MEM)
FLIPS = []                                    # (card, at)
_seen = {}
for n, name in enumerate(MEM):
    _seen.setdefault(name, []).append(n)
for j, name in enumerate(["star", "heart"]):
    a, b = _seen[name]
    FLIPS += [(a, 0.08 + j * 0.45), (b, 0.25 + j * 0.45)]


def g_memory(im, k):
    d = ImageDraw.Draw(im)
    cs, gap = 190, 20
    off = (P - (4 * cs + 3 * gap)) / 2
    for n, name in enumerate(MEM):
        r, c = divmod(n, 4)
        x, y = off + c * (cs + gap), off + r * (cs + gap)
        flip = next((at for card, at in FLIPS if card == n), None)
        f = clamp((k - flip) / 0.14) if flip is not None else 0
        width = abs(math.cos(f * math.pi)) * cs
        face = f > 0.5
        matched = face and any(k > at + 0.2 for card, at in FLIPS if MEM[card] == name and at > flip) or \
            (face and any(at < flip and MEM[card] == name and k > flip + 0.2 for card, at in FLIPS))
        cx = x + cs / 2
        d.rounded_rectangle((cx - width / 2, y + 8, cx + width / 2, y + cs + 8), 22, fill=INK)
        fill = (255, 246, 214) if matched else (250, 246, 236) if face else LILAC
        d.rounded_rectangle((cx - width / 2, y, cx + width / 2, y + cs), 22, fill=fill, outline=YELLOW if matched else INK,
                            width=10 if matched else 6)
        if width > 40:
            if face:
                ic = icon(name, 10)
                ic = ic.resize((max(1, int(ic.width * width / cs)), ic.height), Image.NEAREST)
                im.paste(ic, (int(cx - ic.width / 2), int(y + cs / 2 - ic.height / 2)), ic)
            else:
                f2 = kit.font(80)
                q = "?"
                if width > 120:
                    d.text((cx - d.textlength(q, font=f2) / 2, y + cs / 2 - 60), q, font=f2, fill=WHITE)
    p = player(6, 4)
    im.paste(p, (int(P / 2 - p.width / 2 + math.sin(k * 8) * 300), P - p.height + 6), p)


# ------------------------------------------------------------------ Left or Right

def g_guess(im, k):
    d = ImageDraw.Draw(im)
    for j in range(5):
        h = icon("heart" if j < 2 or (j == 2 and k > 0.55) else "heart_empty", 8)
        im.paste(h, (int(P / 2 - 2.5 * 90 + j * 90 + 10), 40), h)
    ground = 640
    d.rectangle((0, ground, P, P), fill=(124, 203, 122))
    d.line((0, ground, P, ground), fill=INK, width=6)
    hop = clamp((k - 0.35) / 0.3)
    x = lerp(P / 2, P / 2 + 260, ease(hop))
    lift = math.sin(hop * math.pi) * 160
    kit.paste_c(im, player(7, 13), x, ground + 6 - lift)
    for side in (-1, 1):
        bx = P / 2 + side * 220
        press = side == 1 and 0.18 < k < 0.32
        fill = YELLOW if side == 1 and k > 0.18 else WHITE
        d.rounded_rectangle((bx - 150, 720 + 10, bx + 150, 860 + 10), 30, fill=INK)
        d.rounded_rectangle((bx - 150, 720 + (8 if press else 0), bx + 150, 860 + (8 if press else 0)), 30, fill=fill,
                            outline=INK, width=6)
        tri = [(bx + side * 40, 790), (bx - side * 30, 750), (bx - side * 30, 830)]
        d.polygon([(a, b + (8 if press else 0)) for a, b in tri], fill=INK)
    if 0.18 < k < 0.4:
        bx = P / 2 + 220
        r = 40 + (k - 0.18) * 400
        d.ellipse((bx - r, 790 - r, bx + r, 790 + r), outline=WHITE, width=8)
    if k > 0.55:
        kit.outlined(im, TX["right"], P / 2, 300, 90, YELLOW)


DRAW = [g_bounce, g_flutter, g_catch, g_hop, g_maze, g_snack, g_memory, g_guess]


# ------------------------------------------------------------------ frames

def framed(panel, scale=1.0, dx=0):
    im = kit.sky()
    d = ImageDraw.Draw(im)
    s = scale
    w = int(P * s)
    x0, y0 = int(W / 2 - w / 2 + dx), int(PY + P / 2 - w / 2)
    d.rounded_rectangle((x0 - 14, y0 - 14 + 16, x0 + w + 14, y0 + w + 14 + 16), 56, fill=(150, 180, 205))
    d.rounded_rectangle((x0 - 14, y0 - 14, x0 + w + 14, y0 + w + 14), 56, fill=INK)
    pi = panel if s == 1 else panel.resize((w, w), Image.BILINEAR)
    mask = Image.new("L", (w, w), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w, w), 44, fill=255)
    im.paste(pi, (x0, y0), mask)
    return im


def arcade(t):
    """All 8 games as tiles, like the app's arcade."""
    k = t - GRID_AT
    im = kit.sky()
    d = ImageDraw.Draw(im)
    tw, th, gap = 450, 200, 22
    x0 = W / 2 - tw - gap / 2
    y0 = 600
    for n, (title, _, _, (sp, hat), col) in enumerate(GAMES):
        r, c = divmod(n, 2)
        a = back((k - n * 0.07) / 0.25)
        if a <= 0:
            continue
        x, y = x0 + c * (tw + gap) + tw / 2, y0 + r * (th + gap) + th / 2
        w2, h2 = tw * a / 2, th * a / 2
        d.rounded_rectangle((x - w2, y - h2 + 10, x + w2, y + h2 + 10), 30, fill=INK)
        d.rounded_rectangle((x - w2, y - h2, x + w2, y + h2), 30, fill=col, outline=INK, width=7)
        if a > 0.8:
            f = kit.font(46)
            d.text((x - tw / 2 + 28, y - th / 2 + 22), title_of(n), font=f, fill=INK)
            p = kit.pet(sp, "happy", hat, 6)
            hop = abs(math.sin((k * 2.5 - n * 0.2) * math.pi)) * 14
            im.paste(p, (int(x + tw / 2 - p.width - 18), int(y + th / 2 - p.height - 8 - hop)), p)
            chip(d, x - tw / 2 + 26, y + th / 2 - 74, TX["win"], 28, WHITE)
    kit.words(im, t, GRID_AT + 0.1, *kit.parse(TX["g1"])[:1], 300, 120, kit.parse(TX["g1"])[1], 0.18)
    kit.words(im, t, GRID_AT + 0.5, *kit.parse(TX["g2"])[:1], 440, 120, kit.parse(TX["g2"])[1], 0.18)
    return im


def frame(i):
    t = i / FPS
    if t >= END_AT:
        return kit.end_card(t - END_AT, TX["end"][0], TX["end"][1], free=TX["end"][2], pets=
                            [kit.PETS[4], kit.PETS[2], kit.PETS[0], kit.PETS[3], kit.PETS[5]])
    if t >= GRID_AT:
        return arcade(t)
    n = max(j for j in range(8) if T0[j] <= t)
    k = t - T0[n]
    title, line, dur, _, col = GAMES[n]
    panel = panel_base()
    DRAW[n](panel, k)
    # Each game pops in; the last few frames slide out to the left.
    s = 0.86 + 0.14 * back(k / 0.22) if n else 1.0
    out = clamp((k - dur + 0.12) / 0.12)
    im = framed(panel, s, -ease(out) * W)
    if n == 0:
        kit.tiktok_box(im, TX["hook"], 90, 58 if kit.LANG == "en" else 52)
    else:
        kit.pill(im, TX["game"].format(n=n + 1), W / 2, 150, 40, fill=WHITE)
    kit.outlined(im, title_of(n), W / 2, 330 if n else 345, kit.fit(title_of(n), 112), col if col not in (SAGE, PEACH) else WHITE)
    words, strong = line_of(n)
    kit.words(im, t, T0[n] + 0.15, words, 460, 64, strong, 0.12)
    return im


def soundtrack():
    m = kit.Mix(LENGTH)
    prog = [(57, [69, 72, 76]), (53, [65, 69, 72]), (60, [67, 72, 76]), (55, [67, 71, 74])]
    m.music(0, GRID_AT, 140, prog, 0.9)
    m.music(GRID_AT, LENGTH, 140, [(60, [72, 76, 79]), (53, [69, 72, 77]), (55, [71, 74, 79]), (60, [72, 76, 79])], 1.0)
    for n, t in enumerate(T0):
        if n:
            m.whoosh(t - 0.05)
    _, _, events = BOUNCE
    for et, _, _, _, coin in events:
        m.add(et, kit.tone(kit.note(76 + (int(et * 10) % 5) * 2), 0.05, 0.12))
        if coin:
            m.coin(et + 0.02, 0.1)
    for j in range(5):
        m.add(T0[1] + 0.1 + j * 0.33, kit.tone(kit.note(79), 0.06, 0.08, slide=0.5))
    for j in range(6):
        m.add(T0[2] + 0.2 + j * 0.25, kit.tone(kit.note(84 + j), 0.05, 0.1))
    for ox, _ in HOP_OBS:
        m.add(T0[3] + (ox - 230 - 190) / 640, kit.tone(kit.note(72), 0.12, 0.1, slide=0.8))
    for j in range(8):
        m.add(T0[4] + j * 0.17, kit.tone(kit.note(60 + j * 2), 0.04, 0.06, kind="tri"))
    m.coin(T0[4] + GAMES[4][2] * 0.92)
    m.arp(T0[5] + 0.2, [79, 84, 88], 0.05, 0.12, dur=0.08)
    m.arp(T0[5] + 0.8, [81, 86, 90], 0.05, 0.12, dur=0.08)
    for card, at in FLIPS:
        m.add(T0[6] + at, kit.tone(600, 0.05, 0.06, kind="noise"))
    m.arp(T0[7] + 0.55, [76, 80, 83], 0.06, 0.12, dur=0.1)
    for n in range(8):
        m.pop(GRID_AT + n * 0.07, 72 + n * 2, 0.1)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)


def main():
    global BOUNCE, FLUTTER, CATCH, SNACK, TX
    BOUNCE = sim_bounce()
    FLUTTER = sim_flutter()
    CATCH = sim_catch()
    SNACK = build_match()
    out = sys.argv[1]
    if "--lang" in sys.argv:
        lang = sys.argv[sys.argv.index("--lang") + 1]
        kit.set_lang(lang)
        TX = TEXT[lang]
    if "--sheet" in sys.argv:
        times = [0.1, 1.0, 2.0, 2.9, 3.8, 4.6, 5.3, 6.3, 7.1, 7.8, 8.8, 9.3, 9.9, 10.7, 11.2, 11.9, 12.9, 13.8]
        kit.contact(frame, times, sys.argv[sys.argv.index("--sheet") + 1])
        return
    kit.render(out, LENGTH, frame, soundtrack())
    print(out)


if __name__ == "__main__":
    main()
