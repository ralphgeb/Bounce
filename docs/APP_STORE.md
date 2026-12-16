# Kibi: App Store listing (draft)

Set these in App Store Connect (the record is still named "Bounce: A Simple Game"; rename it to Kibi
or, if the name is taken, "Kibi: Pixel Pet").

## English (US and UK)

**Name:** Kibi: Pixel Pet
**Subtitle:** Hatch, raise and walk a tiny friend
**Keywords:** virtual pet,pixel,retro,90s,egg,hatch,cute,walk,steps,care,kawaii,widget,arcade,friends

**Description**

An egg is waiting for you. Keep it warm and see who hatches: a cat, a rabbit, a dog, a bear, a
chick, a fox or a penguin, and once in a thousand eggs, a secret unicorn.

Raise it the way you did in the 90s, without the tiny screen. Feed it, play with it, clean up after
it, give it medicine, turn the light off at bedtime and teach it when it misbehaves. Every call you
miss is a care mistake, and good care shows: great carers raise star adults with golden markings.

- Five stages, baby to senior, each with its own look
- An arcade of eight pixel games starring your pet: a maze in the dark, a brick breaker where
  your pet is the ball, snack match, hop, catch, memory and more
- Your real steps help: every 2,000 cheer it up and keep it trim
- Scan a friend's pet code for a play date, or look after one pet together (no account needed)
- A home-screen widget where you can feed it, clean up and give it a pat without opening the app
- A journal of its whole life, and an album of every pet you've raised
- In English, Japanese, Korean, Simplified Chinese, Spanish, French, German, Portuguese (Brazil) and Arabic
- Powers: charms that make it get sick, hungry, messy or grumpy half as fast
- On iPhone and iPad
- No ads. Coins buy food, toys, 22 hats and powers; optional coin packs
- Each game once a day for free; Kibi Plus (monthly subscription) lets you play as often as you like

**Subscription (required text for App Review):** Kibi Plus, 1 month, £0.99 / $0.99, renews
automatically. Terms of Use: Apple's standard EULA. Privacy Policy:
https://halopro.xyz/kibi/privacy/ (also put this in App Store Connect ›
App Privacy › Privacy Policy URL).

## 日本語

**名前:** Kibi：ドットのペット
**サブタイトル:** たまごからそだてる、ちいさなともだち
**キーワード:** 育成,たまご,ペット,ドット絵,レトロ,平成,かわいい,歩数,散歩,ウィジェット

**説明**

たまごがあなたをまっています。あたためて、だれがうまれるかみてみよう。ねこ、うさぎ、いぬ、くま、ひよこ、きつね、ペンギン…
そして1000こに1こ、ひみつのユニコーン。

ごはん、あそび、おそうじ、くすり、でんき、しつけ。90年代のあの育成ゲームを、いまのスマホで。
よびだしをむしするとおせわミスに。じょうずにそだてると、きんいろのスターになるよ。

- ベビーからシニアまで、5つのすがた
- ペットが主役のミニゲーム8つ
- あなたの歩数がペットのげんきに
- ともだちにペットのカードをおくってあそぼう（アカウントふよう）
- ホーム画面ウィジェット
- ペットのものがたりと、アルバム
- 広告なし。コインでたべもの、おもちゃ、22このぼうし、パワー。コインパックもあります
- ゲームは1日1かいずつむりょう。Kibi Plus（月額）ならなんかいでも

## Before sending a build to App Review

- [ ] **Build with the switch on:** GitHub › Actions › "Tama – upload to TestFlight" › Run workflow › tick
      **"For App Store review"**. That build never shows Settings › Test or the pretend coin checkout. App Review
      runs with a sandbox receipt, like TestFlight, so a normal build would show reviewers the pretend checkout
      (a likely rejection). Ordinary TestFlight builds: leave it unticked.
- [ ] **Kibi Plus and the coin packs** are "Ready to Submit" with their review screenshots
      (docs/tama-plus-review.png, docs/tama-coins-review.png) and attached to the version
      (version page › In-App Purchases and Subscriptions).
- [ ] **Privacy Policy URL:** https://halopro.xyz/kibi/privacy/ (App Privacy › Privacy Policy URL).
- [ ] **Support URL:** needs a page anyone can open, ideally with an email address (the policy's
      "open an issue" link points at this repository, which reviewers may not be able to open).
- [ ] **Age rating:** no violence beyond cartoon, no gambling, no user-generated content (names are shown
      only to friends you share with). Expect 4+.
- [ ] **App Privacy answers** (below), **screenshots** (docs/appstore), name, subtitle, keywords, description.

## App Privacy answers (App Store Connect › App Privacy)

- **Usage Data › Product Interaction:** yes (the anonymous stats: buttons tapped, time played). Not linked to
  the user, not used for tracking. Purpose: Analytics.
- **Identifiers › Device ID:** yes (the random install number made by the app). Not linked, not tracking.
  Purpose: Analytics.
- **Other Data:** yes (the game summary in the stats, the play-date card). Not linked, not tracking.
  Purpose: App Functionality, Analytics.
- **Health & Fitness:** no. Steps are read from Health on the device, never sent anywhere and never put in
  iCloud (the iCloud copy of the game leaves them out).
- **Purchases:** no (handled by Apple; the app sends only whether Kibi Plus is on, as part of the anonymous
  summary). Everything else: not collected.

## Notes for App Review (App Review Information › Notes)

Kibi is a virtual pet. No account or sign-in is needed. To try it: tap the egg to warm it until it hatches,
then use Feed, Play, Clean and the other buttons. The arcade is behind Play. Steps from Apple Health
(optional, asked once) give coins and cheer the pet up; they stay on the device. Sharing a pet with a
friend uses iCloud sharing and needs a second Apple Account. Coin packs (consumable) and Kibi Plus (a
monthly subscription that lifts the once-a-day limit on each arcade game) are in Shop › Coins and on the
arcade page; Restore, Terms of Use and the Privacy Policy are on the Kibi Plus page.
