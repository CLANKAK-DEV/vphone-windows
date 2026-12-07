---
title: "How vphone-windows works"
date: 2026-12-06T12:00
authors: [vphone-windows]
tags: [development, performance, compatibility]
description: "The CPU translation, shared-memory graphics, control relay and WSL2 phone-creation workflow behind the native Windows app."
---

A vphone-windows window contains a running iOS system, an emulated phone and a native Windows graphics path. Understanding those boundaries explains why an open app can scroll reasonably smoothly while launching it still takes seconds, why a graphics processing unit (GPU) with Vulkan needs a particular memory extension, and why installing the emulator is separate from making a phone. This post follows a request through those layers and distinguishes the measured behavior from the work still planned.

<!-- truncate -->

## A guest machine on a different CPU

The **guest** is iOS inside the emulated phone. The **host** is your Windows PC. QEMU is the machine emulator between them, and the `qemu-vphone` fork, a modified copy of QEMU, supplies Apple's virtual research iPhone machine. It presents the devices and machine environment that this guest expects. The tested image is iPhone17,3 with iOS 27.0.1 at 2x display scale.

ARM64 and x86-64 are different processor instruction sets, the operations a central processing unit (CPU) executes. The phone expects ARM64 instructions, while the Windows test machine executes x86-64 instructions. QEMU's **Tiny Code Generator**, or TCG, translates the guest instructions into host instructions at runtime. This is just-in-time translation: execution relies on translated code produced while the guest runs.

```mermaid
flowchart TD
    I[iOS guest] --> Q["Apple virtual research phone"]
    Q --> T["TCG: ARM64 to x86-64"]
    Q --> G[Graphics path]
    T --> W[Windows]
    G --> W
```

The QEMU fork provides the virtual research phone shown above. On an x86-64 host, hardware virtualization cannot run this ARM guest directly. Translation is therefore a continuing CPU cost, even though the graphics route uses the host GPU. The project is a native Windows port of vphone-linux: WSL2 is not running underneath the phone during ordinary use.

The launcher defaults to eight guest CPUs. These are virtual CPUs, distinct from the host threads available to QEMU. On detected hybrid processors, the launcher pins QEMU to performance cores, the faster cores in that CPU design. On the test machine that means 16 performance-core threads. The `-AllCores` option disables pinning. Non-hybrid CPUs, multiple processor groups and detection failures retain the existing affinity, the set of host processors a process may use.

