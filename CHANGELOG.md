# Changelog

## 0.1.0 — 2026-12-05

First version that runs. iOS 27.0.1 boots to the home screen on native x86-64 Windows with GPU
rendering. Source and patches only; no binaries.

### Added

- Native Windows build of the `qemu-vphone` fork (patch against `be35519`):
  - Linux-only code paths made portable.
  - Guest RAM allocated as a pagefile-backed section so the graphics library can map it again.
  - Automatic placement on performance cores and opt-out of power throttling.
  - `apple-gfx` passes the RAM section handle to the graphics library on Windows.
- Windows host support for the reims-vgpu and metal2vulkan forks (patches): memory views over the
  guest RAM section, Win32 Vulkan surface, threads, clocks. Builds for
  `x86_64-pc-windows-gnullvm`.
- Launcher `app/vphone.cmd` / `app/vphone.ps1`.
- Boot script and QMP helpers under `experiments/H-native-boot` (tap, swipe, screenshot,
  frame-rate sampling).
- Experiments: TCG benchmark on Windows, Vulkan host-pointer import probe.
- English and Simplified Chinese READMEs; experiment log.

### Verified on one machine (RTX 4080 SUPER, Windows 11)

- Boot to lock screen in about 2.5 minutes; unlock; Settings; Safari loading apple.com.
- Touch and keyboard input through QEMU's control socket.
- About 20 frames per second while scrolling.

### Known limits

- Mouse input in the real window is unverified.
- No clean shutdown; screen wake only from the keyboard; no side-button bar.
- Not packaged; launcher paths are those of the development machine.
- VM images are still made in WSL2.
