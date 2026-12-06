# vphone-windows

**English** | [简体中文](README.zh-CN.md)

**Site:** <https://atomsprout.com/vphone-windows/>

Run a full iOS 27 virtual iPhone as a normal windowed app on x86-64 Windows, with the screen
rendered by the host GPU.

<p>
  <img src="docs/images/window-home.png" width="260" alt="The vphone-windows window showing the iOS 27 home screen">
  <img src="docs/images/window-settings.png" width="260" alt="Settings in the vphone-windows window">
  <img src="docs/images/window-safari.png" width="260" alt="Safari showing Wikipedia in the vphone-windows window">
</p>

> **Status: 0.3.0, early proof of feasibility.** It boots and is usable on one machine. There is
> an installer for the emulator, but you still make the phone image yourself. It is not fast and
> has had only a few hours of testing. See [What works](#what-works) and
> [Known limits](#known-limits) before expecting anything.

## What it is

vphone-windows is a native Windows port of the [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
stack. Nothing runs inside WSL or a Linux VM at run time.

| Layer | What does it | Windows work in this repo |
|---|---|---|
| CPU | QEMU's TCG JIT translates arm64 to x86-64 (the `qemu-vphone` fork) | Native MSYS2/Clang build; guest RAM as a shareable section; automatic P-core placement on hybrid CPUs |
| GPU | `apple-gfx` device → reims-vgpu → metal2vulkan → the Windows Vulkan driver | Windows host support for both libraries (memory views, Win32 surface, threads, clocks) |
| Window and input | SDL3 window opened by the graphics library; USB touch and keyboard | Launcher, QMP helper scripts |
| VM image | vphone-linux's `create-vm.sh` (firmware restore and patching) | Still made in WSL2, then copied to Windows |

This project is not affiliated with vphone-cli or vphone-linux. The name is similar because the
goal is the same.

## What works

Tested on one machine: Windows 11, Intel hybrid CPU (16 P-threads used), 32 GB RAM, RTX 4080 SUPER,
iOS 27.0.1 (iPhone17,3 image, 2x display scale).

- Boots to the lock screen in about a minute; the launcher then sets the clock and unlocks.
- Home screen, Settings, Safari (real web pages), Weather with live data, home-screen widgets,
  video playback in Safari.
- Sound: iOS plays through a virtio sound device. It is quiet; the volume is not tuned yet.
- Touch (tap, swipe, long press) with the mouse on the window, and keyboard input.
- Battery level in the status bar, from an emulated battery that can be changed while running.
- One window with an icon: a menu bar on top, the iPhone picture, and a status bar at the bottom.
  - **Phone** menu: Home (Ctrl+H), Lock / Wake (Ctrl+L), Volume up (Ctrl+Up), Volume down
    (Ctrl+Down), Mute (Ctrl+M), Screenshot (Ctrl+S), Open screenshot folder, Shut down.
    **Phone > Auto-lock** offers Never / 2 / 5 minutes, from the phone's next start.
  - **View** menu: Actual size, 75%, 50%, Fit to screen. The window can also be resized by
    dragging; the picture scales with it. It opens at a size that leaves part of the screen free.
  - **Help** menu: Website, Discord, Telegram, Report a problem, Check for updates, About.
  - The status bar shows what iOS is doing ("iOS is starting", "Ready"), the result of an action
    (the volume level, where a screenshot was saved), install progress and plain failure
    reasons, and the current zoom.
- New-version check: when the window opens it asks GitHub's public release list once whether a
  newer version exists and, if so, shows "Version X is available" as a link in the status bar.
  Help > Check for updates does the same on demand. Nothing is sent except that request.
- Clean shutdown: closing the window asks, then shuts iOS down; so do Phone > Shut down and
  `app\vphone.cmd -Stop` (about 20 seconds).
- **Speed: slow compared with a real phone.** With `tools/bench.py`, measured from the launch
  call six minutes after boot, with trimmed services and QEMU pinned to performance cores,
  an app appears in about 3.5–5 seconds; scrolling in an open app runs at about 70 frames per
  second. The earlier figures used a different method: from a tap, early after boot, with
  default services and no pinning. Idle on the home screen uses 0.4–0.6 host cores with trimmed
  services (0.58–0.69 before). The phone is slower in the first minutes after boot.

<p>
  <img src="docs/images/home-weather.jpg" width="200" alt="Home screen with battery and Weather widget">
  <img src="docs/images/weather.jpg" width="200" alt="Weather">
  <img src="docs/images/video.jpg" width="200" alt="Video in Safari">
</p>

Current measurements are in [docs/benchmarks.md](docs/benchmarks.md); the earlier log is in
[docs/experiment-log.md](docs/experiment-log.md).

## Games and apps

See [app and game compatibility](docs/compatibility.md) for the ten apps tried on the test
machine. All installed. The Metal apps work as far as tested, including RetroArch through
MoltenVK; OpenGL ES apps do not. The two SDL2 black screens likely have the same cause, but
that is unconfirmed. From 0.3.0 the window automatically sets the launch watchdog scale to 10,
from the phone's next start; osu! and RetroArch then start. No game was played through:
RetroArch menu taps did not register, and actual gameplay speed is still unknown.

## Known limits

- **Sound is quiet.** The volume is not tuned yet. `sound=off` on the machine turns the sound
  device off; `audiodev=<id>` picks a QEMU audio backend.
- **Camera opens but shows no picture.** Nothing feeds it frames yet.
- **Slow for a few minutes after boot.** iOS background services keep several cores busy; frame
  rates are roughly a third lower until they finish.
- **Location Services are off in a fresh image.** Weather needs them on and a location set (see
  `app/vphoned.py location`), then its permission prompts answered once.
- **The installer has no phone image.** It contains the emulator, not iOS. Making the image still
  needs WSL2 and a few hours.
- **The installer was tested on one machine only.**
- **The window is drawn by a helper process.** If that helper is closed forcibly, the picture
  goes away while iOS keeps running. `vphone.cmd -Stop` still shuts it down cleanly.
- **No long-run stability testing.**
- The Windows code in the graphics libraries is new and only partly reviewed.

## Controlling the phone from scripts

iOS in this image runs a control daemon (vphoned, from vphone-cli). QEMU exposes it on a local
TCP port, and two small clients talk to it:

- `app\vphone-ctl.ps1` (no dependencies): `-Button home`, `-Unlock`, `-Clock`, `-Screenshot f.jpg`,
  `-Stop`, `-Rpc <method> -Params '<json>'`. `-Attend` and `-Bar` open the phone's window (menu
  bar, picture, status bar); the launcher uses them.
- `app/vphoned.py` (Python): the same plus `location <lat> <lon>`, `top` (busiest processes inside
  iOS) and `methods` (everything the daemon offers).

The battery is set through QEMU's control socket, for example
`qom-set /machine/battery charge 80` and `qom-set /machine/battery connected false`.

## Getting it running

### Install and first start

There are two parts: the app, which is a normal installer, and a **phone folder** with iOS in
it, which you make once on your PC. The app does not ask for a firmware file and you never pick
one by hand: the script that makes the phone folder downloads the right firmware from Apple.

**What you need:** Windows 10/11 x64; a Vulkan graphics card with
`VK_EXT_external_memory_host` (tested on NVIDIA only); 16 GB RAM or more; about 100 GB of free
disk while making the phone folder; WSL2.

**1. Install the app.** Download `vphone-windows-<version>-setup.exe` from the
[releases page](https://github.com/atomsprout/vphone-windows/releases/latest) and run it. It is
not code-signed, so SmartScreen warns: choose "More info", then "Run anyway". It installs for
the current user, without administrator rights, to `%LOCALAPPDATA%\Programs\vphone-windows`,
and adds Start-menu shortcuts ("vphone-windows", "Choose VM folder", README, Uninstall).

**2. Make the phone folder (once, a few hours, mostly waiting).** This is done in WSL2 with
[vphone-linux](https://github.com/YahiaAngelo/vphone-linux), which restores Apple's firmware
onto a disk image and patches it to boot in the emulator.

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

Alternatively, use these manual steps:

In an administrator PowerShell, install Ubuntu 25.04 or later (24.04 is too old), then restart:

```powershell
wsl --install -d Ubuntu
```

In the Ubuntu terminal:

```bash
git clone https://github.com/YahiaAngelo/vphone-linux.git && cd vphone-linux
./setup/setup.sh
./setup/create-vm.sh --device iPhone17,3 --ios 27.0.1 --scale 2 --name ios27
```

`setup.sh` installs packages and builds the tools (it asks for your Linux password; do not run
it with `sudo`). `create-vm.sh` downloads the firmware, builds the phone and boots it once
inside WSL2. iPhone17,3 with iOS 27.0.1 is the combination this project is tested with; use it
unless you have a reason not to. If either script fails, its own
[README](https://github.com/YahiaAngelo/vphone-linux#readme) is the place to look.

The firmware comes straight from Apple's servers. `create-vm.sh` fetches these two files itself
(about 13.5 GB together) and keeps them in `~/.cache/vphone`; the addresses are here so you can
see exactly what is downloaded:

- iPhone firmware, iPhone17,3, iOS 27.0.1 (24A446), 12.3 GB:
  <https://updates.cdn-apple.com/2026FallFCS/38dca0ee-bb5d-4132-ad13-62d57bcd6d32/iPhone17,3_27.0.1_24A446_Restore.ipsw>
- cloudOS 26.4, 1.2 GB (the graphics driver is taken from it):
  <https://updates.cdn-apple.com/private-cloud-compute/c0ecdb4b310cf5239ab2b248dd3098eec297dc5aa3bbe6ada27273262b0b8b64>

There is no ready-made phone folder to download: it would contain Apple's iOS, which this
project may not redistribute.

**3. Copy the phone folder to Windows.** Stop the phone that `create-vm.sh` left running in
WSL2 (see the vphone-linux README), then copy the folder to a Windows drive, for example:

```bash
mkdir -p /mnt/c/vphone
cp -r --sparse=always ~/vphone-setup-work/devices/ios27 /mnt/c/vphone/
```

The folder holds `Disk.img` (the phone's storage, up to 64 GB), `nvram.bin`, `ecid`,
`config.plist`, `SEPStorage` and the boot ROMs. Keep them together.

**4. Start.** Open "vphone-windows" from the Start menu. The first time, a dialog asks for the
phone folder: choose the one you copied (`C:\vphone\ios27` in the example), the folder that has
`Disk.img` directly inside. The choice is remembered. The window shows the iOS home screen
after about a minute; the first few minutes are slow while iOS settles.

**Every day.** Start it from the Start menu. Click and drag with the mouse as a finger, type
with the keyboard. The **Phone** menu has Home, Lock / Wake, volume, Screenshot and Shut down;
**Phone > Auto-lock** offers Never / 2 / 5 minutes, from the phone's next start;
**View** sets the window size. Closing the window asks, then shuts iOS down cleanly. To use a
different phone folder, run "Choose VM folder" from the Start menu. From a terminal:
`vphone.cmd -VM <folder>` and `vphone.cmd -Stop` in the install folder.

**Install an app.** Choose **Phone > Install app...**, or drag an `.ipa` onto the
window. From a terminal in the install folder, run
`python vphoned.py install APP.ipa`. Only app files that are not encrypted work.
**Phone > Apps...** lists installed apps and lets you remove them. Install progress and plain
failure reasons appear in the status bar. Dropping a file on the phone picture and the Apps
dialog are still untested by hand.

**If it does not start**

| What you see | What to do |
|---|---|
| "VM folder ... has no Disk.img" (or `nvram.bin`, `ecid`, `config.plist`) | The wrong folder was chosen, or the copy was incomplete. Run "Choose VM folder" and pick the folder that contains those files. |
| "already running" | An earlier phone is still running. Use Phone > Shut down, or `vphone.cmd -Stop`. |
| The window stays black for more than a few minutes | Look at `qemu.err.log` and `serial.log` in the phone folder. A graphics card or driver without `VK_EXT_external_memory_host` is the usual cause. |
| `setup.sh` fails building `linux-apfs-rw`: kernel headers not found | Known upstream script problem, seen once on the test machine with WSL kernel 6.18.58 after an update, while making a new phone folder. No fix was verified here; check the [upstream project](https://github.com/YahiaAngelo/vphone-linux) for guidance. |
| Anything else | Ask on [Discord](https://discord.gg/eGzEaP6TzR) or open an [issue](https://github.com/atomsprout/vphone-windows/issues), with those two log files. |

Once running, the app contacts GitHub once per start to check for a newer version (see
[What works](#what-works)). The source of the emulator and of the two graphics libraries is
attached to each release as `<component>-<version>-source.tar.gz`.

### Build from source

You build three things and make one VM image. The steps below are a summary; each folder under
`experiments/` has the details.

1. **Toolchain.** MSYS2 (CLANG64 environment) with clang, meson, ninja and QEMU's dependencies;
   Rust nightly with the `x86_64-pc-windows-gnullvm` target.
2. **Graphics library.** Check out the vphone-linux forks of reims-vgpu and metal2vulkan, apply
   the patches in [`experiments/E-graphics-port`](experiments/E-graphics-port), and build the
   static library (`experiments/F-native-build/build-lib.sh`).
3. **QEMU.** Check out `qemu-vphone`, apply
   [`experiments/F-native-build/qemu-vphone-windows-build.patch`](experiments/F-native-build),
   and build with the graphics library enabled (`build-pvg.sh`).
4. **VM image.** In WSL2 (Ubuntu 25.04 or later), run vphone-linux's `setup.sh` and
   `create-vm.sh --device iPhone17,3 --ios 27.0.1 --scale 2`. This downloads firmware from Apple
   and takes a few hours. Copy the resulting folder to Windows.
5. **Run.** `app\vphone.cmd -VM <folder>`.

To package the result, `app\package.ps1` makes a self-contained portable folder, and
`installer\build.ps1` builds the installer from it (NSIS script `installer/vphone-windows.nsi`).
The version comes from the file `app/VERSION` unless `-Version <v>` is given.

The packaged build uses `experiments/F-native-build/build-opt.sh`: a separate `build-opt`
directory with `-O3 -DNDEBUG -DG_DISABLE_ASSERT`. Repeat launches measured about 7% faster
(3.3 versus 3.5 s); first launches and scrolling showed no difference outside noise.
Assertions are off in this build; use the normal build when chasing a bug.

Requirements: a Vulkan GPU and driver with `VK_EXT_external_memory_host` (tested on NVIDIA
only), 16 GB RAM or more, about 40 GB of disk.

## Repository layout

| Path | Contents |
|---|---|
| `app/` | Windows launcher (`vphone.cmd`, `vphone.ps1`), control tools (`vphone-ctl.ps1`, `vphoned.py`), packaging script (`package.ps1`) |
| `installer/` | NSIS installer script and build script |
| `experiments/E-graphics-port` | Windows patches for reims-vgpu and metal2vulkan |
| `experiments/F-native-build` | QEMU patch and build scripts |
| `experiments/G-vk-hostptr-probe` | Probe: importing shared-section memory into Vulkan |
| `tools/` | Benchmark (`bench.py`) and per-thread CPU use (`thread-cpu.ps1`) |
| `docs/experiment-log.md` | The experiment log: methods, measurements and conclusions |
| `docs/research-*.md` | Research notes and the early plan |
| `docs/` | Roadmap, licensing notes, images, the project site; index in [docs/README.md](docs/README.md) |

## Roadmap

The plan, with what is realistic and the open tasks for each version, is in
[docs/ROADMAP.md](docs/ROADMAP.md). The goals are speed, installing apps (done in 0.2), and games.

- **0.3.0, done:** compatibility results, phone-folder button, install status, Auto-lock and
  automatic launch watchdog scale. Only button steps 1–4 were exercised; the multi-hour build
  and copy were not run through it.
- **0.4, speed: the single thread.** Profile and optimize the launch path, keep the VM resident
  and compiled shaders between runs. Aim: repeat launches in 2.5 seconds (today 3.3); not
  promised. Measure an osu! song and a RetroArch core in actual play; menus were not the limit.
- **0.5, games: make the reachable ones playable.** Metal games are reachable; OpenGL ES games
  are not until OpenGL ES is solved. First investigate system OpenGL ES on the paravirtual GPU
  or document a hard limit: injecting ANGLE's Metal backend or building it into apps is not
  possible for third-party binaries. Then fix RetroArch touch, followed by multi-touch, key
  mapping, controller, landscape, motion input and sound.
- **Alongside: easier setup.** Test an AMD graphics card and a CPU without efficiency cores
  when hardware is available; try dropping a file on the picture and the Apps dialog by hand.

Not planned: Apple ID sign-in, the App Store and iMessage. A virtual phone does not pass
Apple's device check and no workable route is known.

Installing is for app files that are not encrypted. App Store downloads are protected by
FairPlay and this project does not remove that.

## Legal

- No Apple files are distributed. Firmware is downloaded from Apple by the user.
- No App Store and no Apple ID sign-in.
- The code written for this repository is MIT-licensed ([LICENSE](LICENSE)). The patches under
  `experiments/` modify GPL and AGPL projects and keep those projects' licences; see
  [docs/LICENSING.md](docs/LICENSING.md).

## Credits

This builds directly on [vphone-linux](https://github.com/YahiaAngelo/vphone-linux) and its QEMU
fork, [vphone-cli](https://github.com/Lakr233/vphone-cli),
[reims-vgpu](https://github.com/steelbrain/reims-vgpu) and
[metal2vulkan](https://github.com/steelbrain/metal2vulkan), and on QEMU.
