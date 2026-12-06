# E: graphics library port to Windows

The Windows changes now live as real commits on branch `vphone-windows` in
[atomsprout/reims-vgpu](https://github.com/atomsprout/reims-vgpu) and
[atomsprout/metal2vulkan](https://github.com/atomsprout/metal2vulkan), pinned as
`external/reims-vgpu` and `external/metal2vulkan`. The former patch files have been
removed. Changes retain the licences of their respective projects.

The original port started from YahiaAngelo/reims-vgpu `vphone-kvm-up` at
`3b74486dd` and YahiaAngelo/metal2vulkan `vphone-kvm-up2` at `6adfad109`.
The release static library targets `x86_64-pc-windows-gnullvm`.
[PORTING-NOTES.md](PORTING-NOTES.md) records the work and its historical paths.
For current builds use [build/build.sh](../../build/build.sh) and follow
[build/README.md](../../build/README.md).
