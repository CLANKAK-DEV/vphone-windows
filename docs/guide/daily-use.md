---
title: Daily use
---

Start **vphone-windows** from the Start menu. Click to tap, drag to swipe, and hold the mouse button for a long press. Type with the keyboard. The mouse supplies one finger; multi-touch and controller support remain roadmap work.

![Settings in the Windows window](/img/window-settings.png)

## Phone menu

| Item | Shortcut | Action |
|---|---|---|
| Install app... | Ctrl+I | Choose an unencrypted `.ipa`; see [Install apps](install-apps.md) |
| Apps... | | List, open or remove installed apps |
| Home | Ctrl+H | Go Home, or unlock if locked |
| Lock / Wake | Ctrl+L | Lock the phone or wake a blanked screen |
| Auto-lock > Never | | Disable automatic locking from the next start |
| Auto-lock > After 2 minutes | | Set the delay from the next start |
| Auto-lock > After 5 minutes | | Set the delay from the next start |
| Background services > Fewer (no Siri, Wallet, Find My, App Store...) | | Apply the trimmed service profile from the next start |
| Background services > All | | Restore disabled services from the next start |
| Volume up | Ctrl+Up | Raise volume |
| Volume down | Ctrl+Down | Lower volume |
| Mute | Ctrl+M | Switch mute |
| Screenshot | Ctrl+S | Save a JPEG screenshot |
| Open screenshot folder | | Open the screenshot directory in Explorer |
| Export phone... | | Shut down, then export to a new ZIP file |
| Shut down | | Close through the shutdown confirmation |

Auto-lock writes the phone setting; it takes effect when iOS next starts. The menu has not been clicked by hand in testing. Sound works but is quiet and has not been tuned.

Screenshots go into `vphone` inside your Windows Pictures folder. Names use `vphone-yyyyMMdd-HHmmss.jpg`. The status bar reports **Saved NAME (Phone > Open screenshot folder)**. Use **Open screenshot folder** to find the actual directory, including when Windows redirects Pictures.

## View menu

| Item | Shortcut |
|---|---|
| Actual size | Ctrl+1 |
| 75% | Ctrl+2 |
| 50% | Ctrl+3 |
| Fit to screen | Ctrl+0 |

The shell limits the size to the screen's working area. You can also drag the window edges; the picture scales with it. The window initially leaves part of the screen free. The status bar shows zoom along with startup state, action results and install progress.

## Help menu

| Item | Action |
|---|---|
| Website | Open the project site |
| Discord | Open the project Discord |
| Telegram | Open the project Telegram |
| Follow on X | Open the linked X page |
| Report a problem | Open GitHub issues |
| Check for updates | Check GitHub's public release list now |
| About | Show the app version and project information |

The current source includes **Follow on X**. At startup the app checks GitHub's public release list once. If a newer version exists, the status bar offers **Version X is available**. Nothing is sent except that request. Download and run the new installer yourself; see [Install](install.md#update).

## Shut down and change phones

Close the window or choose **Phone > Shut down**, then confirm. This requests a clean iOS shutdown, which took about 20 seconds in testing. Let it finish before starting again, copying the phone folder or replacing the emulator.

The window helper and iOS are separate processes. Forcibly closing the helper can leave iOS running without a picture. From the install folder, request shutdown with:

```powershell
.\vphone.cmd -Stop
```

Use **Choose VM folder** in the Start menu to select another phone, or run this from the install folder:

```powershell
.\vphone.cmd -VM "C:\vphone\ios27"
```

## Move a phone to another PC

Use **Phone > Export phone...** and choose a new ZIP file. The app shuts down
the phone first and exports after QEMU exits. Wait for export to finish.
For command-line export, stop the phone first, then use `vphone.cmd -VM FOLDER -Export FILE.zip`.
An existing archive is not overwritten.
Allow room for the ZIP as well as the source phone; archive size depends on
the phone's contents.

Install the emulator on the other PC. Use **Choose VM folder** to open the
first-start page, then **Open an exported phone...**. Select the ZIP and a new
empty destination folder. Import checks file lengths and ZIP checksums and
creates a sparse `Disk.img`. Allow space for the uncompressed phone; the import
space check uses its full logical size. Normal runtime needs no WSL.

An exported phone contains Apple software and personal data. Move it only
between your own PCs; it must not be shared or published. Keep archives private.
Opening one on a second PC remains unverified.

## Performance options

Wait through the first few minutes of iOS background work before judging performance. QEMU uses performance cores by default on detected hybrid CPUs. To compare all host cores, use:

```powershell
.\vphone.cmd -AllCores
```

The paired tests found steadier scrolling with performance-core pinning. Non-hybrid CPUs, multiple processor groups and detection failures retain the existing affinity. More host or guest CPUs did not solve the serial launch bottleneck.

Trimming services is optional, not automatic. Choose
**Phone > Background services > Fewer (no Siri, Wallet, Find My, App Store...)** to disable
background services for those features. Weather and `com.apple.generativeexperiencesd`
remain enabled. **Phone > Background services > All** restores disabled services.
Restart the phone for either choice to take effect.

With Python available, the command-line option from the install folder is:

```powershell
python vphoned.py services trimmed
```

Reboot the phone for it to take effect. It keeps Weather by default. In the recorded comparison it reduced idle use from 0.58 to 0.41 host cores; scrolling was within noise. Restore disabled services on the next boot with:

```powershell
python vphoned.py services none
```

See [Benchmarks](../benchmarks.md) for conditions and caveats and [Command line](../command-line.md) for more controls.
