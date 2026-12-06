# Native Windows port

These are historical port notes. Current code is committed on the `vphone-windows`
branches of atomsprout/reims-vgpu and atomsprout/metal2vulkan, pinned under
`external/`. Use [build/README.md](../../build/README.md) for current builds;
paths and commands below record the original experiments.

## Status (2026-12-05)

Milestone **1** reached: `metal2vulkan-runtime` checks for
`x86_64-pc-windows-gnullvm`. It emits 46 warnings; warnings-denied builds,
Clippy and the full test suite have not passed or been claimed.
Milestone 2 fails in Rust compilation. Milestones 3, 4 and 5 were not attempted.
No release static library was produced.

All Cargo commands below were run from `vp/reims-vgpu` with
`CARGO_TARGET_DIR=D:/github/vphone-windows/_work/vp/target`, using the pinned
toolchain. The complete logs are beside this file.

| Command | Observed result |
| --- | --- |
| `cargo check -p reims-vgpu-c --features vulkan --target x86_64-unknown-linux-gnu` | Initial baseline blocked before compilation by dependency downloads: `static.crates.io:443` unreachable, including `tikv-jemalloc-sys/0.7.1+5.3.1-0-g81034ce1f1373e37dc865038e1bc8eeecf559ce8`. See `baseline-linux.log`. No passing Linux baseline was established. |
| `cargo check -p metal2vulkan-runtime --target x86_64-pc-windows-gnullvm` | Repeated while editing: initially failed (24 errors), intermediate attempts failed, final two attempts passed, including the final allocation permission guard. See `milestone1.log`. |
| `cargo check -p reims-vgpu-vulkan --target x86_64-pc-windows-gnullvm` | First failed the shader source fingerprint; after the CRLF fix, failed with five Rust errors: Unix fd import and missing Windows `host_os`. See `milestone2.log`. |
| `cargo fmt --all` | Passed. Unrelated reims formatting changes were removed afterward. |
| `cargo fmt --manifest-path ../metal2vulkan/Cargo.toml --all` | Passed. |
| `cargo test --manifest-path ../target/windows-memory-check/Cargo.toml --target x86_64-pc-windows-gnullvm --offline` | First failed because the default linker was absent from PATH. Repeated with `D:/msys64/clang64/bin` prepended to PATH: passed, three tests. See `windows-memory-check.log`. |
| `cargo check -p metal2vulkan-runtime --target x86_64-unknown-linux-gnu --offline` | Blocked by uncached `cc v1.5.1`; did not compile the runtime. See `runtime-linux.log`. |

The standalone smoke harness is under `target/windows-memory-check`. It contains
the actual Windows `host_page`, `windows_permitted`, `mapped_readable`,
`mapped_writable`, and `read_pages` function bodies extracted from the modified
runtime, with visibility adjusted to make them callable. The three native tests
exercise VirtualAlloc/VirtualProtect permissions, guarded/reserved/invalid pages,
ReadProcessMemory success/failure, and pagefile-backed read-write/read-only aliases
of one section (including a 4 KiB subrange at a non-64-KiB offset). This is a helper
smoke test, not the runtime's own unit suite, and invokes no Vulkan driver.

## Changes and Windows exclusions

Paths below are relative to the named worktree. Linux/macOS executable paths were
retained; changes to their compilation or behavior have not been verified by a
successful Linux/macOS build here.

In `metal2vulkan/crates/metal2vulkan-runtime/src`:

- `lib.rs`: keep `dirty_pages` portable (retained the supplied edit). Gate
  `dma_buf` to Unix: Unix descriptors and DRM/dma-buf import/export have no Windows
  implementation. Restore Unix-only full `host_residency`; Windows no-copy
  buffers retain imports for their lifetime rather than release/reimport idle
  buffers. `host_residency_windows.rs` supplies the three timing constants that
  the portable guest-RAM chunk scheduler also uses. Guest-RAM chunk imports remain
  implemented by the existing pointer path; they are not compiled out.
- `host_ram.rs`: use the existing platform `Source` alias (uninhabited off Unix),
  expose `HostRam::with_dma_buf` only on Unix, and compile the dma-buf branch of
  `Device::import_chunk` only on Unix. Windows imports chunks by host pointer.
- `texture/heap.rs::Device::rebound_heap_images` and
  `texture/in_place_image.rs::Device::rebound_in_place_images`: compile dma-buf
  foreign queue-family acquisition branches only on Unix. Windows cannot create
  that backing; pointer/copy-backed texture reconstruction remains available.
- `texture.rs`: keep `mod rotation` portable (retained the supplied edit).
- `rebind.rs::ImportHold::wait`: eliminate the impossible non-Unix empty-enum
  reference match by matching the uninhabited value. No dummy variant or runtime
  failure was introduced.
