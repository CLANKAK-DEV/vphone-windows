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

Allow a few hours to make a phone. See [Make a phone folder](phone-folder.md) for the 2026-12-07 timings and conditions.

## WSL2 for phone creation

Use Windows Subsystem for Linux 2 (WSL2) with Ubuntu 25.04 or later; Ubuntu 24.04 is too old for these instructions. The app's phone-folder button uses the default distro. Keep builds in the Linux home directory, rather than `/mnt/c`, because building on a Windows drive from WSL is many times slower.

On 2026-12-07, the maker made a phone from nothing on one machine (i9-14900F,
NVIDIA, WSL2 kernel 6.18.58.1, newly installed Ubuntu 26.04 that had never been used).
It was stopped and resumed several times while problems were found and fixed; this was not
one uninterrupted run. Installing packages and building tools took about 20 minutes.
The final resumed run took 2 min 24 s for the setup check, 1 h 43 min 52 s for restore and
firmware install, and 4 min 21 s for copying and checking.
One uninterrupted run, the copied folder on a second PC, AMD/Intel GPUs and other CPUs
remain unverified.

WSL2 is used for creation, not normal phone runtime. Continue with [Install](install.md), then [Make a phone folder](phone-folder.md). For a source build, see [Build from source](../build.md).
