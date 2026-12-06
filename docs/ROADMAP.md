# Roadmap

Three goals, in this order:

1. **Speed.** This is the most important one. Today the phone works and is slow.
2. **Install other apps** from `.ipa` files.
3. **Run common games.**

Each milestone below is a version with a goal, a way to tell it is done, and a list of open
tasks. Dates are not promised. Tick marks show what is done.

## Where it stands (0.1.1, 2026-12-05)

Numbers from the one test machine (i9-14900F, NVIDIA, 8 guest CPUs):

| | Today |
|---|---|
| Boot to home screen | about 1 minute |
| Opening an app for the first time | 10–15 seconds |
| Everyday use | roughly 16 frames per second |
| Scrolling in an app that is already open | up to about 60 frames per second |
| Host CPU used while an app opens | about 2 cores out of the 8 guest CPUs; no guest CPU thread is busier than about 50 % |
| Host CPU used while idle on the home screen | about 1.3 cores |
| Making the phone image | WSL2, 2–3 hours |
| Apps | built-in apps only |

Two profiles so far point the same way: the guest CPUs spend much of their time waiting, not
translating. One measured them waiting for QEMU's global lock 30–50 % of the time while
scrolling. The other found that during an app launch no guest CPU thread goes above about half
of a host core. What they wait for has not been separated yet.

## 0.2 — faster

Goal: everyday use feels responsive, not just possible.

Done when, on the test machine: an app opens for the first time in 5 seconds or less, everyday
use holds 30 frames per second or more, and the idle home screen uses less than half a host core.

Measure first:

- [ ] A repeatable benchmark script: boot time, first and second launch of five built-in apps,
      scroll frame rate, idle CPU. One command, one table, kept in the repository.
- [ ] Sampling profile of the guest CPU threads with call stacks (Windows Performance Recorder),
      to split their time into translated code, translation, lock waits and guest idle.
- [ ] Name QEMU's threads on Windows so profiles are readable.
- [ ] Count time waiting for the global lock per caller.
- [ ] Guest side: which processes are busy during a launch and while idle (`vphoned.py top`).

Then fix what the measurements show. Known leads:

- [ ] Global-lock waits: find the device or timer paths that take the lock most and move them
      off it or make them hold it for less time.
- [ ] Idle load: find what keeps guest CPUs 0 and 1 at 35 % or more on an idle home screen.
- [ ] Slow minutes after boot: turn off iOS background services a virtual phone does not need.
- [ ] First-use shader compiles: keep the translated shaders and Vulkan pipelines on disk between
      runs.
- [ ] Translation cache: check its size and how often it is flushed; try keeping translated
      code across runs.
- [ ] Guest CPU count and host placement: try fewer guest CPUs, and pinning them to performance
      cores on hybrid Intel processors.
- [ ] Fast start: keep the VM resident and paused, or resume from a snapshot, instead of
      cold-booting.
- [ ] Graphics path while scrolling: the main loop spends most of its time in the kernel; find
      out in what.

## 0.3 — install apps

Goal: a person can take an `.ipa` file and run it.

Done when: dragging an `.ipa` onto the window installs it and it starts, for at least five
different apps that are not built in, and a compatibility list is published.

- [ ] Find out what installing needs on this image: which signatures the patched system accepts,
      and whether the control daemon can install a package or a helper inside iOS is needed.
- [ ] Copy files between Windows and the phone (needed to get the `.ipa` in).
- [ ] Phone > Install app..., and drag a file onto the window.
- [ ] Progress and a clear result in the status bar; say why when an install fails.
- [ ] List installed apps, start one, remove one.
- [ ] A compatibility list in the repository: app, version, installs, starts, usable, notes.
- [ ] Script access to the same functions (PowerShell and Python clients).

Scope: this is for app files that are not encrypted, such as your own builds, open-source apps
and developer builds. Apps downloaded from the App Store are encrypted with Apple's FairPlay
and tied to an account. This project does not include a tool to remove that protection.
Whether signing in to the App Store inside the virtual phone can work is an open question; it
depends on activation and on the virtual secure enclave. See
[research-legal-and-drm.md](research-legal-and-drm.md).

## 0.4 — games

Goal: common games install, start and are playable.

Done when: at least five games, including one 3D game, start and hold 30 frames per second in
play on the test machine, and they are in the compatibility list.

- [ ] Pick the test set: a few 2D and 3D games that can be installed under the 0.3 scope.
- [ ] Find what fails first in each: missing Metal features in the Metal-to-Vulkan translation,
      crashes, or speed. Fix by frequency.
- [ ] Frame rate under sustained 3D load: measure and work on the graphics command path.
- [ ] Sound: fix the low volume; measure and reduce delay.
- [ ] Multi-touch. The mouse gives one finger; add a second (for pinch and two-thumb controls).
- [ ] Keyboard-to-touch mapping: bind keys to places on the screen.
- [ ] Game controller: pass a Windows controller to iOS.
- [ ] Landscape: rotate the window with the game.
- [ ] Motion sensors (tilt), fed from the keyboard or a controller.

The same account and encryption limits as in 0.3 apply; most well-known games are distributed
only through the App Store.

## Alongside: easier setup

Not one of the three goals, but it decides how many people can try the result. Done in small
steps between the milestones above.

- [ ] Make the phone image from inside the app: choose model and version, the app drives WSL2
      and shows progress.
- [ ] Make the phone image on Windows without WSL2.
- [ ] Turn Location Services on and set a location on first boot, so Weather works without
      manual steps.
- [ ] Test on other machines and graphics cards (AMD, Intel). Everything so far ran on one
      machine with an NVIDIA card.
- [ ] Sign the installer.
- [ ] If the window's helper process is killed, the picture is lost while iOS keeps running:
      let the app find and re-attach to a running phone.

## Later

- Camera fed from a picture, a video file or a webcam.
- Microphone, shared clipboard.
- Windows on ARM.
- Move part of the CPU work to the GPU (an idea, not started).

## Done

### 0.1.1 — 2026-12-05

- [x] First-start page that explains the phone folder, with links to the guide and the firmware.
- [x] A folder that is not a phone folder is refused with what is missing.
- [x] Step-by-step setup guide in the README (English and Chinese) and on the site.

### 0.1.0 — 2026-12-05

- [x] One resizable window: menu bar (Phone, View, Help), the iPhone picture, status bar.
- [x] Home, Lock / Wake, Volume, Mute, Screenshot, Shut down, with keyboard shortcuts.
- [x] Clean shutdown when the window is closed; `vphone.cmd -Stop`.
- [x] New-version check.
- [x] GPU rendering through Vulkan; Weather and widgets with live data; video.
- [x] Mouse as touch, keyboard, networking.
- [x] Sound output (quiet).
- [x] Emulated battery, clock sync, unlock after boot.
- [x] Control channel to the daemon inside iOS, with PowerShell and Python clients.
- [x] Installer with Start-menu shortcuts; self-contained folder.
