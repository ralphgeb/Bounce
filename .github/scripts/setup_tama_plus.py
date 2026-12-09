"""Turns the in-app purchase made for Bricks (com.ralphgeb.bounce.unlock) into "Tama Plus".

Safe to run again. It creates the purchase first if it's missing (by running setup_bounce_unlock.py),
then:
  - renames it and rewrites the note for App Review
  - sets its name and description in English (US, UK) and Japanese
  - swaps the review screenshot for docs/tama-plus-review.png, if that file exists
"""
import hashlib
import os

import requests

import setup_bounce_unlock as base
from setup_bounce_unlock import API, BUNDLE_ID, PRODUCT_ID, S, get, post, rel

NAME = "Tama Plus"
TEXT = {
    "en-US": ("Tama Plus", "Every hat and toy, double coins and a lucky unicorn charm."),
    "en-GB": ("Tama Plus", "Every hat and toy, double coins and a lucky unicorn charm."),
    "ja": ("Tama Plus", "ぼうしとおもちゃぜんぶ、コイン2ばい、ユニコーンのおまもり。"),
}
NOTE = ("A one-time purchase. It unlocks every hat and toy in the shop (Shop button, or Settings > Tama Plus), "
        "doubles the coins from the guessing game and walks, and makes the rare unicorn egg four times as likely. "
        "The whole game is playable without it.")


def patch(path, document):
    r = S.patch(f"{API}{path}", json=document, timeout=60)
    if r.status_code != 200:
        raise SystemExit(f"::error::PATCH {path} answered {r.status_code}: {r.text[:500]}")


def main() -> int:
    base.main()          # makes sure the purchase, price and availability exist
    app = get("/v1/apps", **{"filter[bundleId]": BUNDLE_ID})["data"][0]["id"]
    iap = get(f"/v1/apps/{app}/inAppPurchasesV2", **{"filter[productId]": PRODUCT_ID, "limit": 50})["data"][0]["id"]
    patch(f"/v2/inAppPurchases/{iap}", {"data": {"type": "inAppPurchases", "id": iap,
                                                 "attributes": {"name": NAME, "reviewNote": NOTE}}})
    print("Renamed the purchase to", NAME)

    have = {l["attributes"]["locale"]: l["id"]
            for l in get(f"/v2/inAppPurchases/{iap}/inAppPurchaseLocalizations", limit=50)["data"]}
    for locale, (name, text) in TEXT.items():
        if locale in have:
            patch(f"/v1/inAppPurchaseLocalizations/{have[locale]}", {"data": {
                "type": "inAppPurchaseLocalizations", "id": have[locale],
                "attributes": {"name": name, "description": text}}})
        else:
            post("/v1/inAppPurchaseLocalizations", {"data": {"type": "inAppPurchaseLocalizations", "attributes": {
                "locale": locale, "name": name, "description": text},
                "relationships": {"inAppPurchaseV2": rel("inAppPurchases", iap)}}}, ok_conflict=True)
        print("Name and description set for", locale)

    path = os.path.join(os.path.dirname(__file__), "..", "..", "docs", "tama-plus-review.png")
    if os.path.exists(path):
        r = S.get(f"{API}/v2/inAppPurchases/{iap}/appStoreReviewScreenshot", timeout=60)
        old = r.json().get("data") if r.status_code == 200 else None
        if old and old["attributes"].get("fileName") == "tama-plus-review.png":
            print("The review screenshot is already Tama's")
        else:
            if old:
                S.delete(f"{API}/v1/inAppPurchaseAppStoreReviewScreenshots/{old['id']}", timeout=60)
            data = open(path, "rb").read()
            shot = post("/v1/inAppPurchaseAppStoreReviewScreenshots", {"data": {
                "type": "inAppPurchaseAppStoreReviewScreenshots",
                "attributes": {"fileName": "tama-plus-review.png", "fileSize": len(data)},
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
            print("Uploaded Tama's review screenshot")
    print(f"::notice::{NAME} ({PRODUCT_ID}) is set up.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
