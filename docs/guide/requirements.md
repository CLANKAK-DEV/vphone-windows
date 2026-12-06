---
title: Requirements
---

## Windows and hardware

| Part | Requirement and evidence |
|---|---|
| Windows | Windows 10/11 x64. Windows 11 was tested; Windows 10 remains unverified. |
| CPU | x86-64. Testing used an Intel Core i9-14900F hybrid CPU, with QEMU pinned to its 16 performance-core threads. CPUs without efficiency cores remain untested. |
| RAM | 16 GB or more. The test machine has 32 GB; the launcher defaults to 8 GB of guest RAM. |
| GPU | Vulkan support with `VK_EXT_external_memory_host`. Only NVIDIA has been tested, on an RTX 4080 SUPER. AMD and Intel GPUs remain unverified. |
| Phone | The tested combination is iPhone17,3, iOS 27.0.1, at 2x display scale. Other combinations are not established here. |

`VK_EXT_external_memory_host` lets the graphics stack import host memory into Vulkan. The user guides do not establish a standalone extension-check procedure. Try starting the phone; if the window stays black for more than a few minutes, follow [Troubleshooting](troubleshooting.md) and inspect the logs.

These are project requirements and one-machine results, not evidence that every matching PC works. The installer was also tested on only that machine. There has been no long-run stability testing.

## Space, downloads and time

| Stage | Allowance or measured size |
|---|---|
| Make the phone in WSL2 | At least 100 GiB free in the Linux filesystem |
| Copy it to Windows | At least 70 GiB free at the Windows destination |
| Phone storage | `Disk.img` can be up to 64 GB; keep the rest of the phone folder with it |
| Firmware downloads | About 13.5 GB: 12.3 GB iPhone firmware and 1.2 GB cloudOS, plus tools and sources |
| Tools-only setup checkout | Grew to 21 GB in the verified run, including 9 GB of kernel source |
| Optional Windows source build | About 7 GB for sources plus build, excluding tools, packaging output and the phone image |

The repository does not give a separate installed-emulator disk-space requirement. The WSL and Windows allowances above are for different stages; you need room for both when making and copying a phone.

Allow a few hours to make a phone, mostly waiting for downloads. The fork's `setup.sh` alone took 21 minutes on 2026-12-06 in WSL2 with Ubuntu 26.04 and kernel 6.18.58.1, with system packages and Swift already installed. That is not a timing for a clean Ubuntu setup or the complete phone build.

## WSL2 for phone creation

Use Windows Subsystem for Linux 2 (WSL2) with Ubuntu 25.04 or later; Ubuntu 24.04 is too old for these instructions. The app's phone-folder button uses the default distro. Keep builds in the Linux home directory, rather than `/mnt/c`, because building on a Windows drive from WSL is many times slower.

The fork's tools-only setup completed end to end, including building and loading the APFS filesystem module and obtaining both boot ROMs. A first run on clean Ubuntu remains unverified. The test phone was made with the original vphone-linux; `create-vm.sh` is unchanged in the fork but has not been rerun from it. The phone-folder button was exercised only through steps 1–4, without its multi-hour build and copy.

WSL2 is used for creation, not normal phone runtime. Continue with [Install](install.md), then [Make a phone folder](phone-folder.md). For a source build, see [Build from source](../build.md).
