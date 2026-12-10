"""Creates Kibi Plus in App Store Connect: an auto-renewable monthly subscription. Safe to run again;
anything that exists is left as it is.

  group        Kibi Plus
  product      com.ralphgeb.bounce.plus.monthly   1 month   £0.99 (Apple's equivalent elsewhere)

Kibi Plus lets you play every arcade game as many times as you like each day (without it, each
game can be played once a day). Names in English (US, UK) and Japanese, every territory, and the
review screenshot docs/tama-plus-review.png when that file exists.
"""
import hashlib
import os

import requests

from setup_bounce_unlock import API, BUNDLE_ID, S, get, post, rel

PRODUCT_ID = "com.ralphgeb.bounce.plus.monthly"
GROUP = "Kibi Plus"
PRICE = "0.99"
BASE = "GBR"
TEXT = {
    "en-US": ("Kibi Plus", "Play every arcade game as often as you like."),
    "en-GB": ("Kibi Plus", "Play every arcade game as often as you like."),
    "ja": ("Kibi Plus", "ゲームがなんかいでもあそべる。"),
}
NOTE = ("A monthly subscription. Without it, each of the eight arcade games (Play button) can be played "
        "once a day; with it, as often as you like (each game still uses coins and an energy box). "
        "Open Play and pick a game you've already played today, or Settings > Kibi Plus.")


def patch(path, document):
    r = S.patch(f"{API}{path}", json=document, timeout=60)
    if r.status_code != 200:
        print(f"::warning::PATCH {path} answered {r.status_code}: {r.text[:300]}")


def all_pages(path, **params):
    out, url = [], f"{API}{path}"
    while url:
        r = S.get(url, params=params, timeout=60)
        if r.status_code != 200:
            raise SystemExit(f"::error::GET {path} answered {r.status_code}: {r.text[:400]}")
        j = r.json()
        out += j["data"]
        url, params = j.get("links", {}).get("next"), None
    return out


