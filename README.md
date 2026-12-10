# Tama

A retro pixel pet for iPhone, in English and Japanese. An egg hatches into a cat, rabbit, dog, bear,
chick, fox or penguin (and, once in a thousand eggs, a secret unicorn). It grows through five stages (baby,
child, teen, adult, senior) and needs feeding, playing, cleaning, medicine, bedtime and a bit of
discipline. Your real steps help it.

- **Arcade**: eight little games in the pet's own pixel style, each with its own chiptune loop:
  Left or Right, Catch, Maze (top-down, in the dark, your pet's head finding the star), Bounce
  (your pet is the ball), Snack Match, Tower, Memory and Hop. Each game costs half its prize in coins plus one energy box; wins pay the full prize; bests and levels are kept.
- **Shop**: everything is bought one at a time with coins (snacks from 2 coins, toys and hats 50 to
  300). Coins come from games, walks, growing up, friends and a daily bonus, or from coin packs
  (consumable in-app purchases; in TestFlight a pretend checkout confirms with Face ID and charges
  nothing).
- **Friends**: your pet's QR code (round dots, the pet in the middle) to scan for a play date, and
  **Together**: look after one pet with a friend through iCloud, no sign-in. Together is switched
  off until the iCloud container is registered (see the note in `TamaApp/project.yml`).

- App: `TamaApp/` (SwiftUI, iOS 17, generated with XcodeGen). Art, icon and sounds are made by the
  scripts in `TamaApp/tools/`.
- Build check: every push touching `TamaApp/` compiles it (`.github/workflows/tama-build.yml`).
- TestFlight: run **Tama – upload to TestFlight** by hand from the Actions tab.
- The earlier Bricks games are kept, unchanged, in `Archive/Bricks/`.
