"""Reel 5: "my pet when it has a tiny cold". The fox's deathbed speech over a sad violin, the cat
peeking in for the hats, then one Medicine tap and "I'M BACK"."""
import math
from PIL import Image, ImageDraw, ImageOps
import kit, loc, cozy, fx
from kit import W, H, FPS, YELLOW, WHITE, INK, PINK, ease, back, lerp, clamp

S = {
    "hook": {"en": "my pet when it has\na tiny cold", "ja": "ちょっと風邪ひいた\nときのペット", "ko": "감기 살짝 걸린\n우리 펫", "zh": "我的宠物\n得了个小感冒",
             "es": "mi mascota cuando tiene\nun resfriadito", "pt": "meu pet quando pega\num resfriadinho", "fr": "mon animal quand il a\nun petit rhume",
             "de": "mein Tier mit\neiner kleinen Erkältung", "ar": "حيواني لما\nيصيبه زكام بسيط"},
    "cough": {"en": "*cough.", "ja": "*ごほっ。", "ko": "*콜록.", "zh": "*咳咳。", "es": "*cof.", "pt": "*cof.", "fr": "*kof.", "de": "*hust.",
              "ar": "*كح."},
    "time": {"en": "i don't have much *time.", "ja": "もう|*長くない…", "ko": "나 *얼마 안 남았어.", "zh": "我|*时日无多了…",
             "es": "no me queda mucho *tiempo.", "pt": "não tenho muito *tempo.", "fr": "il me reste peu de *temps.",
             "de": "ich hab nicht mehr viel *Zeit.", "ar": "ما باقي لي *وقت."},
    "story": {"en": "tell my *story.", "ja": "*わたしの物語を|伝えて。", "ko": "내 *이야기를 전해줘.", "zh": "把我的|*故事|传下去。",
              "es": "cuenta mi *historia.", "pt": "conte minha *história.", "fr": "raconte mon *histoire.", "de": "erzähl meine *Geschichte.",
              "ar": "احكِ *قصتي."},
    "hats": {"en": "give my hats to the *cat.", "ja": "帽子は|*ねこに|あげて。", "ko": "내 모자는 *고양이 줘.", "zh": "我的帽子|都给|*猫咪。",
             "es": "dale mis sombreros al *gato.", "pt": "dá meus chapéus pro *gato.", "fr": "donne mes chapeaux au *chat.",
             "de": "gib meine Hüte der *Katze.", "ar": "أعطِ قبعاتي *للقطة."},
    "bye": {"en": "goodbye, *world.", "ja": "*さよなら、|世界。", "ko": "*안녕, 세상아.", "zh": "*永别了，|世界。", "es": "adiós, *mundo.",
            "pt": "adeus, *mundo.", "fr": "adieu, *monde.", "de": "leb wohl, *Welt.", "ar": "وداعًا *يا عالم."},
    "cold": {"en": "(it's a cold.)", "ja": "（ただの風邪です）", "ko": "(그냥 감기임)", "zh": "（只是感冒而已）", "es": "(es un resfriado.)",
             "pt": "(é só um resfriado.)", "fr": "(c'est un rhume.)", "de": "(es ist eine Erkältung.)", "ar": "(إنه مجرد زكام.)"},
    "back": {"en": "I'M *BACK.", "ja": "*復活！", "ko": "*부활!", "zh": "*我回来了！", "es": "¡*VOLVÍ!", "pt": "*VOLTEI!", "fr": "*JE SUIS DE RETOUR.",
             "de": "ICH BIN *ZURÜCK.", "ar": "*رجعت!"},
    "better": {"en": "better than *ever.", "ja": "*前より|元気。", "ko": "*그 어느 때보다 쌩쌩.", "zh": "*比以前|还好。",
               "es": "mejor que *nunca.", "pt": "melhor do que *nunca.", "fr": "en pleine *forme.", "de": "besser als *je zuvor.",
               "ar": "أحسن من *أي وقت."},
    "yes": {"en": "...yes.", "ja": "…やった。", "ko": "...좋아.", "zh": "…好耶。", "es": "...sí.", "pt": "...sim.", "fr": "...oui.",
            "de": "...ja.", "ar": "...أيوه."},
    "end1": {"en": "Look after a tiny pixel pet.", "ja": "小さなドットペットのお世話をしよう。", "ko": "작은 픽셀 펫을 돌봐 주세요.",
             "zh": "照顾一只小小的像素宠物。", "es": "Cuida a una pequeña mascota pixel.", "pt": "Cuide de um pequeno pet em pixel.",
             "fr": "Prends soin d'un petit animal pixel.", "de": "Kümmere dich um ein kleines Pixel-Tier.", "ar": "اعتنِ بحيوان بكسل صغير."},
    "end2": {"en": "Drama included.", "ja": "ドラマつき。", "ko": "드라마는 덤.", "zh": "附赠戏精属性。", "es": "Drama incluido.",
             "pt": "Drama incluso.", "fr": "Drame inclus.", "de": "Drama inklusive.", "ar": "الدراما مجانًا."},
}

