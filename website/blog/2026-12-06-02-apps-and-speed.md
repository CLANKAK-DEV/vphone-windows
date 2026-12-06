---
title: "0.2: installing apps, and measuring speed"
date: 2026-12-06T09:00:00Z
authors: [vphone-windows]
tags: [releases, performance]
---

Version 0.2 adds unencrypted `.ipa` installation and performance-core pinning by default. It also adds a benchmark for idle CPU, launches and scrolling, with enough detail to explain what the new figures mean.

<!-- truncate -->

## Installing apps

Use **Phone > Install app...**, drop an `.ipa` onto the window, or run `python vphoned.py install APP.ipa`. **Phone > Apps...** lists and opens apps and asks before removing one. Only unencrypted app files work. App Store files are encrypted and do not run; the project includes no tool to remove that protection.

iSH 1.3.3, a 4.6 MB open-source app, was installed by script and displayed its shell. Both Python installation with `--launch` and the PowerShell client's `-Install` / `-Launch` worked. Dropping a file on the phone picture and the Apps dialog remain untested by hand in the later release record.

## Measuring the phone

`tools/bench.py` measures 30 seconds of idle CPU, five app launches and relaunches after termination, and 10-second Settings scrolls. The corrected launch method samples the screen while a worker sends the launch RPC, starting the clock at the call. Appearance means more than 30% of sampled pixels differ from the pre-launch frame. Settling is recorded separately.

An earlier version began sampling only after the RPC returned, making launch times upper bounds and obscuring small changes. The [benchmark page](/docs/benchmarks) identifies those early runs; their idle and scrolling measurements remain useful.

On the test machine, six minutes after boot, with trimmed services and QEMU pinned to performance cores, apps appear in about 3.5–5 seconds and scrolling runs at about 70 frames/s. This is an approximate range: Settings reached 5.53 seconds. Idle uses about 0.4–0.6 host cores, compared with 0.58–0.69 before trimming.

These are not comparable with 0.1's tap-based timings taken early after boot, with default services and no pinning. They do not demonstrate a threefold speedup. The first minutes after boot are slower, and the phone remains slow compared with real hardware.

## What changed on the host

QEMU is pinned to performance cores by default; `-AllCores` disables that. Paired affinity runs gave steadier scrolling. Reducing the eight guest CPUs to six or four was not adopted because launches did not improve overall.

The optimized build made repeat launches about 7% faster: roughly 3.3 rather than 3.5 seconds. First launches and scrolling showed no difference outside noise. Assertions are disabled in the packaged build; use the assertions-enabled build for debugging.

Profiling found a serial launch chain in the guest, with 2.4 of eight guest CPUs busy. Graphics threads used under 5% of host CPU. More host cores did not solve launch time. Read the [full measurements](/docs/benchmarks) and [installation guide](/docs/guide/install-apps).
