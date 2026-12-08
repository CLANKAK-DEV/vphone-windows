---
title: Install apps
---

You can install unencrypted `.ipa` app packages. App Store downloads use Apple's FairPlay protection and are tied to an account; they do not run here. The project does not remove that protection. Installation does not guarantee working graphics or input.

## Choose an installation method

Start the phone and wait for **Ready**. Use one of these methods:

1. Choose **Phone > Install app...** or press **Ctrl+I**, then choose your `.ipa`.
2. Drag an `.ipa` onto the window, including the phone picture.
3. With Python available, open a terminal in the installed app folder and run:

```powershell
python vphoned.py install APP.ipa
```

From a source checkout, use `python app/vphoned.py install APP.ipa`. Scripted installation of iSH was verified with both Python and PowerShell clients. Dropping a file onto the phone picture remains untested by hand.

## Read installation status

The status bar reports these messages. `NAME`, `N` and `REASON` stand for runtime values:

| Message | Meaning |
|---|---|
| `Installing NAME...` | The install job has started |
| `Installing NAME: uploading N%` | The package is being sent to the phone |
| `Installing NAME: signing and installing...` | Phone-side installation is running |
| `Installed NAME` | Installation completed successfully |
| `Install failed: REASON` | Read the supplied failure reason |

All ten tested unencrypted packages installed, taking 2–46 seconds; the 46-second case was RetroArch's 450 MB package. These are one-machine results, not promised times.

## Open and remove apps

Choose **Phone > Apps...**. The **Apps** dialog initially lists user-installed apps by bundle ID, the identifier iOS uses for each app. It says **User-installed apps. Select an app for details.** Select an entry to see its details.

- Click **Open** to unlock the phone and request the selected app's launch.
- Click **Remove** to uninstall it. The **Remove app** confirmation asks **Remove BUNDLE_ID?**; choose **Yes** to proceed.
- Select **Show system apps** to include system entries.

If the daemon cannot return a full list, the title includes **(incomplete list)** and the detail area explains why. The Apps dialog remains untested by hand; these controls are documented from the implementation.

## Slow launches and compatibility

The launch watchdog is iOS's timer for killing an app that takes too long to show its first screen. Emulated apps can exceed it. From 0.3.0, the window sets SpringBoard's `FBLaunchWatchdogScale` to 10 when the setting is absent; it takes effect from the phone's next start. SpringBoard is iOS's home-screen process. With the change, osu! and RetroArch started instead of being killed during launch.

Tested Metal apps drew correctly as far as tested. OpenGL ES apps failed. The two SDL2 black screens likely share that cause, but this is unconfirmed. RetroArch's menu works; no core was run. osu!'s tutorial level was finished at about 54 frames/s; see [Compatibility](../compatibility.md#osu-in-play).

Read [Compatibility](../compatibility.md) for versions and results, [Command line](../command-line.md) for scripted controls, and [Troubleshooting](troubleshooting.md#an-app-installs-but-does-not-work) for known app failures.
