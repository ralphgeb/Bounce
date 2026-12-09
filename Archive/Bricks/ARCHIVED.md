# Bricks (archived)

The four-game app (Bounce, Maze, Switch, Hue) that came before Tama. Kept here intact so it can come back
one day: `BounceApp/` is the whole Xcode project (XcodeGen), `workflows/` its build, TestFlight and
in-app purchase workflows, `docs/` its level pictures and sound sampler.

To bring it back: move `BounceApp/` to the repository root and the files in `workflows/` back into
`.github/workflows/`. It shares the bundle ID `com.ralphgeb.bounce` with Tama, so only one of the two
can be on TestFlight at a time (or give one a new bundle ID).
