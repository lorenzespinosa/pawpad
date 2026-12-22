<p align="center">
  <img src="brand/icon.png" width="128" alt="Pawpad icon">
</p>

<h1 align="center">Pawpad</h1>

<p align="center">
  Teach your trackpad new tricks.<br>
  A small, free menu bar app for Mac.
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#the-tricks">Tricks</a> ·
  <a href="docs/PRIVACY.md">Privacy</a> ·
  <a href="docs/TROUBLESHOOTING.md">Help</a> ·
  <a href="CHANGELOG.md">Changelog</a> ·
  <a href="CONTRIBUTING.md">Contributing</a>
</p>

<p align="center">
  <a href="https://github.com/lorenzespinosa/pawpad/releases/latest"><img src="https://img.shields.io/github/v/release/lorenzespinosa/pawpad?label=release&color=c42c52" alt="Latest release"></a>
  <a href="https://github.com/lorenzespinosa/pawpad/actions/workflows/build.yml"><img src="https://github.com/lorenzespinosa/pawpad/actions/workflows/build.yml/badge.svg?branch=main" alt="Build status"></a>
  <a href="#what-you-need"><img src="https://img.shields.io/badge/macOS-14%2B%20Apple%20silicon-14181b" alt="macOS 14 or later, Apple silicon"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--or--later-14181b" alt="License: GPL 3.0 or later"></a>
</p>

<p align="center">
  <img src="docs/assets/tricks.svg" width="860" alt="Animation: a finger slides up the right edge of a trackpad and the volume rises, a double-tap in the corner mutes it, and a press with three fingers opens a link in a new tab">
</p>

The edges and corners of your trackpad don't do much. Pawpad gives them a job: slide an edge to change the volume or the brightness, double-tap a corner to mute, and press with three fingers to middle-click. It has no account, no tracking and no ads.

## The tricks

| Do this | And this happens | At first |
| --- | --- | --- |
| **Slide an edge** | Changes the volume, the brightness or the keyboard light | On |
| **Double-tap a spot** | Runs the action you picked for that spot | On, top right mutes |
| **Press with three fingers** | Middle-clicks, for example to open a link in a new tab | On |
| **Tap with three or four fingers** | Middle-clicks without pressing | Off |
| **Swipe along the bottom edge** | Goes to the next or previous track | Off |
| **Swipe down from the top edge with two fingers** | Opens Control Center | Off |

There are six spots to double-tap: the four corners, and the middle of the top and bottom edges. Each one can:

- mute the sound, or play and pause
- open Mission Control, Show Desktop or Control Center
- run a shortcut from the Shortcuts app, or a command
- open an app

## Make it yours

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/settings-sliders-dark.png">
    <img src="docs/assets/settings-sliders-light.png" width="400" alt="The Sliders settings: a drawing of the trackpad, with the left edge set to brightness and the right edge to volume">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/settings-sections-dark.png">
    <img src="docs/assets/settings-sections-light.png" width="400" alt="The Double-tap settings: Mission Control, Mute, Play or pause and a shortcut, each on its own corner">
  </picture>
</p>

- **Pick what each edge does**, or move both sliders to the top edge.
- **Set how it feels:** edge width, sensitivity, step size and haptic feedback. Hold ⇧⌥ while you slide for finer steps.
- **Avoid accidents:** Pawpad ignores touches while you type. You can also make the edges and double taps work only while you hold fn or ⌥.
- **Turn off what you don't use.** Every kind of trick has its own switch, and the menu bar icon can pause them all.

The drawing in Settings shows your fingers as you touch the trackpad, so you can see where each spot is.

## Install

1. Download the .dmg from the [latest release](https://github.com/lorenzespinosa/pawpad/releases/latest) and drag Pawpad to Applications.
2. Open it. macOS blocks it the first time, because I don't have a paid Apple developer account and Apple hasn't checked this app. If you trust it, go to **System Settings > Privacy & Security** and click **Open Anyway**.
3. Allow Pawpad under **Accessibility** when it asks. From macOS 27.0 this permission is called **Device Control and Data Access**, and from 27.3 **System & App Protection Override**. [Why it needs this](docs/PRIVACY.md#the-one-permission).

If another app already uses the edges or a three-finger press, turn that off there first, or both will react.

### What you need

- A Mac with Apple silicon
- macOS 14 or later
- A built-in trackpad or a Magic Trackpad

### Uninstall

Turn off **Open Pawpad at login** in Settings, quit Pawpad from its menu, and move it to the Trash. To delete your settings too:

```bash
defaults delete com.lorenzespinosa.pawpad
```

## Private by design

Pawpad reads where your fingers are to recognize a trick, and doesn't save it. It never connects to the internet, not even to check for updates. The [privacy page](docs/PRIVACY.md) has the details.

## Good to know

- Pawpad uses parts of macOS that Apple doesn't document. A macOS update can break a trick, and it can't be in the App Store.
- Brightness only changes the built-in display.
- It doesn't work with the Magic Mouse.
- To hear about new versions, choose **Watch > Custom > Releases** at the top of this page.

Is something not working? Start with [Troubleshooting](docs/TROUBLESHOOTING.md), or [open an issue](https://github.com/lorenzespinosa/pawpad/issues/new/choose).

## Build it yourself

You only need the Xcode Command Line Tools.

```bash
git clone https://github.com/lorenzespinosa/pawpad.git
```

```bash
cd pawpad && ./build.sh dmg
```

The app and the .dmg end up in `build/`. Your own build is signed without a certificate, so macOS asks for the permission again after each one.

## Contributing

Bug reports, ideas for tricks and pull requests are welcome. The [contributing guide](CONTRIBUTING.md) explains how the code is laid out and how to check a change.

## License

[GPL-3.0-or-later](LICENSE). Pawpad reuses some open-source code, credited in [CREDITS.txt](Support/CREDITS.txt).

<p align="center">
  <sub>Made by <a href="https://lorenzespinosa.com">Lorenz Espinosa</a></sub>
</p>
