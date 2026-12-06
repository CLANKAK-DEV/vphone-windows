---
title: Overview
---

vphone-windows runs a full iOS 27 virtual iPhone as a normal windowed app on x86-64 Windows, with the screen rendered by the host GPU. It is a native Windows port of the vphone-linux stack; nothing runs inside WSL or a Linux VM at run time.

This is an early proof of feasibility, tested on one machine. The installer contains the emulator, not iOS. You make a phone folder yourself from firmware Apple publishes.

![iOS 27 home screen in the Windows shell](/img/window-home.png)

## What works

Tested on one machine: Windows 11, Intel hybrid CPU (16 P-threads used), 32 GB RAM, RTX 4080 SUPER,
iOS 27.0.1 (iPhone17,3 image, 2x display scale).

- Boots to the lock screen in about a minute; the launcher then sets the clock and unlocks.
- Home screen, Settings, Safari (real web pages), Weather with live data, home-screen widgets,
  video playback in Safari.
- Sound: iOS plays through a virtio sound device. It is quiet; the volume is not tuned yet.
- Touch (tap, swipe, long press) with the mouse on the window, and keyboard input.
- Battery level in the status bar, from an emulated battery that can be changed while running.
- One window with an icon: a menu bar on top, the iPhone picture, and a status bar at the bottom.
  - **Phone** menu: Home (Ctrl+H), Lock / Wake (Ctrl+L), Volume up (Ctrl+Up), Volume down
    (Ctrl+Down), Mute (Ctrl+M), Screenshot (Ctrl+S), Open screenshot folder, Shut down.
    **Phone > Auto-lock** offers Never / 2 / 5 minutes, from the phone's next start.
  - **View** menu: Actual size, 75%, 50%, Fit to screen. The window can also be resized by
    dragging; the picture scales with it. It opens at a size that leaves part of the screen free.
  - **Help** menu: Website, Discord, Telegram, Report a problem, Check for updates, About.
  - The status bar shows what iOS is doing ("iOS is starting", "Ready"), the result of an action
    (the volume level, where a screenshot was saved), install progress and plain failure
    reasons, and the current zoom.
- New-version check: when the window opens it asks GitHub's public release list once whether a
  newer version exists and, if so, shows "Version X is available" as a link in the status bar.
  Help > Check for updates does the same on demand. Nothing is sent except that request.
- Clean shutdown: closing the window asks, then shuts iOS down; so do Phone > Shut down and
  `app\vphone.cmd -Stop` (about 20 seconds).
- **Speed: slow compared with a real phone.** With `tools/bench.py`, measured from the launch
  call six minutes after boot, with trimmed services and QEMU pinned to performance cores,
  an app appears in about 3.5–5 seconds; scrolling in an open app runs at about 70 frames per
  second. The earlier figures used a different method: from a tap, early after boot, with
  default services and no pinning. Idle on the home screen uses 0.4–0.6 host cores with trimmed
  services (0.58–0.69 before). The phone is slower in the first minutes after boot.



See [app compatibility](../compatibility.md) for the ten apps tried. Metal apps drew as far as tested; OpenGL ES apps failed. Gameplay remains untested.

## Requirements

Windows 10/11 x64; a Vulkan graphics card with `VK_EXT_external_memory_host` (tested on NVIDIA only); 16 GB RAM or more; WSL2 to make the phone folder. Allow at least 100 GiB free in WSL and 70 GiB at the Windows destination when using the phone-folder button.

## Known limits

- **Sound is quiet.** The volume is not tuned yet. `sound=off` on the machine turns the sound
  device off; `audiodev=<id>` picks a QEMU audio backend.
- **Camera opens but shows no picture.** Nothing feeds it frames yet.
- **Slow for a few minutes after boot.** iOS background services keep several cores busy; frame
  rates are roughly a third lower until they finish.
- **Location Services are off in a fresh image.** Weather needs them on and a location set (see
  `app/vphoned.py location`), then its permission prompts answered once.
- **The installer has no phone image.** It contains the emulator, not iOS. Making the image still
  needs WSL2 and a few hours.
- **The installer was tested on one machine only.**
- **The window is drawn by a helper process.** If that helper is closed forcibly, the picture
  goes away while iOS keeps running. `vphone.cmd -Stop` still shuts it down cleanly.
- **No long-run stability testing.**
- The Windows code in the graphics libraries is new and only partly reviewed.

Apple ID, App Store, iCloud and iMessage are not planned: no workable sign-in route is known. App Store files are encrypted and do not run. See the [roadmap](../ROADMAP.md).

Start with [Install](install.md), then [Make a phone folder](phone-folder.md).
