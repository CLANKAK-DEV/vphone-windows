# Licensing notes

vphone-windows is made of several parts under different licences. This page is an overview, not legal advice; each project's own licence files take precedence.

| Part | Where | Licence |
|---|---|---|
| Launcher, window shell, scripts, documentation | This repository | MIT (see [LICENSE](../LICENSE)) |
| QEMU fork | Based on [qemu-vphone](https://github.com/YahiaAngelo/qemu-vphone), which is a fork of [ChefKissInc/QEMUAppleSilicon](https://github.com/ChefKissInc/QEMUAppleSilicon) | GPL-3.0 as a whole; the parts ChefKiss wrote are AGPL-3.0; original QEMU code keeps its own licences, mostly GPL-2.0-or-later |
| reims-vgpu fork | Based on [steelbrain/reims-vgpu](https://github.com/steelbrain/reims-vgpu) | GPL-2.0-or-later or LGPL-3.0-or-later, at your choice |
| metal2vulkan fork | Based on [steelbrain/metal2vulkan](https://github.com/steelbrain/metal2vulkan) | GPL-2.0-or-later or LGPL-3.0-or-later, at your choice |

## Conventions

- **Changes to a fork keep the fork's licence.** These changes live in the respective fork repositories. The patch files under `experiments/` are experiment records; they likewise keep the licence of the files they modify and are outside the scope of MIT.
- **The shell and QEMU are two separate processes.** They communicate through the command line and sockets. The shell does not link QEMU's code, so the shell can stay MIT.
- **The QEMU executable is a combination of all three.** QEMU statically links reims-vgpu (which includes metal2vulkan). Whoever distributes this executable takes on the source-provision obligations of GPL-3.0 and AGPL-3.0.
- **No Apple code, firmware or binaries are included.**
