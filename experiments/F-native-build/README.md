# Experiment F: building qemu-vphone on native Windows

`qemu-vphone-windows-build.patch` is a set of changes to `YahiaAngelo/qemu-vphone`, branch `vphone-kvm` (commit `be35519`), that makes it compile under MSYS2 CLANG64 (without the graphics device).

The patch modifies files in the QEMU fork and keeps each of those files' own licence (GPL-2.0-or-later or AGPL-3.0-or-later); it is outside the scope of this repository's MIT licence. It is only an experiment record; the proper changes will later live in the QEMU fork's repository.

Method and results are in the [experiment log](../../docs/experiment-log.md).

`build-opt.sh` builds the packaged QEMU in a separate `build-opt` directory with
`-O3 -DNDEBUG -DG_DISABLE_ASSERT`. Assertions are off; use the normal build when chasing a bug.

`qemu-thread-names-windows.patch` names QEMU threads on Windows so profiles are readable.
`tools/thread-cpu.ps1` reports CPU time by thread name; see the [benchmarks](../../docs/benchmarks.md).
