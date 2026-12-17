"""Reel 7: "gentle parenting my pixel cat". A tantrum with the app's scribble bubble, the Teach button,
and a calm, slightly embarrassed cat. Teach never makes a pet sad: that's the point."""
import math
from PIL import Image, ImageDraw
import kit, loc, cozy, fx
from kit import W, H, FPS, YELLOW, WHITE, INK, LILAC, MINT, ease, back, lerp, clamp

S = {
    "hook": {"en": "gentle parenting\nmy pixel cat", "ja": "ドットのねこを\nやさしく育ててみた", "ko": "픽셀 고양이\n다정하게 육아하기", "zh": "温柔养育\n我的像素猫",
             "es": "crianza respetuosa\ncon mi gato pixel", "pt": "criação com respeito\ndo meu gato pixel", "fr": "éducation bienveillante\npour mon chat pixel",
             "de": "sanfte Erziehung\nfür meine Pixel-Katze", "ar": "تربية لطيفة\nلقطتي البكسل"},
    "no": {"en": "*NO.", "ja": "*やだ。", "ko": "*싫어.", "zh": "*不要。", "es": "*NO.", "pt": "*NÃO.", "fr": "*NON.", "de": "*NEIN.", "ar": "*لا."},
    "want": {"en": "i don't *want to.", "ja": "*やりたく|ない！", "ko": "*하기 싫다고!", "zh": "我|*就不！", "es": "no *quiero.",
             "pt": "não *quero.", "fr": "j'ai pas *envie.", "de": "ich *will nicht.", "ar": "ما *أبغى."},
    "me": {"en": "me, a gentle parent:", "ja": "やさしい飼い主のわたし：", "ko": "다정한 보호자인 나:", "zh": "温柔的我：",
           "es": "yo, una madre respetuosa:", "pt": "eu, pai/mãe paciente:", "fr": "moi, parent bienveillant :",
           "de": "ich, ganz sanft:", "ar": "أنا، المربي اللطيف:"},
    "sorry": {"en": "...*sorry.", "ja": "…*ごめん。", "ko": "...*미안.", "zh": "…*对不起。", "es": "...*perdón.", "pt": "...*desculpa.",
              "fr": "...*pardon.", "de": "...*sorry.", "ar": "...*آسف."},
    "hugs": {"en": "*hugs?", "ja": "*ぎゅー|して？", "ko": "*안아줄래?", "zh": "*抱抱？", "es": "¿*abrazo?", "pt": "*abraço?",
             "fr": "*câlin ?", "de": "*Umarmung?", "ar": "*حضن؟"},
    "never": {"en": "Teach never makes it sad", "ja": "しつけで悲しくなることはない", "ko": "가르치기는 펫을 슬프게 하지 않아요",
              "zh": "教导从不会让它难过", "es": "Enseñar nunca la pone triste", "pt": "Educar nunca deixa ele triste",
              "fr": "Éduquer ne le rend jamais triste", "de": "Erziehen macht es nie traurig", "ar": "التعليم لا يحزنه أبدًا"},
    "works": {"en": "it *works.", "ja": "*効果|あり。", "ko": "*효과 있음.", "zh": "*真的有用。", "es": "*funciona.", "pt": "*funciona.",
              "fr": "ça *marche.", "de": "es *funktioniert.", "ar": "*تنفع."},
    "end1": {"en": "Raise a well-behaved pixel pet.", "ja": "おりこうなドットペットを育てよう。", "ko": "착한 픽셀 펫으로 키워 보세요.",
             "zh": "养一只乖巧的像素宠物。", "es": "Cría una mascota pixel educada.", "pt": "Crie um pet em pixel bem-comportado.",
             "fr": "Élève un animal pixel bien sage.", "de": "Zieh ein braves Pixel-Tier groß.", "ar": "ربِّ حيوان بكسل مؤدب."},
    "end2": {"en": "Good manners help it live longer.", "ja": "おぎょうぎが良いと長生きするよ。", "ko": "예절이 좋으면 더 오래 살아요.",
             "zh": "有礼貌的宠物更长寿。", "es": "Los buenos modales alargan su vida.", "pt": "Bons modos ajudam a viver mais.",
             "fr": "Les bonnes manières l'aident à vivre plus longtemps.", "de": "Gute Manieren lassen es länger leben.",
             "ar": "الأدب يطيل عمره."},
}

SP, HAT = "cat", "hat_crown"
ME = 3.2
TEACH = 4.4                       # the button
CALM = TEACH + 0.75
END_AT = 11.6
LENGTH = END_AT + 3.0
SHEET = [0.3, 0.8, 1.4, 2.2, 3.0, 3.5, 4.6, 5.0, 5.3, 5.8, 6.5, 7.2, 7.9, 8.6, 9.4, 10.4, 11.2, 13.0]
TALK = None
BASE = None


def setup():
    global TALK, BASE
    BASE = BASE or cozy.room_base()
    TALK = cozy.Talk(loc.talk(S, [(0.5, "no", "sad"), (1.4, "want", "sad"), (CALM + 0.9, "sorry", "sad"),
                                  (CALM + 2.3, "hugs", "happy"), (9.9, "works", "happy")]), END_AT,
                     hide=lambda t: ME <= t < CALM + 0.6)


