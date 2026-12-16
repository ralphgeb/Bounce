"""Names and descriptions of Kibi Plus and the three coin packs in every App Store language Kibi has,
and Tama -> Kibi in the reference names. Languages already there are brought up to date; missing
ones are added. Safe to run again.
"""
from setup_bounce_unlock import API, BUNDLE_ID, S, get, post, rel

PLUS_ID = "com.ralphgeb.bounce.plus.monthly"

# App Store Connect locale -> the app's language
LOCALES = {"en-US": "en", "en-GB": "en", "ja": "ja", "ko": "ko", "zh-Hans": "zh", "es-ES": "es", "es-MX": "es",
           "fr-FR": "fr", "fr-CA": "fr", "de-DE": "de", "pt-BR": "pt", "ar-SA": "ar"}

PLUS = {
    "en": "Play every game as often as you like, and raise 4 pets.",
    "ja": "ゲームがなんかいでもあそべて、ペットは4ひきまで。",
    "ko": "모든 게임을 마음껏, 펫은 최대 4마리까지.",
    "zh": "每款游戏随便玩，最多同时养四只宠物。",
    "es": "Juega a todo cuanto quieras y cuida hasta 4 mascotas.",
    "fr": "Joue à tout sans limite et élève jusqu'à 4 animaux.",
    "de": "Spiele alles, so oft du willst, mit bis zu 4 Tieren.",
    "pt": "Jogue tudo à vontade e cuide de até 4 bichinhos.",
    "ar": "العب كل الألعاب كما تشاء، واعتنِ بحتى 4 حيوانات.",
}

# product id -> (reference name, {language: (display name, description)})
PACKS = {
    "com.ralphgeb.bounce.coins.100": ("Coins 100", {
        "en": ("Bag of coins", "100 coins for food, toys, hats and powers."),
        "ja": ("コインのふくろ", "100コイン。たべもの、おもちゃ、ぼうし、パワーに。"),
        "ko": ("코인 주머니", "음식, 장난감, 모자, 파워에 쓸 코인 100개."),
        "zh": ("一袋金币", "100 金币，可买食物、玩具、帽子和能力。"),
        "es": ("Bolsa de monedas", "100 monedas para comida, juguetes, gorros y poderes."),
        "fr": ("Sac de pièces", "100 pièces : nourriture, jouets, chapeaux, pouvoirs."),
        "de": ("Münzbeutel", "100 Münzen für Futter, Spielzeug, Hüte und Kräfte."),
        "pt": ("Bolsa de moedas", "100 moedas para comida, brinquedos, chapéus e poderes."),
        "ar": ("كيس عملات", "100 عملة للطعام والألعاب والقبعات والقوى."),
    }),
    "com.ralphgeb.bounce.coins.550": ("Coins 550", {
        "en": ("Chest of coins", "550 coins for food, toys, hats and powers."),
        "ja": ("コインのはこ", "550コイン。たべもの、おもちゃ、ぼうし、パワーに。"),
        "ko": ("코인 상자", "음식, 장난감, 모자, 파워에 쓸 코인 550개."),
        "zh": ("一箱金币", "550 金币，可买食物、玩具、帽子和能力。"),
        "es": ("Cofre de monedas", "550 monedas para comida, juguetes, gorros y poderes."),
        "fr": ("Coffre de pièces", "550 pièces : nourriture, jouets, chapeaux, pouvoirs."),
        "de": ("Münztruhe", "550 Münzen für Futter, Spielzeug, Hüte und Kräfte."),
        "pt": ("Baú de moedas", "550 moedas para comida, brinquedos, chapéus e poderes."),
        "ar": ("صندوق عملات", "550 عملة للطعام والألعاب والقبعات والقوى."),
    }),
    "com.ralphgeb.bounce.coins.1200": ("Coins 1200", {
        "en": ("Mountain of coins", "1,200 coins for food, toys, hats and powers."),
        "ja": ("コインのやま", "1200コイン。たべもの、おもちゃ、ぼうし、パワーに。"),
        "ko": ("코인 산", "음식, 장난감, 모자, 파워에 쓸 코인 1,200개."),
        "zh": ("金币山", "1200 金币，可买食物、玩具、帽子和能力。"),
        "es": ("Montaña de monedas", "1200 monedas para comida, juguetes, gorros y poderes."),
        "fr": ("Montagne de pièces", "1 200 pièces : nourriture, jouets, chapeaux, pouvoirs."),
        "de": ("Münzberg", "1.200 Münzen für Futter, Spielzeug, Hüte und Kräfte."),
        "pt": ("Montanha de moedas", "1200 moedas para comida, brinquedos, chapéus e poderes."),
        "ar": ("جبل عملات", "1200 عملة للطعام والألعاب والقبعات والقوى."),
    }),
}

problems = []


