# E: graphics library port to Windows

Patches against the vphone-linux forks, so the work is not lost (the checkouts live in the
ignored `_work/` folder):

- `reims-vgpu-windows.patch` — against YahiaAngelo/reims-vgpu `vphone-kvm-up` at 3b74486dd.
- `metal2vulkan-windows.patch` — against YahiaAngelo/metal2vulkan `vphone-kvm-up2` at 6adfad109.

State: builds and links for `x86_64-pc-windows-gnullvm` (release static library). Not yet run
against a GPU or a guest. Most of the code was written by Codex CLI from `CODEX-TASK.md` and
`CODEX-TASK-2.md`; `PORTING-NOTES.md` is its report. The patches keep the licences of the files
they modify (see `docs/LICENSING.md`).
