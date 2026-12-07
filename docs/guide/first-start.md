---
title: First start
---

You need the installed emulator and a complete Windows phone folder. If you have not made one, follow [Make a phone folder](phone-folder.md).

## Choose the folder

1. Open **vphone-windows** from the Start menu.
2. The page titled **vphone-windows: choose your phone folder** explains that the emulator does not include iOS. It offers **Open the step-by-step guide**, a link to the tested Apple firmware, **Make a phone folder...**, **Choose phone folder...**, **Open an exported phone...** and **Close**.
3. Click **Choose phone folder...**. Pick the folder containing `Disk.img` directly, rather than its parent. If the disk is `C:\vphone\ios27\Disk.img`, choose `C:\vphone\ios27`.
4. The app checks for `Disk.img`, `nvram.bin`, `ecid` and `config.plist`. If anything is absent, it says **That folder is not a phone folder: it has no ...** and lists the missing files. Choose the correct folder or complete the copy.

Keep the whole folder together, including `SEPStorage` and the boot ROMs. The four-file check does not replace keeping all the files produced during creation.

The app remembers the choice in `%APPDATA%\vphone-windows\vm-folder.txt`. Use **Choose VM folder** from the Start menu to change it later.

To move your own phone from another PC, choose **Open an exported phone...**,
then select its ZIP and an empty folder. See [Daily use](daily-use.md#move-a-phone-to-another-pc).
The archive contains Apple software and personal data; do not share or publish it.

## Wait for iOS

A newly made phone has not started in WSL. Its first start happens on Windows.
The window waits for iOS to prepare its data and shows
**First start: iOS is preparing its data (20 minutes or more)**. Let it finish.
It then skips the setup assistant and unlocks. The status is **First start finished**.

In this first session the phone still locks itself about once a minute, and the window unlocks it
again after some seconds. Shut the phone down and start it once more to end this: about a minute
after **Ready**, the window sets Auto-lock to Never. It does this only on a phone where Auto-lock was
never chosen. To choose another value, use **Phone > Auto-lock**. iOS has the same setting under
Settings > Display & Brightness > Auto-Lock; choosing it there was not tested.

In the 0.3.3 test (i9-14900F, NVIDIA, 2026-12-07) this took about 13 minutes without any input;
an earlier test phone took about 45 minutes. App icons can stay grey squares for the first minutes.

On later starts, the window has a menu bar above the phone picture and a status bar below it.
It says **iOS is starting (about a minute)**. The previously tested phone reaches the lock
screen in about a minute; this is not a timing for a new phone's data preparation.
The launcher waits for the control daemon, sets the clock and unlocks; the status becomes **Ready**.

If the phone is locked later, **Phone > Home** unlocks it. **Phone > Lock / Wake** locks or wakes it. The first minutes after boot are slower while iOS background work settles.

**Phone** contains phone controls, app installation and shutdown. **View** changes the displayed size. **Help** opens project resources and checks for updates. The status bar shows action results, install progress, failure reasons and zoom. A newer release can appear as a **Version X is available** link.

If the picture stays black for more than a few minutes, inspect `qemu.err.log` and `serial.log` in the phone folder and follow [Troubleshooting](troubleshooting.md). A GPU or driver without `VK_EXT_external_memory_host` is the documented usual cause. If the app says **already running**, shut down the existing phone first.

Continue with [Daily use](daily-use.md) for every menu, shortcuts and shutdown.
