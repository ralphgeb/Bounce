"""Reel 3: "POV: it's 2am and your pet catches you on your phone". The bear wakes up in the dark room,
lit by your screen, tells you off, switches you off like an old TV, and goes back to sleep."""
import math
from PIL import Image, ImageDraw
import kit, loc, cozy, fx
from kit import W, H, FPS, YELLOW, WHITE, ease, back, lerp, clamp

S = {
    "hook": {"en": "POV: it's 2am and your pet\ncatches you on your phone", "ja": "深夜2時、スマホを見てたら\nペットに見つかった",
             "ko": "새벽 2시에 폰 하다가\n펫한테 걸림", "zh": "凌晨2点玩手机\n被宠物抓包", "es": "POV: son las 2am y tu mascota\nte pilla con el móvil",
             "pt": "POV: são 2h e seu pet\nte pega no celular", "fr": "POV : il est 2h et ton animal\nte surprend sur ton tel",
             "de": "POV: 2 Uhr nachts und dein Tier\nerwischt dich am Handy", "ar": "الساعة 2 فجرًا\nوحيوانك يمسكك على الجوال"},
    "phone": {"en": "is that a *phone?", "ja": "それ…|*スマホ？", "ko": "그거 *폰이야?", "zh": "那是…|*手机？",
              "es": "¿eso es un *móvil?", "pt": "isso é um *celular?", "fr": "c'est un *téléphone ?", "de": "ist das ein *Handy?",
              "ar": "هذا *جوال؟"},
    "two": {"en": "it's *2am.", "ja": "*深夜2時|だよ。", "ko": "*새벽 2시야.", "zh": "现在是|*凌晨2点。", "es": "son las *2am.",
            "pt": "são *2h.", "fr": "il est *2h.", "de": "es ist *2 Uhr.", "ar": "الساعة *2 فجرًا."},
    "school": {"en": "you have *school.", "ja": "明日|*学校|でしょ。", "ko": "내일 *학교 가야지.", "zh": "明天还要|*上学。",
               "es": "mañana hay *clase.", "pt": "amanhã tem *aula.", "fr": "t'as *cours demain.", "de": "du hast *Schule.",
               "ar": "عندك *مدرسة."},
    "sleep": {"en": "*GO. *TO. *SLEEP.", "ja": "*はやく|*寝な|*さい。", "ko": "*당장. *가서. *자.", "zh": "*马上|*给我|*睡觉。",
              "es": "*A. *DOR. *MIR.", "pt": "*VAI. *DOR. *MIR.", "fr": "*VA. *TE. *COUCHER.", "de": "*GEH. *JETZT. *SCHLAFEN.",
              "ar": "*روح. *نام. *الحين."},
    "night": {"en": "goodnight *bestie", "ja": "おやすみ、|*親友", "ko": "잘 자 *베프야", "zh": "晚安|*宝", "es": "buenas noches *bestie",
              "pt": "boa noite *bestie", "fr": "bonne nuit *bestie", "de": "gute Nacht *bestie", "ar": "تصبح على خير *يا صاحبي"},
    "still": {"en": "(we both know you're still scrolling)", "ja": "（どうせまだ見てるでしょ）", "ko": "(아직도 폰 보는 거 다 알아)",
              "zh": "（我知道你还在刷）", "es": "(los dos sabemos que sigues mirando)", "pt": "(a gente sabe que você ainda tá rolando)",
              "fr": "(on sait tous les deux que tu scrolles encore)", "de": "(wir wissen beide, dass du weiterscrollst)",
              "ar": "(كلنا نعرف إنك لسه تتصفح)"},
    "fact": {"en": "Kibi pets have real bedtimes", "ja": "Kibiのペットには本当の寝る時間がある", "ko": "Kibi 펫은 진짜로 잠을 자요",
             "zh": "Kibi宠物真的会按时睡觉", "es": "Las mascotas de Kibi tienen hora de dormir", "pt": "Os pets do Kibi têm hora de dormir",
             "fr": "Les animaux Kibi ont une vraie heure de coucher", "de": "Kibi-Tiere haben echte Schlafenszeiten",
             "ar": "حيوانات Kibi لها وقت نوم حقيقي"},
    "end1": {"en": "A pixel pet that lives on your time.", "ja": "あなたと同じ時間を生きるペット。", "ko": "나와 같은 시간을 사는 픽셀 펫.",
             "zh": "和你同步作息的像素宠物。", "es": "Una mascota pixel que vive a tu ritmo.", "pt": "Um pet em pixel no seu ritmo.",
             "fr": "Un animal pixel qui vit à ton rythme.", "de": "Ein Pixel-Tier, das in deiner Zeit lebt.",
             "ar": "حيوان بكسل يعيش على وقتك."},
    "end2": {"en": "Feed it. Play. Tuck it in.", "ja": "ごはん、あそび、おやすみ。", "ko": "밥 주고, 놀고, 재워 주세요.", "zh": "喂饭、玩耍、哄睡。",
             "es": "Aliméntala. Juega. Arrópala.", "pt": "Alimente. Brinque. Coloque pra dormir.", "fr": "Nourris-le. Joue. Borde-le.",
             "de": "Füttern. Spielen. Zudecken.", "ar": "أطعمه. العب. نوّمه."},
}

SP, HAT = "bear", None
WAKE = 1.7
SHOUT = 6.1
OFF = (7.7, 8.35)
STILL = 10.4
END_AT = 12.6
LENGTH = END_AT + 3.0
SHEET = [0.3, 1.2, 1.8, 2.4, 3.3, 4.2, 5.0, 5.8, 6.2, 6.6, 7.3, 7.9, 8.2, 8.8, 9.6, 10.6, 11.8, 14.0]
TALK = None
BASE = None


