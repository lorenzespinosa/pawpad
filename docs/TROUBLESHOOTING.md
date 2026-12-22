# Troubleshooting

## macOS won't open Pawpad

Apple hasn't checked this app, so macOS blocks it the first time. If you trust it, open **System Settings > Privacy & Security**, scroll down and click **Open Anyway**.

## No trick works

1. Look at the paw in the menu bar. If it's dimmed, Pawpad is paused: click it and choose **Resume Pawpad**.
2. If the menu starts with **Allow Accessibility…**, or the newer name of that permission, click it and turn Pawpad on.
3. Open **Settings…** and touch the trackpad. The drawing should show a dot for each finger. If it does, Pawpad can read your trackpad and the trick itself may be off. If it doesn't, quit Pawpad and open it again.

## The permission is on, but Pawpad still asks for it

This can happen after you replace the app with a build of your own. Quit Pawpad, run this, then open it and allow it again:

```bash
tccutil reset Accessibility com.lorenzespinosa.pawpad
```

## Three fingers don't middle-click

- Middle click needs the permission above.
- If three-finger drag is on in macOS, three fingers belong to it. Press with four instead. A light tap needs four fingers then too.
- Another app that also uses three fingers can get in the way. Turn it off in one of the two.

## The page scrolls while I slide

Pawpad needs the permission to hold the page still. Also check that **Keep pages from scrolling** is on under **Settings > Sliders**.

## The level doesn't change

- **Volume:** some outputs, such as many HDMI displays, have no volume that macOS can change.
- **Brightness:** only the built-in display changes, not an external one.
- **Keyboard light:** your Mac needs a keyboard with a backlight.

## A trick runs when I don't want it to

- Turn on **Ignore touches while typing** under **Settings > General**.
- Make **Edge width** smaller, or let a slide start only on the lower part of the edge, under **Settings > Sliders**.
- Turn on **Only while holding fn or ⌥** under **Settings > General**.

## A corner no longer clicks

A spot with an action stops clicking when you tap it, so that a double tap doesn't click twice. Set the spot to **Nothing** to get the click back. Pressing down still clicks.

## A trick stopped after a macOS update

Pawpad uses parts of macOS that Apple can change at any time. Please [open an issue](https://github.com/lorenzespinosa/pawpad/issues/new/choose) with your macOS version.

## Start over

Quit Pawpad, then delete its settings:

```bash
defaults delete com.lorenzespinosa.pawpad
```
