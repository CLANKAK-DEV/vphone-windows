# vphone-windows

在 x86-64 的 Windows 上,以一个普通应用的形式运行完整的 iOS 27。


## 当前状态(2026-12-05)

iOS 27.0.1 已经在原生 Windows(x86-64,RTX 4080 SUPER)上启动到主屏幕,触摸可用,设置应用能打开。

![主屏幕](docs/images/ios27-home-native-windows.png)

- 启动:双击 `app/vphone.cmd`。需要先按 `experiments/` 里的说明编好 QEMU 和图形库,并准备好虚拟机镜像。
- 镜像目前在 WSL2 里用 vphone-linux 的 `create-vm.sh` 制作,再拷到 Windows。
- 过程和数据见 `reports/实验记录.md`。

## 状态

规划和调研阶段。仓库里目前只有文档,没有可运行的代码,文档里的项目状态都来自各项目自述,还没有复现。

## 做法

以 [vphone-linux](https://github.com/YahiaAngelo/vphone-linux) 为基础,做成原生 Windows 版并接上显卡加速:

- arm64 指令由 QEMU 的 JIT(TCG)翻译成 x86-64 执行。
- 图形走 `apple-gfx` 设备加 [reims-vgpu](https://github.com/steelbrain/reims-vgpu) 和 [metal2vulkan](https://github.com/steelbrain/metal2vulkan),由 Windows 的 Vulkan 驱动渲染。
- 窗口、触摸、键盘和一键启动由本项目提供。

本项目与 vphone-cli、vphone-linux 没有隶属关系,名字相近是因为目标相同。

## 目标

| 指标 | 目标 |
|---|---|
| 系统版本 | iOS 27 |
| 启动到可用 | 30 秒以内 |
| 打开一个普通 app | 5 秒以内 |
| 界面操作 | 基本流畅 |

## 文档

- [起步方案](<reports/Windows 运行整机 iOS 的起步方案.md>):路线选择、分阶段方案、性能差距。
- [Pixel 10 与 Windows 路线对比及工期估算](<reports/Pixel 10 与 Windows 路线对比及工期估算.md>)
- [Windows 运行 iOS 与 IPA 路线调研](<reports/Windows 运行 iOS 与 IPA 路线调研.md>):前期调研报告,原始笔记在 `research_notes/`。
- [实验记录](reports/实验记录.md):每个可行性实验的做法、数据和结论。
- [许可证说明](docs/LICENSING.md)
- [方案与难点(PDF)](<reports/Windows 运行整机 iOS:方案与难点.pdf>)

## 限制

- 不分发任何 Apple 的文件。固件由使用者自己从 Apple 下载。
- 不内置解密。只接受使用者已解密的 IPA。
- 没有 App Store 和 Apple ID 登录。
