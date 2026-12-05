# 许可证说明

vphone-windows 由几个许可证不同的部分组成。本页是概述,不是法律意见,各项目自己的许可证文件为准。

| 部分 | 位置 | 许可证 |
|---|---|---|
| 启动器、窗口外壳、脚本、文档 | 本仓库 | MIT(见 [LICENSE](../LICENSE)) |
| QEMU 分叉 | 基于 [qemu-vphone](https://github.com/YahiaAngelo/qemu-vphone),它是 [ChefKissInc/QEMUAppleSilicon](https://github.com/ChefKissInc/QEMUAppleSilicon) 的分叉 | 整体 GPL-3.0;ChefKiss 自己写的部分是 AGPL-3.0;QEMU 原有代码保持各自的许可证,多数是 GPL-2.0-or-later |
| reims-vgpu 分叉 | 基于 [steelbrain/reims-vgpu](https://github.com/steelbrain/reims-vgpu) | GPL-2.0-or-later 或 LGPL-3.0-or-later,二选一 |
| metal2vulkan 分叉 | 基于 [steelbrain/metal2vulkan](https://github.com/steelbrain/metal2vulkan) | GPL-2.0-or-later 或 LGPL-3.0-or-later,二选一 |

## 约定

- **对分叉的修改沿用分叉的许可证。** 这些修改放在各自的分叉仓库里。`experiments/` 下的补丁文件是实验记录,同样沿用被修改文件的许可证,不属于 MIT 的范围。
- **外壳和 QEMU 是两个独立进程。** 两者通过命令行和套接字通信,外壳不链接 QEMU 的代码,所以外壳可以保持 MIT。
- **QEMU 可执行文件是三者的组合。** QEMU 静态链接 reims-vgpu(其中包含 metal2vulkan)。分发这个可执行文件的人要承担 GPL-3.0 和 AGPL-3.0 的源码提供义务。
- **不包含任何 Apple 的代码、固件或二进制文件。**
