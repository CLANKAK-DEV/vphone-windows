---
title: "One repository to build it all"
date: 2026-12-06T15:00:00Z
authors: [vphone-windows]
tags: [development, releases]
---

Version 0.3.1 builds the Windows stack from pinned forks under `external/` with one script. The release build and installer were verified on Windows 11 on 2026-12-06; a fresh prerequisite installation and the full phone-folder button flow remain unverified.

<!-- truncate -->

## Pinned sources and one build script

The four top-level submodules are atomsprout's vphone-linux, qemu-vphone, reims-vgpu and metal2vulkan forks. Each has a `vphone-windows` branch; the parent repository pins exact commits. No patches need to be applied.

Initialize them with `git submodule update --init --depth 1`, then run `bash build/build.sh` in **MSYS2 CLANG64**. The script builds metal2vulkan into reims-vgpu, builds lzfse, and links the graphics library into QEMU. The PowerShell launcher and window need no build.

The default executable is `_work/out/qemu-release/qemu-system-aarch64.exe`. `--debug` enables assertions; `--out` selects an output directory. Output must be outside `external/` and the path must contain no spaces. QEMU builds from a local checkout of the pinned commit, so uncommitted QEMU changes are not copied.

Packaging uses `installer/build.ps1` in Windows PowerShell. Source archives come from the QEMU and graphics submodule commits, rather than working-tree changes. The [build guide](/docs/build) is now the single source for prerequisites, commands and troubleshooting; [forks and upstreams](/docs/forks) records where the code comes from.

## The WSL build-folder failure

Upstream `setup.sh` checked only whether `/lib/modules/<release>/build` existed. Newer WSL can mount that directory with just `include/`, without a Makefile. linux-apfs-rw then failed with “No targets specified and no makefile found”. Nothing had been deleted or was missing from the machine.

The project's vphone-linux fork checks for the Makefile and builds against Microsoft's kernel source when it is absent. New phone folders use this fork, including its pinned smaller dependencies. Existing upstream checkouts are accepted as they are and are not updated automatically.

## What verification covers

A clean release build produced the 395 MB executable. Packaging produced an 82 MB `vphone-windows-0.3.1-setup.exe` and three source archives. That installer was installed and the phone booted on the development Windows 11 machine.

This does not verify a fresh installation of all prerequisites, a Windows 10 build or the debug build. Source plus build occupied about 7 GB, excluding tools, packaging and the phone image. The first full build was not timed exactly; QEMU's 1,986 compile steps took roughly ten minutes on the development i9-14900F machine.

Building the emulator does not make an iOS image. That still needs [a phone folder made in WSL2](/docs/guide/phone-folder). Only steps 1–4 of the button flow were exercised; its multi-hour build and copy remain unverified. These limits also appear in the [release record](https://github.com/atomsprout/vphone-windows/blob/main/CHANGELOG.md).
