# Privacy

Pawpad has no account, no tracking and no ads.

## What it reads

- **Your fingers on the trackpad:** where they are, how many there are and how large each touch is. Pawpad uses this to recognize a trick and to draw your fingers in Settings. It isn't saved.
- **Clicks, scrolling and where the pointer is,** to turn a press into a middle click and to hold the page and the pointer still while you slide.
- **When you last pressed a key,** so touches can be ignored while you type, and whether you're holding fn, ⌥ or ⇧. It doesn't read what you type.
- **The names of your shortcuts,** when you pick **Run a shortcut** for a spot, so you can choose one from a list.

## What it saves

Only your settings, on your Mac, in `~/Library/Preferences/com.lorenzespinosa.pawpad.plist`. That includes the shortcut names, commands and apps you picked.

## What it sends

Nothing. Pawpad never connects to the internet, not even to check for updates. A shortcut, command or app that you choose for a trick can connect on its own.

## The one permission

Pawpad asks for **Accessibility**. From macOS 27.0 it is called **Device Control and Data Access**, and from 27.3 **System & App Protection Override**. This permission lets an app see and change clicks and key presses, so only give it to apps you trust.

Pawpad uses it to:

- turn a three-finger press into a middle click
- keep the page from scrolling while you slide
- stop a double tap from also clicking
- press the media keys and the Control Center shortcut for you

Without it, the sliders still work, and so do muting, Mission Control, Show Desktop, shortcuts, commands and apps. You can turn the permission off at any time in **System Settings > Privacy & Security**.

If a command you wrote controls another app, macOS asks you about that separately.
