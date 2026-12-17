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

## Ten social reels in 9 languages (`make10.py`)

Ten short, meme-style reels (13 to 18 s each), every one in English, Japanese, Korean, Simplified
Chinese, Spanish, Portuguese, French, German and Arabic (right to left). Between them they show all
8 pets. Each ends on the localized App Store badge.

```bash
python3 TamaApp/tools/tiktok/make10.py OUTDIR                    # all 90 videos + one zip per language
python3 TamaApp/tools/tiktok/make10.py OUTDIR --lang en --only r03_bedtime --sheet   # a contact sheet
```

Output: `OUTDIR/<lang>/kibi_<name>_<lang>.mp4` and `OUTDIR/kibi_reels_<lang>.zip`. A full run takes
about half an hour on 4 cores.

| # | Reel | Pet | Hook |
| --- | --- | --- | --- |
| 1 | `r01_tier.py` | all 8 | "ranking every Kibi pet (no hate)": a tier list; the unicorn gets its own tier |
| 2 | `r02_chat.py` | all 8 | "POV: the Kibi group chat at 3am": every pet texts in character, then the unicorn joins |
| 3 | `r03_bedtime.py` | bear | "POV: it's 2am and your pet catches you on your phone": "GO. TO. SLEEP." then a TV switch-off |
| 4 | `r04_oops.py` | penguin | "your pet's most embarrassing moment": a poop, a record-scratch freeze, the Clean button |
| 5 | `r05_drama.py` | fox (+ cat) | "my pet when it has a tiny cold": a deathbed speech, then Medicine and "I'M BACK." |
| 6 | `r06_glowup.py` | bunny | "the Kibi glow up is real": instant photos from egg to Wise Elder, with the game's real stage times |
| 7 | `r07_teach.py` | cat | "gentle parenting my pixel cat": tantrum, Teach, "Calm again · Discipline +20" |
| 8 | `r08_custody.py` | chick | "you and your bestie share custody of a pixel chick": two phones in sync, then up to 5 friends |
| 9 | `r09_widget.py` | dog | "your pet lives on your home screen": it escapes the widget, then gets fed from it |
| 10 | `r10_elder.py` | unicorn | "the rarest flex in Kibi": a whole life with 0 mistakes becomes a Wise Elder |

Words: each reel keeps its own table of lines in every language; `loc.py` has the pet names and the
app's own button names (from `Resources/l10n`), so Teach, Clean, Medicine and Wise Elder match the game.
`fx.py` holds the shared effects (night light, app button with a tapping finger, tantrum scribble, TV
switch-off, light rays). The home screen in reel 9 is drawn, with no real apps or brands on it.

## The three main ads

All built on `TamaApp/tools/tiktok/kit.py` (sprites, captions, chiptune sound, end card). Each ends on
Apple's official "Download on the App Store" badge (`appstore_badge*.svg`, unaltered; localized badges
for Japanese, Korean and Simplified Chinese). Add `--sheet SHEET.png` to any script for a contact sheet.

| Reel | Script | Hook |
| --- | --- | --- |
| Cosy room | `reel_hungry.py OUT.mp4 [--lang ja\|ko\|zh]` | "POV: you didn't open Kibi for 3 days" |
| 8 pets | `reel_pets.py OUT.mp4 [--lang ja\|ko\|zh]` | "only 1 in 1000 eggs hatches this pet" (the unicorn: true odds) |
| Arcade | `reel_games.py OUT.mp4 [--lang ja\|ko\|zh]` | "POV: your pet has its own arcade": all 8 games, played live |
| Fit check | `reel_outfits.py OUT.mp4` | "POV: your pet has a better wardrobe than you": the chick, a hat a day, then the real Shop |
| Walk | `reel_walk.py OUT.mp4` | "POV: your pet found out your steps count": the dog, a park walk and the app's real step rewards |

Languages: the first run with `--lang` downloads that language's font from Google Fonts' GitHub into
`tools/tiktok/fonts/` (not committed). The app itself isn't translated into Japanese yet, so the
Japanese reel keeps "Feed" on the phone; in Korean and Chinese the tapped button shows 밥 / 喂食
(the rest of the phone screen is still the English screenshot).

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
