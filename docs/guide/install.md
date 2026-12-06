---
title: Install
---

There are two parts: the Windows app and a **phone folder** containing iOS. Installing the app does not create that folder.

## Install the Windows app

Download `vphone-windows-<version>-setup.exe` from the
[releases page](https://github.com/atomsprout/vphone-windows/releases/latest) and run it. It is
not code-signed, so SmartScreen warns: choose "More info", then "Run anyway". It installs for
the current user, without administrator rights, to `%LOCALAPPDATA%\Programs\vphone-windows`,
and adds Start-menu shortcuts ("vphone-windows", "Choose VM folder", README, Uninstall).

## First start

Open **vphone-windows** from the Start menu. If you do not have a phone folder, follow [Make a phone folder](phone-folder.md). You can use the button on the first-start page or the manual WSL2 steps.

If you already have one, choose the folder that has `Disk.img` directly inside, for example `C:\vphone\ios27`. It must also contain `nvram.bin`, `ecid` and `config.plist`. The app remembers your choice. The home screen appears after about a minute; the first few minutes are slower while iOS settles.

Use **Choose VM folder** from the Start menu to change the folder later. Continue with [Daily use](daily-use.md), or see [Troubleshooting](troubleshooting.md).
