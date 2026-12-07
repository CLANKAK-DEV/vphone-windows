---
title: Roadmap
---


Three goals, in this order:

1. **Speed.** This is the most important one. Today the phone works and is slow.
2. **Install other apps** from `.ipa` files.
3. **Run common games.**

Each milestone below is a version with a goal, a way to tell it is done, and a list of open
tasks. The order follows what is feasible and what each step teaches about the next. Installing
apps came first (0.2) because it was cheap and the games work could not start without it;
trying games comes before the next speed work (0.3 before 0.4) because it shows where speed
matters. Dates are not promised. Tick marks show what is done.

## Where it stands (0.3.2, 2026-12-06)

Numbers from the one test machine (i9-14900F, NVIDIA, 8 guest CPUs):
`tools/bench.py`, six minutes after boot, trimmed services, QEMU pinned to performance cores.
Launches are timed from the control call, without the tap animation. Earlier figures used a
different method: from a tap, early after boot, default services and no pinning.

| | Today |
|---|---|
| Boot to home screen | about 1 minute |
| App appears after the launch call | about 3.5–5 seconds |
| Launch again, five-app mean | about 3.5 seconds normal; 3.3 optimized |
| Scrolling in an app that is already open | about 70 frames per second |
| Guest CPU use while an app opens (separate profile) | 2.4 of 8 guest CPUs |
| Host CPU used while idle on the home screen | 0.4–0.6 cores with trimmed services (0.58–0.69 before) |
| Making the phone image | WSL2, a few hours; the fork's tools-only setup took 21 minutes with packages and Swift already installed |
| Apps | All ten tested unencrypted `.ipa` files installed; results and limits in [compatibility.md](compatibility.md) |

The phone is slow compared with a real phone, and slower in the first minutes after boot.
The launch range is approximate: Settings reached 5.53 seconds. Measurements and earlier profiles are in [benchmarks.md](benchmarks.md).

## What is realistic

| Goal | Outlook | What limits it |
|---|---|---|
| Speed | Clearly better is within reach; ten times faster on x86 is not | An app launch is a serial chain that runs at the single-thread speed of instruction translation |
| Install apps | Mostly there already; the work is the interface | Only app files that are not encrypted |
| Games | Metal games are reachable; OpenGL ES games are not until OpenGL ES works | OpenGL ES fails on the paravirtual GPU; RetroArch menu taps do not register; gameplay speed is unknown. App Store files are encrypted |

What is known about speed, from this machine and from vphone-linux's own measurements:

- While an app opens, only 2–3 of the 8 guest CPUs are busy. More host cores do not help.
- In every guest process about half of the time is QEMU overhead (finding the next block of
  translated code, refilling the software TLB), not iOS code.
- vphone-linux has already done a lot of work on the translation engine (Settings scrolling
  went from about 37 to over 60 frames per second there). What is left in that layer is
  smaller and harder.
- x86 has no hardware virtualization for an ARM guest. On ARM hosts vphone-linux runs the guest
  natively under KVM, but with a patched Linux kernel for Apple-specific CPU features; whether
  Windows on ARM can do the same is unknown and looks doubtful.

Host settings can help idle and scrolling. Launches remain limited by the guest's serial work;
the new timings and the earlier figures were measured differently and are not a speedup ratio.

## 0.4 — speed: the single thread

Goal: make apps open faster. 0.2 showed that a launch is a serial chain in the guest (2.4 of 8
guest CPUs busy) and does not respond to host settings, so what is left is the speed of
translated code on one thread, and doing less work at all.

Done when: a profile says where the guest CPU threads spend their time, and repeat launches
are measurably faster with `tools/bench.py`. The aim is 2.5 seconds (today 3.3); whether that
is reachable is not known until the profile exists. A change with no measurable gain is not
merged.

Find out:

- [ ] Measure frame rate in actual play: an osu! song and a RetroArch core. Menus were not
      the limit in 0.3; gameplay speed is still unknown.
