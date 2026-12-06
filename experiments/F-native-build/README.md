# Experiment F: building qemu-vphone on native Windows

`qemu-vphone-windows-build.patch` is every change this project makes to `YahiaAngelo/qemu-vphone`, branch `vphone-kvm` (commit `be35519`): building under MSYS2 CLANG64, the shared-memory guest RAM the graphics device needs, the control bridge to the daemon inside iOS (`virtio-vsock-user-pci`), sound output, the emulated battery, and thread names on Windows.

The patch modifies files in the QEMU fork and keeps each of those files' own licence (GPL-2.0-or-later or AGPL-3.0-or-later); it is outside the scope of this repository's MIT licence. The exact source of each release is also attached to that release.

Build order: `build-lib.sh` (the graphics library), `build-pvg.sh` (QEMU with the graphics device), and for the packaged build `build-opt.sh`.

Method and results are in the [experiment log](../../docs/experiment-log.md).

`build-opt.sh` builds the packaged QEMU in a separate `build-opt` directory with
`-O3 -DNDEBUG -DG_DISABLE_ASSERT`. Assertions are off; use the normal build when chasing a bug.

With the thread names from the patch, `tools/thread-cpu.ps1` reports CPU time by thread name; see the [benchmarks](../../docs/benchmarks.md).
