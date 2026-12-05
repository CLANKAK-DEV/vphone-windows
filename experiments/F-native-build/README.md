# 实验 F:原生 Windows 构建 qemu-vphone

`qemu-vphone-windows-build.patch` 是对 `YahiaAngelo/qemu-vphone` 分支 `vphone-kvm`(提交 `be35519`)的改动,让它在 MSYS2 CLANG64 下编译通过(不带显卡设备)。

这个补丁修改的是 QEMU 分叉里的文件,沿用那些文件各自的许可证(GPL-2.0-or-later 或 AGPL-3.0-or-later),不属于本仓库的 MIT 许可范围。它只是实验记录,正式的改动以后放在 QEMU 分叉的仓库里。

做法和结果见 [实验记录](../../reports/实验记录.md)。
