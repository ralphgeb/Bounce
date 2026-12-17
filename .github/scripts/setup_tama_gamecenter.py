"""Turns on Game Center for Kibi in App Store Connect and creates its leaderboards. Safe to run
again; anything that exists is left as it is.

  kibi.oldest        Longest-lived pet      days with one decimal (the app reports days x 10)
  kibi.sages         Wise Elders raised     a count
  kibi.game.<id>     each arcade game's best score

Leaderboards work in the Game Center sandbox (TestFlight) as soon as they exist; for the App
Store they go live with the next version that has Game Center switched on.
"""
from setup_bounce_unlock import BUNDLE_ID, S, API, get, post, rel

import os

GAMES = ["guess", "catcher", "maze", "bounce", "match", "flap", "memory", "hop"]
EN = {"guess": "Left or Right", "catcher": "Catch", "maze": "Maze", "bounce": "Bounce", "match": "Snack Match",
      "flap": "Flutter", "memory": "Memory", "hop": "Hop"}
JA = {"guess": "みぎ？ひだり？", "catcher": "キャッチ", "maze": "めいろ", "bounce": "バウンス", "match": "おやつパズル",
      "flap": "パタパタ", "memory": "しんけいすいじゃく", "hop": "ジャンプ"}

# App Store locale: the app's own translation file (TamaApp/tools/l10n/<file>.tsv).
LOCALES = {"ko": "ko", "zh-Hans": "zh-Hans", "es-ES": "es", "es-MX": "es", "fr-FR": "fr", "fr-CA": "fr",
           "de-DE": "de", "pt-BR": "pt", "ar-SA": "ar"}
L10N = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "TamaApp", "tools", "l10n")


def game_names(file):
    """The arcade games' names, as the app shows them in that language."""
    out = {}
    with open(os.path.join(L10N, file + ".tsv"), encoding="utf-8") as f:
        for line in f:
            k, _, v = line.rstrip("\n").partition("\t")
            if k.startswith("g.") and k[2:] in GAMES:
                out[k[2:]] = v
    return out


# (name, suffix, singular suffix) for the two pet leaderboards.
OLDEST = {"en-US": ("Longest-lived pet", " days", " day"), "en-GB": ("Longest-lived pet", " days", " day"),
          "ja": ("いちばんながいきしたペット", "にち", "にち"),
          "ko": ("가장 오래 산 펫", "일", "일"), "zh-Hans": ("最长寿的宠物", "天", "天"),
          "es-ES": ("Mascota más longeva", " días", " día"), "es-MX": ("Mascota más longeva", " días", " día"),
          "fr-FR": ("Animal le plus âgé", " jours", " jour"), "fr-CA": ("Animal le plus âgé", " jours", " jour"),
          "de-DE": ("Langlebigstes Haustier", " Tage", " Tag"), "pt-BR": ("Pet mais longevo", " dias", " dia"),
          "ar-SA": ("أطول الحيوانات عمرًا", " يوم", " يوم")}
SAGES = {"en-US": ("Wise Elders raised", None, None), "en-GB": ("Wise Elders raised", None, None),
         "ja": ("ちょうろうになったペット", "ひき", "ひき"),
         "ko": ("현자가 된 펫", "마리", "마리"), "zh-Hans": ("长寿贤者", "只", "只"),
         "es-ES": ("Sabios Ancianos criados", None, None), "es-MX": ("Sabios Ancianos criados", None, None),
         "fr-FR": ("Sages Anciens élevés", None, None), "fr-CA": ("Sages Anciens élevés", None, None),
         "de-DE": ("Alte Weise großgezogen", None, None), "pt-BR": ("Sábios Anciões criados", None, None),
         "ar-SA": ("الحكماء المعمّرون", None, None)}


def arcade(gid):
    names = {"en-US": (EN[gid], None, None), "en-GB": (EN[gid], None, None), "ja": (JA[gid], None, None)}
    for locale, file in LOCALES.items():
        names[locale] = (game_names(file).get(gid, EN[gid]), None, None)
    return names


BOARDS = [
    ("kibi.oldest", "Longest-lived pet", "DECIMAL_POINT_1_PLACE", OLDEST),
    ("kibi.sages", "Wise Elders raised", "INTEGER", SAGES),
] + [(f"kibi.game.{gid}", f"Arcade: {EN[gid]}", "INTEGER", arcade(gid)) for gid in GAMES]


def main() -> int:
    app = get("/v1/apps", **{"filter[bundleId]": BUNDLE_ID})["data"][0]["id"]

    r = S.get(f"{API}/v1/apps/{app}/gameCenterDetail", timeout=60)
    detail = r.json().get("data") if r.status_code == 200 else None
    if not detail:
        detail = post("/v1/gameCenterDetails", {"data": {
            "type": "gameCenterDetails",
            "relationships": {"app": rel("apps", app)}}})
        print("Game Center switched on")
    detail_id = detail["id"]

    r = S.get(f"{API}/v1/gameCenterDetails/{detail_id}/gameCenterLeaderboards", params={"limit": 200}, timeout=60)
    existing = {b["attributes"]["vendorIdentifier"]: b["id"] for b in (r.json().get("data") or [])} if r.status_code == 200 else {}

    for vendor, ref, fmt, names in BOARDS:
        board = existing.get(vendor)
        if not board:
            board = post("/v1/gameCenterLeaderboards", {"data": {
                "type": "gameCenterLeaderboards",
                "attributes": {"referenceName": ref, "vendorIdentifier": vendor, "defaultFormatter": fmt,
                               "submissionType": "BEST_SCORE", "scoreSortType": "DESC"},
                "relationships": {"gameCenterDetail": rel("gameCenterDetails", detail_id)}}})["id"]
            print(f"created {vendor}")
        else:
            print(f"{vendor} is there already")
        r = S.get(f"{API}/v1/gameCenterLeaderboards/{board}/localizations", timeout=60)
        have = {l["attributes"]["locale"] for l in (r.json().get("data") or [])} if r.status_code == 200 else set()
        for locale, (name, suffix, single) in names.items():
            if locale in have:
                continue
            attrs = {"locale": locale, "name": name}
            if suffix:
                attrs["formatterSuffix"] = suffix
                attrs["formatterSuffixSingular"] = single
            post("/v1/gameCenterLeaderboardLocalizations", {"data": {
                "type": "gameCenterLeaderboardLocalizations", "attributes": attrs,
                "relationships": {"gameCenterLeaderboard": rel("gameCenterLeaderboards", board)}}}, ok_conflict=True)
            print(f"  {locale}: {name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
