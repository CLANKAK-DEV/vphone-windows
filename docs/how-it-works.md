---
title: How it works
---

## CPU and machine

The `qemu-vphone` fork emulates Apple's virtual research iPhone. QEMU's TCG JIT translates ARM64 instructions into x86-64 instructions. The Windows host cannot use hardware virtualization for this ARM guest. The runtime is native Windows; WSL2 is used to create the image, not to run it.

## Graphics

The guest's `apple-gfx` device sends work to reims-vgpu, the host side of the paravirtual GPU. reims-vgpu uses metal2vulkan to translate Metal work to Vulkan for the Windows graphics driver. Rendering runs on the host GPU.

Guest RAM is a pagefile-backed Windows section. `apple-gfx` passes its section handle to the graphics library, which maps shared memory views. Vulkan host-pointer import needs `VK_EXT_external_memory_host`. Windows support in the graphics forks includes memory views, a Win32 surface, threads and clocks.

The [historical port notes](https://github.com/atomsprout/vphone-windows/blob/main/experiments/E-graphics-port/PORTING-NOTES.md) record intermediate milestones and limitations, rather than the current release state. The [build guide](build.md) describes the current pinned forks.

## Window and input

The graphics library opens an SDL3 window; QEMU supplies USB touch and keyboard input. The PowerShell shell puts a menu bar above the phone picture and a status bar below it. The shell and QEMU run as separate processes and communicate through command-line arguments and sockets.

![Safari in the shell window](/img/window-safari.png)

## Control channel

The image runs vphoned, a control daemon from vphone-cli. QEMU's `virtio-vsock-user-pci` device relays a local TCP port to guest vsock ports. The PowerShell and Python clients use it for buttons, unlock, clock sync, screenshots, app installation and shutdown. The launcher waits for iOS, sets the clock and unlocks it.

An emulated Apple virtual-platform power source supplies battery state. A virtio sound device supplies sound, currently quiet. See [Command line](command-line.md), [Forks and upstreams](forks.md) and [Licensing](LICENSING.md).
