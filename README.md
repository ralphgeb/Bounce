# Tama

A retro pixel pet for iPhone, in English and Japanese. An egg hatches into a cat, rabbit, dog, bear
or chick (and, once in a thousand eggs, a secret unicorn). It grows through five stages (baby,
child, teen, adult, senior) and needs feeding, playing, cleaning, medicine, bedtime and a bit of
discipline. Your real steps help it. Friends can send each other their pet's card for a play date.

- App: `TamaApp/` (SwiftUI, iOS 17, generated with XcodeGen). Art, icon and sounds are made by the
  scripts in `TamaApp/tools/`.
- Build check: every push touching `TamaApp/` compiles it (`.github/workflows/tama-build.yml`).
- TestFlight: run **Tama – upload to TestFlight** by hand from the Actions tab.
- The earlier Bricks games are kept, unchanged, in `Archive/Bricks/`.
