"""Creates Kibi's coin packs in App Store Connect: consumable in-app purchases, bought as often as
people like (never a subscription). Safe to run again; anything that exists is left as it is.

  com.ralphgeb.bounce.coins.100   100 coins   £0.99
  com.ralphgeb.bounce.coins.550   550 coins   £3.99
  com.ralphgeb.bounce.coins.1200  1,200 coins £7.99

Each gets English (US, UK) and Japanese names, every territory, its price, and the review
screenshot docs/tama-coins-review.png when that file exists.
"""
import hashlib
import os

import requests

from setup_bounce_unlock import API, BUNDLE_ID, S, get, post, rel

BASE = "GBR"
PACKS = [
    ("com.ralphgeb.bounce.coins.100", "100 coins", "Bag of coins", "コインのふくろ", "1.0", 100, "0.99"),
    ("com.ralphgeb.bounce.coins.550", "550 coins", "Chest of coins", "コインのはこ", "2.0", 550, "3.99"),
    ("com.ralphgeb.bounce.coins.1200", "1200 coins", "Mountain of coins", "コインのやま", "3.0", 1200, "7.99"),
]
NOTE = ("A consumable pack of coins for Kibi's shop (food, toys and hats). Open Shop > Coins. "
        "Coins are also earned by playing, walking and caring for the pet.")


def patch(path, document):
    r = S.patch(f"{API}{path}", json=document, timeout=60)
    if r.status_code != 200:
        print(f"::warning::PATCH {path} answered {r.status_code}: {r.text[:300]}")


def screenshot(iap):
    path = os.path.join(os.path.dirname(__file__), "..", "..", "docs", "tama-coins-review.png")
    if not os.path.exists(path):
        return
    r = S.get(f"{API}/v2/inAppPurchases/{iap}/appStoreReviewScreenshot", timeout=60)
    if r.status_code == 200 and r.json().get("data"):
        return
    data = open(path, "rb").read()
    shot = post("/v1/inAppPurchaseAppStoreReviewScreenshots", {"data": {
        "type": "inAppPurchaseAppStoreReviewScreenshots",
        "attributes": {"fileName": "tama-coins-review.png", "fileSize": len(data)},
        "relationships": {"inAppPurchaseV2": rel("inAppPurchases", iap)}}})
    for op in shot["attributes"]["uploadOperations"]:
        headers = {h["name"]: h["value"] for h in op.get("requestHeaders", [])}
        part = data[op["offset"]:op["offset"] + op["length"]]
        u = requests.request(op["method"], op["url"], headers=headers, data=part, timeout=120)
        if u.status_code not in (200, 201, 204):
            raise SystemExit(f"::error::Screenshot upload answered {u.status_code}")
    patch(f"/v1/inAppPurchaseAppStoreReviewScreenshots/{shot['id']}", {"data": {
        "type": "inAppPurchaseAppStoreReviewScreenshots", "id": shot["id"],
        "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
    print("  uploaded the review screenshot")


def main() -> int:
    app = get("/v1/apps", **{"filter[bundleId]": BUNDLE_ID})["data"][0]["id"]
    territories = None
    for pid, ref, en, ja, _, coins, price in PACKS:
        print(f"{pid}:")
        found = get(f"/v1/apps/{app}/inAppPurchasesV2", **{"filter[productId]": pid, "limit": 50})["data"]
        iap = found[0]["id"] if found else post("/v2/inAppPurchases", {"data": {"type": "inAppPurchases", "attributes": {
            "name": ref, "productId": pid, "inAppPurchaseType": "CONSUMABLE", "reviewNote": NOTE},
            "relationships": {"app": rel("apps", app)}}})["id"]
        have = {l["attributes"]["locale"] for l in get(f"/v2/inAppPurchases/{iap}/inAppPurchaseLocalizations", limit=50)["data"]}
        for locale, name, text in (("en-US", en, f"{coins} coins for the shop."), ("en-GB", en, f"{coins} coins for the shop."),
                                   ("ja", ja, f"おみせでつかえる{coins}コイン。")):
            if locale not in have:
                post("/v1/inAppPurchaseLocalizations", {"data": {"type": "inAppPurchaseLocalizations", "attributes": {
                    "locale": locale, "name": name, "description": text},
                    "relationships": {"inAppPurchaseV2": rel("inAppPurchases", iap)}}}, ok_conflict=True)
                print("  name set for", locale)
        r = S.get(f"{API}/v2/inAppPurchases/{iap}/inAppPurchaseAvailability", timeout=60)
        if r.status_code != 200 or not r.json().get("data"):
            territories = territories or [t["id"] for t in get("/v1/territories", limit=200)["data"]]
            post("/v1/inAppPurchaseAvailabilities", {"data": {"type": "inAppPurchaseAvailabilities",
                 "attributes": {"availableInNewTerritories": True},
                 "relationships": {"inAppPurchase": rel("inAppPurchases", iap),
                                   "availableTerritories": {"data": [{"type": "territories", "id": t} for t in territories]}}}},
                 ok_conflict=True)
            print("  on sale everywhere")
        r = S.get(f"{API}/v2/inAppPurchases/{iap}/iapPriceSchedule", params={"include": "manualPrices"}, timeout=60)
        has_price = r.status_code == 200 and bool(r.json().get("data", {}).get("relationships", {})
                                                   .get("manualPrices", {}).get("data"))
        if not has_price:
            points = get(f"/v2/inAppPurchases/{iap}/pricePoints", **{"filter[territory]": BASE, "limit": 200})["data"]
            pp = next((p["id"] for p in points if p["attributes"].get("customerPrice") == price), None)
            if not pp:
                raise SystemExit(f"::error::No £{price} price point")
            post("/v1/inAppPurchasePriceSchedules", {
                "data": {"type": "inAppPurchasePriceSchedules", "relationships": {
                    "inAppPurchase": rel("inAppPurchases", iap), "baseTerritory": rel("territories", BASE),
                    "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${price}"}]}}},
                "included": [{"type": "inAppPurchasePrices", "id": "${price}", "attributes": {"startDate": None},
                              "relationships": {"inAppPurchaseV2": rel("inAppPurchases", iap),
                                                "inAppPurchasePricePoint": rel("inAppPurchasePricePoints", pp)}}]},
                ok_conflict=True)
            print(f"  price £{price}")
        screenshot(iap)
        state = get(f"/v2/inAppPurchases/{iap}")["data"]["attributes"].get("state")
        print("  state:", state)
    print("::notice::Coin packs are set up.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
