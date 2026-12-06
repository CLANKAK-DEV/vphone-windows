---
title: "0.3: what runs and what does not"
date: 2026-12-06T12:00:00Z
authors: [vphone-windows]
tags: [releases, compatibility]
---

All ten tested unencrypted apps installed. The useful distinction was what happened after installation: tested Metal apps drew, OpenGL ES apps failed, and no game was played through.

<!-- truncate -->

## The ten apps

The tests used open-source projects' own unencrypted `.ipa` files, on one i9-14900F / RTX 4080 SUPER machine with iOS 27.0.1 and eight guest CPUs.

- **osu!** drew setup screens and its main menu through Metal at 56–58 frames/s; touch worked. No song was played.
- **RetroArch** drew its menu through MoltenVK, and therefore Metal, at 40–100 frames/s. Menu taps did not register; no core was run.
- **Dolphin** displayed first-run UIKit screens. No game was run; it needs game files and JIT.
- **Mini vMac** asked for a Mac ROM file as expected.
- **iSH** displayed a working Linux shell, serving as a baseline.
- **iDOS** displayed the gamepad but left the OpenGL ES DOS picture empty.
- **DevilutionX** stayed black with or without shareware data, with no frames reaching the display.
- **VCMI** stayed black.
- **PPSSPP** aborted on an assertion while its first OpenGL ES view loaded.
- **Delta** trapped in `GameView.init` while loading its first OpenGL ES view.

The SDL2 black screens in DevilutionX and VCMI likely share the OpenGL ES problem, but this is unconfirmed. No missing Metal feature was found in the two Metal apps tested; that is a small sample, not a general compatibility claim.

## The launch watchdog

iOS kills an app that takes too long to show its first screen. RetroArch was killed after 19.5 seconds; osu! was killed on a second launch after 5.2 seconds. Setting SpringBoard's `FBLaunchWatchdogScale` to 10 gave both enough time to start. From 0.3.0, the window sets this automatically, effective from the phone's next start.

Menus ran at 40–100 frames/s, so speed was not the first blocker in these tests. Gameplay speed remains unknown. No osu! song, RetroArch core or full game was tried. AMD graphics and CPUs without efficiency cores were not tested because that hardware was unavailable.

Version 0.3 also adds the phone-folder button, install status and Auto-lock settings. Only button steps 1–4 were exercised; the multi-hour build and copy were not run through it. File dropping on the picture and the Apps dialog remain untested by hand.

See the [compatibility table](/docs/compatibility) for versions, results and commands to repeat the attempts, and the [roadmap](/docs/ROADMAP) for the remaining work.
