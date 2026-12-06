# Roadmap

Three goals, in this order:

1. **Speed.** This is the most important one. Today the phone works and is slow.
2. **Install other apps** from `.ipa` files.
3. **Run common games.**

Each milestone below is a version with a goal, a way to tell it is done, and a list of open
tasks. The order follows what is feasible and what each step teaches about the next, so
installing apps comes early: it is cheap, and the games work cannot start without it. Dates are
not promised. Tick marks show what is done.

## Where it stands (0.2 work, 2026-12-06)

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
| Making the phone image | WSL2, 2–3 hours |
| Apps | iSH installed and started by script; window controls implemented, awaiting testing by a person |

The phone is slow compared with a real phone, and slower in the first minutes after boot.
Measurements and earlier profiles are in [benchmarks.md](benchmarks.md).

## What is realistic

| Goal | Outlook | What limits it |
|---|---|---|
| Speed | Clearly better is within reach; ten times faster on x86 is not | An app launch is a serial chain that runs at the single-thread speed of instruction translation |
| Install apps | Mostly there already; the work is the interface | Only app files that are not encrypted |
| Games | Light 2D games look possible; big 3D titles on x86 look unlikely | Where the games come from (App Store files are encrypted) and CPU speed |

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

## 0.2 — faster, and install apps

Goal: use what is already known to make everyday use smoother, be able to measure it, and get
`.ipa` installing working because it is cheap and the games work depends on it.

Done when, on the test machine: the benchmark script exists and its table is in the repository;
the idle home screen uses less than half a host core (today 0.4–0.6 with trimmed services);
an app appears within 4 seconds of the launch call (today 3.5–5); and dragging an `.ipa` onto the window
installs it.

Found: launches are a serial chain in the guest (2.4 of 8 guest CPUs busy), so they do not
respond to host-side settings. Graphics threads use under 5% of the host CPU.
The optimized packaged build makes repeat launches about 7% faster (3.3 versus 3.5 s);
first launches and scrolling show no difference outside noise. Use the normal build when
chasing a bug, since the optimized build has assertions off.

Measure:

- [x] A repeatable benchmark script: boot time, first and second launch of five built-in apps,
      scroll frame rate, idle CPU. One command, one table, kept in the repository.
- [x] Name QEMU's threads on Windows so profiles are readable.
- [ ] Sampling profile of the guest CPU threads with call stacks (Windows Performance Recorder),
      to split their time into translated code, translation, lock waits and guest idle.

Settings vphone-linux already has that this port may not use yet (cheap, likely to help):

- [x] Check which of vphone-linux's launcher and QEMU switches the Windows launcher sets, and
      which it misses.
- [x] Offer the trimmed background-service profile as `python app/vphoned.py services trimmed`.
      Keep Weather working (`weatherd` allowed); reboot after applying.
- [ ] Reduce Motion and Reduce Transparency, set on first boot.
- [ ] Keep more compiled pipeline variants (upstream uses 256 instead of 16).
- [ ] A display width that is a multiple of 32 pixels, which avoids full-screen copies on NVIDIA.

Windows-specific:

- [ ] Global-lock waits (measured at 30–50 % of guest CPU time while scrolling): find the paths
      that take the lock most.
- [ ] The main loop spends about two thirds of its time in the kernel while scrolling: find out
      in what.
- [x] Pin QEMU to performance cores on hybrid Intel processors; try fewer guest
      CPUs.
- [ ] Graphics-card power mode. Upstream, locking the GPU clocks on Linux cut guest GPU time to
      a third; the Windows equivalent is untested.

Install apps (the daemon inside iOS already has `apps.install`, `apps.list`, `apps.uninstall`
and file transfer; upstream's `install-ipa.py` uses them and signs the app inside the phone, no
Apple ID needed):

- [x] Install one `.ipa` by script on this machine: iSH installed and started.
- [x] Implement Phone > Install app..., and drag a file onto the window (picture included).
- [ ] Progress and a clear result in the status bar; say why when an install fails.
- [x] Implement listing installed apps, starting one and removing one in the Phone > Apps dialog.
- [ ] Test the Install menu, Apps dialog and drag and drop in the window by a person.
      These have not been exercised in the window by a person yet.
- [ ] Start a compatibility list in the repository: app, version, installs, starts, usable,
      notes.

Scope: app files that are not encrypted, such as your own builds, open-source apps and
developer builds. Files downloaded from the App Store are encrypted with Apple's FairPlay and
tied to an account; they install but do not run. This project does not include a tool to
remove that protection. An app that installs may still not work if it depends on push
notifications, iCloud, purchase checks, the camera or location. See
[research-legal-and-drm.md](research-legal-and-drm.md).

## 0.3 — games: find out first

Goal: know, from real attempts, which games can run and what stops the others, before
promising anything.

Done when: three to five games that are not encrypted (2D and 3D) have been installed and
tried, each with a written result (starts or not, what fails first, frame rate), and the 0.4
plan below has been rewritten from those results.

- [ ] Pick the test set.
- [ ] Try each one; record what fails first: a missing Metal feature in the Metal-to-Vulkan
      translation, a crash, a sign-in or integrity check, or speed.
- [ ] Measure frame rate and guest CPU use in play.
- [ ] Look into whether signing in to the App Store inside the virtual phone can work at all
      (activation, virtual secure enclave). Upstream turns the App Store off by default. This
      decides how many well-known games are reachable.
- [ ] Sound: fix the low volume. Needed for any game.

Speed work that makes the phone do less (also part of 0.3):

- [ ] Keep the VM resident and paused, or resume from a snapshot, instead of cold-booting. This
      removes the one-minute boot and the slow minutes after it.
- [ ] Keep translated shaders and Vulkan pipelines on disk between runs. Today every shader is
      compiled again on first use after each boot, 12–113 ms each.
- [ ] Pre-start the apps a person used last.

## 0.4 — games: make the reachable ones playable

The task list depends on what 0.3 finds. What is certain to be needed:

- [ ] Multi-touch. The mouse gives one finger; add a second (pinch, two-thumb controls).
- [ ] Keyboard-to-touch mapping: bind keys to places on the screen.
- [ ] Game controller: pass a Windows controller to iOS.
- [ ] Landscape: rotate the window with the game.
- [ ] Motion sensors (tilt), fed from the keyboard or a controller.
- [ ] Metal features the test games need and the translation lacks, by how often they come up.
- [ ] Sound delay.

What to expect: games limited by one CPU thread, which is most 3D engines, will stay slow on
x86. Online games with account sign-in and integrity checks will likely refuse this
environment.

## Keeping up with upstream

- [ ] Rebase onto newer `qemu-vphone`, reims-vgpu and metal2vulkan regularly; most gains in the
      translation engine and the graphics stack will come from there.
- [ ] Send the Windows build changes upstream so the forks stay small.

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
