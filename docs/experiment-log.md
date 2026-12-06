# Experiment log

This is the working log of the feasibility experiments behind vphone-windows: what was done, the
data, and the conclusions. All data was measured on one machine on 2026-12-05: i9-14900F
(8 performance cores plus 16 efficiency cores), 32 GB RAM, RTX 4080 SUPER (driver 610.60),
Windows 11. Entries are in the order they were written; where a later entry corrects an earlier
figure or conclusion, both are kept and the correction is stated. The one-off scripts the
entries name under `experiments/A-tcg-baseline` and `experiments/H-native-boot` were removed
after 0.1.1, when `app/vphoned.py` and `tools/bench.py` replaced them; they are in the
repository history at tag `v0.1.1`. "The plan" refers to
[research-routes-and-plan.md](https://github.com/atomsprout/vphone-windows/blob/main/docs/research-routes-and-plan.md).

Items marked "inference" are judgements, not measurements. Conclusions that come from reading
code say where they come from.

## Summary

| Experiment | Question | Conclusion |
|---|---|---|
| A | What affects the speed of translated execution on native Windows | Landing on efficiency cores is 2 to 3 times slower; vphone's QEMU fork is 20% to 50% faster than stock QEMU; vphone has already bypassed the pointer-authentication cost |
| F | Can vphone's QEMU fork be compiled on native Windows | Yes. With the graphics device turned off, only 4 places and 41 lines need changing |
| G | Can an NVIDIA GPU read guest memory directly from a Windows shared memory section | Yes, provided the mapping is read-write. A read-only mapping fails and makes every later import in the same process fail |
| E | How to port the graphics stack to Windows | The only way is to carry Windows support back into vphone's forks by hand. Upstream has deleted the graphics path iOS uses |
| Snapshots | Can a 30-second start be achieved by restoring a snapshot | Not with what exists: the graphics device explicitly blocks saving state |
| Search | Is there an existing native Windows version | Someone claims to have done it (Warwin), but the core patches are not public |

Not done yet (at the time this summary was written; see the later sections):

- A Windows versus Linux speed comparison. It needs WSL2, and installing that needs administrator
  rights.
- Any measurement on iOS. A virtual machine has to be made in WSL2 first.

## Experiment A: translated-execution benchmark on native Windows

Scripts were in `experiments/A-tcg-baseline` (see the note at the top).

### Method

- Guest: the Debian 13 arm64 installer kernel (6.12) and initrd, `-M virt -smp 4 -m 2048`, pure
  TCG. No Apple firmware is involved.
- Debian 13's kernel and user space both enable pointer authentication (return-address signing).
- The test script runs as process 1 and powers off when done. Each test runs once.
- Stock QEMU: 11.1.4 from the MSYS2 CLANG64 repository.
- Fork QEMU: the `qemu-vphone` built in experiment F (based on QEMU 10.1).

### Data 1: performance cores and efficiency cores

Stock QEMU, `-cpu max,pauth=off`, in seconds.

| Test | Pinned to performance cores | Not pinned (this run) | Pinned to efficiency cores |
|---|---|---|---|
| Shell loop, 200,000 iterations | 2.16 | 2.42 | 5.56 |
| awk loop, 2,000,000 iterations | 8.01 | 7.74 | 14.78 |
| Sort 300,000 lines | 1.05 | 0.97 | 2.24 |
| Create 1,000 processes | 4.64 | 4.25 | 7.87 |

- Efficiency cores are 1.7 to 2.6 times slower.
- Without pinning the result is unstable: this run was as fast as the performance cores, but an
  earlier run the same day (also not pinned) gave 6.57, 15.08, 2.31 and 9.80 seconds, which
  matches the efficiency-core figures.
- Conclusion: the launcher must put QEMU on the performance cores itself and cannot rely on the
  Windows scheduler. vphone-linux does the same on Linux (`run-vphone.sh` uses `taskset`); its
  documentation says this cannot be done inside WSL2.

### Data 2: pointer authentication

Stock QEMU, pinned to performance cores, in seconds.

| Test | Off | Fast algorithm (default) | QARMA5 |
|---|---|---|---|
| Shell loop | 2.16 | 4.64 | 22.78 |
| 600,000 system calls | 1.18 | 2.21 | 7.63 |
| awk loop | 8.01 | 21.16 | 109.78 |
| Sort | 1.05 | 2.16 | 11.69 |
| Create processes | 4.64 | 5.82 | 13.38 |
| Copy 2 GB in the kernel | 0.55 | 0.49 | 1.05 |

- On stock QEMU, pointer authentication makes call-heavy code 2 to 2.6 times slower even with the
  fast algorithm, and more than 10 times slower with QARMA5.
- **vphone has already bypassed this cost.** Confirmed by reading the `qemu-vphone` code:
  - It has a `pauth-noop` property, on by default (`target/arm/cpu64.c`). When it is on,
    pointer-authentication instructions are translated as no-ops (`target/arm/tcg/hflags.c`).
  - The machine type iOS uses, `vresearch101`, defaults to the `apple-gxf` CPU and reports
    "master key valid" to the guest.
- So the "Off" column above is the one that corresponds to vphone's actual state. Pointer
  authentication is not remaining optimisation headroom for vphone.

Correction: the previous version of this document said "vphone-linux has never dealt with pointer
authentication, so it is an optimisation direction". That was a wrong conclusion drawn from
checking only the commit history of `pauth_helper.c`.

### Data 3: stock QEMU and the vphone fork

Pinned to performance cores, `-cpu neoverse-n1` (the fork's `max` model is tuned for iOS, and
Debian fails to boot on it), in seconds.

| Test | Stock 11.1 | Fork | Fork plus vphone's switches |
|---|---|---|---|
| Shell loop | 2.01 | 1.64 | 1.40 |
| awk loop | 7.92 | 6.01 | 4.09 |
| Sort | 1.05 | 0.88 | 0.74 |
| Create processes | 6.38 | 4.58 | 4.78 |
| 600,000 system calls | 10.29 | 7.37 | 8.96 |
| SHA-256 of 64 MB | 0.65 | 0.61 | 0.63 |

"vphone's switches" are the three environment variables that `run-vphone.sh` sets:
`VPHONE_XPAGE_LINKS=1`, `VPHONE_RET_PREFETCH=2` and `QEMU_TLB_UNSYNCED=2`. The fourth switch
(16K target pages) was not turned on because Debian uses 4K pages.

- vphone's optimisations to the translation engine also take effect on native Windows: awk is 24%
  faster, and 48% faster with the switches.
- The switches are passed through environment variables. The native Windows launcher has to
  remember to set them.

### Limits

- Each test ran once.
- The guest is Linux, not iOS, so this only shows direction and order of magnitude.
- There is no Linux-host comparison.

## Experiment F: building the QEMU fork on native Windows

The patch is in [experiments/F-native-build](https://github.com/atomsprout/vphone-windows/blob/main/experiments/F-native-build).

### Method

- Environment: MSYS2 CLANG64 (clang 23.1.6), installed in `D:\msys64`; no administrator rights
  needed.
- Source: `YahiaAngelo/qemu-vphone`, branch `vphone-kvm` (`be35519`).
- Configuration: `--target-list=aarch64-softmmu --enable-lzfse --enable-slirp --enable-zstd --enable-nettle --enable-gnutls --enable-sdl --disable-gtk --disable-werror --disable-qom-cast-debug`,
  without `--enable-pvg` (that is, without the graphics device).
- MSYS2 has no lzfse package, so a static library was built from source.
- The submodule `util/mlib` also has to be fetched separately.

### Result

The build succeeds and produces `qemu-system-aarch64.exe`. `-M help` lists `vresearch101`
(vphone600) and `t8030`; `-cpu help` lists `apple-gxf`.

Only 4 places needed changing, 41 lines in total, all in diagnostic or utility code:

| File | Problem | Fix |
|---|---|---|
| `target/arm/helper.c` | Uses the Linux performance-counter interface (`perf_event_open`), which only serves the `VPHONE_MARK` measurement | On non-Linux the counters read 0; the timing is kept |
| `hw/usb/dev-hid.c` | `CLOCK_BOOTTIME`, which only serves the touch trace log | Fall back to `CLOCK_MONOTONIC` when it is missing |
| `hw/vmapple/vresearch101.c` | `memmem` | Add an equivalent implementation |
| `hw/arm/apple-silicon/t8030.c` | `pwrite` | Replace with seek plus write |

### Conclusion

- The compile part of stage 5 in the plan (native build, serial output only) is done; confidence
  is raised from "medium" to "high".
- What is not verified yet is running it: booting iOS with it needs a VM image, and the image has
  to be made in WSL2.
- A build with the graphics device (`--enable-pvg`) depends on the port in experiment E.

## Experiment G: GPU import of a Windows shared memory section

Code is in [experiments/G-vk-hostptr-probe](https://github.com/atomsprout/vphone-windows/blob/main/experiments/G-vk-hostptr-probe).

### Background

The graphics path has to let the GPU read textures and framebuffers directly from guest memory,
without copying. On Linux this relies on `/dev/udmabuf` or import by pointer. On Windows the
approach is: QEMU allocates guest memory as a pagefile-backed memory section, the graphics library
maps it, and then imports it by pointer with the Vulkan extension
`VK_EXT_external_memory_host`. Upstream reims-vgpu's documentation marks this path on NVIDIA on
Windows as "not measured".

### Method

A small program: create a 64 MB memory section, write known data, map it in different ways and
import it, have the GPU copy it into an ordinary buffer, then read back and compare. Each case
runs in its own process.

### Result

| Case | Result |
|---|---|
| First read-write mapping, the whole 64 MB | Succeeds; import takes 0.5 ms, the GPU copies 64 MB in 15 ms |
| One 16K page inside it (the iOS page size) | Succeeds |
| One 4K page inside it, at an offset that is not a multiple of 64K | Succeeds |
| A mapping that has never been touched | Succeeds; import takes 3 ms |
| A second read-write mapping of the same section (an alias) | Succeeds, data correct |
| Read-only mapping | Fails, `ERROR_OUT_OF_DEVICE_MEMORY` |
| After a failed read-only import, importing any read-write mapping | All fail |
| A read-only mapping exists but is not imported; then import a read-write mapping | Succeeds |
| Import and release 2,000 times in a row (16 MB each) | All succeed |
| Hold 4,096 imports of 16K at the same time | All succeed |
| Control: ordinary `VirtualAlloc` memory | Succeeds |

The minimum alignment the driver reports is 4K.

### Conclusion

- **The key precondition holds:** this NVIDIA GPU can read guest memory in a Windows memory
  section with zero copies; 16K pages and alias mappings are both fine.
- **One hard constraint:** never try to import a read-only mapping. It not only fails itself but
  makes every later import in the same process fail. Upstream's Windows code already has a
  "read-only becomes a copy" rule for Intel integrated graphics; the port has to make NVIDIA
  follow that rule too.
- Only one GPU and one driver version were tested. AMD and Intel were not tested.

## Experiment E: how to port the graphics stack

### Step 1: measure the distance (measured)

Cherry-picking each commit unique to vphone's forks onto the latest upstream:

| | reims-vgpu | metal2vulkan |
|---|---|---|
| Fork point | 2026-11-08 | 2026-11-08 |
| Commits unique to the fork | 13 | 23 |
| Upstream commits since | 4075 | 8564 |
| Apply without conflict | 2 / 13 | 0 / 23 |

### Step 2: read the code to find out why (found by a background agent reading the code; I did not re-check every item)

- **Within the first few commits after the fork point, upstream deleted the graphics path iOS
  uses.** vphone relies on the `apple-gfx` device, which implements Apple's
  ParavirtualizedGraphics protocol. Upstream commit `c723ef1` ("Delete core's paravirt protocol")
  and others removed it from both the library and QEMU; the document `docs/qemu.md` states that
  the device has been removed from the library and from QEMU.
- Upstream now supports only its own `reims-graphics-pci` device, which requires installing a
  driver written by upstream into the guest. iOS has no such driver.
- So "moving the iOS changes onto the latest upstream" is not a question of how many conflicts
  there are; the target no longer exists.
- Upstream's Windows support was added after the deletion (from 2026-11-15) and never existed
  together with the `apple-gfx` path.

### Step 3: type-checking the fork's graphics library for a Windows target (measured)

`cargo check -p reims-vgpu-c --features vulkan --target x86_64-pc-windows-gnullvm`, fork branch
`vphone-kvm-up` plus `vphone-kvm-up2`:

- `reims-vgpu-core` (the protocol core) passes.
- `reims-graphics`: 33 errors: file descriptors, `poll`, `fcntl`, `mmap`.
- `reims-vgpu-window`: 56 errors: there is no Windows window backend.
- `reims-vgpu-vulkan` and `reims-vgpu-c` depend on the previous two and were not reached.

### Conclusion

The only realistic route is to keep vphone's fork branches and carry Windows support back into
them by hand. The agent estimated 3,000 to 4,000 lines of Rust across about 60 files, plus a bit
over 100 lines on the QEMU side. Existing code that can serve as reference:

| Source | Content | Note |
|---|---|---|
| Upstream `steelbrain/reims-vgpu` | `os/windows/vm.rs` (1,375 lines) and others, with concurrency handling | Based on the code structure after the deletion; cannot be merged directly |
| `tqmane/reims-vgpu`, branch `windows-native-tahoe-upstream-sync-20261014` | A Windows port made on the code structure from before the deletion; `apple-gfx.c` in its QEMU has the Windows memory-section code | Closest in structure to vphone's fork. Only ever run with x86 guests; concurrency handling is simpler than upstream's |
| Upstream QEMU commit `6c2cae16` | Makes shared memory a memory section on Windows, about 70 lines | Can be ported to `qemu-vphone` directly |

Main risk: no public code has run the `apple-gfx` path on Windows with a 16K-page arm64 guest.

The description of stage 6 in the plan has to change: it is not "merge upstream's Windows support
into the fork" but "redo Windows support on the fork, using two existing code bases as
reference". Confidence stays at "medium"; the estimate of 1 to 3 months is unchanged, but the
lower bound is unlikely to be reached.

### Corrections

- In the previous round, the README of NeMusya/vphone-win-port was read as saying "the working
  branch has changed to `vphone-next4`". On checking, that is old information; the `vphone-kvm`
  series is the latest.
- `qemu-vphone` is a fork of ChefKiss Inferno; its licence is GPL-3.0 plus AGPL-3.0.
- vphone-linux's reference model `iPhone17,3` is the iPhone 16, not the iPhone 16 Pro as the plan
  said.

## Snapshot restore (from reading code)

The "30 seconds from launch to usable" in the plan relied on snapshot restore. From reading the
`qemu-vphone` code:

- `hw/display/apple-gfx.c` registers a migration blocker when the device is initialised, with the
  message "Migration state blocked by apple-gfx display device". QEMU's snapshot saving and
  migration use the same mechanism, so `savevm` is refused when the graphics device is present.
- Several devices under `hw/vmapple/` have no state description: `vresearch101.c`, `vusb.c`,
  `aes.c`, `cfg.c`, `virtio-blk.c`.
- vphone-linux's documentation never mentions snapshots.
- Warwin's documentation (see below) likewise says not to attempt `savevm` on a normal VM, for the
  same reason, and adds that the state of the renderer and of the guest's GPU objects is not
  checkpointed.

Conclusion:

- A 30-second start cannot rely on existing snapshots. Doing it would need state save and restore
  added to the graphics device and the graphics library, which is a lot of work; the plan's
  estimate of "another 1 to 2 months" is optimistic (inference).
- A cheaper alternative: keep the VM resident in the background and pause it when the window is
  closed instead of shutting down. Warwin's documentation records the practice of "pausing the VM
  when the window is minimised and correcting the clock within a few seconds after resuming".
  That way only the first start after each power-on of the PC is a cold boot.

## Similar projects

### Warwin (vphone-linux PR #80)

[PR #80](https://github.com/YahiaAngelo/vphone-linux/pull/80) is a "Windows branch" that was
closed without being merged, 64,000 lines. A background agent fetched the full diff and read it; I
read its performance document. The following is what its documentation says about itself, and
cannot be reproduced:

- It claims to run iOS 26.6.2 natively to the home screen on Windows 11, Ryzen 7 5800X,
  RTX 3060, with no administrator rights, WSL or drivers.
- Pure TCG; graphics go through `apple-gfx` plus reims-vgpu plus Vulkan; only NVIDIA was tested.
- Scrolling in Settings: 8.8 frames per second at first; after tuning, 40 at 3x scale, 47 at 2x,
  51 to 55 at 1x.
- Cold boot to unlock takes about 2 minutes. The Photos app launches in about 8 to 11 seconds.
- There is no Windows data for iOS 27.

**The core patches are not public.** Its Windows changes to QEMU, reims-vgpu and metal2vulkan live
in commits of three submodules; none of those three commits exists in a public repository, and the
submitter's repositories have been deleted. The PR contains only the peripheral parts.

Parts that are still useful:

- `tools/build-windows.py`: a build recipe for MSYS2 CLANG64 plus Rust's `gnullvm` target. It
  agrees with the approach in experiment F.
- `tools/run-warwin.py`, `app/src/vm_config.rs`: the complete QEMU launch arguments. Guest memory
  uses `memory-backend-ram,share=on`.
- The Windows host problems listed in `docs/PERFORMANCE.md`, which can serve as a to-do list for
  the QEMU side:
  - The character-device thread for standard input spins, using 0.4 to 0.8 of a core.
  - Windows throttles the process's execution speed and its timer resolution.
  - The main-loop thread's 1 ms wait times out after 12 ms on average under load.
  - The TCG switches that `run-vphone.sh` sets were not passed to QEMU on Windows; after adding
    them the frame rate rose from 8.8 to 29.5.
- A driverless restore flow (USB/IP loopback), a tool that modifies APFS without mounting it, and
  the Swift adaptation of vphone-cli for Windows.

Note: the author claims to have published a QEMU binary that contains GPL and AGPL code, but did
not publish the corresponding source. Do not use its binaries.

### Others

| Project | What it is | Use |
|---|---|---|
| [weims-vgpu](https://github.com/H0yeR404/weims-vgpu) | A Windows packaging of reims-vgpu; runs x86 macOS only. From 1.2.0 it uses unmodified upstream directly | Only useful as a reference for packaging and the MSYS2 package list |
| [vphone-win](https://github.com/Rin-ot/vphone-win) | Install scripts and troubleshooting notes for WSL2, MIT | Reference when reproducing under WSL2 |
| [UniXNU](https://github.com/UniXNU/UniXNU) | Boots iOS directly on non-Apple Android devices, 3,304 stars | Unrelated to this project, but possibly the one that was widely shared on Twitter |

Risks:

- ChefKiss Inferno's GitHub repository has been archived and moved to a self-hosted code site. It
  is the upstream of `qemu-vphone`.
- In vphone-linux issue #75 someone asked for the project to be deleted, and the maintainer
  replied that they "will consider it". It may stop being updated; we should keep our own complete
  copy.

## Preparing the WSL2 reproduction

Steps after WSL2 is installed, from vphone-linux's `docs/WSL.md`:

1. Allocate memory to WSL in `%UserProfile%\.wslconfig`. The document recommends 24 GB, 16 GB at
   minimum. This machine has only 32 GB; try 20 GB first.
2. Keep all files in the Linux file system, not under `/mnt/c` or `/mnt/d`.
3. `./tools/check-host.sh`, then `./setup/setup.sh`, then
   `./setup/create-vm.sh --device "iPhone17,3" --ios 26.6.2 --scale 1`.
4. The scripts download the firmware from Apple: `iPhone17,3_26.6.2_23G90_Restore.ipsw` and
   `cloudOS-26.4-23E5207q.ipsw`. For iOS 27.0.1 it is `iPhone17,3_27.0.1_24A446_Restore.ipsw`.

Known pitfalls:

- Inside WSL2 only CPU rendering (lavapipe) is available; the test hardware named in the document
  happens to be an RTX 4080 SUPER as well.
- The data migration on first boot may trigger a watchdog panic; re-running `create-vm.sh`
  continues from there.
- **iOS 27 can use 2x scale at the lowest**; 26.6.2 can use 1x. That is 4 times the pixels, and
  noticeably slower under CPU rendering.
- QEMU cannot be pinned to performance cores inside WSL2.

## Progress on the afternoon of 2026-12-05

The goal changed to booting iOS 27.0.1 directly, without reproducing 26.6.2 first.

### Two Windows changes to QEMU (measured)

Both are in the Windows commits in `external/qemu-vphone`.

- **Guest memory became a shareable memory section.** Upstream QEMU commit 6c2cae16 was ported: a
  memory backend with `share=on` is allocated with `CreateFileMapping` plus `MapViewOfFile`. The
  trace log shows `win32_map_alloc size:2147483648`; the Debian guest boots as before and the
  benchmark results are unchanged.
- **Performance cores are selected and throttling is turned off automatically at start.** The log
  prints `vphone: 16 of 32 logical CPUs (efficiency class 1)`. Affinity no longer has to be set by
  hand. The environment variables `VPHONE_CPUS=all` and `VPHONE_NO_THROTTLE=0` turn these off.

### WSL2 environment

- Ubuntu 26.04 was installed. vphone-linux's `setup.sh` refuses 24.04 and requires 25.04 or
  later.
- `.wslconfig`: 22 GB memory, 24 processors, 8 GB swap.
- After `setup.sh` finished, QEMU, reims-vgpu and vphone-cli 2.17.1 were all built.
- **The APFS kernel module was not built automatically.** The kernel headers directory that WSL
  ships is empty, and `setup.sh` skipped the step that prepares the kernel source.
  `tools/wsl-kernel-tree.sh` has to be run by hand (with `WSL_KERNEL_CC=gcc-13`), and then
  `linux-apfs-rw` compiled.
- WSL2 is used only to make the VM image. The tools for making it (firmware patching, restore,
  usbip, the APFS module) exist only for Linux. Once made, the image is copied to Windows and
  booted by the native QEMU.

### Division of work for the graphics-library port

- Upstream's Windows commits cannot be cherry-picked onto the fork directly; the second commit
  already conflicts, and the two sides differ too much in structure. Windows support is written
  directly on the fork instead.
- This part was handed to the Codex CLI on this machine; the task description is in
  `_work/vp/CODEX-TASK.md`, and I check the results.
- Error counts at the start: `metal2vulkan-runtime` 15, `reims-graphics` 33, `reims-vgpu-window`
  56; `reims-vgpu-core` passes.

### Native boot script

`experiments/H-native-boot/run.sh <VM directory>` is the Windows counterpart of vphone-linux's
`run-vphone.sh`. There is no vsock. The graphics device has to wait until the graphics library is
ported; it is turned on with `GFX=1`.

### The graphics library initialises on native Windows (measured, 13:42)

- After two rounds of Codex, all five milestones of the graphics library compile, producing the
  static library `libreims_vgpu_c.a` (about 950 MB). The patches are in
  `experiments/E-graphics-port/`.
- QEMU changes: two places in `meson.build` opened up for Windows; on Windows `apple-gfx.c` puts
  the memory-section handle into `RvgMemoryRangeFile.fd`. When re-configuring,
  `-Dpkg_config_path=` has to be used; the environment variable `PKG_CONFIG_PATH` has no effect.
- One boot was done with an empty disk: `GFX=1 experiments/H-native-boot/run.sh <directory>`.
  Result:
  - The `vresearch101` machine starts, OpenBootROM finishes the SEP boot, and it stops at
    "firmware not found" (the disk is empty, as expected).
  - The graphics library created the device on the RTX 4080 SUPER, compiled pipelines, and
    obtained 930x2016 window swapchain images.
  - No crash; ended by the timeout after 40 seconds. The window content was not confirmed by eye.
- Not verified yet: the guest actually drawing, zero-copy memory import, input.

## To do

- **Investigate whether CPU load can be moved to the GPU** (raised 2026-12-05, not urgent).
  Preliminary judgement, to be verified:
  - Instruction translation itself (branch-heavy, serial) is not suited to running on a GPU.
  - What can be moved is graphics-related work. In WSL2 rendering runs on the CPU (lavapipe), so
    the first boot is very CPU-heavy; on native Windows rendering already runs on the GPU.
  - Directions to check: after a native boot, which work still stays on the CPU (video decoding,
    image compositing, shader translation), and which of it can be handed to the GPU.

## iOS 27 boots to the lock screen on native Windows (measured, 2026-12-05 16:12)

![Lock screen](images/ios27-lockscreen-native-windows.png)

- Image: iOS 27.0.1 (iPhone17,3, 2x scale) made with `create-vm.sh` in WSL2 and copied to
  Windows. A 64 GB sparse file, 19 GB actually used.
- Boot: `GFX=1 experiments/H-native-boot/run.sh <directory>`, native QEMU plus the RTX 4080
  SUPER. About a minute and a half from power-on to the lock screen.
- The screenshot comes from QEMU's `screendump` (QMP), not from a capture of the window: Windows
  itself was on its lock screen at the time, so the desktop could not be captured.
- Problems along the way and their causes:
  - SpringBoard crashed and the kernel repeatedly printed "Trying to restart GPU". The cause was
    that the graphics library was forced to use "in-process" tasks on Windows, and that kind of
    task does not support features iOS needs.
  - This was caused by a mistake in the task description I gave Codex: I assumed an "isolated
    task" had to fork a child process. In this fork an isolated task is actually a thread in the
    same process, which can be used on Windows as it is. With the forced disabling removed it
    works.
- Not verified yet: touch and keyboard input, unlocking to the home screen, running apps,
  long-run stability, whether zero-copy is in effect.
- One difference to look into: on a native boot the key migration for `disk1s7` reports failure
  (it succeeded on the first boot in WSL); the data volume still mounts successfully.

## Unlock, home screen, opening Settings (measured, 2026-12-05 16:13–16:17)

![Home screen](images/ios27-home-native-windows.png)
![Settings](images/ios27-settings-native-windows.png)

- Touches were sent with QMP's `input-send-event`: the swipe up to unlock worked and reached the
  home screen; tapping the Settings icon opened the Settings app. The scripts are
  `experiments/H-native-boot/swipe.py` and `tap.py`.
- Holding for more than about half a second is recognised as a long press (the "Remove App" menu
  pops up); a tap has to be short.
- Some icons in Settings were still grey placeholders 15 seconds after opening, still loading.
- Launcher `app/vphone.cmd` (which calls `app/vphone.ps1`): it does not depend on MSYS bash, hides
  the console, and starts QEMU with a window directly. Started with it, the lock screen is reached
  in about two and a half minutes.
- Not verified: operating directly with the mouse in the window (Windows was on its lock screen at
  the time, so the desktop was not visible), keyboard, network, sound, long-run stability.
- Every stop was done by killing the process; there was no normal shutdown.

## Further verification by remote operation (measured, 2026-12-05 16:40–16:46)

![Safari showing apple.com](images/ios27-safari-apple-com.png)

Everything here sent input through QMP and took pictures with `screendump`, on the run started
with `app/vphone.cmd`.

- **Networking works.** Tapping Apple in Safari's favourites loaded apple.com within about 20
  seconds. The launch arguments do not configure a network card specifically.
- **The keyboard works.** After the screen turns off, touch does not wake it, but pressing a key
  (space) does. After waking, the screen takes about 4 seconds before it accepts the swipe up; a
  swipe made too early is ignored.
- **Auto-Lock was changed to "Never".** It was 5 minutes, and the lock screen turned the display
  off after ten-odd seconds. Changed in Settings → Display & Brightness → Auto-Lock.
- **While the screen is off, `screendump` returns the last frame.** It looks like the picture has
  frozen, but the screen is actually off (the serial output has
  `request_power_change ... powerstate 0`).
- **`system_powerdown` (the virtual power button) did not wake the screen.** The cause was not
  investigated.
- **Real mouse input in the window is still not verified.** Posting mouse messages to the window
  (`winmouse.ps1`) had no effect, but Windows was on its lock screen at the time, so this result
  shows nothing.

## Rough smoothness measurement (measured, around 16:50 on 2026-12-05)

Method: `experiments/H-native-boot/fps.py`. It drags the page continuously through QMP, takes a
`screendump` after every step, and counts how often two adjacent pictures differ. The sampling
rate is only about 25 per second, so it cannot show differences above 25 frames per second.

| Scene | Sampling rate | Samples in which the picture changed | Estimated frame rate |
|---|---|---|---|
| Dragging apple.com in Safari | 24 per second | 185/240, 190/240 | About 19 frames per second |
| Dragging the Settings list | 27 per second | 204/240 | About 23 frames per second |

- In about 15–23% of the sampling intervals (about 40 ms each) the picture did not update, which
  means the frame rate is below the sampling rate and not a full 60.
- After tapping the Settings icon, the first frame change (the pressed highlight) appears within
  0.02 seconds, and the picture only becomes stable at about 4 seconds. Settings had been opened
  before, so this is a resume from the background, not a cold launch.
- When idle, QEMU uses 0.5–0.9 of a core; `nvidia-smi` shows 0% GPU utilisation and 3.2 GB of
  video memory. The GPU is not the bottleneck; the slowness is in CPU translation.
- These are machine-measured numbers, not a person's subjective impression; how it actually looks
  in the window was not seen.

Correction: the "about 20 frames per second" conclusion here was the ceiling of the measurement
method, not the actual frame rate. See "Item 4: performance" in the next section.

## Control channel, battery, shutdown, compatibility and profiling (measured, 2026-12-05 17:00–18:30)

### Control channel: a user-space vsock bridge

- vphone-linux reaches vphoned, the control daemon inside iOS (vsock port 1339), through the
  kernel's vhost-vsock, which Windows does not have. A user-space device,
  `virtio-vsock-user-pci`, was added to QEMU (`hw/virtio/virtio-vsock-user.c`, written by Codex,
  reviewed and tested by me): it listens on a local TCP port; a connection first sends
  `CONNECT <port>`, QEMU replies `OK`, and after that bytes are forwarded unchanged.
- vphoned speaks plain HTTP. Tested and working: health check, clock sync, unlock, the
  Home/power/wake/volume buttons, screenshot, location, process list, system log, launching an
  app, shutdown.
- Two clients: `app/vphoned.py` (Python) and `app/vphone-ctl.ps1` (pure PowerShell; the launcher
  uses it).

### Item 2: day-to-day usability

- **Normal shutdown works.** `vphone.cmd -Stop` has iOS shut itself down; the last line on the
  serial port is `ApplePSCI - system off`, and QEMU exits by itself, in about 21 seconds.
- **Sleep and wake work.** Through vphoned's `wake`/`power` buttons; the serial output shows
  `powerstate 0` and `1` switching back and forth. QEMU's own `system_powerdown` (the GPIO power
  button) was tested once more and still has no effect; it is no longer used.
- **The button bar works.** After boot the launcher starts a helper process: it waits for iOS to
  be ready, syncs the clock, unlocks, then shows a small always-on-top window (Home, Lock/Wake,
  volume up and down, mute, screenshot, shut down), syncs the clock once a minute, and closes
  automatically when QEMU exits. The existence of the window and its buttons was confirmed with UI
  automation; the calls behind the buttons were each tested from the command line. They were not
  clicked with a real mouse (nobody was at the computer at the time).
- The launcher gained `-Stop`, `-NoBar` and `-Vsock <port>`, and passes the firmware directory
  explicitly (when the QEMU executable is put in a different location it cannot find
  `efi-virtio.rom`).

### Item 3: compatibility

| Item | Result |
|---|---|
| Battery level | Fixed. The status bar shows full and charging; changed at run time to 42% and unplugged, iOS reads 0.40 and not charging |
| Weather app | Works. Shows real weather for Cupertino and the week's forecast |
| Weather widget | Works |
| Calendar widget | Works |
| Icons in Settings | Displayed normally (the earlier grey placeholders had simply not finished loading) |
| Video playback in Safari | There is a picture, presented at 40–56 frames per second during playback; no sound |
| Camera | The app opens and shows the onboarding page; there is no picture source |
| Sound | None. The machine model has no audio device |

- **How the battery was fixed.** Previously iOS read a battery level of -1 (no battery).
  Disassembling the driver in the kernel (`AppleVirtualPlatformPowerSource`) showed that it wants
  an Apple-specific virtio device, PCI ID 106b:1a07, with one queue, into which the device writes
  a 12-byte state (type 1, the charge percentage as a double-precision number, and three flags
  for connected / charging / fully charged), written only when the state changes.
  `hw/vmapple/power-source.c` (about 300 lines) was written to that, attached to the machine at
  `/machine/battery`; `charge`, `connected` and `charging` are changed with QMP's `qom-set`.
- **Why Weather did not work before.** Two causes together: Location Services is off in a new
  image; and after turning it on and setting a location, the Weather app and the widget each ask
  for permission once. With both handled it works. It is not a defect of the emulator.
- Camera and sound are not connected on vphone-linux either. Upstream's approach: the camera
  picture is fed in by the host through vsock port 1338; sound uses a virtio sound card plus an
  audio plug-in on the iOS side.

### Item 4: performance

**The earlier "about 20 frames" conclusion was the ceiling of the measurement method, not the
actual frame rate.** The graphics library has its own statistics (`REIMS_VGPU_STATS=1`, which
prints the number of frames actually presented each second); re-measured with it:

| Scene | Frames presented per second |
|---|---|
| Boot animation | 81–92 |
| Swiping up and down continuously in Settings, after the post-boot background tasks have finished (30 seconds × 3 runs) | Mean 59.9, 59.0, 57.7; median 59–63; minimum 26–37, maximum 77–83 |
| Same, within 1 minute after boot | Mean 34–39 |
| Video playback in Safari | 40–56 |

- So **a 60-frame average while scrolling is already reached**, on condition that the phone itself
  is idle. The problem becomes: the seconds that drop to around 35 frames, and the first few
  minutes after boot.
- The GPU is not the bottleneck: GPU time per window frame is about 0.9–1.9 ms. It rises briefly
  to about 10 ms when an app is opened.
- **Why it is slow after boot:** iOS's own background services. 45 seconds after boot,
  `amsengagementd`, `eligibilityd`, `healthd`, `mobileassetd` and others together use more than 4
  cores, dropping below half a core after about 2–3 minutes.
- **What is busy inside iOS while scrolling:** the Settings app's main thread at about 100% (one
  core), `backboardd` (the compositor) at about 83%, about 3.2 cores in total. The frame rate is
  limited by single-thread speed.
- **What is busy inside QEMU while scrolling** (the call stacks of all threads were taken 40 times
  with a debugger during one scroll):
  - Only 4 virtual CPU threads are doing work; the other 4 are essentially idle.
  - Each of those 4 threads spends 42–62% of its time running and **32–52% of its time waiting for
    QEMU's global lock** (interrupts, exceptions, reads of certain system registers and exits from
    the execution loop all take this lock).
  - Of the running time, about 39% is in translated code and about 15% is in waiting for cross-CPU
    TLB flushes (the iOS kernel broadcasts about 7,000 TLB invalidations per second; 99% complete
    within 1 ms, and about 50 per second time out and degrade to stopping all CPUs).
  - The main-loop thread is running about 28% of the time.
- **Three things that were tried and gave no gain:**
  - Binding QEMU to the 16 performance-core threads: 57 versus 57, no difference (the system was
    already scheduling it on the performance cores).
  - Having the global lock spin before sleeping: the frame rate halved (57 down to 25). This shows
    the lock really is held for long periods; it is not a wake-up latency problem. Reverted.
  - Handling queued TLB flushes in place inside the execution loop, without leaving the loop or
    taking the global lock: 60.3, 58.8 versus 59.9, 59.0, 57.7, no difference. Reverted.
- **One thing fixed along the way:** the exception path for every entry to and exit from guarded
  mode called `getenv` once (a debug switch), and on Windows that takes a process-wide lock.
  Changed to look it up only once. Its effect was not measured separately.
- **A lesson:** the first round of comparisons was measured within 1 minute after boot, and the
  background tasks muddled the results; for a while this led to the wrong conclusion that
  "in-place handling is slower". The benchmark scripts now wait for iOS to be idle before
  measuring (`experiments/H-native-boot/abtest.sh`, `bench.sh`).
- A pitfall when sampling with a debugger: when lldb exits it takes QEMU down with it. Sampling
  has to be completed within a single attach (`sampler.py`), accepting that the VM will exit
  afterwards.

### Not done / not verified

- Real mouse operation in the window: still nobody has clicked while watching the screen.
- Sound, camera picture.
- The share of global-lock contention by kind of operation: there are only call-stack counts
  (return from the execution loop 50, exceptions 23, interrupts 23, system-register reads about
  19, exception returns 7), with no further breakdown.
- Long-run stability.
