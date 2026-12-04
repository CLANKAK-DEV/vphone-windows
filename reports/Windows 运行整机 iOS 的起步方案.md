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

## 分阶段方案

| 阶段 | 做什么 | 完成标志 |
|---|---|---|
| 1. 复现 | 按 `docs/WSL.md` 在 WSL2 里原样跑通,记录启动时间、app 启动时间、帧率 | 到主屏,有一份自己的基准数据 |
| 2. 原生 Windows 构建 | 用 MSYS2 把它的 QEMU 分支编成 Windows 程序,让 metal2vulkan 直接用 Windows 的 Vulkan 驱动 | 不依赖 WSL2 启动到主屏,图形走显卡 |
| 3. 做成能用的东西 | Windows 窗口前端(鼠标映射触摸、键盘、缩放)、固件下载和首次配置的一键流程、明文 IPA 的拖拽安装 | 非开发者能装上并打开一个 app |
| 4. 调性能 | 针对 QEMU 的翻译热点和启动流程做优化,比如保存开机后的快照来跳过启动 | 从点击到主屏在十几秒内 |

阶段顺序是推断,不是任何项目验证过的计划。

不要尝试在 WSL2 里用 Mesa 的 Dozen 驱动(Vulkan 转 D3D12)拿显卡加速:`docs/WSL.md` 已写明 WSL2 下 NVIDIA 驱动只提供 CUDA 和 D3D12,Dozen 缺少所需扩展,只能用 lavapipe 软渲染。原生 Windows 构建才是拿到显卡加速的途径。

## 要提前接受的上限

- **速度有天花板。** x86 上整个系统(内核、所有守护进程、app)都要过指令翻译。文档里的数据是 app 冷启动 13–20 秒,空闲时 8 个虚拟核心占用约 80%。显卡加速能改善画面流畅度,改善不了这部分。它适合研究、调试、演示,做不成能日常玩游戏的产品。
- **没有 App Store 和 Apple ID。** 非 Mac 宿主上只能侧载自己编译的或已解密的 app。
- **不能分发固件。** 让用户自己从 Apple 下载 IPSW,项目里不放任何 Apple 的文件。
- **运行时不内置解密。** 只接受用户已解密的 IPA(见下文 Yuzu 案)。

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
