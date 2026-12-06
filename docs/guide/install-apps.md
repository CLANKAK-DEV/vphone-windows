---
title: Install apps
---

Choose **Phone > Install app...**, or drag an `.ipa` onto the
window. From a terminal in the install folder, run
`python vphoned.py install APP.ipa`. Only app files that are not encrypted work.
**Phone > Apps...** lists installed apps and lets you remove them. Install progress and plain
failure reasons appear in the status bar. Dropping a file on the phone picture and the Apps
dialog are still untested by hand.

## What can run

App Store files are encrypted with Apple's FairPlay and tied to an account; they do not run here. The project includes no tool to remove that protection.

All ten tested unencrypted apps installed. Installing successfully does not mean an app draws or is playable: tested Metal apps drew, while OpenGL ES apps failed. No game was played through. See [Compatibility](../compatibility.md) for app versions and individual results.

From 0.3.0, the window sets SpringBoard's `FBLaunchWatchdogScale` to 10, effective from the phone's next start. This gives slow-starting apps more time; osu! and RetroArch then start.

For scripted installation and file transfers, see [Command line](../command-line.md).
