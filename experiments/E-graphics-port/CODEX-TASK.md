# Task: make the vphone graphics library build for native Windows

You are working in `D:\github\vphone-windows\_work\vp`. It holds two git worktrees side by side:

- `reims-vgpu/` — YahiaAngelo/reims-vgpu, branch `vphone-kvm-up` (a paravirtual GPU library; QEMU's
  `apple-gfx` device links it as a static library through the C API crate `reims-vgpu-c`).
- `metal2vulkan/` — YahiaAngelo/metal2vulkan, local branch `vphone-windows` (already has one commit
  making `libc` unix-only and adding `windows-sys` on Windows; `src/lib.rs` and `src/texture.rs` of
  `metal2vulkan-runtime` may have uncommitted edits that remove `#[cfg(unix)]` from
  `mod dirty_pages`, `mod host_residency`, `mod rotation` — keep or redo them as you see fit).

`reims-vgpu/Cargo.toml` patches metal2vulkan to `../metal2vulkan`, so both build together.

Both projects only support Linux and macOS hosts on these branches. The goal is a native Windows
host (x86-64, target `x86_64-pc-windows-gnullvm`, toolchain pinned by `rust-toolchain.toml`,
already installed). The guest is an arm64 iOS VM under QEMU TCG with 16 KiB guest pages.

## Definition of done (in order; stop and report at whatever milestone you reach)

Run every cargo command from `reims-vgpu/` with
`CARGO_TARGET_DIR=D:/github/vphone-windows/_work/vp/target`.

1. `cargo check -p metal2vulkan-runtime --target x86_64-pc-windows-gnullvm` passes.
2. `cargo check -p reims-vgpu-vulkan --target x86_64-pc-windows-gnullvm` passes.
3. `cargo check -p reims-graphics --target x86_64-pc-windows-gnullvm` and
   `cargo check -p reims-vgpu-window --target x86_64-pc-windows-gnullvm` pass.
4. `cargo check -p reims-vgpu-c --features vulkan --target x86_64-pc-windows-gnullvm` passes.
5. `cargo build --release -p reims-vgpu-c --features vulkan --target x86_64-pc-windows-gnullvm`
   produces the static library.

Linux and macOS behaviour must not change: put Windows code behind `#[cfg(windows)]` /
`#[cfg(target_os = "windows")]` and existing unix code behind `#[cfg(unix)]` where needed. After
your changes `cargo check -p reims-vgpu-c --features vulkan --target x86_64-unknown-linux-gnu`
must still pass if it passed before (check that first and note the baseline).

## How guest memory must work on Windows (design constraints, measured on this machine)

- QEMU allocates guest RAM as a pagefile-backed section (`CreateFileMapping(INVALID_HANDLE_VALUE,
  SEC_COMMIT)` + `MapViewOfFile`). The library is handed the section `HANDLE`, an offset and a
  length per range (instead of a file descriptor), duplicates the handle, and maps its own views.
- GPU access is by host pointer only: `VK_EXT_external_memory_host`. There is no dma-buf and no
  udmabuf on Windows; gate those paths `#[cfg(unix)]` / Linux-only.
- Measured on NVIDIA (RTX 4080 SUPER, driver 610.60): importing a pointer inside a read-write
  view works (whole range, single 16 KiB pages, 4 KiB pages at non-64K offsets, a second aliasing
  read-write view, untouched pages). Importing a pointer inside a READ-ONLY view fails with
  `ERROR_OUT_OF_DEVICE_MEMORY` and every later import in the process then fails too. So: never
  attempt a host-pointer import of a read-only view on Windows; copy instead.
- `MapViewOfFile` bases are 64 KiB aligned; views are 4 KiB pages; address reservations are
  64 KiB granular (`VirtualAlloc2` / `MapViewOfFile3` placeholders exist on Windows 10 1803+).
- No `fork`. Any per-task process isolation that relies on `fork` must be an in-process mode on
  Windows (QEMU will be run with `apple-gfx-mmio.process-isolation=off`).
- No Unix-domain control socket requirement for the first milestone: a window control channel may
  be compiled out on Windows (`REIMS_VGPU_WINDOW_CONTROL` unsupported) as long as the window
  itself (SDL3 + Vulkan swapchain) builds.

## References you may read (same licence: GPL-2.0-or-later OR LGPL-3.0-or-later)

Upstream later added native Windows support, on a code structure that has since diverged a lot
(it deleted the paravirtual path this fork depends on), so cherry-picks conflict. Use upstream as a
reference for *what* Windows needs, and write the code against this fork's structure:

- `D:\github\vphone-windows\_work\reims-vgpu` (bare-ish clone; do not check out or modify it):
  `git -C D:/github/vphone-windows/_work/reims-vgpu show origin/master:crates/reims-vgpu-vulkan/src/os/windows/vm.rs`
  and its siblings `lease.rs`, `clock.rs`, `threads.rs`, `thread_times.rs`, `hints.rs`,
  `app_data.rs`; `crates/reims-vgpu-window/src/native/windows.rs`;
  `crates/reims-vgpu-c/src/memory/windows.rs`.
- `D:\github\vphone-windows\_work\metal2vulkan` (same rule): upstream commits c40358858,
  4c6a29c40, b8bb06bca, 673d542c3, 3369c52a3, 402135752, de2921df9 are its Windows work on the
  runtime (`git -C D:/github/vphone-windows/_work/metal2vulkan show <sha>`).

These clones are partial (blob:none): `git show <rev>:<path>` and `git show <sha>` work (they fetch
on demand); avoid `git grep` over history.

## Rules

- Real implementations for anything on the path "QEMU hands over guest RAM section -> library maps
  it -> Vulkan imports pages by host pointer -> a frame is presented in an SDL3 window". For
  everything else that is unix-only and not on that path (video decode via VA-API/NVDEC, dma-buf
  export, perf counters, QoS classes, the control socket), compile it out on Windows or return a
  clean "unsupported" error. Do not use `todo!()`/`unimplemented!()` on the main path.
- Do not weaken or delete tests to make things compile; gate unix-only tests with `#[cfg(unix)]`.
- Do not touch files outside `D:\github\vphone-windows\_work\vp`.
- Do not run `git push`, do not change git remotes, do not fetch from the network beyond what
  cargo needs.
- Commit as you go, in both worktrees, on a branch named `vphone-windows` (create it in
  `reims-vgpu/`; it exists in `metal2vulkan/`), small commits with clear messages, author
  `vphone-windows <noreply@example.invalid>`. Each commit should leave at least the previously
  reached milestone passing.
- Keep `D:\github\vphone-windows\_work\vp\PORTING-NOTES.md` up to date: milestone reached, every
  place you compiled something out or returned "unsupported" (file, function, why), every design
  decision that the C API's caller (QEMU's `hw/display/apple-gfx.c`) must match — in particular
  the exact new C API for passing a Windows section handle per memory range (struct and function
  names, field meanings), and anything you were unsure about.

## Final message

State the milestone reached, the exact cargo commands you ran with their pass/fail result, the
number of commits in each worktree, and the open problems. Be precise about what was NOT verified
(nothing here can be run against a real guest yet).