def patch(path, kind, ident, attrs):
    r = S.patch(f"{API}{path}", json={"data": {"type": kind, "id": ident, "attributes": attrs}}, timeout=60)
    if r.status_code != 200:
        problems.append(f"PATCH {path}: {r.status_code} {r.text[:300]}")
        print(f"::warning::PATCH {path} answered {r.status_code}: {r.text[:300]}")
        return False
    return True


def upsert(existing, locale, attrs, create_path, kind, parent_key, parent_kind, parent_id, patch_path):
    """Brings one language up to date, or adds it."""
    cur = existing.get(locale)
    if cur:
        a = cur["attributes"]
        if all(a.get(k) == v for k, v in attrs.items()):
            print(f"  {locale}: already right")
        elif patch(f"{patch_path}/{cur['id']}", kind, cur["id"], attrs):
            print(f"  {locale}: updated")
    else:
        r = S.post(f"{API}{create_path}", json={"data": {"type": kind, "attributes": {"locale": locale, **attrs},
                   "relationships": {parent_key: rel(parent_kind, parent_id)}}}, timeout=60)
        if r.status_code in (200, 201):
            print(f"  {locale}: added")
        else:
            problems.append(f"POST {create_path} {locale}: {r.status_code} {r.text[:300]}")
            print(f"::warning::{locale}: {r.status_code} {r.text[:300]}")


def main() -> int:
    app = get("/v1/apps", **{"filter[bundleId]": BUNDLE_ID})["data"][0]["id"]

    # Kibi Plus: find it by its product id, whatever its group is called
    group = sub = None
    for g in get(f"/v1/apps/{app}/subscriptionGroups", limit=50)["data"]:
        for s in get(f"/v1/subscriptionGroups/{g['id']}/subscriptions", limit=50)["data"]:
            if s["attributes"]["productId"] == PLUS_ID:
                group, sub = g, s
    if not sub:
        raise SystemExit(f"::error::{PLUS_ID} isn't in App Store Connect yet (run the purchases setup first)")

    print(f"Subscription group (was '{group['attributes']['referenceName']}'):")
    if group["attributes"]["referenceName"] != "Kibi Plus":
        if patch(f"/v1/subscriptionGroups/{group['id']}", "subscriptionGroups", group["id"], {"referenceName": "Kibi Plus"}):
            print("  renamed to Kibi Plus")
    have = {l["attributes"]["locale"]: l for l in
            get(f"/v1/subscriptionGroups/{group['id']}/subscriptionGroupLocalizations", limit=50)["data"]}
    for locale in LOCALES:
        upsert(have, locale, {"name": "Kibi Plus"}, "/v1/subscriptionGroupLocalizations", "subscriptionGroupLocalizations",
               "subscriptionGroup", "subscriptionGroups", group["id"], "/v1/subscriptionGroupLocalizations")

    print(f"Subscription (was '{sub['attributes']['name']}'):")
    if sub["attributes"]["name"] != "Kibi Plus monthly":
        if patch(f"/v1/subscriptions/{sub['id']}", "subscriptions", sub["id"], {"name": "Kibi Plus monthly"}):
            print("  renamed to Kibi Plus monthly")
    have = {l["attributes"]["locale"]: l for l in
            get(f"/v1/subscriptions/{sub['id']}/subscriptionLocalizations", limit=50)["data"]}
    for locale, lang in LOCALES.items():
        upsert(have, locale, {"name": "Kibi Plus", "description": PLUS[lang]}, "/v1/subscriptionLocalizations",
               "subscriptionLocalizations", "subscription", "subscriptions", sub["id"], "/v1/subscriptionLocalizations")

    for pid, (ref, text) in PACKS.items():
        found = get(f"/v1/apps/{app}/inAppPurchasesV2", **{"filter[productId]": pid, "limit": 50})["data"]
        if not found:
            problems.append(f"{pid} isn't in App Store Connect")
            print(f"::warning::{pid} isn't in App Store Connect")
            continue
        iap = found[0]
        print(f"{pid} (was '{iap['attributes']['name']}'):")
        if iap["attributes"]["name"] != ref:
            if patch(f"/v2/inAppPurchases/{iap['id']}", "inAppPurchases", iap["id"], {"name": ref}):
                print(f"  renamed to {ref}")
        have = {l["attributes"]["locale"]: l for l in
                get(f"/v2/inAppPurchases/{iap['id']}/inAppPurchaseLocalizations", limit=50)["data"]}
        for locale, lang in LOCALES.items():
            name, desc = text[lang]
            upsert(have, locale, {"name": name, "description": desc}, "/v1/inAppPurchaseLocalizations",
                   "inAppPurchaseLocalizations", "inAppPurchaseV2", "inAppPurchases", iap["id"],
                   "/v1/inAppPurchaseLocalizations")

    if problems:
        print("\nNot done:")
        for p in problems:
            print(" -", p)
        return 1
    print("::notice::Kibi Plus and the coin packs have their names in every language.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
