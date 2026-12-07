---
title: Roadmap
---


Three goals, in this order of importance:

1. **Speed.** Today the phone works and is slow.
2. **Install other apps** from `.ipa` files. Done in 0.2 for files that are not encrypted.
3. **Run common games.**

One thing comes before all three now: **getting a phone made at all.** The reports after 0.3.1
were all about the phone-creation step, so the next two versions are about setup. Speed and
games follow, unchanged in content.

Each milestone below is a version with a goal, a way to tell it is done, and a list of open
tasks. Dates are not promised. Tick marks show what is done.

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

## The order of work

0.3.2 showed where people actually get stuck: not in using the phone, but in making it. Three
people sent logs in one day, all from the phone-creation step. So setup now comes before
speed and games.

| Version | Theme | Done when |
|---|---|---|
| 0.3.3 | Setup that is verified | The button makes a phone from nothing on the test machine, and on one clean WSL install |
| 0.4 | Setup that is short | A new user needs no compiler: tools come prebuilt; only Apple's firmware is downloaded and restored locally |
| 0.5 | Speed: the single thread | Repeat launches measurably faster than 3.3 s, with the method in benchmarks.md |
| 0.6 | Games: the reachable ones | One Metal game played through, with numbers; OpenGL ES either working or documented as a hard limit |

No dates are promised. Each version ships when its "done when" is true and measured.

## 0.3.3 — setup that is verified

0.3.2 fixed the failures that were reported, but two of its changes were not run end to end.
This version adds no features. It proves the path a new user takes.

- [ ] Run **Make a phone folder...** from nothing on the test machine: no checkout, no phone,
      through all six steps to a phone that opens. Record the time of each step.
- [ ] Run it again on a clean WSL install (a fresh Ubuntu 25.04 or later, nothing installed),
      to cover package installation, the Swift toolchain and the first kernel build.
- [ ] Watch the window finish a first start by itself (data preparation, then the setup
      assistant skipped), instead of doing those steps by hand as in 0.3.2.
- [ ] The first start inside WSL fails with WSL's software Vulkan driver (llvmpipe): twice in
      two tries on the test machine. Decide and implement one of: skip that step in WSL by
      design and always finish on Windows; or start it without graphics. Until then the script
      relies on the fallback added in 0.3.2.
- [ ] After the first start on Windows, apply what the WSL step would have applied: Auto-lock
      never (already a menu item), the trimmed service profile as an option, and the display
      scale check.
- [ ] Find out why one user's GPU driver folder was incomplete (waiting for their file
      listing). If 7-Zip cannot read the whole driver, make the mounted read the default.
- [ ] Show the time each step usually takes in the button's log, and a clear line when a step
      is only waiting.
- [ ] Copy a finished phone folder to a second PC and open it there; document the result
      (see "Moving a phone to another PC" below).
- [ ] Offer the two fork fixes to the original vphone-linux (the Makefile check and the GPU
      driver check), so Linux users get them and the fork stays small.
- [ ] Byte-comparing a 64 GB disk across WSL took over 90 minutes and was abandoned: replace
      the copy check with sizes plus a hash of the small files, and say so in the log.

## 0.4 — setup that is short

Today a new user installs WSL, then waits while compilers build QEMU, the graphics library,
the Swift firmware tool and a Linux kernel. None of that contains Apple software, so it does
not have to happen on the user's machine. What must stay local is Apple's firmware: the
download (13.5 GB), the GPU driver extraction, the restore and the patching.

- [ ] **Prebuilt tools.** Publish the WSL tools that `setup.sh` builds as a release asset,
      built from the pinned forks by a script in this repository, with source archives.
      The button downloads and unpacks them instead of compiling. Measure the saving; on the
      test machine `setup.sh` took 21 minutes with packages already installed.
- [ ] **The kernel module.** `apfs.ko` must match the user's exact WSL kernel. Ship modules
      for the current WSL kernel releases and fall back to building one when none matches.
- [ ] **A ready WSL environment** (after the above works): one `wsl --import` of an image with
      the tools already inside, so the user's own Ubuntu version stops mattering. Contains no
      Apple software.
- [ ] **Moving a phone to another PC.** Document and test copying the whole phone folder
      (`Disk.img`, `nvram.bin`, `ecid`, `config.plist`, `SEPStorage`, boot ROMs) to a machine
      without WSL. Add "Export phone folder..." that writes a compact copy.
- [ ] Keep `Disk.img` sparse on Windows: the copy grew from 30 GB to 77 GB on NTFS.
- [ ] Sign the installer.
- [ ] Test on other hardware as it becomes available: an AMD and an Intel graphics card, a
      CPU without efficiency cores, Windows 10.
- [ ] Research, one or two days, written up whatever the result: can the phone be made on
      Windows with no WSL at all? The three open questions are building the Swift firmware
      tool on Windows, the restore over emulated USB, and writing APFS without a Linux kernel
      module (possibly from inside the temporary phone system instead of the host).

What cannot be shortened: the firmware download, the restore, and the first start. A
ready-made phone folder will not be offered; see
[Why there is no ready-made phone](guide/why-no-phone-image.md).

## 0.5 — speed: the single thread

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

## 0.6 — games: make the reachable ones playable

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

## Smaller things, between versions

- [ ] Try dropping a file on the phone picture and the Apps dialog by hand.
- [ ] Click the Auto-lock menu by hand.
- [ ] Turn Location Services on and set a location on first boot, so Weather works without
      manual steps.
- [ ] If the window's helper process is killed, the picture is lost while iOS keeps running:
      let the app find and re-attach to a running phone.
- [ ] A jailbreak variant was asked for (issue #2). It would have to come from the
      firmware-preparation step upstream; not planned here.

## Later

- Camera fed from a picture, a video file or a webcam.
- Microphone, shared clipboard.
- Windows on ARM.
- Move part of the CPU work to the GPU (an idea, not started).

## Done

### 0.3.2 — 2026-12-06

- [x] The phone-folder script always uses and updates this project's vphone-linux fork.
- [x] Fork: an incomplete GPU driver folder is detected and extracted again.
- [x] A phone whose first start did not finish in WSL finishes it on Windows.
- [x] Built a new phone with the fork's `create-vm.sh` through `cfw` (about 1 hour 50 minutes
      with the firmware cached), copied it to Windows, finished its first start there (about
      45 minutes) and reached the home screen. The first start inside WSL failed twice.
- [x] Documentation site, two blog posts, website build guide, `AGENTS.md`.
- The new first-start handling and the changed script were not run end to end; that is 0.3.3.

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
