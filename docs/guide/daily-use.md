---
title: Daily use
---

Start **vphone-windows** from the Start menu. Click, drag and long-press with the mouse as a finger; use the keyboard to type.

![Settings in the Windows window](/img/window-settings.png)

## Phone menu and shortcuts

| Action | Shortcut |
|---|---|
| Home | Ctrl+H |
| Lock / Wake | Ctrl+L |
| Volume up | Ctrl+Up |
| Volume down | Ctrl+Down |
| Mute | Ctrl+M |
| Screenshot | Ctrl+S |

**Phone** also offers **Open screenshot folder**, **Install app...**, **Apps...** and **Shut down**. See [Install apps](install-apps.md).

**Phone > Auto-lock** offers Never / 2 / 5 minutes. The setting takes effect from the phone's next start.

## View and status

**View** offers Actual size, 75%, 50% and Fit to screen. Drag the window edges to resize it; the picture scales with it. It opens at a size that leaves part of the screen free.

The status bar shows startup state, action results, screenshot paths, install progress, plain failure reasons and zoom.

## Help and updates

**Help** has Website, Discord, Telegram, Report a problem, Check for updates and About. At startup the app asks GitHub's public release list once whether a newer version exists. If one does, a “Version X is available” link appears in the status bar. Help > Check for updates checks on demand. Nothing is sent except that request.

## Shut down or change folders

Closing the window asks, then shuts iOS down cleanly (about 20 seconds). **Phone > Shut down** and `vphone.cmd -Stop` do the same. If the window helper is forcibly closed, iOS keeps running; use `vphone.cmd -Stop`.

Use **Choose VM folder** from the Start menu to select another phone. From the install folder, use `vphone.cmd -VM <folder>`. See [Command line](../command-line.md).
