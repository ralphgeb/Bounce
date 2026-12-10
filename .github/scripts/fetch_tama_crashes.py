"""Prints the newest TestFlight crash reports for the app (the ones testers send with "Share"
after a crash), with their comments, device and build. Read-only."""
import os
import sys

from setup_bounce_unlock import API, BUNDLE_ID, S, get

HOW_MANY = int(os.environ.get("HOW_MANY", "6"))


def main() -> int:
    app = get("/v1/apps", **{"filter[bundleId]": BUNDLE_ID})["data"][0]["id"]
    r = S.get(f"{API}/v1/apps/{app}/betaFeedbackCrashSubmissions",
              params={"limit": HOW_MANY, "sort": "-createdDate", "include": "build"}, timeout=60)
    if r.status_code != 200:
        print(f"::error::crash submissions answered {r.status_code}: {r.text[:600]}")
        return 1
    j = r.json()
    builds = {b["id"]: b["attributes"].get("version") for b in j.get("included", []) if b["type"] == "builds"}
    if not j["data"]:
        print("No crash reports sent from TestFlight yet.")
    for s in j["data"]:
        a = s["attributes"]
        b = s.get("relationships", {}).get("build", {}).get("data") or {}
        print("=" * 100)
        print(f"{a.get('createdDate')}  build {builds.get(b.get('id'), '?')}  {a.get('deviceModel')}  iOS {a.get('osVersion')}")
        if a.get("comment"):
            print("Comment:", a["comment"])
        c = S.get(f"{API}/v1/betaFeedbackCrashSubmissions/{s['id']}/crashLog", timeout=60)
        if c.status_code != 200:
            print(f"(crash log answered {c.status_code}: {c.text[:300]})")
            continue
        text = (c.json().get("data") or {}).get("attributes", {}).get("logText") or ""
        lines = text.splitlines()
        # The header, the exception, and the crashed thread's frames.
        keep, in_crashed = [], False
        for i, line in enumerate(lines):
            if i < 60 or "Exception" in line or "Termination" in line or "crashed" in line.lower() \
                    or "Fatal" in line or "Assertion" in line:
                keep.append(line)
            if "Crashed:" in line:
                in_crashed = True
                continue
            if in_crashed:
                if not line.strip():
                    in_crashed = False
                else:
                    keep.append(line)
        seen = set()
        for line in keep:
            if line not in seen:
                seen.add(line)
                print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