The [benchmark results](https://atomsprout.com/vphone-windows/docs/benchmarks) explain why this is not simply a matter of adding CPUs. During a Calendar launch, the guest reported 2.4 of its eight CPUs busy. The app, SpringBoard, which manages the home screen, and backboardd had work that waited on other work. The launch was a serial chain running at the speed of one translated CPU. Reducing the guest to six or four CPUs did not improve launches overall either.

Paired host-affinity runs did make scrolling steadier: averages rose from 64.0–68.3 to 71.8–72.0 frames/s, and the slowest second improved from 9–38 to 67–70. The launch measurements in those early runs have a timing caveat, so they cannot establish small launch gains. The useful distinction is between improving scheduling for an active display and shortening the guest's launch sequence.

## From a virtual GPU to the physical GPU

The guest does not send a Windows drawing command directly. It talks to `apple-gfx`, its virtual graphics device. **Paravirtual graphics** means that a guest device and a cooperating host implementation divide the work. Here reims-vgpu supplies the host side, and metal2vulkan translates Metal graphics work into Vulkan. Metal is Apple's graphics application programming interface (API); Vulkan is the host graphics API used by this Windows port.

```mermaid
flowchart TD
    A["apple-gfx device"] --> R["reims-vgpu"]
    R --> M[metal2vulkan]
    M --> V[Vulkan]
    V --> D[Windows driver]
    D --> G[GPU]
    G --> S[SDL3 window]
    Q[Guest RAM] --> P["Pagefile-backed section"]
    P --> R
    P --> E["VK_EXT_external_memory_host"]
    E --> V
```

The Windows Vulkan driver submits work to the physical GPU. SDL3, the window and input library used by the graphics stack, provides the window where the phone picture appears. The Windows work in the graphics forks includes memory views, a Win32 Vulkan surface, threads and clocks. Those host interfaces are needed to move a stack previously running on Linux onto Windows.

The memory edges in the diagram are as important as the drawing edges. QEMU allocates guest random-access memory (RAM) as a **pagefile-backed section**, a Windows memory object that can have multiple mapped views. The device passes the section handle to the graphics library. That library can map views over the guest's memory, instead of treating its own view as an unrelated allocation.

Vulkan's `VK_EXT_external_memory_host` extension imports host memory pointers into the graphics path. That is why the requirement is more specific than “a GPU with Vulkan.” The graphics libraries need access to the memory used by the guest. Only NVIDIA has been tested; the recorded Windows machine has an RTX 4080 SUPER. AMD and Intel graphics remain unverified.

If the picture stays black for more than a few minutes, the repository identifies a missing extension in the card or driver as the usual cause. The relevant evidence is in `qemu.err.log` and `serial.log` in the phone folder. The [troubleshooting guide](https://atomsprout.com/vphone-windows/docs/guide/troubleshooting) gives the documented checks rather than assuming that a black screen always has the same cause.

## What the graphics results establish

In the host-thread profile, graphics threads used under 5% of total host CPU. Most CPU time went to the guest CPU threads. That does not measure GPU utilization, but it does show why graphics optimization alone is not the demonstrated answer to launch latency.

Graphics still has startup costs. The roadmap records shader compilation on first use after boot at 12–113 ms per shader. A shader is a program used by the graphics pipeline. Keeping translated shaders and Vulkan pipelines on disk between runs is proposed work. It is not something the current release already guarantees.

Compatibility tests give a separate view of the route. osu! used Metal and drew its setup screens and menu. RetroArch used **MoltenVK**, which translates Vulkan calls to Metal inside the guest, and also drew its menu. Both then reached the host route above. No missing Metal feature was found in those two tested apps, but two apps are a small sample.

**OpenGL ES** is another graphics API used by several tested apps. Those apps failed: PPSSPP and Delta failed while loading their first views, while iDOS showed its controls but no DOS picture. Apple's OpenGL ES depends on a GPU driver the virtual phone does not have. DevilutionX and VCMI used SDL2 and stayed black; the same cause is likely, but unconfirmed.

These findings separate drawing from playability. RetroArch's menu ran at 40–100 frames/s, yet menu taps did not register. No core was run. osu! accepted touch in its menu, but no song was played. The [compatibility page](https://atomsprout.com/vphone-windows/docs/compatibility) records versions and individual outcomes without treating a working menu as a completed game test.

## A shell around the picture

The PowerShell shell supplies the menu bar and status bar. The graphics library supplies the SDL3 phone window, which the shell arranges in the visible phone area. The shell and QEMU are separate processes communicating through arguments and sockets.

This boundary lets the shell provide ordinary Windows operations: resizing, zoom, screenshots, app selection and update links. QEMU supplies USB touch and keyboard input for the guest. Mouse input gives one finger for tapping, dragging and long presses. Multi-touch, controller input and landscape handling are still roadmap tasks.

It also explains a failure mode. If the helper drawing the shell is forcibly closed, iOS can keep running while the picture is gone. The documented recovery is to request shutdown with `vphone.cmd -Stop`. Closing the window normally asks before requesting a clean guest shutdown, measured at about 20 seconds. See [Daily use](https://atomsprout.com/vphone-windows/docs/guide/daily-use) for the exact menu items.

Other virtual devices have their own responsibilities. The emulated Apple virtual-platform power source supplies battery state. A virtio sound device supplies audio, which has been heard but remains quiet and untuned. Camera opens without a picture because no frames are supplied. Successful graphics does not establish that these other device paths are complete.

## Commands travel through a guest service

The menus need more than mouse input. **vphoned** is a daemon, a service running inside iOS, from vphone-cli. It can unlock the phone, set the clock, take screenshots, install apps and request shutdown. Windows has a PowerShell client with no extra dependencies and a Python client for these operations.

**TCP** is the host networking transport used for the local bridge. **vsock** is the guest socket transport. QEMU's `virtio-vsock-user-pci` device relays the local TCP connection to guest vsock ports. This makes the iOS daemon reachable from the Windows tools.

For example, a screenshot follows this request-and-response route:

```mermaid
sequenceDiagram
    participant C as Shell or Python
    participant T as Local TCP bridge
    participant Q as QEMU vsock relay
    participant D as vphoned in iOS
    C->>T: screen.screenshot
    T->>Q: Forward request
    Q->>D: Guest request
    D-->>Q: Screenshot data
    Q-->>T: Relay response
    T-->>C: Save image
```

The screenshot comes from the guest service; it is a different operation from presenting the live SDL3 picture. The shell saves it as a JPEG in the `vphone` directory under Windows Pictures. That gives the user a menu action while keeping the actual guest operation in vphoned.

App installation uses the same connection. The client uploads an unencrypted `.ipa` package, then requests phone-side signing and installation. The shell can report uploading percentage, “signing and installing,” success or a failure reason. All ten packages in the test set installed, which establishes that path for those packages rather than universal app compatibility.

The **launch watchdog** is iOS's timer for terminating an app that takes too long to show a first screen. It killed RetroArch and osu! before a setting change. The shell now sets SpringBoard's `FBLaunchWatchdogScale` to 10 when absent; iOS reads it on the next start. Both apps then started. Extending the timeout does not accelerate translation or remove App Store FairPlay protection.

## Making the phone is a separate workflow

The installer contains the emulator and tools, with no Apple software. A **phone folder** contains the disk, configuration and persistent files needed to boot iOS. Your machine makes it using vphone-linux in **Windows Subsystem for Linux 2**, or WSL2. The folder is then copied to Windows and opened by the native app.

```mermaid
flowchart TD
    W["WSL2 and vphone-linux"] --> S["setup.sh"]
    S --> C["create-vm.sh"]
    C --> A[Apple firmware download]
    A --> R[Restore and patch]
    R --> P[Phone folder]
    P --> X[Copy to Windows]
    X --> O[Open in Windows app]
```

The setup script builds the Linux tools needed during creation, including QEMU, firmware tooling and the APFS filesystem module. APFS, the Apple File System, is used by the phone image. Setup also obtains the boot ROMs. The creation script downloads the firmware, restores and patches a disk image, and leaves its first start to Windows with `--no-first-boot`.

The tested downloads are iPhone17,3 iOS 27.0.1 firmware at 12.3 GB and cloudOS 26.4 at 1.2 GB. The latter supplies the graphics driver. The files come directly from Apple's servers. Making and copying a phone needs at least 100 GiB free in WSL and 70 GiB at the Windows destination, plus a few hours. See [Make a phone folder](https://atomsprout.com/vphone-windows/docs/guide/phone-folder) for the commands and download addresses.

The phone must be stopped in WSL before copying. Keep `Disk.img`, `nvram.bin`, `ecid`, `config.plist`, `SEPStorage` and the boot ROMs together. The Windows launcher checks for the first four files. This validates the selected folder's basic contents; it does not create the image or replace the other files.

On December 6, the fork's fixed setup completed end to end in 21 minutes in WSL2 on Ubuntu 26.04, with packages and Swift already installed. It handled a kernel build directory lacking a Makefile by building against Microsoft's kernel source. The APFS module loaded and both boot ROMs were present. On December 7, the maker made a phone from nothing on newly installed Ubuntu 26.04 that had never been used (i9-14900F, NVIDIA, WSL2 kernel 6.18.58.1). It was stopped and resumed several times while problems were found and fixed. One uninterrupted run and opening the copied folder on a second PC remain unverified.

## Reproducing the Windows side

The main repository owns the launcher, shell, packaging and build script. Four submodules pin vphone-linux, QEMU, reims-vgpu and metal2vulkan. The WSL tools pin the smaller vphone-cli, linux-apfs-rw and usbmuxd dependencies. These boundaries keep the Windows runtime and phone-creation sources explicit.

The unified script `build/build.sh` builds the Windows components outside the submodules, and packaging makes source archives from the pinned commits. The [build guide](https://atomsprout.com/vphone-windows/docs/build) and [fork reference](https://atomsprout.com/vphone-windows/docs/forks) describe that layout. For how these pieces arrived across the releases, read [From the first release to 0.3.1](./2026-12-06-from-01-to-031.md).

## Thanks

vphone-windows builds directly on [vphone-linux](https://github.com/YahiaAngelo/vphone-linux), [vphone-cli](https://github.com/Lakr233/vphone-cli), [reims-vgpu](https://github.com/steelbrain/reims-vgpu), [metal2vulkan](https://github.com/steelbrain/metal2vulkan) and QEMU.

Thanks to weishu ([@weishu1024](https://x.com/weishu1024)) for the many discussions we had early on, and for the insights and ideas that came from our discussions.
