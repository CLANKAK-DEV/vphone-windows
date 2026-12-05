# Windows 运行整机 iOS 的起步方案

本文是调研报告《Windows 运行 iOS 与 IPA 路线调研》之后的讨论整理。所有项目状态来自各项目的 README 和文档自述,没有经过我们自己复现。

## 结论

不从零写。以 [vphone-linux](https://github.com/YahiaAngelo/vphone-linux) 为基础,做成原生 Windows 版并接上显卡加速。

理由:

- 它是目前唯一有文档记录能在 Windows PC 上把现代 iOS 启动到主屏的开源方案。
- 它在 Windows 上的短板很明确:只能经 WSL2 运行,图形是 CPU 软渲染,没有原生 Windows 版本。
- 其他选项更弱:
  - asoft-ios 原生跑在 Windows 上,但可信度较低,窗口刷新上限约 30ms 一帧。
  - ChefKiss Inferno 的文档只覆盖到 iOS 14,GitHub 仓库已于 2026-11-01 归档。
  - Windows on ARM 加硬件虚拟化没有任何实测,Apple 的专有 CPU 扩展很可能挡住它(推断)。

## 依据的文档

| 内容 | 出处 |
|---|---|
| Windows 11 + WSL2 + i7-14700K 到 iOS 26.6.2 主屏(1x 缩放);建议分配 24GB 内存;首次启动可能触发看门狗崩溃 | [docs/WSL.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/WSL.md) |
| 已测组合:iPhone 16 Pro 的 iOS 26.6.2 和 27.0.1,"iPhone Duo" 的 iOS 27.1 | [README](https://github.com/YahiaAngelo/vphone-linux) |
| iOS 27 支持,2026-10-28 合并 | [PR #5](https://github.com/YahiaAngelo/vphone-linux/pull/5) |
| 启动时间和 app 启动时间 | [docs/PERFORMANCE.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/PERFORMANCE.md) |

PR #5 的描述注明由 AI 编程工具生成,没有人工评审意见,可信度要打些折扣。

## 目标

- 运行 iOS 27。
- 启动到可用:30 秒以内。
- 打开一个普通 app:5 秒以内。
- 界面操作基本流畅。

## 现状与目标的差距

以下是 vphone-linux 文档中 i7-14700K 上的自述数据(Linux,x86 纯翻译,有显卡加速)。

| 指标 | 现状 | 目标 | 差距 |
|---|---|---|---|
| 冷启动到解锁 | 约 62–86 秒(2026-11-09 测量) | 30 秒 | 冷启动达不到,靠快照恢复 |
| app 冷启动 | 日历 13.6 秒,地图 7.1 秒;另一组日历、照片 19–20 秒 | 5 秒 | 需要快 1.5 到 4 倍 |
| app 热启动 | 日历 4.8 秒,地图 1.7 秒;另一组 4–8 秒 | 5 秒 | 基本达标或接近 |
| 界面滚动 | 设置页约 60 fps,有卡顿 | 基本流畅 | 接近 |
| 空闲 CPU | 8 个虚拟核心约 80% | | 后台服务占用过高 |

判断(推断):

- 启动 30 秒可以通过快照恢复达到,前提是这个 QEMU 分支新增的设备(虚拟显卡、模拟的安全芯片)支持状态保存和恢复,尚未确认。
- app 热启动已在 5 秒附近。
- app 冷启动 5 秒是最难的一项,需要 1.5 到 4 倍的提升,没有数据证明能达到。可用的手段:
  - 确认是否启用了指针认证的快速算法(上游 QEMU 有此开关,iOS 27 大量使用指针认证)。
  - 关闭用不到的后台系统服务,把算力让给前台 app。
  - 让常用 app 保持在后台,把冷启动变成热启动。
  - 针对翻译热点做优化。项目自己已做过一轮(iOS 27.1 解锁时间从 388 秒降到 107 秒)。
- 显卡加速只改善画面流畅度,不改善 app 启动时间。
- 重度游戏不在这条路线能达到的范围内。

## 分阶段方案

| 阶段 | 做什么 | 完成标志 | 把握 |
|---|---|---|---|
| 0. 准备 | 一台强单核的 x86 机器,给 WSL2 分 24GB 内存;自己从 Apple 下载 iOS 固件和 cloudOS 26.4 固件 | 环境和固件就绪 | 高 |
| 1. 复现已知组合 | 在 WSL2 里按 `docs/WSL.md` 跑 iOS 26.6.2 | 到主屏 | 高 |
| 2. 换成 iOS 27 | 同一环境换 iPhone 16 Pro 的 iOS 27.0.1,再试 27.1 | 到主屏并能解锁 | 较高 |
| 3. 性能摸底 | 测快照恢复是否可用及耗时;测指针认证快速算法、关闭后台服务各自的收益;用性能分析工具看时间花在翻译代码、内存访问模拟还是设备仿真 | 有一份对照目标的数据 | 高 |
| 4. 关卡 | 拿摸底结果对照目标 | 决定继续还是转向 | |
| 5. 原生构建,先不要画面 | 用 MSYS2 把 QEMU 分支编成 Windows 程序,只看串口输出;虚拟机的制作仍留在 WSL2 | 内核启动日志跑到用户态 | 中 |
| 6. 原生画面 | 把图形链路(reims-vgpu 加 metal2vulkan)接到 Windows 的 Vulkan 驱动;上游已支持原生 Windows,需把 iOS 用的 `apple-gfx` 设备路径移植过来 | 主屏画面由显卡渲染 | 中 |
| 7. 输入和外壳 | 窗口、鼠标映射触摸、键盘、缩放;一键启动;明文 IPA 拖拽安装 | 不开终端也能用 | 高 |
| 8. 持续调性能 | 快照启动成为默认;继续优化翻译热点 | 达到上面的目标 | 中 |

说明:

- 阶段顺序和把握是推断,不是任何项目验证过的计划。vphone-linux 及其 QEMU 分支的代码尚未读过,第 5、6 阶段的评估会在读代码后修正。
- "iOS 27 + WSL2"这个组合没有人记录过:文档里 iOS 27 是在 Linux 上测的,WSL2 上测的是 iOS 26.6.2。
- 先 26 后 27,是为了出问题时能分清是环境问题还是 iOS 27 的问题。
- 第 4 阶段的关卡:
  - app 冷启动能压到 5 秒附近:继续第 5 阶段。
  - 明显压不下来:整机方案保留为参照环境,主力转向 IPA 兼容层。那是 x86 上唯一只翻译 app 进程、不翻译内核和守护进程的路线,但难度高得多,也没有公开项目做成。
- 第 3 阶段在 Linux 上就能做,不依赖 Windows。
- 不要尝试在 WSL2 里用 Mesa 的 Dozen 驱动(Vulkan 转 D3D12)拿显卡加速:`docs/WSL.md` 已写明 WSL2 下 NVIDIA 驱动只提供 CUDA 和 D3D12,Dozen 缺少所需扩展,只能用 lavapipe 软渲染。

## 其他限制

- **没有 App Store 和 Apple ID。** 非 Mac 宿主上只能侧载自己编译的或已解密的 app。
- **不能分发固件。** 让用户自己从 Apple 下载 IPSW,项目里不放任何 Apple 的文件。
- **运行时不内置解密。** 只接受用户已解密的 IPA(见下文 Yuzu 案)。
- **首次启动不稳定。** 文档提到首次启动的数据迁移要 20 分钟以上,可能触发看门狗崩溃,需要重跑。

## 和 IPA 兼容层路线的关系

整机路线做出来的两样东西之后可以直接复用:metal2vulkan 在 Windows 上的适配,以及窗口前端。跑起来的完整 iOS 也是兼容层开发时对照行为的参照环境。所以先做整机不算绕路。

## 执行方式:x86-64 上用 JIT

主线是 x86-64 的 Windows。arm64 指令的执行方式是 JIT(动态翻译),不是解释执行,也不用自己写:vphone-linux 用的 QEMU 自带一个,叫 TCG。

| 方式 | 做法 | 用不用 |
|---|---|---|
| 解释执行 | 每条指令每次执行都重新模拟 | 不用,最慢 |
| JIT 动态翻译 | 第一次遇到一段代码时翻译成 x86 机器码并缓存 | 用这个 |
| 提前翻译 | 运行前把整个程序翻译好 | 对整个操作系统不现实 |

已经是 JIT 仍然慢,原因是翻译范围是一整台手机(以下为一般原理,没有针对本项目的测量):

1. 每次读写内存都要走软件模拟的内存管理单元,通常是整机模拟最大的一块成本。
2. 内核和几十个后台服务全都要翻译,前台 app 只占一小部分。
3. 指针认证要用软件计算,iOS 27 大量使用。
4. 中断、定时器、外设都是软件模拟。

想要数量级的提升只有缩小翻译范围:只翻译 app 进程和它用到的系统库,这就是 IPA 兼容层路线,上面第 1、2、4 项开销会消失。

## 支线:Windows on ARM

指令不用翻译,是整机路线唯一有希望接近原生速度的形态,但没有找到任何实测。以下多为推断。

拦路的问题:

- Apple 原版内核依赖 Apple 芯片专有的 CPU 扩展,高通芯片没有。硬件虚拟化时无法像 QEMU 那样用软件模拟它们,Windows 的虚拟化层闭源,也打不了补丁。所以 vphone-linux 的原版内核方案不能直接搬过来做硬件加速。
- 绕开办法是换内核:开源 XNU 内核加真实 iOS 用户态,跑在 Windows 的硬件虚拟化上。线索来自两个项目的自述:
  - HackiOS 把开源 XNU 移植到骁龙手机裸机运行,自称 iOS 26.6.2 和 27.2 到主屏,但显卡关闭、软件绘制。
  - Scion 在 Pixel 10 上用硬件虚拟化跑该内核加 iOS 16.5,约 80 秒到主屏。
- 三个未知数:
  - Windows 的虚拟化层是否把指针认证开放给虚拟机。
  - 骁龙 X 和 Windows 虚拟化是否允许虚拟机使用 16K 内存页。
  - 骁龙的 Windows 版 Vulkan 驱动能否支撑 metal2vulkan(只在 NVIDIA 上测过)。

可行性探测(需要一台骁龙 X 的 Windows 笔记本,约半天):

1. 用 QEMU 加 Windows 硬件虚拟化启动一个普通的 arm64 Linux 虚拟机,检查指针认证是否可用、16K 内存页的内核能否启动。
2. 两项都通过,再尝试启动 HackiOS 的开源内核。
3. 任何一项不通过,这条路退化成软件模拟,相对 x86 没有优势,放弃。

结论:Windows on ARM 占有率低(没有可靠数字),不替换主线。等主线过了性能关卡,如果 x86 压不到目标,再做这个探测。使用 HackiOS 的代码前要先审一遍:信息全部来自其 README,且有第三方称其周边存在未经证实的加密代币。

### 不要用 Parallels 里的 Windows 来测

- 那是虚拟机里再开虚拟机,要求 Parallels 支持嵌套虚拟化。Apple 芯片上是否支持没有确认;不支持时 Windows 里只能软件模拟,没有速度优势。
- 结果不能代表骁龙电脑:底下是 Apple 芯片和 Apple 的虚拟化,指针认证、16K 内存页、显卡驱动的答案都可能不同。
- Parallels 的虚拟显卡对 Vulkan 支持有限,图形链路测不了。
- 它只适合验证程序的 Windows 版本能否编译、启动、界面是否可用。

### 硬件分工

| 机器 | 用途 |
|---|---|
| Apple Silicon Mac | 用 vphone-cli 跑 iOS 26/27 作为参照环境(需关闭 SIP 等保护,不要在主力系统上做) |
| x86-64 Windows 电脑 | 主线的复现和开发 |
| 骁龙 X 笔记本 | 仅在探索 ARM 支线时需要 |

## 参考项目:WSM 及其上游 reims-vgpu

2026-12-04 读了三个仓库的源码和文档:[mxhm11cr/WSM](https://github.com/mxhm11cr/WSM)(提交 `1a9268b`)、[steelbrain/reims-vgpu](https://github.com/steelbrain/reims-vgpu)(`0dc2233`)、[steelbrain/metal2vulkan](https://github.com/steelbrain/metal2vulkan)(`a0db12e`),并核对了 vphone-linux(`5c4e0ec`)的子模块配置。只读了代码和文档,没有构建或运行。

### WSM 本身

WSM(Windows Subsystem for macOS)在 Windows x64 上后台运行 x86 版 macOS Tahoe 虚拟机,把单个 Mac app 的窗口显示到 Windows 桌面。它跑的是 macOS,不涉及 iOS 和 IPA。

- **许可证:没有。** 仓库里没有 LICENSE 文件,README 也没有许可声明。按默认规则是保留所有权利,它自己的代码不能复用,只能参考思路。
- **图形不是它做的。** 它没有自己的图形代码,直接调用上游 reims-vgpu 的 `reims-ctl` 和上游的 QEMU(`steelbrain/qemu-reims-vgpu`,提交 `4571bc5`),启动参数里用 `-device reims-graphics-pci`。它只额外打了三个让 WHPX 兼容 Windows 10 的 QEMU 补丁(来自 `Nwflower/Reims-Go`)。
- **窗口显示的做法不值得学。** 它通过本机的 VNC 连接(或让 QEMU 把截图存成文件)拿到整屏画面,再按窗口位置裁剪后显示。画面经过了一次回读和拷贝,不是显卡直接呈现。
- **构建脚本不可移植。** 路径写死为 `F:\WSM\...`。
- **`src/wsm-arm64/README.md` 提到两个 arm64 转 x86-64 的翻译器(rebar、maclator)**,描述为解释器加 JIT 加 Mach-O 加载器。仓库里没有它们的链接,代码里只有一个标志位和一行注释提到,没有实际调用。无法核实,不作为依据。
- 性能数据(冷启动 47–49 秒、app 热启动 1.4–2.4 秒)来自 x86 客户机加硬件虚拟化,不能迁移到 iOS。
- 仓库在读取时只有两天历史、12 次提交,却有 2.2k star;安装器没有数字签名。不要在主力机器上运行。

### 上游 reims-vgpu 和 metal2vulkan(真正有价值的部分)

- **许可证**:两者都是 `GPL-2.0-or-later OR LGPL-3.0-or-later` 双许可。可以复用和修改;选 LGPL 时可以被其他许可的程序链接,但对它们本身的修改要开源。QEMU 分叉是 ChefKiss Inferno 的分叉,整体 GPL-3.0,其中 Inferno 自己的部分是 AGPL-3.0。
- **官方支持原生 Windows。**
  - 用 MSYS2 的 CLANG64 环境构建库和 QEMU,提供一键安装脚本 `scripts/install.ps1`。
  - 在 Windows 11 加 Intel UHD 630 上测过 x86 macOS 26。
  - Windows 上的客户机内存共享有专门实现:Linux 用 `/dev/udmabuf`,Windows 用页面文件支持的内存段(`crates/reims-vgpu-vulkan/src/os/windows/`),QEMU 一侧有对应提交。
  - 自述"Windows 支持比 Linux 新",已知问题集中在视频解码和音画延迟。
- **x86 Windows 上用纯翻译跑 arm64 客户机已有报告。** README 写明:x86-64 Windows 可以用 TCG 跑 arm64 macOS,"慢得多";目前只有一位贡献者的报告,macOS 27.2.1 在 Windows 11(12 代 i7 加 RTX 3060 笔记本显卡)上恢复并启动到桌面,作者自己还没测过。这和我们的场景(x86 Windows 上翻译执行 arm64 的 Apple 系统并用显卡加速)很接近。

### 和 vphone-linux 的关系

vphone-linux 用的是这三个项目的分叉,各自停在专门的分支上:

| 子模块 | 分叉 | 分支 |
|---|---|---|
| QEMU | `YahiaAngelo/qemu-vphone` | `vphone-kvm` |
| reims-vgpu | `YahiaAngelo/reims-vgpu` | `vphone-kvm-up` |
| metal2vulkan | `YahiaAngelo/metal2vulkan` | `vphone-kvm-up2` |

两点差异决定了不能直接套用上游的 Windows 支持:

1. **虚拟显卡设备不同。** 上游给 macOS 用的是自己的设备 `reims-graphics-pci` 加自己写的客户机驱动。vphone-linux 给 iOS 用的是 `apple-gfx` 设备,实现 Apple 的 ParavirtualizedGraphics 协议,让 iOS 自带的驱动直接工作。上游文档写明它的 arm64 机型已经去掉了这个设备。也就是说 iOS 用的那条设备路径只存在于分叉里,没有人在 Windows 上跑过。
2. **分叉里有 Linux 专用的做法。** 例如 `run-vphone.sh` 里为 16K 内存页对齐的共享文件映射,启动脚本整体是 bash。

### 对方案的影响

第 6 阶段"原生画面"的把握从"中偏低"上调到"中"。理由:最难的两件事(图形库跑在 Windows 的 Vulkan 驱动上、客户机内存在 Windows 上共享给显卡)上游已经做完并有实测。剩下的工作变成三件具体的事:

1. 把上游的 Windows 支持合进 vphone-linux 的三个分叉分支(或反过来把 iOS 相关改动移到上游的新版本上)。两边分叉的距离有多大还没查。
2. 让 `apple-gfx` 设备在 Windows 上走内存段的共享方式,对照上游给 `reims-graphics-pci` 做的那次提交。
3. 把启动脚本改成能在 MSYS2 或 PowerShell 下运行。

第 5 阶段"原生构建"也有了现成做法可循:上游就是用 MSYS2 CLANG64 构建的。

窗口外壳(第 7 阶段)不要照 WSM 的截图裁剪方式做,用 reims-vgpu 自带的窗口(`REIMS_VGPU_WINDOW=1`,vphone-linux 已经在用)作为起点。

2026-12-05 已比较:分叉里没有上游的 Windows 支持,两边距离很大,数据见《实验记录》的实验 E。

旁路:macOS 虚拟机里可以跑 Xcode 的 iOS 模拟器,x86 上不需要指令翻译,但只能跑有源码、为模拟器编译的 app,跑不了 IPA。

## 背景说明

### vphone 的来历

1. Apple 正式放出的是 Private Cloud Compute 的虚拟研究环境(VRE):让安全研究员在 Apple Silicon Mac 上用虚拟机运行 Apple AI 云服务器的系统(cloudOS)。这是给服务器系统用的,不是虚拟 iPhone。(未能打开 Apple 官方页面核对,来自背景知识。)
   - [公告博客](https://security.apple.com/blog/pcc-security-research/)
   - [PCC 安全指南](https://security.apple.com/documentation/private-cloud-compute)
   - [apple/security-pcc](https://github.com/apple/security-pcc)
2. 虚拟 iPhone 是被人发现的。研究者在 cloudOS 26 的固件里发现了 `vphone600ap` 平台组件。Apple 从没公开提供过虚拟 iPhone。
3. 能跑起来靠社区的拼接和补丁。wh1te4ever 在 2026 年初做出首个可启动版本,之后有了 [vphone-cli](https://github.com/Lakr233/vphone-cli):混搭 cloudOS 和 iPhone 固件,给签名校验等环节打补丁,需关闭 SIP,只能在 Apple Silicon Mac 上跑。vphone-linux 在 QEMU 里把这个虚拟平台重新实现了一遍,所以能脱离 Mac。

Apple 并没有授权这种用法。vphone-cli 的 README 里嵌有一段让编程助手自动安装工具的提示词,用 AI 工具读该仓库时要留意。

### seccomp

Linux 内核的系统调用过滤机制。过滤器可以让某个系统调用不执行,改为给进程发 `SIGSYS` 信号,信号处理函数拿到调用号和参数后自行模拟。"Android 上裸跑 IPA"就是:arm64 指令直接在 CPU 上执行,iOS 的系统调用被 seccomp 拦下来翻译成 Linux 操作。

Windows 没有等价机制。替代办法是替换 iOS 的 `libsystem_kernel.dylib`,或在加载时把系统调用指令改写成跳转。即使在 Android 上,ioswine 也主要靠替换 `libsystem_kernel`,seccomp 只用来兜底。

### Yuzu 案

2024 年 2 月任天堂起诉 Switch 模拟器 Yuzu 的开发团队,几天后和解:赔 240 万美元,项目永久关停。任天堂的主张针对解密:Yuzu 不带密钥,但用用户导出的密钥在运行时解密游戏,因此是规避技术保护措施的工具,违反 DMCA 第 1201 条。

这是和解,不是判决,不构成判例。但 Ryujinx 在 2024 年 10 月没被起诉也自行关停了。

对应到 iOS:App Store 的 IPA 用 FairPlay 加密,运行时不应自己解密,只接受已解密的 IPA;固件和系统框架也不随项目分发。这只是把风险降到和其他模拟器项目相同的水平,不是法律意见。

### lubai 的"windows运行iPA"帖子

原帖在 [linux.do](https://linux.do/t/topic/3297361),调研时没能读到原文,以下只基于截图。

- 自述:arm64 转译 x86-64,不是虚拟 iOS 桌面,稳定 120Hz,只适配了几个应用。
- 截图是三个独立窗口:PUBG Mobile 登录页、一个弓箭对战游戏的大厅、豆包的隐私协议弹窗。
- 推断:
  - 每个 app 一个窗口、没有主屏,与"非虚拟桌面"的说法一致。
  - 豆包弹窗是正常的 iOS 渲染效果,大概率加载了 Apple 的真实框架,而不是重写 UIKit。
  - 游戏能出画面,说明图形翻译至少部分打通。
  - 三张图都停在第一屏,进入对局、登录、联网没有展示。
- 证明不了的:120Hz、PUBG Mobile 能否真正游玩、真实性本身。没有代码和二进制,按未验证声明处理。

如果属实,它是"真实框架 + 兼容层 + JIT"路线在 Windows 上走得通的第一个实例。

## 后续讨论

Pixel 10 与 Windows 的对比(前提:iOS 作为应用运行,不刷机)和 Windows 路线的工期估算,见《Pixel 10 与 Windows 路线对比及工期估算》。
