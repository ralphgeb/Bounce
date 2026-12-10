# Tama

A retro pixel pet for iPhone and iPad, in English and Japanese. An egg hatches into a cat, rabbit, dog, bear,
chick, fox or penguin (and, once in a thousand eggs, a secret unicorn). It grows through five stages (baby,
child, teen, adult, senior) and needs feeding, playing, cleaning, medicine, bedtime and a bit of
discipline. Your real steps help it.

- **Arcade**: eight little games in the pet's own pixel style, each with its own chiptune loop:
  Left or Right, Catch, Maze (top-down, in the dark, your pet's head finding the star), Bounce
  (your pet is the ball), Snack Match, Tower, Memory and Hop. Each game can be played once a day (as often as you like with **Tama Plus**, a £0.99 monthly subscription), for half its prize in coins plus one energy box; wins pay the full prize; bests are kept.
- **Shop**: everything is bought one at a time with coins: food, toys, 22 hats (250 to 2,500) and
  **Powers**, charms that halve a need for good (sickness, hunger, mess, grumpiness) plus the lucky
  clover for the next egg. Coins come from games, walks, growing up, friends and a daily bonus, or from coin packs
  (consumable in-app purchases; in TestFlight a pretend checkout confirms with Face ID and charges
  nothing).
- **Friends**: your pet's QR code (round dots, the pet in the middle) to scan for a play date, and
  **Together**: look after one pet with a friend through iCloud, no sign-in. Together is switched
  off until the iCloud container is registered (see the note in `TamaApp/project.yml`).

- App: `TamaApp/` (SwiftUI, iOS 17, generated with XcodeGen). Art, icon and sounds are made by the
  scripts in `TamaApp/tools/`.
- iPad and foldables: the screens stay phone-sized in the middle, paper all around; short screens scroll.
- Purchases: run **Tama – set up purchases (coin packs and Tama Plus)** once to create them in App
  Store Connect. Privacy policy: `docs/PRIVACY.md`.
- Build check: every push touching `TamaApp/` compiles it (`.github/workflows/tama-build.yml`).
- TestFlight: run **Tama – upload to TestFlight** by hand from the Actions tab.
- The earlier Bricks games are kept, unchanged, in `Archive/Bricks/`.
