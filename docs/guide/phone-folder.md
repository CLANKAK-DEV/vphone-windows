---
title: Make a phone folder
---

Read [Why there is no ready-made phone](why-no-phone-image.md) before starting.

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
afterwards. The log shows elapsed time for each completed step.

On 2026-12-07, the maker made a phone from nothing on one machine (i9-14900F,
NVIDIA, WSL2 kernel 6.18.58.1, newly installed Ubuntu 26.04 that had never been used).
It was stopped and resumed several times while problems were found and fixed; this was not
one uninterrupted run. Installing packages and building tools took about 20 minutes.
The final resumed run took 2 min 24 s for the setup check, 1 h 43 min 52 s for restore and
firmware install, and 4 min 21 s for copying and checking.
One uninterrupted run, the copied folder on a second PC, AMD/Intel GPUs and other CPUs
remain unverified.

To select a distribution from a source checkout, run this in PowerShell at the repository root
(replace NAME with its name):

```powershell
.\app\vphone-make.ps1 -Distro NAME
```

The button uses the default WSL distribution. The maker stops leftover usbip-autoattach.sh
and usbmuxd-32k helpers in all running distributions before creation and before copying.
All WSL2 distributions share one network and kernel, so another distribution's helpers can
otherwise take the phone's USB device.

## Manual steps

There are three stages: install WSL2, run `setup.sh` (builds the tools), run `create-vm.sh`
(downloads the firmware and builds the phone).

### 1. Install WSL2 with Ubuntu

In an administrator PowerShell, install Ubuntu 25.04 or later (24.04 is too old), then restart:

```powershell
wsl --install -d Ubuntu
```

Open **Ubuntu** from the Start menu and create your Linux user when asked. Check what you have:

```bash
lsb_release -ds
```

```bash
uname -r
```

```bash
df -h ~
```

You need about 100 GiB free. Keep everything in the Linux home directory (`~`), not under
`/mnt/c`: building on a Windows drive from WSL is many times slower.

### 2. Build the tools: `setup.sh`

```bash
git clone -b vphone-windows https://github.com/atomsprout/vphone-linux.git ~/vphone-linux
```

```bash
cd ~/vphone-linux
```

```bash
./setup/setup.sh
```

Do not run it with `sudo`; it asks for your Linux password when it installs packages. Add `-y`
to skip its questions. It prints a `==>` line as each part starts.

Installing packages and building tools took about 20 minutes in the 2026-12-07 run
described above. This is a combined timing, not a separate timing for each build step.

It is safe to run `./setup/setup.sh` again: finished parts are skipped. To check the result:

```bash
ls -l OpenAVB/OpenAVB.bin OpenSEP/OpenSEP.bin
```

```bash
modinfo -F vermagic .build/linux-apfs-rw/apfs.ko
```

The last line must start with the same version as `uname -r`. In the 2026-12-06 tools-only run,
`apfs.ko` was built against Microsoft's kernel source and loaded into the running kernel;
both boot ROMs were present.

:::note If you see "No targets specified and no makefile found"
This happens with the original vphone-linux on recent WSL kernels, at
`Building linux-apfs-rw`, followed by `WARN missing: .../OpenAVB.bin` and
`ERROR step sanity failed` from `create-vm.sh`. The fork above fixes it. See
[Troubleshooting](troubleshooting.md#setupsh-stops-with-no-targets-specified-and-no-makefile-found).
:::

### 3. Build the phone: `create-vm.sh`

```bash
./setup/create-vm.sh --device iPhone17,3 --ios 27.0.1 --scale 2 --name ios27 --no-first-boot
```

This downloads the firmware, restores it onto a disk image and patches it. `--no-first-boot`
leaves the first start to Windows. Allow a few hours. iPhone17,3 with iOS 27.0.1 is the
combination this project is tested with. If it stops, fix what it reports and run the same
command again: it resumes at the failed step. Downloads are retried and resumed.
Restore is tried up to three times; a failure reported by the device
stops that attempt instead of hanging.

If either script fails in a way not covered here, its own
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

## Copy the phone folder to Windows

With `--no-first-boot`, creation leaves the phone stopped. If you started it manually in
WSL2, stop it before copying (see the vphone-linux README). Copy to a Windows drive, for example:

```bash
mkdir -p /mnt/c/vphone
```

```bash
cp -r --sparse=always ~/vphone-setup-work/devices/ios27 /mnt/c/vphone/
```

The folder holds `Disk.img` (64 GB logical size), `nvram.bin`, `ecid`,
`config.plist`, `SEPStorage` and the boot ROMs. Keep them together.

The maker keeps Disk.img sparse on Windows: only the used part takes space. Its copy check
compares nvram.bin, ecid and config.plist completely, checks the disk size and compares
256 sampled 1 MB places across the disk. It does not compare the entire disk image.
The manual copy above does not run this check.

## Open the phone

Open **vphone-windows** and choose the Windows folder with `Disk.img` directly inside. The button selects it automatically when finished. See [First start](first-start.md) and [Daily use](daily-use.md).
