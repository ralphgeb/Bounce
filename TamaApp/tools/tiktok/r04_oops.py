"""Reel 4: the penguin's main-character moment goes wrong: a poop, a record-scratch freeze frame,
denial, the Clean button, and "we never speak of this"."""
import math
from PIL import Image, ImageDraw, ImageOps
import kit, loc, cozy, fx
from kit import W, H, FPS, YELLOW, WHITE, INK, ease, back, lerp, clamp

S = {
    "hook": {"en": "POV: your pet's most\nembarrassing moment", "ja": "ペットの人生で\nいちばん恥ずかしい瞬間", "ko": "우리 펫\n인생 최대 흑역사", "zh": "宠物这辈子\n最尴尬的瞬间",
             "es": "POV: el momento más\nvergonzoso de tu mascota", "pt": "POV: o momento mais\nvergonhoso do seu pet",
             "fr": "POV : le moment le plus\ngênant de ton animal", "de": "POV: der peinlichste Moment\ndeines Tiers",
             "ar": "أكثر لحظة محرجة\nفي حياة حيوانك"},
    "hello": {"en": "*hello.", "ja": "*ごきげんよう。", "ko": "*안녕하신가.", "zh": "*你好。", "es": "*hola.", "pt": "*olá.",
              "fr": "*bonjour.", "de": "*hallo.", "ar": "*مرحبًا."},
    "gorgeous": {"en": "main character *energy.", "ja": "*主人公|オーラ。", "ko": "*주인공 아우라.", "zh": "*主角|光环。",
                 "es": "energía de *protagonista.", "pt": "energia de *protagonista.", "fr": "énergie de *personnage principal.",
                 "de": "*Hauptfiguren-Energie.", "ar": "طاقة *البطل."},
    "oops": {"en": "...*oops.", "ja": "…*あっ。", "ko": "...*앗.", "zh": "…*糟了。", "es": "...*ups.", "pt": "...*opa.", "fr": "...*oups.",
             "de": "...*hoppla.", "ar": "...*أوبس."},
    "look": {"en": "don't *look.", "ja": "*見ないで。", "ko": "*보지 마.", "zh": "*别看。", "es": "no *mires.", "pt": "não *olha.",
             "fr": "*regarde pas.", "de": "nicht *hinsehen.", "ar": "*لا تطالع."},
    "fish": {"en": "it was the *fish.", "ja": "*魚の|せい。", "ko": "*생선 때문이야.", "zh": "都怪|*那条鱼。", "es": "fue el *pescado.",
             "pt": "foi o *peixe.", "fr": "c'est le *poisson.", "de": "das war der *Fisch.", "ar": "السبب *السمكة."},
    "fresh": {"en": "*fresh.", "ja": "*ピカピカ。", "ko": "*상쾌.", "zh": "*焕然一新。", "es": "*impecable.", "pt": "*novinho.",
              "fr": "*tout propre.", "de": "*frisch.", "ar": "*نظيف."},
    "never": {"en": "we never speak of *this.", "ja": "*このことは|二度と|言わないで。", "ko": "*이 일은 비밀이야.", "zh": "*这件事|永远|别提。",
              "es": "nunca hablaremos de *esto.", "pt": "a gente nunca fala *disso.", "fr": "on n'en parle *jamais.",
              "de": "wir reden *nie darüber.", "ar": "لن نتكلم عن *هذا أبدًا."},
    "end1": {"en": "Clean up. Cuddle. Repeat.", "ja": "おそうじ、なでなで、くりかえし。", "ko": "치우고, 쓰다듬고, 반복.", "zh": "打扫、抱抱、循环。",
             "es": "Limpia. Mima. Repite.", "pt": "Limpe. Abrace. Repita.", "fr": "Nettoie. Câline. Recommence.",
             "de": "Putzen. Kuscheln. Wiederholen.", "ar": "نظّف. دلّل. كرّر."},
    "end2": {"en": "A tiny pixel pet with big feelings.", "ja": "小さなドットペット、大きな気持ち。", "ko": "작은 픽셀 펫, 큰 감정.",
             "zh": "小小像素宠物，大大的情绪。", "es": "Una mascota pixel con grandes sentimientos.", "pt": "Um pet pequenininho com grandes sentimentos.",
             "fr": "Un petit animal pixel aux grands sentiments.", "de": "Ein kleines Pixel-Tier mit großen Gefühlen.",
             "ar": "حيوان بكسل صغير بمشاعر كبيرة."},
}

