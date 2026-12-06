---
title: Make a phone folder
---

This is done in WSL2 with
[vphone-linux](https://github.com/atomsprout/vphone-linux/tree/vphone-windows), which restores Apple's firmware
onto a disk image and patches it to boot in the emulator.

## Use the button

Open the app and click **Make a phone folder...** next to **Choose phone folder...**.
After setting up WSL2 with Ubuntu 25.04 or later as the default distro, choose an empty Windows
destination and click **Start**. The default is `%LOCALAPPDATA%\vphone-windows\phone`.
Allow at least 100 GiB free in WSL and 70 GiB at the Windows destination, a few hours, and about
13.5 GB of firmware downloads plus tools and sources. The dialog shows a live log; **Cancel**
stops the build. Start again with the same destination to resume completed steps. When it
finishes, the app selects and remembers the folder for you, so skip the manual copy below.
For the length of the run, the app grants the Linux user password-free sudo and removes it
afterwards. Only steps 1–4 were exercised on the test machine; the multi-hour build and the
copy were not run through the button.

## Manual steps

In an administrator PowerShell, install Ubuntu 25.04 or later (24.04 is too old), then restart:

```powershell
wsl --install -d Ubuntu
```

In the Ubuntu terminal:

```bash
git clone -b vphone-windows https://github.com/atomsprout/vphone-linux.git && cd vphone-linux
./setup/setup.sh
./setup/create-vm.sh --device iPhone17,3 --ios 27.0.1 --scale 2 --name ios27
```

`setup.sh` installs packages and builds the tools (it asks for your Linux password; do not run
it with `sudo`). `create-vm.sh` downloads the firmware, builds the phone and boots it once
inside WSL2. iPhone17,3 with iOS 27.0.1 is the combination this project is tested with; use it
unless you have a reason not to. If either script fails, its own
[README](https://github.com/atomsprout/vphone-linux/tree/vphone-windows#readme) is the place to look.

The firmware comes straight from Apple's servers. `create-vm.sh` fetches these two files itself
(about 13.5 GB together) and keeps them in `~/.cache/vphone`; the addresses are here so you can
see exactly what is downloaded:

- iPhone firmware, iPhone17,3, iOS 27.0.1 (24A446), 12.3 GB:
  [Firmware download](https://updates.cdn-apple.com/2026FallFCS/38dca0ee-bb5d-4132-ad13-62d57bcd6d32/iPhone17,3_27.0.1_24A446_Restore.ipsw)
- cloudOS 26.4, 1.2 GB (the graphics driver is taken from it):
  [Firmware download](https://updates.cdn-apple.com/private-cloud-compute/c0ecdb4b310cf5239ab2b248dd3098eec297dc5aa3bbe6ada27273262b0b8b64)

There is no ready-made phone folder to download: it would contain Apple's iOS, which this
project may not redistribute.

## Copy the phone folder to Windows Stop the phone that `create-vm.sh` left running in
WSL2 (see the vphone-linux README), then copy the folder to a Windows drive, for example:

```bash
mkdir -p /mnt/c/vphone
cp -r --sparse=always ~/vphone-setup-work/devices/ios27 /mnt/c/vphone/
```

The folder holds `Disk.img` (the phone's storage, up to 64 GB), `nvram.bin`, `ecid`,
`config.plist`, `SEPStorage` and the boot ROMs. Keep them together.

## Open the phone

Open **vphone-windows** and choose the Windows folder with `Disk.img` directly inside. The button selects it automatically when finished. See [Install](install.md#first-start) and [Daily use](daily-use.md).