SP, HAT = "fox", "hat_witch"
CAT_IN = (4.2, 5.6)
BYE = 5.6
CARD = 7.0
MED = 8.0                          # the Medicine button
PILL = MED + 0.6
BACK = PILL + 0.7
END_AT = 12.8
LENGTH = END_AT + 3.0
SHEET = [0.3, 1.0, 1.8, 2.8, 3.6, 4.4, 5.0, 5.8, 6.6, 7.3, 8.3, 8.8, 9.2, 9.5, 10.0, 10.8, 12.0, 14.5]
TALK = None
BASE = None


def setup():
    global TALK, BASE
    BASE = BASE or cozy.room_base()
    TALK = cozy.Talk(loc.talk(S, [(0.5, "cough", "sick"), (1.3, "time", "sick"), (2.8, "story", "sad"), (3.9, "hats", "sick"),
                                  (BYE, "bye", "sad"), (BACK + 0.05, "back", "happy"), (BACK + 1.3, "better", "happy")]),
                     END_AT, hide=lambda t: CARD <= t < BACK)


def frame(i):
    t = i / FPS
    if t >= END_AT:
        return kit.end_card(t - END_AT, loc.tr(S, "end1"), loc.tr(S, "end2"), free=loc.free(),
                            pets=[("fox", "hat_witch"), ("cat", "hat_crown"), ("rabbit", "hat_bow"), ("penguin", "hat_santa"),
                                  ("dog", "hat_cap")])
    im = cozy.room(t, BASE)
    sad = t < BACK
    if sad:
        im = fx.night(im, 0.45, (40, 50, 90))
    x = W / 2
    mood = TALK.mood(t, "sick")
    lift, sx, sy = 0.0, 1.0, 1.0
    if t < BACK:
        b = math.sin(t * 1.8) * 0.02
        sx, sy = 1.04 + b, 0.94 - b                # slumped
        if BYE <= t < CARD:                         # faints
            k = ease((t - BYE) / 0.6)
            sx, sy = 1 + 0.25 * k, 1 - 0.45 * k
            mood = "sick"
    if PILL + 0.25 <= t < BACK:
        mood = "eat"
    if t >= BACK:
        k = t - BACK
        lift = abs(math.sin(k * math.pi * 2.2)) * 120 if k < 1.0 else abs(math.sin(k * math.pi * 1.6)) * 30
        mood = TALK.mood(t, "happy")
    if lift < 5:
        tx, ty = TALK.squash(t)
        sx, sy = sx * tx, sy * ty
    # A wet towel on its head while it's sick.
    if t < BACK:
        cozy.put_pet(im, kit.pet(SP, mood, None, 30), x, lift, sx, sy)
        d = ImageDraw.Draw(im)
        top = cozy.GROUND + 10 - 16 * 30 * sy + 40
        d.rectangle((x - 140, top + 10, x + 140, top + 70), fill=(230, 240, 255), outline=INK, width=8)
        fx.icon_at(im, "thermo", x + 260, cozy.GROUND - 300, 10)
    else:
        cozy.put_pet(im, kit.pet(SP, mood, HAT, 30), x, lift, sx, sy)
    # The cat peeks in from the right edge when the hats come up.
    if CAT_IN[0] <= t < CAT_IN[1] + 0.4:
        k = clamp((t - CAT_IN[0]) / 0.3) - clamp((t - CAT_IN[1]) / 0.3)
        cx = W + 120 - ease(k) * 330
        cat = kit.pet("cat", "happy", "hat_crown", 18)
        kit.paste_c(im, cat, cx, cozy.GROUND + 10)
        if t >= CAT_IN[0] + 0.5:
            ws = [loc.tr(S, "yes")]
            kit.outlined(im, ws[0], cx - 40, cozy.GROUND - 470, 72, YELLOW)
    # Its ghost drifts up for the goodbye.
    if BYE + 0.3 <= t < CARD + 0.5:
        k = t - BYE - 0.3
        fx.icon_at(im, "ghost", x + math.sin(k * 3) * 60, cozy.GROUND - 450 - k * 160, 13)
    if PILL <= t < PILL + 0.5:
        k = (t - PILL) / 0.25
        y = lerp(-100, cozy.GROUND - 260, min(1, k * k))
        fx.icon_at(im, "pill", x, y, 14)
    if t >= BACK:
        cozy.sparkles(im, t, [(W / 2 - 330, 900), (W / 2 + 300, 820), (W / 2 - 220, 1180), (W / 2 + 330, 1200)])
    z = 1.0
    if 1.3 <= t < BYE:
        z = lerp(1.0, 1.35, ease((t - 1.3) / 4.0))
    elif BYE <= t < CARD:
        z = 1.35
    elif t >= BACK:
        z = lerp(1.35, 1.0, ease((t - BACK) / 0.25))
    im = cozy.camera(im, t, z, W / 2, cozy.GROUND - 300, 14 if BACK <= t < BACK + 0.2 else 0)
    if CARD <= t < MED:
        im = ImageOps.grayscale(im).convert("RGB")
        txt = loc.tr(S, "cold")
        kit.tiktok_box(im, [txt], 860, kit.fit(txt, 64, 860))
    if MED <= t < BACK:
        fx.app_button(im, t, MED, loc.app("medicine"), "pill", W / 2, 1650, 0.55, PINK)
    if BACK <= t < BACK + 0.15:
        im = cozy.flash(im, (t - BACK) / 0.15, 0.8)
    TALK.draw(im, t, 500, 118)
    if t < 2.7:
        kit.tiktok_box(im, loc.tr(S, "hook").split("\n"), 150, 50)
    return im


