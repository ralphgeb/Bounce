# Kibi: reply to App Review (paste in App Store Connect and in App Review Information › Notes)

Hello, and thank you for reviewing Kibi. Answers to each point follow.

**1. Screen recording**
Attached: a recording on an iPhone running the latest iOS. It starts with launching the app and shows hatching the egg, naming the pet, Feed, Play, Clean, Teach, Light and Medicine, the arcade and a game, the Shop, the Kibi Plus page (with Restore, Terms of Use and Privacy Policy), buying a coin pack and the Kibi Plus subscription in the sandbox, sharing a pet with a friend, and Settings › Delete all my data.
Kibi has no accounts: there is no registration or login, so there is no account to delete. Settings › Delete all my data erases everything the app keeps (on the device, in the user's iCloud, and the anonymous stats on our server).
There is no user-generated content shared publicly. The only thing friends see from each other is a name and a pixel avatar they pick from fixed parts, and only between people who chose to share a pet by sending each other an iCloud invitation. A person can stop sharing or remove a friend at any time (Friends › remove, or Delete all my data).

**2. Purpose and audience**
Kibi is a pixel virtual pet for anyone who enjoys a small, calm daily game, from children to adults. You hatch an egg and raise the pet through five life stages by feeding it, playing with it, cleaning up, putting it to bed and teaching it manners. It gives a few minutes of light-hearted fun each day, eight short arcade games starring your pet, a collection of animals and hats to unlock, and the option to look after a pet together with friends and family.

**3. How to use it**
No login, credentials or sample files are needed.
- Launch the app and tap the egg until it hatches, then name your pet.
- Use the buttons under the pet: Feed, Play, Clean, Light, Medicine, Teach, Walk and Shop. The bars below show hunger, happiness, cleanliness, health, rest and discipline.
- Play opens the arcade: each game can be played once a day for coins.
- Shop sells food, toys, hats and powers for coins. Shop › Coins sells coin packs.
- Steps (optional): Kibi asks once to read today's step count from Apple Health; steps give coins and cheer the pet up. Saying no is fine.
- Friends (optional): the two-hearts button shares the pet through an iCloud invitation; this needs a second Apple Account to try.
- On iPad, and on iPhone Duo opened sideways, the screen shows the pet on the left and everything else on the right.

**4. External services**
- Apple StoreKit (In-App Purchase and the subscription)
- Apple iCloud: key-value storage (the player's own game, synced between their devices) and CloudKit sharing (pets shared with friends)
- Apple HealthKit and Core Motion (today's step count only, read on the device and never sent)
- Apple Game Center (leaderboards)
- Our own small server on Cloudflare Workers: anonymous usage stats (a random install number, no personal data; can be turned off in Settings › Your data) and "play date" cards passed between friends' apps, deleted once picked up or after two weeks.
No ads, no analytics or tracking SDKs, no AI services, no third-party sign-in.

**5. Regions**
The app works the same in every region. It is translated into English, Japanese, Korean, Simplified Chinese, Spanish, French, German, Portuguese (Brazil) and Arabic; only the language and the local prices shown by the App Store change.

**6. Regulated industry or third-party material**
Not applicable. Kibi is not in a regulated industry and contains no third-party protected material: all art, pets, games and sounds were made for the app.

**7. In-App Purchases**
- Coins 100, Coins 550 and Coins 1200 (consumable): in-game coins for food, toys, hats and powers in the Shop. Everything can also be earned for free by playing.
- Kibi Plus, a monthly auto-renewing subscription: lifts the once-a-day limit on each arcade game and unlocks extra avatar parts. Found on the arcade page and in Shop › Coins, with Restore Purchases, Terms of Use and the Privacy Policy on the same page. It renews monthly until cancelled in Settings › your name › Subscriptions.