- [ ] Sampling profile of the guest CPU threads with call stacks (Windows Performance Recorder),
      to split their time into translated code, translation, lock waits and guest idle.
- [ ] Which kinds of guest operations are hottest in translated code: memory access, pointer
      authentication, floating point and vectors.
- [ ] Global-lock waits (measured at 30–50 % of guest CPU time while scrolling): find the paths
      that take the lock most.
- [ ] The main loop spends about two thirds of its time in the kernel while scrolling: find out
      in what.

Make it faster, the one or two with the largest measured gain:

- [ ] Optimize the hottest operations found above.
- [ ] Keep more compiled pipeline variants (upstream uses 256 instead of 16).
- [ ] A display width that is a multiple of 32 pixels, which avoids full-screen copies on NVIDIA.
- [ ] Graphics-card power mode. Upstream, locking the GPU clocks on Linux cut guest GPU time to
      a third; the Windows equivalent is untested.

Do less:

- [ ] Keep the VM resident and paused, or resume from a snapshot, instead of cold-booting. This
      removes the one-minute boot and the slow minutes after it.
- [ ] Keep translated shaders and Vulkan pipelines on disk between runs. Today every shader is
      compiled again on first use after each boot, 12–113 ms each.
- [ ] Reduce Motion and Reduce Transparency, set on first boot.
- [ ] Pre-start the apps a person used last.

## 0.5 — games: make the reachable ones playable

Goal: make the reachable games playable. Metal games are reachable; OpenGL ES games are not
until OpenGL ES is solved. Neither an osu! song nor a RetroArch core was run in 0.3.

- [ ] OpenGL ES first: investigate whether a system OpenGL ES can work on the paravirtual
      GPU, or document it as a hard limit. Injecting ANGLE's Metal backend or building it
      into apps is not possible for third-party binaries.
- [ ] Find why touch does not register in RetroArch's menu and fix it.
- [ ] Multi-touch. The mouse gives one finger; add a second (pinch, two-thumb controls).
- [ ] Keyboard-to-touch mapping: bind keys to places on the screen.
- [ ] Game controller: pass a Windows controller to iOS.
- [ ] Landscape: rotate the window with the game.
- [ ] Motion sensors (tilt), fed from the keyboard or a controller.
- [ ] Sound: fix the low volume and the delay.

What to expect: games limited by one CPU thread, which is most 3D engines, will stay slow on
x86. Online games with account sign-in and integrity checks will likely refuse this
environment.

## Not planned

- **Apple ID, App Store, iCloud, iMessage.** The most asked-for thing. Signing in needs Apple
  to trust the device, and a virtual research phone is not trusted. No workable route is
  known, so no version promises it.