- `buffer.rs::HostImport::after_free`: gate the Unix-only placement binding along
  with its existing dma-buf deferred-free branch. Windows still drops the supplied
  release value by the existing non-dma-buf path.
- `host_memory.rs::host_page`: query `GetSystemInfo.dwPageSize`; use the 4 KiB host
  page size, not the 64 KiB address reservation granularity or 16 KiB guest page.
- `host_memory.rs::{windows_permitted,mapped_readable,mapped_writable}`: walk every
  `VirtualQuery` region, rejecting uncommitted memory, guards, permission failures,
  holes, and non-progressing queries. Readable read-only pages can be copied.
- `host_memory.rs::refuse_unwritable`: Windows rejects the complete import window
  before pointer import when any part lacks write permission; overflow is refused.
  The existing no-copy constructor then takes the copy path, dropping GPU writes
  back to unwritable pages.
- `memory.rs::import_pointer`: repeat the full-range Windows permission check at
  the final common allocation point, including chunk imports and paths where a
  caller asserted writability. Refuse with `ImportFailure::NoMemoryType` before
  `vkAllocateMemory`, avoiding a read-only import that could poison NVIDIA's
  later allocations. The caller must keep pages writable throughout an import's
  lifetime; querying cannot protect against a concurrent permission change.
- `copied.rs::read_pages`: use `ReadProcessMemory(GetCurrentProcess(), ...)`,
  requiring a complete successful copy; inaccessible/partial reads return false.

In `reims-vgpu/crates/reims-vgpu-vulkan/build.rs::digest`, Windows canonicalizes
CRLF source lines to LF before checking the committed metallib fingerprint. The
shader check is retained. For `shaders.metallib`, the checked-out CRLF hash was
`3fc6a16b4a3e37f31c010a35b347ac3e56c87d605b5564eaa06cceadc332b077`; LF and Git HEAD
both reproduced the committed
`fde4244c2f4356f1c4d045f0c2865df8ce51fd611833d6f8f2895a419f7629a5`.
After the fix all shader fingerprint checks completed and Rust compilation began.
No shader sources, binaries, recorded hashes or tests were weakened or replaced.

No new video, process isolation, control socket or performance-counter stubs were
added. Their existing Windows gaps remain for later milestones.

## C API and QEMU contract

**No Windows section-handle C API has been added yet.** There are no new structs,
fields, or functions for QEMU to call. The existing Unix-fd interface must not be
used to pass a Windows HANDLE, truncated or otherwise. Milestone 1 alone does not
make this fork usable by native Windows QEMU.

The remaining implementation must define and document a per-range API carrying a
Windows section HANDLE, section byte offset, length, and guest address, duplicate
the HANDLE, and own/map the duplicate for the necessary lifetime. Exact struct and
function names are deliberately not specified before they exist. Caller/library
ownership, offset validation, mapping alignment/overflow, and teardown ordering
still need implementation and validation.

The caller requirements already imposed by this task remain:

- Pagefile-backed `SEC_COMMIT`, `PAGE_READWRITE` guest RAM section, shared
  read-write views, host-pointer GPU imports via `VK_EXT_external_memory_host`.
  Never submit a read-only view to a host-pointer import; copy it instead.
- Preserve the distinction between 16 KiB guest pages, 4 KiB host pages, and
  64 KiB view-base/reservation alignment. Arbitrary per-page remapping and
  alias assembly at 16 KiB offsets still need a real Windows implementation;
  the runtime permission helpers do not implement those mappings.
- Use `apple-gfx-mmio.process-isolation=off`. In-process Windows task support
  is not implemented by this change.
- The SDL3/Vulkan window and its swapchain still need to build; Windows may omit
  `REIMS_VGPU_WINDOW_CONTROL` support in a subsequent change.
- Keep every pointer's mapped pages and section ownership alive until all Vulkan
  imports, buffers, textures and queued work using them are released. Keep import
  pages writable for that entire lifetime.

## Remaining problems and limits

- Milestone 2: `reims-vgpu-vulkan/src/os.rs` has only Linux/macOS `host_os`
  implementations; its surface/wsi users cannot resolve a Windows one. There is
  also a Unix fd import in `src/os.rs`. A Windows VM/mapping implementation,
  leases, clocks, threads, thread times, hints, app data, surfaces and WSI need
  porting against this fork's paravirtual structures.
- Milestones 3-5: graphics, SDL3 window, core/task isolation, C API and release
  archive remain unverified. No Windows section duplication/mapping path exists
  end to end. No release archive or QEMU integration was built.
