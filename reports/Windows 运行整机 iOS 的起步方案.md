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
| 6. 原生画面 | 把图形链路(reims-vgpu 加 metal2vulkan)接到 Windows 的 Vulkan 驱动 | 主屏画面由显卡渲染 | 中偏低 |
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
