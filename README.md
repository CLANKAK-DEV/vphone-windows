# vphone-windows

**English** | [简体中文](README.zh-CN.md)

**Site:** <https://atomsprout.com/vphone-windows/>

Run a full iOS 27 virtual iPhone as a normal windowed app on x86-64 Windows, with the screen
rendered by the host GPU.

<p>
  <img src="docs/images/ios27-home-native-windows.png" width="260" alt="iOS 27 home screen">
  <img src="docs/images/ios27-settings-native-windows.png" width="260" alt="Settings">
  <img src="docs/images/ios27-safari-apple-com.png" width="260" alt="Safari showing apple.com">
</p>

> **Status: 0.1.0, early proof of feasibility.** It boots and is usable on one machine. There is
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
  - **View** menu: Actual size, 75%, 50%, Fit to screen. The window can also be resized by
    dragging; the picture scales with it. It opens at a size that leaves part of the screen free.
  - **Help** menu: Website, Discord, Telegram, Report a problem, Check for updates, About.
  - The status bar shows what iOS is doing ("iOS is starting", "Ready"), the result of an action
    (the volume level, where a screenshot was saved) and the current zoom.
- New-version check: when the window opens it asks GitHub's public release list once whether a
  newer version exists and, if so, shows "Version X is available" as a link in the status bar.
  Help > Check for updates does the same on demand. Nothing is sent except that request.
- Clean shutdown: closing the window asks, then shuts iOS down; so do Phone > Shut down and
  `app\vphone.cmd -Stop` (about 20 seconds).
- **Speed: usable, not smooth.** Opening an app for the first time takes 10–15 seconds at 12–19
  frames per second. Everyday use averaged about 16 frames per second in a hands-on session.
  Scrolling an app that is already open, on an otherwise idle phone, reaches about 59. The GPU
  needs about 1 ms per frame; the limit is CPU translation.

<p>
  <img src="docs/images/home-weather.jpg" width="200" alt="Home screen with battery and Weather widget">
  <img src="docs/images/weather.jpg" width="200" alt="Weather">
  <img src="docs/images/video.jpg" width="200" alt="Video in Safari">
</p>

Measurements and the full log are in [docs/experiment-log.md](docs/experiment-log.md).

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

### Install

1. **Download.** Get `vphone-windows-<version>-setup.exe` from the
   [releases page](https://github.com/atomsprout/vphone-windows/releases/latest) and run it. It
   installs for the current user, without administrator rights, to
   `%LOCALAPPDATA%\Programs\vphone-windows`, and adds Start-menu shortcuts ("vphone-windows",
   "Choose VM folder", README, Uninstall). It contains the emulator (the QEMU build, its DLLs and
   the launcher). It does not contain iOS. Once running, the app contacts GitHub once per start
   to check for a newer version (see [What works](#what-works)).
2. **VM image.** Make one as described in step 4 of [Build from source](#build-from-source)
   below. This part still needs WSL2.
3. **Run.** Start "vphone-windows" from the Start menu. The first time, a dialog asks for the VM
   folder; the choice is remembered, and "Choose VM folder" changes it. Or run
   `vphone.cmd -VM <folder>` from the install folder.

The source of the emulator and of the two graphics libraries is attached to each release as
`<component>-<version>-source.tar.gz`.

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

Requirements: a Vulkan GPU and driver with `VK_EXT_external_memory_host` (tested on NVIDIA
only), 16 GB RAM or more, about 40 GB of disk.

## Repository layout

| Path | Contents |
|---|---|
| `app/` | Windows launcher (`vphone.cmd`, `vphone.ps1`), control tools (`vphone-ctl.ps1`, `vphoned.py`), packaging script (`package.ps1`) |
| `installer/` | NSIS installer script and build script |
| `experiments/A-tcg-baseline` | CPU translation benchmark on native Windows |
| `experiments/E-graphics-port` | Windows patches for reims-vgpu and metal2vulkan |
| `experiments/F-native-build` | QEMU patch and build scripts |
| `experiments/G-vk-hostptr-probe` | Probe: importing shared-section memory into Vulkan |
| `experiments/H-native-boot` | Boot script and QMP helpers (tap, swipe, screenshot, frame-rate) |
| `docs/experiment-log.md` | The experiment log: methods, measurements and conclusions |
| `docs/research-*.md` | Research notes and the early plan |
| `docs/` | Roadmap, licensing notes, images, the project site; index in [docs/README.md](docs/README.md) |

## Roadmap

The version-by-version plan is in [docs/ROADMAP.md](docs/ROADMAP.md). In short:

Near term:

- An easier way to make the phone image (today: WSL2 and a few hours).
- Sound volume.
- Camera fed from a file or a webcam.

Performance:

- App launch time and everyday responsiveness come first: cold launches take 10–15 seconds.
  Warm scrolling already reaches about 60 frames per second. A profile shows the four active
  guest CPUs waiting for QEMU's global lock 30–50% of the time; that is one lead.
- Faster start: keep the VM resident and paused instead of cold-booting.

Later:

- Make the VM image on Windows without WSL2.
- AMD and Intel GPUs; Windows on ARM.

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
