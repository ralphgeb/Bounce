# Kibi on TikTok: five talking-pet ads

Made with `python3 TamaApp/tools/tiktok/reels.py OUT_DIR TamaApp/tools/tiktok/fonts` (1080 × 1920, 30 fps, 13–16 s, with sound).
Each reel has a hook at the top from the first frame, the pet "talking" in a speech bubble with a chiptune
babble, and ends on the Kibi card ("Free on the App Store"). Text stays clear of TikTok's caption and
buttons (bottom and right).

| Reel | Hook | The joke | Caption idea |
|---|---|---|---|
| 01_hungry | POV: you forgot to feed your pet | guilt trip, then forgiven for a snack | he's not mad. just hungry. 🍙 |
| 02_screentime | your pet just saw your screen time | 5 hours of scrolling, 0 minutes with me | 2 minutes a day. that's all he asks. |
| 03_hats | rate my hat 1-10 | tries on crown, witch, santa, party hat | 22 hats and she needs them ALL 🎩 |
| 04_hatch | wait for it... | egg cracks, chick says hi, gets named Nugget | name yours in the comments 🐣 |
| 05_shared | when you share a pet with your bestie | "you fed me 3 times, Sam cleaned me twice... you're my favorite tho" | tag the friend who'd forget to feed it |

Hashtags to try: #virtualpet #pixelart #cozygames #cozygaming #pixelpet #iphonegames

## Where the link goes

- **As an ad (recommended):** TikTok Ads Manager (ads.tiktok.com) › Create › objective **App promotion** (or
  **Traffic** with the App Store link). Upload a reel, add the call-to-action button **Download**, and paste
  the App Store link. The button sits under the video, so the ad itself needs no link.
- **As a normal post:** TikTok doesn't allow links in captions. Put the App Store link in the profile bio
  (needs a Business account) and say "link in bio".
- Start with all five reels in one ad group at a small daily budget (for example $20/day for 5–7 days),
  then keep the two with the best cost per install and pause the rest. Hooks matter most: try new hooks
  on the winners.
- Music: the reels have their own chiptune and voice. If you'd rather add a trending sound, pick it from
  TikTok's **Commercial Music Library** (ads can't use other songs).

## The main ad: "you didn't open Kibi for 3 days" (reel_hungry.py)

`python3 TamaApp/tools/tiktok/reel_hungry.py OUT.mp4` makes one polished 17-second reel, built on TikTok's
advice for game ads: movement in the first half second (the cat drops in and lands), the hook text from
the first frame, big word-by-word captions in the middle, the real app on a phone halfway through
("just tap Feed"), and a clear end card. The cat keeps one face per moment and moves around: lands,
paces, gets in your face for "HUNGRY.", hops to its bowl, eats, and bounces when it forgives you.
Caption idea: "he's not mad. just hungry." Hashtags: #virtualpet #pixelart #cozygames #cozygaming
