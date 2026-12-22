<img src="brand/icon.png" width="128" alt="Pawpad icon">

# Pawpad

Teach your trackpad new tricks.

Pawpad is a small, free menu bar app for Macs with a trackpad.

## The tricks

- **Slide an edge.** The right edge changes the volume and the left edge the brightness. You can swap them, use the keyboard light, or move both to the top edge.
- **Double-tap a spot.** The top right corner mutes the sound. The four corners and the middle of the top and bottom edges can each mute, play or pause, open Mission Control, Show Desktop or Control Center, run a shortcut or a command, or open an app.
- **Press with three fingers** to middle-click, for example to open a link in a new tab. A light tap with three or four fingers can do it too.
- **Swipe**, if you turn it on: along the bottom edge to change the track, or down from the top edge with two fingers for Control Center.

Every kind of trick has its own switch.

## Install

You need a Mac with Apple silicon, macOS 14 or later, and a trackpad.

1. Download the .dmg from [Releases](https://github.com/lorenzespinosa/pawpad/releases) and drag Pawpad to Applications.
2. Open it. macOS blocks it, because I don't have a paid Apple developer account and Apple hasn't checked this app. If you trust it, go to **System Settings > Privacy & Security** and click **Open Anyway**.
3. Allow Pawpad under **Accessibility** when it asks. It needs this to turn a press into a middle click and to keep pages from scrolling while you slide. From macOS 27.0 this permission is called **Device Control and Data Access**, and from 27.3 **System & App Protection Override**.

If another app already uses the edges or a three-finger press, turn that off there first, or both will react.

## Privacy

No account, no tracking and no update checks. Pawpad reads where your fingers are to recognize a trick and doesn't save it. Pawpad itself never connects to the internet.

## Good to know

- Pawpad uses parts of macOS that Apple doesn't document. A macOS update can break a trick, and it can't be in the App Store.
- Brightness only changes the built-in display.
- It works with trackpads, not with the Magic Mouse.

Something off? Please [open an issue](https://github.com/lorenzespinosa/pawpad/issues).

## Build it yourself

With Xcode or its Command Line Tools installed:

```bash
./build.sh test
./build.sh dmg
```

The app and the .dmg end up in `build/`. Your own build is signed without a certificate, so macOS asks for the permission again after each one.

## License

[GPL-3.0-or-later](LICENSE). Credits are in [CREDITS.txt](Support/CREDITS.txt).