def setup():
    global TALK, BASE
    BASE = BASE or cozy.room_base()
    TALK = cozy.Talk(loc.talk(S, [(2.2, "phone", "idle"), (3.6, "two", "idle"), (4.8, "school", "idle"),
                                  (SHOUT, "sleep", "idle"), (8.6, "night", "sleep")]), OFF[1] + 1.8,
                     hide=lambda t: OFF[0] <= t < OFF[1])


def scene(t):
    im = cozy.room(t, BASE, night=True)
    im = fx.night(im, 0.66)
    # Your phone, just off the bottom of the screen, lights the room.
    flick = 0.5 + 0.06 * math.sin(t * 13) if t < OFF[0] else 0.0
    if flick:
        fx.glow(im, W / 2, H + 60, 1100, (170, 215, 255), flick + 0.25)
    x = W / 2
    mood = "sleep" if t < WAKE else TALK.mood(t, "idle")
    lift, sx, sy = 0, 1.0, 1.0
    if WAKE <= t < WAKE + 0.35:                  # startled jump
        k = (t - WAKE) / 0.35
        lift = math.sin(k * math.pi) * 160
    elif t < WAKE:
        b = math.sin(t * 2.4) * 0.03                # breathing
        sx, sy = 1 + b, 1 - b
    if SHOUT <= t < OFF[0]:
        sx, sy = 1.12, 1.12
    tx, ty = TALK.squash(t)
    cozy.put_pet(im, kit.pet(SP, mood, HAT, 30), x, lift, sx * tx, sy * ty)
    if t < WAKE or t >= OFF[1]:
        for j in range(3):
            k = (t * 0.6 + j / 3) % 1
            fx.icon_at(im, "z", x + 200 + k * 120 + j * 10, cozy.GROUND - 520 - k * 260, 8 + j, 1)
    if WAKE <= t < WAKE + 0.8:
        fx.icon_at(im, "bang", x + 230, cozy.GROUND - 560, 10, back((t - WAKE) / 0.15, 2.5))
    return im


def frame(i):
    t = i / FPS
    if t >= END_AT:
        return kit.end_card(t - END_AT, loc.tr(S, "end1"), loc.tr(S, "end2"), free=loc.free(),
                            pets=[("bear", "hat_beanie"), ("penguin", "hat_santa"), ("cat", "hat_wizard"), ("rabbit", "hat_bow"),
                                  ("fox", "hat_witch")])
    if OFF[0] <= t < OFF[1]:
        im = scene(OFF[0])
        im = cozy.camera(im, t, 1.35, W / 2, cozy.GROUND - 330)
        return fx.crt_off(im, (t - OFF[0]) / (OFF[1] - OFF[0]))
    im = scene(t)
    if t >= OFF[1]:
        # Lights out: just the room in deep night, the bear asleep.
        im = fx.night(im, 0.55, (6, 6, 20))
        k = clamp((t - OFF[1]) / 0.6)
        im = Image.blend(Image.new("RGB", (W, H), (6, 6, 12)), im, k)
    z, shake = 1.0, 0
    if 3.6 <= t < SHOUT:
        z = lerp(1.0, 1.15, ease((t - 3.6) / 2.0))
    elif SHOUT <= t < OFF[0]:
        z, shake = 1.45, (16 if (t - SHOUT) % 0.5 < 0.1 else 3)
    im = cozy.camera(im, t, z, W / 2, cozy.GROUND - 330, shake)
    if SHOUT <= t < OFF[0]:
        ov = Image.new("RGBA", (W, H), (255, 60, 60, int(40 + 30 * math.sin(t * 20))))
        im.paste(ov, (0, 0), ov)
    TALK.draw(im, t, 500, 128 if SHOUT <= t < OFF[0] else 118)
    if t < 3.4:
        kit.tiktok_box(im, loc.tr(S, "hook").split("\n"), 150, 50)
    if t >= STILL:
        txt = loc.tr(S, "still")
        kit.outlined(im, txt, W / 2, 1720, kit.fit(txt, 52, 980), WHITE, scale=1 + 0.3 * max(0, 1 - (t - STILL) / 0.12))
    if OFF[1] + 0.4 <= t < STILL:
        kit.pill(im, loc.tr(S, "fact"), W / 2, 1720, kit.fit(loc.tr(S, "fact"), 44, 900), fill=YELLOW)
    return im


def audio():
    m = kit.Mix(LENGTH)
    lull = [(48, [64, 67, 72]), (53, [65, 69, 72]), (45, [64, 69, 72]), (55, [62, 67, 71])]
    m.music(0, SHOUT, 84, lull, 0.55, drums=False)
    TALK.voice(m, 66)
    m.add(WAKE, kit.tone(kit.note(76), 0.08, 0.18, slide=0.8))
    m.add(WAKE + 0.08, kit.tone(kit.note(88), 0.14, 0.16, slide=0.6))
    for j in range(3):
        m.thud(SHOUT + j * 0.5, 0.35)
    m.add(OFF[0], kit.tone(3000, 0.5, 0.12, kind="sine", slide=-0.9))      # TV whine down
    m.add(OFF[0] + 0.5, kit.tone(80, 0.1, 0.2, kind="noise"))
    m.music(OFF[1] + 0.3, END_AT, 70, [(48, [67, 72, 76]), (53, [69, 72, 77])], 0.45, drums=False)
    m.pop(STILL, 84)
    m.fanfare(END_AT + 0.05)
    return m.pcm(LENGTH)
