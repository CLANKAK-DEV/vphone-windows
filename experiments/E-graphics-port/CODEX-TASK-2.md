# Task (continuation): finish the Windows build of the graphics library

Read `CODEX-TASK.md` (original brief, still authoritative for design constraints and references)
and `PORTING-NOTES.md` (what the previous run did). Milestone 1 is done and committed on branch
`vphone-windows` in both worktrees. Continue with milestones 2, 3, 4 and 5 **in this run** — do not
stop after a single milestone. Stop only when milestone 5 produces the release static library, or
when you hit something that truly cannot be done; then report exactly where.

Changes from the previous run's conditions:

- Network access is enabled now, so cargo can download crates.
- Do NOT run git commit / branch / stash (the git metadata is outside your writable area). Leave
  changes in the working tree; the reviewer commits them. `git diff` / `git status` are fine.
- Prepend `D:/msys64/clang64/bin` to PATH for linking (`x86_64-pc-windows-gnullvm`).
- Do not spend time on a Linux baseline, extra smoke-test harnesses, or exhaustive notes. Priority
  is working code reaching milestone 5. Keep PORTING-NOTES.md short: append what changed and what
  the caller (QEMU, C) must do.

Decisions already made (do not re-debate):

- C API on Windows: keep `RvgMemoryRangeFile` at 16 bytes. On Windows its `fd` field carries the
  section `HANDLE` truncated to 32 bits (Windows kernel handles are 32-bit significant and
  sign-extend), `-1` meaning none; `offset` is the byte offset in the section. The library
  duplicates the handle with `DuplicateHandle` and maps views with `MapViewOfFile(3)`. Document
  this in the header comment under `#ifdef _WIN32` wording.
- No process isolation on Windows: tasks run in-process. Compile the helper-process/fork/socket
  paths out on Windows.
- Window: whatever windowing the fork's `reims-vgpu-window` already uses (SDL3 / winit / raw
  surface) should be made to work on Windows with a Win32 Vulkan surface; the unix-socket
  window-control channel may be compiled out on Windows.
- Never import a read-only view by host pointer on Windows (already handled in the runtime).

Final answer: a table of the five milestone commands with pass/fail, the path of the built static
library and header, and the list of link libraries QEMU needs (the `native-static-libs` output).