SP, HAT = "penguin", "hat_tophat"
PLOP = 2.9
FREEZE = (PLOP + 0.15, PLOP + 1.3)
CLEAN = 6.9                      # the button pops up
WIPE = (CLEAN + 0.6, CLEAN + 1.15)
END_AT = 11.6
LENGTH = END_AT + 3.0
SHEET = [0.3, 0.8, 1.5, 2.4, 2.95, 3.3, 4.0, 4.6, 5.3, 6.3, 7.1, 7.5, 7.8, 8.3, 8.9, 9.6, 10.6, 13.0]
POOP_X = W / 2 + 250
TALK = None
BASE = None


def setup():
    global TALK, BASE
    BASE = BASE or cozy.room_base()
    TALK = cozy.Talk(loc.talk(S, [(0.45, "hello", "happy"), (1.35, "gorgeous", "happy"), (FREEZE[0] + 0.15, "oops", "sad"),
                                  (4.4, "look", "sad"), (5.6, "fish", "idle"), (WIPE[1] + 0.15, "fresh", "happy"),
                                  (9.6, "never", "idle")]), END_AT, hide=lambda t: CLEAN <= t < WIPE[1])


def spotlight(im, a):
    ov = Image.new("RGBA", (W, H), (10, 10, 30, int(150 * a)))
    od = ImageDraw.Draw(ov)
    od.polygon([(W / 2 - 120, 0), (W / 2 + 120, 0), (W / 2 + 380, cozy.GROUND + 40), (W / 2 - 380, cozy.GROUND + 40)],
               fill=(255, 240, 200, int(40 * a)))
    od.ellipse((W / 2 - 390, cozy.GROUND - 40, W / 2 + 390, cozy.GROUND + 80), fill=(255, 240, 200, int(50 * a)))
    im.paste(ov, (0, 0), ov)


def poop(im, t):
    if t < PLOP or t >= WIPE[0] + (WIPE[1] - WIPE[0]) * 0.6:
        return
    a = t - PLOP
    s = back(a / 0.2, 3)
    fx.icon_at(im, "poop", POOP_X, cozy.GROUND - 70, 14, s)
    d = ImageDraw.Draw(im)
    for j in range(3):                     # wavy stink lines
        x = POOP_X - 70 + j * 70
        pts = [(x + math.sin(t * 6 + y / 30 + j) * 14, cozy.GROUND - 200 - y) for y in range(0, 140, 10)]
        d.line(pts, fill=(150, 190, 110), width=10)
    for k in range(3):                     # flies
        ang = t * 5 + k * 2.1
        fxp, fyp = POOP_X + math.cos(ang) * 110, cozy.GROUND - 260 + math.sin(ang * 1.3) * 50
        d.rectangle((fxp - 7, fyp - 7, fxp + 7, fyp + 7), fill=INK)