- Runtime diagnostics retain 46 Windows warnings, including Unix-only dead code
  and uninhabited-source branches; warning cleanup and warnings-denied CI remain.
  Existing non-Unix clock/probe/optimization fallbacks were not comprehensively
  audited or converted in this milestone.
- Linux baseline and post-change Linux runtime check were both dependency-blocked;
  no Linux or macOS regression-free claim is possible.
- No Vulkan pointer import, GPU command, SDL presentation, guest frame, QEMU boot,
  or real guest execution was tested. Native smoke tests only cover OS helpers.

## Git restrictions

This session added **0 commits in reims-vgpu and 0 commits in metal2vulkan**.
The actual starting reims branch was `forkb`, not the branch named in the task;
metal2vulkan was already `vphone-windows`.

`git -C reims-vgpu switch -c vphone-windows` failed with permission denied creating
`D:/github/vphone-windows/_work/reims-vgpu/.git/refs/heads/vphone-windows.lock`.
The worktrees' `.git` files point to metadata outside `vp` (the metal2vulkan
metadata is likewise outside `vp`), which is read-only in this session. The task
also prohibits writes outside `vp`. Thus branch creation, staging and commits
cannot be completed here. Changes are left in the working files for review;
no remotes were changed and no push was attempted.

Preserved existing dirty `reims-vgpu/Cargo.lock` and the supplied runtime edits.
No upstream reference clone was modified or queried over the network.

## Continuation: Windows release build (2026-12-05)

This section supersedes the earlier status, C API proposal and remaining-build-gap lists.
Milestones 1?5 pass; the release archive is
`target/x86_64-pc-windows-gnullvm/release/libreims_vgpu_c.a`.
Header: `reims-vgpu/crates/reims-vgpu-c/include/reims_vgpu.h`.
Final command logs are `milestone1.log`, `milestone2.log`, `milestone3-graphics.log`,
`milestone3-window.log`, `milestone4.log`, `milestone5.log`; link flags are in
`native-static-libs.log` (`cargo rustc --release -p reims-vgpu-c --features vulkan
--target x86_64-pc-windows-gnullvm -- --print native-static-libs`). No commits made.

- Vulkan `os/windows`: section-backed allocations, placeholder splitting/remapping,
  protection, teardown and guest-RAM registrations; clocks and detached threads;
  surface stand-ins reuse the fork's semantics. Windows WSI enables `VK_KHR_win32_surface`.
- Window uses the fork's SDL3 UI/render threads and Vulkan surface creation on Windows.
  `native/linux.rs` excludes the Unix control transport there; `REIMS_VGPU_WINDOW_CONTROL`
  is unsupported. Graphics uses Windows event wakeups and VirtualAlloc memory;
  Unix fd doorbells return false on Windows (use the MMIO doorbell).
- Windows tasks run in-process (`DeviceConfig::into_core` disables isolation flags).
  KVM dirty-source selection is disabled in C; OS KVM ioctl methods return false.
  VA-API/NVDEC are excluded by existing Linux gates; Windows advertises no such video backend.
- QEMU keeps the existing `RvgMemoryRangeFile` ABI: **16 bytes**; `fd` is
  `(int32_t)(intptr_t)section_handle`, sign-extended back to HANDLE; **-1 means none**;
  `flags = 0`; `offset` is the byte offset in the section (host-page aligned).
  Supply one entry per `RvgMemoryMap` range through the existing `memory_files` field.
  Creation validates a read-write section view and duplicates each handle with DuplicateHandle.
  QEMU may close its original handle after creation, but must keep its host mapping alive
  and writable until all devices/work using it are released. Use pagefile-backed SEC_COMMIT,
  PAGE_READWRITE sections, 16 KiB guest pages, 4 KiB host pages and process-isolation=off.
  Read-only views are copied; they are never submitted for a host-pointer Vulkan import.
- Build from `reims-vgpu` with `CARGO_TARGET_DIR=D:/github/vphone-windows/_work/vp/target`,
  PATH prefixed by `D:/msys64/clang64/bin`, `CMAKE_GENERATOR=Ninja`,
  `CC=D:/msys64/clang64/bin/clang.exe`, `CXX=D:/msys64/clang64/bin/clang++.exe`.
  Cargo's Schannel TLS failed here; `target/windows-cargo.py` populated a workspace-local
  CARGO_HOME at `target/cargo-home` using HTTPS downloads checked against Cargo.lock SHA-256,
  then ran Cargo offline. It is build scratch, not a source dependency.

Compilation/linking only: warnings remain. No guest, GPU presentation, QEMU integration,
Linux/macOS baseline, full test suite or Clippy run in this continuation.
