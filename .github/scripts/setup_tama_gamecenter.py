"""Turns on Game Center for Kibi in App Store Connect and creates its leaderboards. Safe to run
again; anything that exists is left as it is.

  kibi.oldest        Longest-lived pet      days with one decimal (the app reports days x 10)
  kibi.sages         Wise Elders raised     a count
  kibi.game.<id>     each arcade game's best score

Leaderboards work in the Game Center sandbox (TestFlight) as soon as they exist; for the App
Store they go live with the next version that has Game Center switched on.
"""
from setup_bounce_unlock import BUNDLE_ID, S, API, get, post, rel

GAMES = {
    "guess": ("Left or Right", "みぎ？ひだり？"),
    "catcher": ("Catch", "キャッチ"),
    "maze": ("Maze", "めいろ"),
    "bounce": ("Bounce", "バウンス"),
    "match": ("Snack Match", "おやつパズル"),
    "flap": ("Flutter", "パタパタ"),
    "memory": ("Memory", "しんけいすいじゃく"),
    "hop": ("Hop", "ジャンプ"),
}

BOARDS = [
    ("kibi.oldest", "Longest-lived pet", "DECIMAL_POINT_1_PLACE",
     {"en-US": ("Longest-lived pet", " days", " day"), "en-GB": ("Longest-lived pet", " days", " day"),
      "ja": ("いちばんながいきしたペット", "にち", "にち")}),
    ("kibi.sages", "Wise Elders raised", "INTEGER",
     {"en-US": ("Wise Elders raised", None, None), "en-GB": ("Wise Elders raised", None, None),
      "ja": ("ちょうろうになったペット", "ひき", "ひき")}),
] + [
    (f"kibi.game.{gid}", f"Arcade: {en}", "INTEGER",
     {"en-US": (en, None, None), "en-GB": (en, None, None), "ja": (ja, None, None)})
    for gid, (en, ja) in GAMES.items()
]


def main() -> int:
    app = get("/v1/apps", **{"filter[bundleId]": BUNDLE_ID})["data"][0]["id"]

    r = S.get(f"{API}/v1/apps/{app}/gameCenterDetail", timeout=60)
    detail = r.json().get("data") if r.status_code == 200 else None
    if not detail:
        detail = post("/v1/gameCenterDetails", {"data": {
            "type": "gameCenterDetails",
            "attributes": {"challengeEnabled": False},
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
