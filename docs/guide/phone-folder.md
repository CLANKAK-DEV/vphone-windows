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
afterwards. Only steps 1–4 were exercised on the test machine; the multi-hour build and the
copy were not run through the button.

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
to skip its questions. It prints a `==>` line as each part starts:

| Line you see | What happens | Time on the test machine |
| --- | --- | --- |
| `Installing system packages` | `apt` installs compilers and libraries | not timed (already installed) |
| `Fetching submodules` | Gets the QEMU, reims-vgpu and metal2vulkan forks | about 1 minute |
| `Building reims-vgpu` | Rust build of the graphics library | a few minutes |
| `Building QEMU` | The Linux emulator used to make the phone | a few minutes |
| `Building vphone-cli's firmware tooling` | Swift build of the firmware patcher | about 7 minutes |
| `Building linux-apfs-rw for kernel ...` | Downloads Microsoft's WSL kernel source, builds it once, then builds the APFS file-system module against it | about 3 minutes |
| `Setting up the vphone-cli 2.17.1 release bundle` | Downloads the boot ROMs (`OpenAVB.bin`, `OpenSEP.bin`) | under a minute |
| `Setup complete` | Done | |

The whole run took 21 minutes on the test machine (i9-14900F, 24 threads, WSL kernel
6.18.58.1, Ubuntu 26.04) on 2026-12-06, in a fresh clone with the system packages and the Swift
toolchain already installed from an earlier run. A first run on clean Ubuntu, including
package installation and timing, remains unverified. The checkout grew to 21 GB, 9 GB of it the kernel
tree.

It is safe to run `./setup/setup.sh` again: finished parts are skipped. To check the result:

```bash
ls -l OpenAVB/OpenAVB.bin OpenSEP/OpenSEP.bin
```

```bash
modinfo -F vermagic .build/linux-apfs-rw/apfs.ko
```

The last line must start with the same version as `uname -r`. In the verified run,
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
./setup/create-vm.sh --device iPhone17,3 --ios 27.0.1 --scale 2 --name ios27
```

This downloads the firmware, restores it onto a disk image, patches it, and boots the phone
once inside WSL2. Allow a few hours, most of it downloading. iPhone17,3 with iOS 27.0.1 is the
combination this project is tested with; use it unless you have a reason not to. If it stops,
fix what it reports and run the same command again: it resumes at the failed step. The phone
used for this project's testing was made this way with the original vphone-linux; this step
was not repeated with the fork, which does not change `create-vm.sh`.

:::note If the first start fails inside WSL
`create-vm.sh` ends by starting the new phone once inside WSL (`▶ booted`). WSL has no real
graphics card there, and on the test machine this step stopped with
`reims-vgpu: fatal: ... the Vulkan runtime refused it` and `ERROR QEMU exited`. If every step
up to `cfw` is done, the phone is built: copy the folder to Windows as below and open it. From
0.3.2 the Windows app finishes the first start itself, which takes 20 minutes or more once
(about 45 minutes on the test machine), and then shows the home screen.
:::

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

Stop the phone that `create-vm.sh` left running in
WSL2 (see the vphone-linux README), then copy the folder to a Windows drive, for example:

```bash
mkdir -p /mnt/c/vphone
```

```bash
cp -r --sparse=always ~/vphone-setup-work/devices/ios27 /mnt/c/vphone/
```

The folder holds `Disk.img` (the phone's storage, up to 64 GB), `nvram.bin`, `ecid`,
`config.plist`, `SEPStorage` and the boot ROMs. Keep them together.

## Open the phone

Open **vphone-windows** and choose the Windows folder with `Disk.img` directly inside. The button selects it automatically when finished. See [First start](first-start.md) and [Daily use](daily-use.md).