- **Apps downloaded from the App Store.** They are encrypted with Apple's FairPlay and tied to
  an account; they install but do not run. This project does not include a tool to remove
  that protection. See [research-legal-and-drm.md](https://github.com/atomsprout/vphone-windows/blob/main/docs/research-legal-and-drm.md).
- **macOS as the guest.** The whole stack is built around the virtual research iPhone.

## Keeping up with upstream

- [ ] Rebase onto newer `qemu-vphone`, reims-vgpu and metal2vulkan regularly; most gains in the
      translation engine and the graphics stack will come from there.
- [ ] Send the Windows build changes upstream so the forks stay small.

## Alongside: easier setup

Not one of the three goals, but it decides how many people can try the result. Done in small
steps between the milestones above.

- [ ] Test on other machines: an AMD graphics card and a CPU without efficiency cores.
      No such hardware was available for 0.3; testing remains limited to one machine.
- [ ] Try dropping a file on the phone picture and the Apps dialog by hand; still untested
      by hand in 0.3.
- [ ] Make the phone image on Windows without WSL2.
- [ ] Turn Location Services on and set a location on first boot, so Weather works without
      manual steps.
- [ ] Test on Intel graphics cards.
- [ ] Test Windows 10 and click the Auto-lock menu by hand.
- [ ] Sign the installer.
- [ ] If the window's helper process is killed, the picture is lost while iOS keeps running:
      let the app find and re-attach to a running phone.

## Later

- Camera fed from a picture, a video file or a webcam.
- Microphone, shared clipboard.
- Windows on ARM.
- Move part of the CPU work to the GPU (an idea, not started).

## Done

### 0.3.1 — 2026-12-06

- [x] Pinned the Windows sources as submodules and replaced patch-based builds with
      `build/build.sh`; updated packaging, launcher defaults and source archives.
- [x] Documented the build and fork layout.

### Verified after 0.3.1 — 2026-12-06

- [x] Ran the fork's fixed `setup.sh` end to end from a fresh clone in WSL2
      (kernel 6.18.58.1, Ubuntu 26.04): 21 minutes with system packages and Swift
      already installed. The APFS module built against Microsoft's kernel source
      and loaded; both boot ROMs were present.
- A first run on clean Ubuntu and `create-vm.sh` from the fork remain unverified.
  The test phone came from the original vphone-linux; the fork leaves that script unchanged.
  See [Make a phone folder](guide/phone-folder.md) for commands and limits.

### 0.3.0 — 2026-12-06

- [x] Tried ten open-source projects' own unencrypted `.ipa` files; recorded installs,
      starts, drawing and first blockers in [compatibility.md](compatibility.md).
- [x] Added `tools/try-app.py` and `tools/crash-summary.py` for app attempts and crash reports.
- [x] Rewrote the 0.4 and 0.5 plans from the results. Both Metal apps drew correctly as far as
      tested; OpenGL ES apps failed. The SDL2 black screens likely share that cause, unconfirmed.
- [x] Set SpringBoard's `FBLaunchWatchdogScale` to 10 automatically, from the phone's next
      start; osu! and RetroArch then start instead of being killed by the launch watchdog.
- [x] First-start **Make a phone folder...** button drives WSL2, resumes completed steps and
      shows a log. It grants the Linux user password-free sudo for the run and removes it after.
- [x] Install progress and plain failure reasons in the status bar.
- [x] **Phone > Auto-lock**: Never / 2 / 5 minutes, from the phone's next start.

Not done:

- Actual play and its frame rate: no osu! song or RetroArch core was run. RetroArch menu taps
  did not register. Menus were not limited by speed; no missing Metal feature was found in
  the two Metal apps tested.
- The button was exercised only through steps 1–4 on the test machine; the multi-hour build
  and the copy were not run through it.
- Other-machine testing (AMD graphics, CPU without efficiency cores): no hardware available.
  Dropping a file on the picture and the Apps dialog are still untested by hand. Both remain
  under “Alongside: easier setup”.
- Making a new phone folder hit an upstream `setup.sh` check that accepted a WSL
  `/lib/modules/<release>/build` directory containing only `include/` and no Makefile.
  The build failed with "No targets specified and no makefile found"; nothing was
  missing or deleted on the machine. This project's vphone-linux fork checks for
  the Makefile and builds against Microsoft's kernel source if it is absent.
  Making a phone folder with that fork avoids this failure.

### 0.2.0 — 2026-12-06

- [x] Install an unencrypted `.ipa` by dropping it on the window or from Phone > Install app...;
      Phone > Apps... lists, opens and removes apps.
- [x] `tools/bench.py`: idle CPU, app launches, scroll frame rate; results in
      [benchmarks.md](benchmarks.md).
- [x] QEMU pinned to performance cores on hybrid Intel CPUs; steadier scrolling.
- [x] Packaged build optimized (`-O3`, assertions off); repeat launches about 7% faster.
- [x] Trimmed background services offered as `vphoned.py services trimmed`.
- [x] QEMU's threads named on Windows; `tools/thread-cpu.ps1`.
- Found: launches are a serial chain in the guest (2.4 of 8 guest CPUs busy) and do not
  respond to host settings; graphics threads use under 5% of the host CPU.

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
