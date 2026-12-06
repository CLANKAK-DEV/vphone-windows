# Experiment F: building qemu-vphone on native Windows

The Windows changes now live as commits on branch `vphone-windows` in
[atomsprout/qemu-vphone](https://github.com/atomsprout/qemu-vphone), pinned at
`external/qemu-vphone`. They cover MSYS2 CLANG64 builds, shared guest RAM, the
control bridge (`virtio-vsock-user-pci`), sound output, the battery and thread names.
The original port started at YahiaAngelo/qemu-vphone `vphone-kvm`, commit `be35519`.
Changes keep each file's own licence; they are outside this repository's MIT licence.

The patch and three experiment build scripts have been removed. Use the unified
[build/build.sh](../../build/build.sh); prerequisites and packaging instructions
are in [build/README.md](../../build/README.md). Default QEMU uses
`-O3 -DNDEBUG -DG_DISABLE_ASSERT`; `--debug` retains assertions.

Method and results are in the [experiment log](../../docs/experiment-log.md).
With the thread names in the fork, `tools/thread-cpu.ps1` reports CPU time by
thread name; see the [benchmarks](../../docs/benchmarks.md).