def frame(i):
    t = i / FPS
    if t >= END_AT:
        return kit.end_card(t - END_AT, loc.tr(S, "end1"), loc.tr(S, "end2"), free=loc.free(),
                            pets=[("cat", "hat_crown"), ("bear", "hat_beanie"), ("chick", "hat_flower"), ("rabbit", "hat_bow"),
                                  ("unicorn", None)])
    im = cozy.room(t, BASE)
    tantrum = t < CALM
    x = W / 2
    lift, sx, sy = cozy.drop_in(t)
    mood = TALK.mood(t, "sad" if tantrum else "happy")
    flip = False
    if tantrum and t > 0.4:
        x += math.sin(t * 40) * 14                     # shaking with rage
        if 2.4 <= t < ME:                              # stomp stomp
            lift = abs(math.sin((t - 2.4) * math.pi * 4)) * 60
    if CALM <= t < CALM + 0.4:
        k = (t - CALM) / 0.4
        sx, sy = 1 + 0.15 * math.sin(k * math.pi), 1 - 0.1 * math.sin(k * math.pi)
    if CALM + 0.9 <= t < CALM + 2.3:
        flip = True                                    # shy: looks away
    if t >= CALM + 2.3:
        lift = abs(math.sin((t - CALM - 2.3) * math.pi * 1.6)) * 30
    if lift < 5:
        tx, ty = TALK.squash(t)
        sx, sy = sx * tx, sy * ty
    if tantrum:
        ov = Image.new("RGBA", (W, H), (150, 100, 220, 50))
        im.paste(ov, (0, 0), ov)
    cozy.put_pet(im, kit.pet(SP, mood, HAT, 30), x, lift, sx, sy, flip=flip)
    cozy.dust(im, t, x)
    if 0.4 <= t < CALM:
        fx.scribble(im, W / 2 + 270, cozy.GROUND - 620, t, 130)
        for k, (dx, dy) in enumerate([(-330, -420), (320, -260)]):
            if (int(t * 5) + k) % 2:
                fx.icon_at(im, "bang", x + dx, cozy.GROUND + dy, 10)
    if CALM <= t:
        if t < CALM + 1.4:
            k = t - CALM
            for j in range(6):
                a = j * math.tau / 6 + k
                fx.icon_at(im, "heart", W / 2 + math.cos(a) * 340 * min(1, k * 3), cozy.GROUND - 250 + math.sin(a) * 260 * min(1, k * 3), 8)
        if t >= CALM + 2.3:
            cozy.sparkles(im, t, [(W / 2 - 330, 900), (W / 2 + 300, 820), (W / 2 - 220, 1180), (W / 2 + 330, 1200)])
    z = 1.0
    if 1.4 <= t < ME:
        z = lerp(1.0, 1.2, ease((t - 1.4) / 0.3))
    if CALM + 0.9 <= t < CALM + 2.3:
        z = lerp(1.0, 1.3, ease((t - CALM - 0.9) / 0.3))
    im = cozy.camera(im, t, z, W / 2, cozy.GROUND - 330, 8 if 0.5 <= t < 0.7 else 0)
    if ME <= t < CALM + 0.6:
        txt = loc.tr(S, "me")
        kit.tiktok_box(im, [txt], 300, kit.fit(txt, 64, 900))
    if TEACH <= t < CALM + 0.3:
        fx.app_button(im, t, TEACH, loc.app("teach"), "teach", W / 2, 1650, 0.55, LILAC)
    if CALM <= t < CALM + 0.15:
        im = cozy.flash(im, (t - CALM) / 0.15, 0.6)
    if CALM + 0.1 <= t < CALM + 2.2:
        lab = loc.app("calm")
        kit.pill(im, lab, W / 2, 1700, kit.fit(lab, 50, 880), fill=MINT)
    if CALM + 2.4 <= t < 9.8:
        lab = loc.tr(S, "never")
        kit.pill(im, lab, W / 2, 1700, kit.fit(lab, 50, 880), fill=YELLOW)
    TALK.draw(im, t, 500, 118)
    if t < ME - 0.1:
        kit.tiktok_box(im, loc.tr(S, "hook").split("\n"), 150, 50)
    return im


def audio():
    m = kit.Mix(LENGTH)
    angry = [(52, [64, 67, 70]), (52, [64, 67, 71])]
    m.music(0.3, ME, 150, angry, 0.8)
    TALK.voice(m, 74)
    m.thud(0.35)
    for j in range(4):
        m.thud(2.4 + j * 0.25, 0.25)
    m.whoosh(TEACH)
    m.add(TEACH + 0.55, kit.tone(kit.note(88), 0.06, 0.2))
    m.arp(CALM, [79, 84, 88, 91], 0.08, 0.1, kind="tri", dur=0.3)
    soft = [(60, [67, 72, 76]), (65, [69, 72, 77]), (57, [69, 72, 76]), (67, [71, 74, 79])]
    m.music(CALM + 0.4, END_AT, 96, soft, 0.7)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)
