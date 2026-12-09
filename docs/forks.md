---
title: Forks and upstreams
---

The Windows build uses three top-level submodules under `external/`, pinned to exact commits. The Windows work lives on each fork's `vphone-windows` branch. No patches need to be applied.

vphone-linux, which makes the phone in WSL, is not a submodule. Since 2026-12-09 it is a folder of this repository, `vphone-linux/`, copied from the `vphone-windows` branch of [atomsprout/vphone-linux](https://github.com/atomsprout/vphone-linux) at commit `10764d2`. Its own copies of QEMU, reims-vgpu and metal2vulkan were removed: `setup/setup.sh` links `vphone-linux/qemu`, `reims-vgpu` and `metal2vulkan` to the submodules under `external/`, so Windows and WSL build the same commits. Changes from upstream vphone-linux are copied in by hand. The old fork stays online for released versions that still clone it.

| Part | Where | Licence |
|---|---|---|
| Launcher, window shell, scripts, documentation | This repository | MIT (see [LICENSE](https://github.com/atomsprout/vphone-windows/blob/main/LICENSE)) |
| vphone-linux | The `vphone-linux` folder of this repository, copied from [atomsprout/vphone-linux](https://github.com/atomsprout/vphone-linux); upstream [YahiaAngelo/vphone-linux](https://github.com/YahiaAngelo/vphone-linux) | MIT for its own scripts; dependencies keep their own licences |
| QEMU fork | [atomsprout/qemu-vphone](https://github.com/atomsprout/qemu-vphone), upstream [YahiaAngelo/qemu-vphone](https://github.com/YahiaAngelo/qemu-vphone), based on [ChefKissInc/QEMUAppleSilicon](https://github.com/ChefKissInc/QEMUAppleSilicon); pinned at `external/qemu-vphone` | GPL-3.0 as a whole; the parts ChefKiss wrote are AGPL-3.0; original QEMU code keeps its own licences, mostly GPL-2.0-or-later |
| reims-vgpu fork | [atomsprout/reims-vgpu](https://github.com/atomsprout/reims-vgpu), upstream [YahiaAngelo/reims-vgpu](https://github.com/YahiaAngelo/reims-vgpu), based on [steelbrain/reims-vgpu](https://github.com/steelbrain/reims-vgpu); pinned at `external/reims-vgpu` | GPL-2.0-or-later or LGPL-3.0-or-later, at your choice |
| metal2vulkan fork | [atomsprout/metal2vulkan](https://github.com/atomsprout/metal2vulkan), upstream [YahiaAngelo/metal2vulkan](https://github.com/YahiaAngelo/metal2vulkan), based on [steelbrain/metal2vulkan](https://github.com/steelbrain/metal2vulkan); pinned at `external/metal2vulkan` | GPL-2.0-or-later or LGPL-3.0-or-later, at your choice |
| vphone-cli | [atomsprout/vphone-cli](https://github.com/atomsprout/vphone-cli), upstream [Lakr233/vphone-cli](https://github.com/Lakr233/vphone-cli); fetched at a pinned version by vphone-linux | [MIT](https://github.com/atomsprout/vphone-cli/blob/main/LICENSE) for its own code; bundled dependencies retain their licences |
| linux-apfs-rw | [atomsprout/linux-apfs-rw](https://github.com/atomsprout/linux-apfs-rw), upstream [linux-apfs/linux-apfs-rw](https://github.com/linux-apfs/linux-apfs-rw); fetched at a pinned commit by vphone-linux | [GPL-2.0](https://github.com/atomsprout/linux-apfs-rw/blob/master/LICENSE) |
| usbmuxd | [atomsprout/usbmuxd](https://github.com/atomsprout/usbmuxd), upstream [libimobiledevice/usbmuxd](https://github.com/libimobiledevice/usbmuxd); fetched at a pinned commit by vphone-linux | [GPL-2.0-only or GPL-3.0-only](https://github.com/atomsprout/usbmuxd/blob/master/README.md#license), at your choice; utility files are LGPL-2.1-or-later |



The smaller vphone-cli, linux-apfs-rw and usbmuxd forks are dependencies of the WSL phone-creation tools, rather than additional Windows runtime submodules.

Initialize the Windows sources with `git submodule update --init --depth 1`. A recursive clone also fetches the Linux copies and nested dependencies and is much larger. Changing a branch name in `.gitmodules` does not move a pinned commit. See [Build from source](build.md#changing-a-fork) for the update procedure and [Licensing](LICENSING.md) for distribution obligations.

This project is based on vphone-cli and vphone-linux and is not affiliated with them.

## Thanks

Thanks to weishu ([@weishu1024](https://x.com/weishu1024)) for the many discussions we had early on, and for the insights and ideas that came from our discussions.

Thanks to [CLANKAK-DEV](https://github.com/CLANKAK-DEV) for [pull request 4](https://github.com/atomsprout/vphone-windows/pull/4), and to [reiasu2](https://github.com/reiasu2) for the detailed report in [issue 3](https://github.com/atomsprout/vphone-windows/issues/3) behind it. Together they led to the 0.5.1 fix for processors with fewer than eight usable threads. reiasu2 also found, measured and first wrote the placement of threads on processors with few performance cores ([pull request 7](https://github.com/atomsprout/vphone-windows/pull/7)), which 0.5.5 does inside QEMU.