def audio():
    m = kit.Mix(LENGTH)
    # A sad violin: slow sine melody in A minor.
    mel = [(0.4, 76, 1.0), (1.4, 74, 0.6), (2.0, 72, 0.8), (2.8, 71, 1.0), (3.8, 72, 0.6), (4.4, 69, 1.2), (5.6, 68, 1.4)]
    for at, n, d in mel:
        m.add(at, kit.tone(kit.note(n), d, 0.12, kind="sine"))
        m.add(at, kit.tone(kit.note(n - 12), d, 0.06, kind="tri"))
    TALK.voice(m, 66)
    for j in range(3):
        m.add(0.5 + j * 0.12, kit.tone(300, 0.06, 0.12, kind="noise"))
    m.pop(CAT_IN[0] + 0.5, 86)
    m.add(CARD, kit.tone(900, 0.3, 0.16, kind="noise", slide=-0.8))
    m.whoosh(MED)
    m.add(MED + 0.55, kit.tone(kit.note(88), 0.06, 0.2))
    m.add(PILL + 0.25, kit.tone(kit.note(80), 0.1, 0.16, slide=0.8))
    m.fanfare(BACK, 0.18)
    m.music(BACK, END_AT, 140, [(60, [72, 76, 79]), (65, [72, 77, 81]), (67, [71, 74, 79]), (60, [72, 76, 79])], 1.0)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)
