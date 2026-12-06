---
title: "vphone-windows 0.1: iOS 27 in a window on Windows"
date: 2026-12-05T12:00:00Z
authors: [vphone-windows]
tags: [releases]
---

The first release boots iOS 27.0.1 to the home screen on native x86-64 Windows, with GPU rendering and one window containing a menu bar and a status bar. The installer contains the emulator; the phone image is made by the user.

<!-- truncate -->

## How the phone runs

The machine is Apple's virtual research iPhone, emulated by the `qemu-vphone` fork. QEMU's TCG translates ARM64 instructions to x86-64. The guest's `apple-gfx` device sends graphics work through reims-vgpu and metal2vulkan to the Windows Vulkan driver. Guest RAM is a shareable Windows section that the graphics library maps again.

The shell supplies Home, Lock / Wake, volume, screenshots, zoom and shutdown. A local TCP-to-vsock bridge reaches vphoned inside iOS for control, clock sync and unlock. Nothing runs inside WSL at run time; WSL2 is still needed to create the image.

![iOS home screen in the Windows window](/img/window-home.png)

## What was checked

On the one Windows 11 machine with an RTX 4080 SUPER, the phone booted to the lock screen in about a minute. Settings, Safari loading real pages, Weather and widgets with live data, and video playback worked. Mouse and keyboard input, sound and clean shutdown were checked. Shutdown took about 20 seconds.

Sound is quiet, Camera has no picture, and long-run stability has not been tested. This is an early proof of feasibility, built on the work of vphone-cli and vphone-linux; the project is not affiliated with either.

The 0.1 release recorded cold app launches of 10–15 seconds at 12–19 frames/s and Settings scrolling at about 59 frames/s once idle. Later measurements use a different method and conditions; they cannot be divided into these numbers to claim a speedup.

See [Getting started](/docs/guide/install), [How it works](/docs/how-it-works) and the [release record](https://github.com/atomsprout/vphone-windows/blob/main/CHANGELOG.md#010--2026-12-05).
