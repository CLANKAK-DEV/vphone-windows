# Roadmap

[简体中文](ROADMAP.zh-CN.md)

Versions are ordered by what blocks people first: daily use, then handing it to someone else,
then speed, then completeness. Dates are not promised.

## 0.2.0 — usable day to day

Released 2026-12-05.

Done:

- Clean shutdown (`vphone.cmd -Stop`), lock and wake, a button bar (Home, Lock / Wake, Volume,
  Mute, Screenshot, Shut down).
- Battery level from an emulated battery.
- Weather and home-screen widgets with live data.
- A control channel to the daemon inside iOS, with PowerShell and Python clients.
- Frame rate measured properly: warm scrolling reaches about 59 frames per second; everyday use
  is much slower (cold app launches take 10–15 seconds).
- Mouse input on the phone window, verified by a person.
- Sound output through a virtio sound device. It is quiet.
- A self-contained folder (no MSYS2, copy it anywhere and run) and an installer with Start-menu
  shortcuts. Neither contains the phone image.
- The button bar attaches to the side of the phone window and follows it.

## 0.3.0 — something you can hand to someone else

- An easier way to make the phone image. Today it needs WSL2 and a few hours.
- Sound volume.
- An icon; closing the window shuts iOS down cleanly.
- The launcher turns Location Services on and sets a location on first boot, so Weather works
  without manual steps.
- Testing on other machines and GPUs. Everything so far ran on one machine.

## 0.4.0 — smoother

- Faster app launches and everyday responsiveness. Today a cold launch takes 10–15 seconds at
  12–19 frames per second. Leads: time spent translating new code, first-use shader compiles,
  and waiting on QEMU's global lock (30–50% of the active guest CPUs' time while scrolling).
- A shorter slow period after boot, by turning off iOS background services a virtual phone does
  not need.
- Fast start: keep the VM resident and paused instead of cold-booting.

## 0.5.0 — more complete

- Camera fed from a picture, a video file or a webcam.
- Microphone, shared clipboard, drag a file onto the window to install an app, window rotation.

## Later

- Make the VM image on Windows without WSL2.
- AMD and Intel GPUs; Windows on ARM.
- Move part of the CPU work to the GPU (an idea, not started).

## Order

0.3 comes before 0.4 on purpose. Making the phone image and running on other machines decide
whether anyone else can use this; speed work is open-ended and should not hold that up.
