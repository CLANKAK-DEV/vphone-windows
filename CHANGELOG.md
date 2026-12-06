# Changelog

## 0.2.1 — 2026-12-05

### Added

- An icon (`app/vphone.ico`, drawn by `installer/make-icon.ps1`) for the installer, the Start-menu
  shortcuts and the phone window with its taskbar button.

### Changed

- The button bar appears as soon as the phone window does, with its buttons disabled and
  "iOS is starting" shown until iOS answers. Before, it appeared only after boot.
- When the phone window leaves no room on either side, the bar sits inside its right edge
  instead of off screen.

### Fixed

- Every button on the bar froze it for about 30 seconds. The PowerShell client waited for the
  connection to close instead of stopping at the end of the reply. Calls now return in under a
  second.

## 0.2.0 — 2026-12-05

### Added

- A virtio sound device on the machine; iOS plays sound through it. Machine options `sound=off`
  and `audiodev=<id>`.
- `app/package.ps1`: makes a self-contained portable folder (the QEMU build, its DLLs and the
  launcher) that runs without MSYS2.
- A Windows installer, `vphone-windows-<version>-setup.exe`, built by `installer/build.ps1` from
  the NSIS script `installer/vphone-windows.nsi`. It installs per user without administrator
  rights to `%LOCALAPPDATA%\Programs\vphone-windows` and adds Start-menu shortcuts. It contains
  the emulator, not iOS; the VM image is still made in WSL2.
- Launcher switches `-Gui` and `-ChooseVM`. The chosen VM folder is remembered in
  `%APPDATA%\vphone-windows\vm-folder.txt`.
- The button bar attaches to the side of the phone window (right, or left if there is no room)
  and follows it, instead of floating above all windows. It is DPI-aware.
- The project site, <https://atomsprout.com/vphone-windows/>.

- QEMU device `virtio-vsock-user-pci`: relays a local TCP port to guest vsock ports, so the
  control daemon inside iOS (vphoned) is reachable on Windows.
- QEMU device for the Apple virtual-platform power source (PCI 106b:1a07). iOS now shows a
  battery level; charge and connection can be changed at run time (`/machine/battery`).
- `app/vphone-ctl.ps1` and `app/vphoned.py`: buttons, unlock, clock sync, screenshot, location,
  process list, shutdown.
- The launcher waits for iOS, sets the clock, unlocks, and shows a button bar (Home, Lock / Wake,
  Volume, Mute, Screenshot, Shut down). `vphone.cmd -Stop` shuts iOS down cleanly.
- Benchmark and profiling helpers under `experiments/H-native-boot` (`bench.sh`, `abtest.sh`,
  `sampler.py`, `stacks2.py`).

### Verified

- Clean shutdown in about 20 seconds; lock and wake; volume buttons.
- Weather app and widget with live data (after turning Location Services on and setting a
  location); Calendar widget; video playback in Safari; Camera opens (no picture).
- Sound heard by a person. It is quiet; the volume is not tuned yet.
- Mouse input on the phone window, verified by a person.
- Scrolling Settings averages about 59 frames per second once the phone is idle after boot,
  measured with the graphics library's own frame counter. The earlier "about 20" figure was the
  ceiling of the screenshot-based method, not the real rate.

### Fixed

- A per-exception `getenv` call in the CPU emulation is now looked up once.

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
