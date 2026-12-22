# Contributing to Pawpad

Thanks for helping. Bug reports, ideas and pull requests are all welcome.

- **Something is broken:** check [Troubleshooting](docs/TROUBLESHOOTING.md), then [report it](https://github.com/lorenzespinosa/pawpad/issues/new/choose).
- **An idea for a trick:** [suggest it](https://github.com/lorenzespinosa/pawpad/issues/new/choose) before you build it, so we can agree on how it should work.
- **A small fix:** open a pull request right away.

## Set up

You need a Mac with Apple silicon, macOS 14 or later and the Xcode Command Line Tools. Pawpad has no other dependencies.

```bash
./build.sh test
```

```bash
./build.sh
```

The first command runs the tests. The second builds `build/Pawpad.app`. Quit any other copy of Pawpad before you open yours, or both will react to the same touch.

Your build is signed without a certificate, so macOS asks for the permission again after each one. If the switch is on but nothing happens, see [this fix](docs/TROUBLESHOOTING.md#the-permission-is-on-but-pawpad-still-asks-for-it).

## Where things are

| Folder | What's in it |
| --- | --- |
| `Sources/PawpadCore` | Everything that decides: which touch is which trick. It needs nothing from macOS, so its tests also run on Linux. |
| `Sources/Pawpad/Touch` | Reads the fingers from the trackpad |
| `Sources/Pawpad/Edges` | Sliders, double taps, swipes and the level bar |
| `Sources/Pawpad/MiddleClick` | The three-finger press and the light tap |
| `Sources/Pawpad/Tricks` | Runs the actions |
| `Sources/Pawpad/System` | Volume, brightness, keyboard light, the permission and the login item |
| `Sources/Pawpad/UI` | Settings, the welcome window and the drawing of the trackpad |
| `Tests/PawpadTests` | The tests, as a small program of their own |

## What fits Pawpad

- **It stays on your Mac.** Nothing connects to the internet.
- **One permission.** A trick shouldn't need another one.
- **Everyday gestures keep working.** A trick must not get in the way of pointing, scrolling, clicking or the gestures macOS has.
- **Every kind of trick can be turned off.** A new one that could surprise people starts turned off.
- **Plain words** in the app and in the guides.

## Check your change

1. Add or update a test when you change how a touch is recognized.
2. Run `./build.sh test`.
3. Try it on a real trackpad. The tests can't tell you how a trick feels.
4. Draw the windows if you changed one, and look at the pictures in `build/pictures`:

```bash
build/Pawpad.app/Contents/MacOS/Pawpad --selftest build/pictures
```

## Pull requests

- Keep each one about a single thing, and say what changes for the person using Pawpad.
- Say which Mac, trackpad and macOS version you tried it on.
- Add a line under **Unreleased** in the [changelog](CHANGELOG.md) if people will notice the change.

GitHub builds and tests every pull request on a Mac. Your contribution is shared under the project's license, [GPL-3.0-or-later](LICENSE).