def scene(t):
    im = cozy.room(t, BASE)
    if t < PLOP:
        spotlight(im, clamp(t / 0.4))
    x = W / 2
    lift, sx, sy = cozy.drop_in(t)
    mood = TALK.mood(t, "happy")
    if 1.35 <= t < PLOP:                         # strut: slides side to side on the beat
        x = W / 2 + math.sin((t - 1.35) * math.pi * 2.2) * 120
    if PLOP <= t < PLOP + 0.2:
        sy = 1 - 0.18 * math.sin((t - PLOP) / 0.2 * math.pi)
    flip = 4.4 <= t < 5.6                     # turns away: "don't look."
    if lift < 5:
        tx, ty = TALK.squash(t)
        sx, sy = sx * tx, sy * ty
    poop(im, t)
    cozy.put_pet(im, kit.pet(SP, mood, HAT, 30), x, lift, sx, sy, flip=flip)
    cozy.dust(im, t, x)
    if WIPE[0] <= t < WIPE[1] + 0.6:             # a sparkle wave sweeps the floor
        k = (t - WIPE[0]) / (WIPE[1] - WIPE[0])
        wx = lerp(-200, W + 200, k)
        ov = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(ov).rectangle((wx - 160, cozy.GROUND - 380, wx + 160, cozy.GROUND + 60), fill=(200, 240, 255, 120))
        im.paste(ov, (0, 0), ov)
        for j in range(6):
            fx.icon_at(im, "sparkle", wx - 120 + (j % 3) * 120, cozy.GROUND - 320 + (j // 3) * 200, 9)
    if t >= WIPE[1]:
        cozy.sparkles(im, t, [(W / 2 - 330, 900), (W / 2 + 300, 820), (W / 2 - 220, 1180), (W / 2 + 330, 1200)])
    return im


def frame(i):
    t = i / FPS
    if t >= END_AT:
        return kit.end_card(t - END_AT, loc.tr(S, "end1"), loc.tr(S, "end2"), free=loc.free(),
                            pets=[("penguin", "hat_tophat"), ("chick", "hat_flower"), ("dog", "hat_cap"), ("cat", "hat_crown"),
                                  ("bear", "hat_beanie")])
    frozen = FREEZE[0] <= t < FREEZE[1]
    im = scene(FREEZE[0] if frozen else t)
    z, cx, cy = 1.0, W / 2, cozy.GROUND - 330
    if 1.35 <= t < PLOP:
        z = lerp(1.0, 1.25, ease((t - 1.35) / 0.3))
    elif PLOP <= t < FREEZE[0]:
        z = 1.25
    elif frozen:
        z, cx, cy = 1.5, (W / 2 + POOP_X) / 2, cozy.GROUND - 250
    elif 4.4 <= t < 6.8:
        z = lerp(1.15, 1.3, (t - 4.4) / 2.4)
    im = cozy.camera(im, t, z, cx, cy, 10 if PLOP <= t < PLOP + 0.15 else 0)
    if frozen:
        g = ImageOps.grayscale(im).convert("RGB")
        im = Image.blend(g, Image.new("RGB", (W, H), (255, 220, 120)), 0.18)
        d = ImageDraw.Draw(im)
        d.rectangle((0, 0, W, 120), fill=(0, 0, 0))
        d.rectangle((0, H - 120, W, H), fill=(0, 0, 0))
    if CLEAN <= t < WIPE[1] + 0.3:
        fx.app_button(im, t, CLEAN, loc.app("clean"), "sponge", W / 2, 1650, 0.6, (140, 220, 255))
    TALK.draw(im, t, 520, 118)
    if t < PLOP:
        kit.tiktok_box(im, loc.tr(S, "hook").split("\n"), 150, 50)
    return im


def audio():
    m = kit.Mix(LENGTH)
    strut = [(57, [69, 72, 76]), (62, [69, 74, 77]), (64, [68, 71, 76]), (57, [69, 72, 76])]
    m.music(0, FREEZE[0], 120, strut, 0.9)
    TALK.voice(m, 70)
    m.thud(0.35)
    m.add(PLOP, kit.tone(kit.note(60), 0.25, 0.25, kind="tri", slide=-0.6))        # plop
    m.add(FREEZE[0], kit.tone(900, 0.35, 0.18, kind="noise", slide=-0.8))           # record scratch
    m.add(FREEZE[0] + 0.12, kit.tone(500, 0.2, 0.14, kind="noise", slide=0.9))
    m.music(FREEZE[1], CLEAN, 90, [(45, [64, 67, 72]), (50, [65, 69, 72])], 0.5, drums=False)
    m.whoosh(CLEAN)
    m.add(CLEAN + 0.6, kit.tone(kit.note(88), 0.06, 0.2))
    m.whoosh(WIPE[0], vol=0.12)
    m.arp(WIPE[1], [84, 88, 91, 96, 100], 0.06, 0.1, dur=0.1)
    m.music(WIPE[1], END_AT, 120, strut, 0.8)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)
