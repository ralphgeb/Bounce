"""Words in every language the app speaks, for the reels.

A reel keeps its own table: {"key": {"en": "...", "ja": "...", ...}}. A line is split into the chunks
that pop in one at a time: on "|" if there is one, else on spaces (Japanese and Chinese, which have no
spaces, come as one chunk unless split with "|"). A chunk that starts with "*" is yellow.
"""
import kit

LANGS = ["en", "ja", "ko", "zh", "es", "pt", "fr", "de", "ar"]

FREE = {"en": "Free to play", "ja": "無料であそべる", "ko": "무료로 플레이", "zh": "免费畅玩", "es": "Juega gratis",
        "pt": "Jogue grátis", "fr": "Gratuit", "de": "Kostenlos spielen", "ar": "العب مجانًا"}

_SP = ["cat", "rabbit", "dog", "bear", "chick", "fox", "penguin", "unicorn"]
_NAMES = {
    "en": "Cat,Bunny,Dog,Bear,Chick,Fox,Penguin,Unicorn",
    "ja": "ねこ,うさぎ,いぬ,くま,ひよこ,きつね,ペンギン,ユニコーン",
    "ko": "고양이,토끼,강아지,곰,병아리,여우,펭귄,유니콘",
    "zh": "猫咪,兔子,小狗,小熊,小鸡,狐狸,企鹅,独角兽",
    "es": "Gato,Conejo,Perro,Oso,Pollito,Zorro,Pingüino,Unicornio",
    "pt": "Gato,Coelho,Cachorro,Urso,Pintinho,Raposa,Pinguim,Unicórnio",
    "fr": "Chat,Lapin,Chien,Ours,Poussin,Renard,Manchot,Licorne",
    "de": "Katze,Hase,Hund,Bär,Küken,Fuchs,Pinguin,Einhorn",
    "ar": "قطة,أرنب,كلب,دب,كتكوت,ثعلب,بطريق,يونيكورن",
}


def name(sp):
    return dict(zip(_SP, _NAMES[kit.LANG].split(",")))[sp]


def free():
    return FREE[kit.LANG]


def tr(table, key):
    d = table[key]
    return d.get(kit.LANG) or d["en"]


def raw(table, key):
    """The chunks of a line, still with their "*" marks (what cozy.Talk takes)."""
    text = tr(table, key)
    if "|" in text:
        parts = text.split("|")
    elif kit.LANG in ("ja", "zh"):
        parts = [text]
    else:
        parts = text.split(" ")
    out = []
    for p in parts:
        if not p.strip():
            continue
        p = p.strip() if kit.LANG not in ("ja", "zh") else p
        if "*" in p[1:]:                  # "...*oops." / "¡*VOLVÍ!": the whole chunk is yellow
            p = "*" + p.replace("*", "")
        out.append(p)
    return out


def words(table, key):
    """The chunks of a line and the set of yellow ones."""
    return kit.parse(raw(table, key))


def plain(table, key):
    """The line as plain text (no markers)."""
    return tr(table, key).replace("|", "" if kit.LANG in ("ja", "zh") else " ").replace("*", "")


# The app's own words for its buttons and badges (from Resources/l10n), so the reels match the game.
APP = {
    "teach": {"en": "Teach", "ja": "しつけ", "ko": "가르치기", "zh": "教导", "es": "Enseñar", "pt": "Educar", "fr": "Éduquer",
              "de": "Erziehen", "ar": "تعليم"},
    "clean": {"en": "Clean", "ja": "おそうじ", "ko": "청결", "zh": "清洁", "es": "Limpieza", "pt": "Limpeza", "fr": "Propreté",
              "de": "Sauber", "ar": "النظافة"},
    "medicine": {"en": "Medicine", "ja": "おくすり", "ko": "약", "zh": "吃药", "es": "Medicina", "pt": "Remédio", "fr": "Remède",
                 "de": "Medizin", "ar": "دواء"},
    "feed": {"en": "Feed", "ja": "ごはん", "ko": "밥", "zh": "喂食", "es": "Comida", "pt": "Comer", "fr": "Manger",
             "de": "Füttern", "ar": "إطعام"},
    "light": {"en": "Light", "ja": "でんき", "ko": "불", "zh": "灯", "es": "Luz", "pt": "Luz", "fr": "Lumière", "de": "Licht",
              "ar": "الضوء"},
    "sage": {"en": "Wise Elder", "ja": "長老", "ko": "현자", "zh": "长寿贤者", "es": "Sabio Anciano", "pt": "Sábio Ancião",
             "fr": "Sage Ancien", "de": "Alter Weiser", "ar": "الحكيم المعمّر"},
    "calm": {"en": "Calm again · Discipline +20", "ja": "おちついた · しつけ +20", "ko": "진정 · 예절 +20", "zh": "安抚了 · 礼貌+20",
             "es": "Se ha calmado · Disciplina +20", "pt": "Acalmou · Disciplina +20", "fr": "Calmé · Discipline +20",
             "de": "Beruhigt · Erziehung +20", "ar": "هدأ · الأدب +20"},
}


def app(key):
    return tr(APP, key)


def talk(table, spec):
    """cozy.Talk lines from (start, key, mood)."""
    return [(t, raw(table, k), m) for t, k, m in spec]