def screenshot(sub):
    path = os.path.join(os.path.dirname(__file__), "..", "..", "docs", "tama-plus-review.png")
    if not os.path.exists(path):
        print("  (no docs/tama-plus-review.png yet: add the review screenshot in App Store Connect)")
        return
    r = S.get(f"{API}/v1/subscriptions/{sub}/appStoreReviewScreenshot", timeout=60)
    if r.status_code == 200 and r.json().get("data"):
        return
    data = open(path, "rb").read()
    shot = post("/v1/subscriptionAppStoreReviewScreenshots", {"data": {
        "type": "subscriptionAppStoreReviewScreenshots",
        "attributes": {"fileName": "tama-plus-review.png", "fileSize": len(data)},
        "relationships": {"subscription": rel("subscriptions", sub)}}})
    for op in shot["attributes"]["uploadOperations"]:
        headers = {h["name"]: h["value"] for h in op.get("requestHeaders", [])}
        part = data[op["offset"]:op["offset"] + op["length"]]
        u = requests.request(op["method"], op["url"], headers=headers, data=part, timeout=120)
        if u.status_code not in (200, 201, 204):
            raise SystemExit(f"::error::Screenshot upload answered {u.status_code}")
    patch(f"/v1/subscriptionAppStoreReviewScreenshots/{shot['id']}", {"data": {
        "type": "subscriptionAppStoreReviewScreenshots", "id": shot["id"],
        "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
    print("  uploaded the review screenshot")


def main() -> int:
    app = get("/v1/apps", **{"filter[bundleId]": BUNDLE_ID})["data"][0]["id"]

    # The group
    groups = get(f"/v1/apps/{app}/subscriptionGroups", limit=50)["data"]
    group = next((g["id"] for g in groups if g["attributes"]["referenceName"] == GROUP), None)
    if not group:
        group = post("/v1/subscriptionGroups", {"data": {"type": "subscriptionGroups",
                     "attributes": {"referenceName": GROUP}, "relationships": {"app": rel("apps", app)}}})["id"]
        print("Made the subscription group", GROUP)
    have = {l["attributes"]["locale"] for l in get(f"/v1/subscriptionGroups/{group}/subscriptionGroupLocalizations", limit=50)["data"]}
    for locale in TEXT:
        if locale not in have:
            post("/v1/subscriptionGroupLocalizations", {"data": {"type": "subscriptionGroupLocalizations",
                 "attributes": {"locale": locale, "name": GROUP},
                 "relationships": {"subscriptionGroup": rel("subscriptionGroups", group)}}}, ok_conflict=True)
            print("Group name set for", locale)

    # The subscription
    subs = get(f"/v1/subscriptionGroups/{group}/subscriptions", limit=50)["data"]
    sub = next((s["id"] for s in subs if s["attributes"]["productId"] == PRODUCT_ID), None)
    if not sub:
        sub = post("/v1/subscriptions", {"data": {"type": "subscriptions", "attributes": {
            "name": "Kibi Plus monthly", "productId": PRODUCT_ID, "subscriptionPeriod": "ONE_MONTH",
            "familySharable": False, "groupLevel": 1, "reviewNote": NOTE},
            "relationships": {"group": rel("subscriptionGroups", group)}}})["id"]
        print("Made", PRODUCT_ID)
    have = {l["attributes"]["locale"] for l in get(f"/v1/subscriptions/{sub}/subscriptionLocalizations", limit=50)["data"]}
    for locale, (name, text) in TEXT.items():
        if locale not in have:
            post("/v1/subscriptionLocalizations", {"data": {"type": "subscriptionLocalizations",
                 "attributes": {"locale": locale, "name": name, "description": text},
                 "relationships": {"subscription": rel("subscriptions", sub)}}}, ok_conflict=True)
            print("Name set for", locale)

    # On sale everywhere
    r = S.get(f"{API}/v1/subscriptions/{sub}/subscriptionAvailability", timeout=60)
    if r.status_code != 200 or not r.json().get("data"):
        territories = [t["id"] for t in all_pages("/v1/territories", limit=200)]
        post("/v1/subscriptionAvailabilities", {"data": {"type": "subscriptionAvailabilities",
             "attributes": {"availableInNewTerritories": True},
             "relationships": {"subscription": rel("subscriptions", sub),
                               "availableTerritories": {"data": [{"type": "territories", "id": t} for t in territories]}}}},
             ok_conflict=True)
        print("On sale everywhere")

    # Prices: £0.99 in the UK, and Apple's equivalent in every other territory
    priced = {p["relationships"]["territory"]["data"]["id"]
              for p in all_pages(f"/v1/subscriptions/{sub}/prices", include="territory", limit=200)
              if p.get("relationships", {}).get("territory", {}).get("data")}
    if BASE not in priced:
        points = all_pages(f"/v1/subscriptions/{sub}/pricePoints", **{"filter[territory]": BASE, "limit": 200})
        base = next((p["id"] for p in points if p["attributes"].get("customerPrice") == PRICE), None)
        if not base:
            raise SystemExit(f"::error::No £{PRICE} price point")
    else:
        base = None
    todo = []
    if base:
        todo.append((BASE, base))
        for eq in all_pages(f"/v1/subscriptionPricePoints/{base}/equalizations", include="territory", limit=200):
            t = eq["relationships"]["territory"]["data"]["id"]
            if t not in priced:
                todo.append((t, eq["id"]))
    for t, point in todo:
        post("/v1/subscriptionPrices", {"data": {"type": "subscriptionPrices",
             "attributes": {"startDate": None, "preserveCurrentPrice": False},
             "relationships": {"subscription": rel("subscriptions", sub),
                               "subscriptionPricePoint": rel("subscriptionPricePoints", point),
                               "territory": rel("territories", t)}}}, ok_conflict=True)
    print(f"Prices set in {len(todo)} territories" if todo else "Prices already set")

    screenshot(sub)
    state = get(f"/v1/subscriptions/{sub}")["data"]["attributes"].get("state")
    print("State:", state)
    print(f"::notice::Kibi Plus ({PRODUCT_ID}) is set up.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
