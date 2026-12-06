# vphone-windows

**English** | [简体中文](README.zh-CN.md)

Run a full iOS 27 virtual iPhone as a normal windowed app on x86-64 Windows, with the screen
rendered by the host GPU.

<p>
  <img src="docs/images/ios27-home-native-windows.png" width="260" alt="iOS 27 home screen">
  <img src="docs/images/ios27-settings-native-windows.png" width="260" alt="Settings">
  <img src="docs/images/ios27-safari-apple-com.png" width="260" alt="Safari showing apple.com">
</p>

> **Status: 0.1.0, early proof of feasibility.** It boots and is usable on one machine. It is not
> packaged, not fast, and has had only a few hours of testing. See [What works](#what-works) and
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

- Boots to the lock screen in about 2.5 minutes from a cold start.
- Unlock, home screen, Settings, Safari. Safari loads real web pages (networking works).
- Touch (tap, swipe, long press) and keyboard input.
- Scrolling runs at roughly 20 frames per second. The GPU is idle; the limit is CPU translation.

Measurements and the full log are in [reports/实验记录.md](reports/实验记录.md) (Chinese).

## Known limits

- **Mouse input in the real window is unverified.** All testing so far drove input through QEMU's
  control socket, which uses the same input path inside QEMU.
- **No clean shutdown.** Stopping the VM kills the process.
- **A sleeping screen wakes only from the keyboard.** The image is set to Auto-Lock: Never.
- **No side-button bar** (Home, volume, rotate) on Windows yet.
- **Not packaged.** The launcher has paths for the development machine built in and needs MSYS2's
  DLLs.
- **No audio testing, no long-run stability testing.**
- **Built-in apps are only spot-checked.** Battery level, Weather widgets and others are not yet
  verified.
- The Windows code in the graphics libraries is new and only partly reviewed.

## Getting it running

There is no installer and no binary download. You build three things and make one VM image.
The steps below are a summary; each folder under `experiments/` has the details.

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

Requirements: a Vulkan GPU and driver with `VK_EXT_external_memory_host` (tested on NVIDIA
only), 16 GB RAM or more, about 40 GB of disk.

## Repository layout

| Path | Contents |
|---|---|
| `app/` | Windows launcher (`vphone.cmd`, `vphone.ps1`) |
| `experiments/A-tcg-baseline` | CPU translation benchmark on native Windows |
| `experiments/E-graphics-port` | Windows patches for reims-vgpu and metal2vulkan |
| `experiments/F-native-build` | QEMU patch and build scripts |
| `experiments/G-vk-hostptr-probe` | Probe: importing shared-section memory into Vulkan |
| `experiments/H-native-boot` | Boot script and QMP helpers (tap, swipe, screenshot, frame-rate) |
| `reports/` | Plan, research and the experiment log (Chinese) |
| `docs/` | Licensing notes, images |

## Roadmap

Near term:

- Verify and fix mouse input in the window; clean shutdown; wake from sleep; side-button bar.
- A self-contained package: one folder, no MSYS2, an icon and a shortcut.
- Compatibility of built-in apps and system features (battery level, Weather, widgets, camera,
  media playback).

Performance:

- Find where frames are lost (profiling the translator and the graphics path) and raise the
  frame rate. Whether 60 fps is reachable under pure CPU translation is an open question.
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
