---
title: First start
---

You need the installed emulator and a complete Windows phone folder. If you have not made one, follow [Make a phone folder](phone-folder.md).

## Choose the folder

1. Open **vphone-windows** from the Start menu.
2. The page titled **vphone-windows: choose your phone folder** explains that the emulator does not include iOS. It offers **Open the step-by-step guide**, a link to the tested Apple firmware, **Make a phone folder...**, **Choose phone folder...** and **Close**.
3. Click **Choose phone folder...**. Pick the folder containing `Disk.img` directly, rather than its parent. If the disk is `C:\vphone\ios27\Disk.img`, choose `C:\vphone\ios27`.
4. The app checks for `Disk.img`, `nvram.bin`, `ecid` and `config.plist`. If anything is absent, it says **That folder is not a phone folder: it has no ...** and lists the missing files. Choose the correct folder or complete the copy.

Keep the whole folder together, including `SEPStorage` and the boot ROMs. The four-file check does not replace keeping all the files produced during creation.

The app remembers the choice in `%APPDATA%\vphone-windows\vm-folder.txt`. Use **Choose VM folder** from the Start menu to change it later.

## Wait for iOS

The window has a menu bar above the phone picture and a status bar below it. During startup it says **iOS is starting (about a minute)**. The tested phone reaches the lock screen in about a minute. The launcher waits for the control daemon, sets the clock and unlocks; the status becomes **Ready**.

If the phone is locked later, **Phone > Home** unlocks it. **Phone > Lock / Wake** locks or wakes it. The first minutes after boot are slower while iOS background work settles.

**Phone** contains phone controls, app installation and shutdown. **View** changes the displayed size. **Help** opens project resources and checks for updates. The status bar shows action results, install progress, failure reasons and zoom. A newer release can appear as a **Version X is available** link.

If the picture stays black for more than a few minutes, inspect `qemu.err.log` and `serial.log` in the phone folder and follow [Troubleshooting](troubleshooting.md). A GPU or driver without `VK_EXT_external_memory_host` is the documented usual cause. If the app says **already running**, shut down the existing phone first.

Continue with [Daily use](daily-use.md) for every menu, shortcuts and shutdown.
