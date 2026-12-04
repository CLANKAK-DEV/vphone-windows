# 2026 年(尤其下半年)"iOS / IPA 跑在非 Apple 平台"社区项目与讨论调研

> 调研日期:2026-12-04。
> 重要说明(取证方式与限制):
> - 本会话的网络白名单**无法访问** `linux.do`、`www.locdd.com`、`androidauthority.com`、`decrypt.co`、`debtman.dev`、`hn.svelte.dev`(均 DNS 解析失败)。这些站点的内容只能通过**搜索引擎摘要**间接获得,下文一律标注"(仅搜索摘要,未读到原文)"。
> - GitHub 可直接访问。所有 GitHub 项目的描述均来自**项目 README 自述**(由抓取工具摘要),我没有运行任何代码,也没有独立验证。star 数、commit 数为抓取时页面显示值。
> - 多数仓库页面不显示创建日期;日期取自 README/PR 中写明的测试日期。

## 1. "windows运行iPA"(lubai)帖子:是谁、在哪、说了什么、有没有放出代码?

### Takeaway
帖子已定位:同名帖同时存在于 LINUX DO(开发调优版)与"大佬说"(locdd.com,开发版),楼主自述"arm64→x86-64 指令转译、不是虚拟 iOS 桌面、稳定 120Hz、只适配了几个应用、再打磨几天后发布"。截至调研时**没有找到任何代码、二进制、GitHub 仓库或项目名**,全部说法为楼主自述,未经验证;两个站点的原文和完整回复我都没能读到。

### Cited Findings
- 帖子 URL 一:LINUX DO,标题"windows运行iPA",版块"开发调优",topic id 3297361。(仅搜索摘要,未读到原文) — [LINUX DO](https://linux.do/t/topic/3297361)
- 帖子 URL 二:大佬说(locdd.com),标题"windows运行iPA",版块"开发",topic id 116777,至少有第 2 页。(仅搜索摘要,未读到原文) — [大佬说](https://www.locdd.com/t/topic/116777);[第 2 页](https://www.locdd.com/t/topic/116777?page=2)
- 楼主正文(搜索摘要转述):已完成 iOS 的 iPA 应用通过 arm64 转译 x86-64 指令的工作,能在 Windows 上运行 ipa,并且不是虚拟 iOS 桌面;目前可以稳定 120hz 运行,但仍有适配和细节需要打磨。 — [大佬说](https://www.locdd.com/t/topic/116777)
- 楼主后续回复(搜索摘要转述):"完成 Apple 支付应该是成不了了";会在打磨几天后发布,目前只适配了几个应用。 — [大佬说](https://www.locdd.com/t/topic/116777)
- 回复区(搜索摘要转述):有人问能否用 Frida 调试,楼主答"可能可以,但还没测试";有人质疑 iOS 独占应用在 PC 上运行的价值;第 2 页有用户说自己只在 Mac 上用 vPhone 跑过 iPhone 虚拟机("lz nb啊")。 — [LINUX DO](https://linux.do/t/topic/3297361);[大佬说第 2 页](https://www.locdd.com/t/topic/116777?page=2)
- 搜索摘要中**没有**出现开源承诺、许可证、仓库链接或下载地址。 — [LINUX DO](https://linux.do/t/topic/3297361)
- 大佬说上另有一帖"我看ios的ipa都开始内测了"(topic 96796),从标题看是相关话题,内容未读到。 — [大佬说](https://www.locdd.com/t/topic/96796)

### Inferences
- 任务描述里的截图特征("楼主"标签、设备徽章、23 条回复)符合 Discourse 论坛样式,LINUX DO 与大佬说都是 Discourse 站点,与搜索结果吻合;但截图具体来自哪一个站点我无法确认。
- "不是虚拟 iOS 桌面 + arm64→x86-64 转译 + 每个 App 一个桌面窗口"的描述,属于**用户态 IPA 兼容层**路线(类似 Wine/Darling 思路),而非整机虚拟化。它是"复用 Apple 真框架 + 仿内核 ABI"(ioswine/x86Sim 式)还是"自己重写框架"(touchHLE/ib-2-3-android 式),帖子摘要中没有信息,无法判断。
- PUBG Mobile、豆包这类重度依赖 UIKit/Metal/WebKit/网络的商业应用能出登录页或隐私弹窗,如果属实,用"自己重写框架"路线极难做到,更可能是加载 Apple 真框架(dyld shared cache);这只是推断,无来源支持。
- 截图只显示登录页与隐私弹窗,不能证明能进入对局或通过反作弊。

### Gaps
- **未取得**:帖子确切发布日期、楼主主页、楼主其他帖子、GitHub/Twitter 账号、完整 23 条回复原文。原因:`linux.do` 与 `www.locdd.com` 不在本会话网络白名单内,需要在会话网络设置中放行后重新抓取。
- 任务中提到的聊天言论("直接跑 iOS 固件理论上更简单"、"应该可以移植到所有平台,只有指令执行层和部分直通组件依赖平台"、"安卓跑 IPA 很简单,arm64 裸跑,seccomp 直接拦 syscall")**没有找到任何公开出处**。搜索"seccomp + 安卓 + IPA"只命中通用的 Android seccomp/SVC hook 教程,与该帖无关。这些言论可能出自私聊/群聊,无法归属到具体的人。
- 是否已发布:未找到任何发布迹象。
- 已尝试的搜索:`windows运行iPA lubai arm64 x86-64 指令翻译`;`大佬说 locdd "windows运行iPA" lubai 回复 安卓 seccomp 指令执行层`;`linux.do "windows运行iPA" 楼主 lubai 120hz 不是虚拟iOS桌面 回复 开源 发布`。未单独搜索 V2EX、看雪、52pojie、Bilibili、酷安、Telegram、X。

## 2. "iOS 27 on Linux"是哪个项目?是什么路线?

### Takeaway
"iOS 27 跑在 Linux"对应两个不同路线的真实开源项目:**vphone-linux**(把 Lakr233 的 vphone-cli 虚拟 iPhone 从 macOS 移植到 Linux/QEMU,启动真实 IPSW 整机,iOS 27.0.1/27.1 到主屏幕)和 **x86Sim**(在 x86-64 Linux 上用 Darling + dynarmic + metal2vulkan 跑 Apple 的 iOS 27.2 **Simulator 运行时**,不是真机固件)。两者都共用 steelbrain 的 metal2vulkan 作为 Metal→Vulkan 层。

### Cited Findings

#### vphone-linux(整机虚拟化/仿真路线)
- 定位:"Run a virtual iPhone on Linux — no Mac required",在 Linux 上用 QEMU + reims-vgpu + metal2vulkan 运行 vphone-cli 的虚拟 iPhone(Apple vresearch101 平台)。作者 GitHub 账号 YahiaAngelo。372 star、55 fork、260 commits。 — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- QEMU:基于 ChefKissInc/QEMUAppleSilicon 的 fork,增加 `vresearch101` 机型与 `apple-gxf` CPU;x86 上走 **TCG 纯软件仿真(8 vCPU)**,在跑 Linux 的 Apple Silicon Mac 上走 **KVM**(需打补丁的内核 `linux-aurora-kvm`,仅在一台 M1 Pro 16GB 上测过)。 — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- 图形:reims-vgpu 在宿主侧实现 Apple ParavirtualizedGraphics 协议并静态链接进 QEMU;metal2vulkan 把 guest 的 Metal 工作转成 Vulkan。 — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- 宿主要求:x86_64 Linux + Vulkan GPU(仅测过 NVIDIA)+ ≥16GB RAM + 约 100GB 磁盘;Ubuntu 24.04 太旧,支持 Fedora 43/44、Arch、Debian 13、Ubuntu 25.10/26.04;Windows 11 可经 WSL2 启动(lavapipe CPU 渲染)。 — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- 已测固件:iPhone 16 Pro (iPhone17,3) iOS 26.6.2 与 iOS 27.0.1 (24A446) 均到主屏幕;"iPhone Duo"(iPhone19,4)iOS 27.1 到主屏幕;guest cloudOS 为 26.4。 — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- 可用功能:完整启动到锁屏/主屏,内置应用经宿主 GPU 绘制,触摸、Home 手势、vphoned 守护进程(vsock)、安装 xtool 构建的 app、无需 Mac 即可在 Linux 上创建 VM。未测:网络、音频、多 VM。 — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- 性能(x86,2026-10-19 测):冷启动 app 约 19–20 秒,热启动 4–8 秒;设置页滚动平均约 60–68 fps,偶发 50–110 ms 卡顿。 — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- 许可证:胶水代码 MIT;仓库声明不含任何 Apple 软件/固件/镜像。依赖:Lakr233/vphone-cli、steelbrain 的 reims-vgpu/metal2vulkan/qemu-reims-vgpu、xtool、OpenAVB/OpenSEP boot ROM。 — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- PR #5 "iOS 27 on Linux":2026-10-25 起提交,**2026-10-28 合并**;为 QEMU 增加 `AUTIASPPC/AUTIBSPPC`、`ADDPT/SUBPT/MADDPT/MSUBPT` 及 FEAT_CSSC 指令支持,Duo 解锁时间由约 388 秒降到约 107 秒;修复 18 个 setup 脚本问题;PR 描述注明由 Claude Code 生成,多个 commit 带 AI 协作署名;无人工 review 评论。 — [PR #5](https://github.com/YahiaAngelo/vphone-linux/pull/5)
- 最新 release v0.6 日期为 2026-11-25(仅搜索摘要)。 — [v0.2 release 页](https://github.com/YahiaAngelo/vphone-linux/releases/tag/v0.2)
- 固件约束(搜索摘要,出自某 fork 的指南):cloudOS 26.4 beta 是仍含 vphone600ap 固件的最新 cloudOS,更新的 cloudOS 不可用。 — [vphone-ios-runner](https://github.com/sarut0bi/vphone-ios-runner)
- 衍生:vphone-spark(DGX Spark aarch64 移植)、vphone-ios-runner(在 Linux 服务器上用 WebDriverAgent/Appium 驱动 iOS 26)、vphone-win(Windows 11 + WSL2 的安装脚本)。 — [vphone-spark](https://github.com/HemangKumawat/vphone-spark);[vphone-ios-runner](https://github.com/sarut0bi/vphone-ios-runner);[vphone-win](https://github.com/Rin-ot/vphone-win)
- vphone-win 实测(作者单机):跑在 WSL2 内而非原生 Windows QEMU,lavapipe CPU 渲染(RTX 3050 在 WSL 内用不上),iOS 26.6.2;16GB 内存"很紧",正常启动到解锁约 7 分钟,建 VM 全程约 1 小时;0 star。 — [vphone-win](https://github.com/Rin-ot/vphone-win)

#### x86Sim(Simulator 运行时 + 用户态翻译路线)
- 定位:在 x86-64 Linux 上运行 Apple 的 iOS/iPadOS/tvOS/watchOS/visionOS **Simulator**,"unmodified",默认 iOS 27.2;组织账号 x86sim,无个人署名;232 star、1,937 commits;GPL-3.0-or-later;提供 AppImage 与源码构建。 — [x86Sim](https://github.com/x86sim/x86sim)
- 架构:**Darling** 作为 macOS 兼容系统层(加载 Apple 程序并应答其系统调用,每个设备一个容器);**dynarmic** 把 arm64 翻译为 x86-64,"大部分提前(AOT)翻译一次";**metal2vulkan** 把 Metal 映射到 Vulkan;显示/输入/音频/网络/文件服务用小型替身实现。 — [x86Sim](https://github.com/x86sim/x86sim)
- 运行时来源:从 Apple 公开目录(Xcode 读取的同一目录)下载到用户本机,不再分发;iOS 27.2 约 8GB。 — [x86Sim](https://github.com/x86sim/x86sim)
- 宿主要求:glibc ≥2.39,CPU 需 SSE4.1/POPCNT/CX16,Vulkan GPU 可选(可 CPU 绘制),8GB RAM 起,45GB 磁盘。 — [x86Sim](https://github.com/x86sim/x86sim)
- 已知缺口:**App Store 下载的应用不能运行**;无相机/加速度计/Apple Pencil/CarPlay;README 未给出性能基准数字。 — [x86Sim](https://github.com/x86sim/x86sim)
- 同一 README 文案还出现在 `dredozubov/x86sim` 与 `x86code/x86code` 两个仓库下(搜索结果标题完全相同);抓取 x86code 页面得到的内容与 x86sim 相同。 — [dredozubov/x86sim](https://github.com/dredozubov/x86sim);[x86code](https://github.com/x86code/x86code)

#### 其他同名/相关仓库
- Legasitech/ios-emulator-linux:自称研究框架而非可用模拟器;README(2026-10-19)称"在纯 Linux 上完整的 SpringBoard + Metal + 传感器在开源界尚不存在",现实目标是用 jprx/darwin-vm + qemu-sptm 拿到 iOS 26/27 内核上的 root shell;无日志或证据;1 star、5 commits。 — [ios-emulator-linux](https://github.com/Legasitech/ios-emulator-linux)
- kallmek3nny/ios-27:搜索摘要称其仅为研究,未实现可用的 iOS 27 SpringBoard/Apple 服务/App Store 应用。(仅搜索摘要) — [ios-27](https://github.com/kallmek3nny/ios-27)
- metal2vulkan(steelbrain):读取 Metal AIR(metallib/AIR bitcode),逐阶段编译为 SPIR-V,并在 Vulkan 1.3 设备上提供 Metal API 运行时;不能精确执行时返回类型化的拒绝("FALLBACK")而非错误结果;GPL-2.0+ 或 LGPL-3.0+ 双许可;357 star、10,474 commits;beta。 — [metal2vulkan](https://github.com/steelbrain/metal2vulkan)

### Inferences
- Legasitech README 中"开源界没有 Linux 上的完整 SpringBoard+Metal"的说法,与同月 vphone-linux 的自述直接矛盾;后者有具体固件版本号、测试日期、PR 记录与多个独立 fork,可信度明显更高。Legasitech 的结论应视为过时或信息不全。
- 社区所说的"iOS 27 on Linux"最可能指 vphone-linux PR #5(标题即为此),时间点 2026-10 月底。
- vphone-linux 在 x86 上是 TCG 全系统仿真,app 冷启动 20 秒级,只适合研究/自动化测试,不适合游戏;只有在 ARM64 宿主 + KVM 时才可能接近原生速度。
- x86Sim 跑的是 Simulator 切片的 app(需要源码重新编译为 simulator 目标,或 simulator 构建产物),因此**不能直接跑 App Store 的设备版 IPA**,与 lubai 的"跑 IPA"不是一回事。
- x86Sim 的三仓库同文案现象(个人账号 dredozubov + 两个组织账号)暗示同一作者或改名/镜像,但 README 未说明关系,无法确认。

### Gaps
- 未找到 Phoronix、Hackaday、9to5Mac、The Verge、Ars Technica、IT之家、少数派 对 vphone-linux / x86Sim 的报道(搜索未命中,不代表不存在)。
- 未找到对应的 Hacker News 讨论串原文(`hn.svelte.dev/item/49459140` 被搜索命中但无法访问,内容与主题的关联未确认)。
- 未核实 x86Sim 的 PARITY.md / ARCHITECTURE.md,以及其内核 ABI 层的具体实现。
- 未调查 Asahi Linux / Hector Martin、zhuowei、Saagar Jha、khanhduytran0、opa334、NyaMisty、Torrekie 等人 2026 年是否有相关实验;搜索中这些名字均未出现。wh1te4ever 仅在一篇 2026-02 的博文摘要中作为 vphone VM 作者被提及(该文讲为 vphone 的半虚拟化 GPU 写了 clean-room 的 Metal 着色器编译器插件替代品)。 — [zeroxjf 博文](https://zeroxjf.github.io/blog/metal-patch.html)

## 3. 2026 年"安卓跑 iOS / IPA"有哪些项目?各自怎么做?

### Takeaway
2026 年 9–11 月出现了至少五条不同路线的安卓项目:Wine 式用户态(ioswine,用 Apple 真框架 + 重写 libsystem_kernel + seccomp 兜底)、自写框架的 HLE(ib-2-3-android / ios-android-runtime / xnuroid)、APK 内 QEMU 跑整个 iOS(asoft-ios-android)、以及在安卓手机裸机上移植 XNU 启动 iOS 16(ios-sweet,获主流媒体报道)。与聊天中"arm64 裸跑 + seccomp 拦 syscall"描述最吻合的公开项目是 **ioswine**,但它目前只跑通一个开源 app,没有证据表明聊天者就是其作者。

### Cited Findings

#### ioswine(dipa-studio)— Wine 式,最贴近"seccomp"说法
- 定位:在已 root 的 arm64 安卓上 Wine 式运行 iOS app,"Nothing is emulated";0 star、5 commits。 — [ioswine](https://github.com/dipa-studio/ioswine)
- 加载器:静态、freestanding 的 Mach-O loader,映射 app 与 **dyld shared cache**,做 fixups,并改写 TLS 访问以适配 Linux;用 **seccomp filter 捕获漏网的原生 Darwin syscall**。 — [ioswine](https://github.com/dipa-studio/ioswine)
- 内核 ABI:重写 Apple 最底层的 `libsystem_kernel`,在 Linux 上重建 BSD syscall、Mach trap/port、锁、workqueue、kevent,并替身 launchd、cfprefsd 等启动期服务。 — [ioswine](https://github.com/dipa-studio/ioswine)
- **libsystem_kernel 以上全部是 Apple 未修改的代码**,取自用户自备的 iOS IPSW(iOS 26.6.2 / 23G90 / iPhone17,3);仓库不含 Apple 二进制。 — [ioswine](https://github.com/dipa-studio/ioswine)
- PAC:arm64e 指针用进程自己的 PAC key 重新签名;手机 CPU 必须支持指针认证(`/proc/cpuinfo` 有 `paca`、`pacg`);开发机为 Snapdragon 8 Gen 1。 — [ioswine](https://github.com/dipa-studio/ioswine)
- 图形:CoreAnimation 目前 CPU 渲染;Metal-over-Vulkan(AIR→SPIR-V,Adreno 上用 Turnip)在 `gpu/` 中是早期工作,尚未接通。 — [ioswine](https://github.com/dipa-studio/ioswine)
- 能跑的 app:只点名 Aidoku(开源漫画阅读器),能启动、经 UIKit 与 SwiftUI 绘制、响应触摸、切换 tab;长时间使用后随机崩溃;网络仅基础可用;需要**未加密的 .ipa**。 — [ioswine](https://github.com/dipa-studio/ioswine)

#### ib-2-3-android(jelqedagain)与 fork ios-android-runtime(Kreijstal)— 自写框架 HLE
- ib-2-3-android:面向 Unreal Engine 3 的 ARM64 iOS app 兼容层,目标游戏 IB2、IB3(README 仅用缩写);**安卓上 arm64 代码直接在 CPU 上跑,Windows 版用 JIT 翻译**(未说明是哪个 JIT);自己实现 C 库、pthreads、Objective-C runtime、Foundation、UIKit,不使用 Apple 框架;图形/音频/视频走 OpenGL ES、AAudio、MediaCodec。 — [ib-2-3-android](https://github.com/jelqedagain/ib-2-3-android)
- 支持 720p/1080p/1440p 与 30/60/120 帧率上限;首个版本 1.2.x 于 2026-09-29,最新 1.9.7 于 2026-10-19;MIT;27 star;需用户自备 .ipa。 — [ib-2-3-android](https://github.com/jelqedagain/ib-2-3-android)
- ios-android-runtime(fork):目标是通用 app 支持,但"尚不能运行任意 IPA";`src/cpu_native` 后端在 Android/Linux arm64 上原生执行,x86-64 Linux 上经 `qemu-aarch64` user mode;README **未提 seccomp**;Cydia 1.1.30 能启动并画出第一帧;arm64e、Metal、WebKit、App Store 加密、Apple 服务均明确不在范围内;0 star。 — [ios-android-runtime](https://github.com/Kreijstal/ios-android-runtime)

#### xnuroid(tanosshi)— 单游戏 PoC
- 在安卓 arm64 进程内加载 iOS arm64 Mach-O(Unity IL2CPP 游戏),自称"不是通用 iOS 模拟器"、24 小时 PoC、AI 协助构建;每个导入函数经汇编 trampoline 进入 shim;Foundation/UIKit/QuartzCore/AVFoundation 是"有状态的假实现";Metal 用 OpenGL ES 3.2 模拟,运行时 MSL 转 GLSL ES 3.20;不支持 arm64e/PAC;只测过一款游戏一台设备;2 star;MIT。 — [xnuroid](https://github.com/tanosshi/xnuroid)
- 2026-10-30 的 PR 增加"App mode",可跑纯 Objective-C / UIKit / OpenGL ES 的 iOS app。(仅搜索摘要) — [xnuroid PR #1](https://github.com/tanosshi/xnuroid/pull/1)

#### asoft-ios-android(alpersamur3)— APK 内整机 iOS
- 定位:在未 root、未解锁的原厂安卓手机上以普通 app 形式运行 iOS;QEMU 作为 app 子进程模拟 XNU 内核;iOS 用户态进程通过"native EL0 engine"直接在手机 CPU 上执行(把每个 iOS 地址空间映射到辅助进程,syscall 与缺页陷入 QEMU);CPU 缺 ARMv8.2 特性时退回全 QEMU 仿真。 — [asoft-ios-android](https://github.com/alpersamur3/asoft-ios-android)
- 版本:iOS 16.7(最成熟,CPU 绘制)、iOS 26.6.2(研究预览,Metal 经 reims-vgpu + metal2vulkan 转 Vulkan,Adreno 用 Turnip;Mali/Xclipse/PowerVR 暂不支持)、watchOS 27.2。Apple ID 与 App Store 不可用。 — [asoft-ios-android](https://github.com/alpersamur3/asoft-ios-android)
- iOS 26 支持"Install an .ipa…"安装**已解密**的 ipa;README 明说 App Store 下载的是加密的,无法运行。MIT;APK 约 110MB;334 star、189 commits、102 个 open issue。 — [asoft-ios-android](https://github.com/alpersamur3/asoft-ios-android)

#### ios-sweet(dipa-studio)— 安卓手机裸机启动 iOS 16
- 把 Apple 开源 XNU(xnu-8796)移植到 Redmi Note 10 Pro(`sweet`,Snapdragon 732G),其上运行 iPhone X 的 iOS 16.7.16 (20H392) 用户态;自称"Experimental bring-up, not a usable phone OS";1.4k star、1.1k fork;MIT;状态日期 2026-10-18。 — [ios-sweet](https://github.com/dipa-studio/ios-sweet)
- 启动链:原厂 ABL → `fastboot boot` 裸机 shim → XNU → UFS 驱动 → HFS+ 根 → dyld/shared cache → launchd → backboardd/SpringBoard。可用:主屏、锁屏、控制中心、设置、触摸;不可用:Wi-Fi、蓝牙、蜂窝、音频、相机、GPU(纯 CPU 软件 CoreAnimation),启动约 4 分钟;AMFI/沙盒被放宽,无数据保护。 — [ios-sweet](https://github.com/dipa-studio/ios-sweet)
- 媒体报道(2026-10,仅搜索摘要):Android Authority、PhoneArena、Decrypt("Hackers Are Running Apple's iOS on Android Phones for the First Time")、Root-Nation 等;报道称已有 Redmi Note 12 Pro、LG V60、Redmi Note 12 4G、POCO X5 Pro 等 fork/移植;Snapdragon 732G 不具备 PAC,这正是选 iPhone X 用户态的原因。 — [Android Authority](https://androidauthority.com/ios-on-android-phones-3726001);[PhoneArena](https://www.phonearena.com/news/someone-successfully-booted-ios-on-an-android-device_id184233);[Decrypt](https://decrypt.co/381351/hackers-running-apple-ios-android-phones);[Root-Nation](https://root-nation.com/en/news-en/it-news-en/en-real-ios-16-now-boots-on-xiaomi-redmi-note-12-4g/)

### Inferences
- "arm64 裸跑 + seccomp 拦 syscall"在技术上与 ioswine 的自述一致(原生执行 + seccomp 兜底),但 ioswine 的主路径是**替换 libsystem_kernel**(在库层面把 Darwin 调用改成 Linux 调用),seccomp 只抓直接 `svc` 的漏网调用。聊天者描述的可能是同类的另一个未公开实现。
- "很简单"的只是执行层。ioswine 的自述表明真正的工作量在 Mach port/XPC、launchd 等服务替身、PAC 重签名、TLS 改写与 Metal;它目前只跑通一个开源 app 且不稳定。
- dipa-studio 同时是 ios-sweet(XNU 移植)与 ioswine 的所有者,且 ios-sweet 的 XNU 补丁被 asoft-ios(Windows)直接复用,这个账号是 2026 下半年这波项目的核心上游之一。
- 这批仓库多数带有明显的 AI 辅助开发痕迹(vphone-linux 的 commit 署名、xnuroid 的"Built with AI"),commit 数量大、迭代极快,但也意味着 README 的声明需要实机验证。

### Gaps
- 没有找到能在安卓上跑 PUBG Mobile、豆包等商业 iOS app 的公开项目或演示。
- 未搜索 Telegram、X/Twitter、Bilibili、酷安、看雪、Reddit(r/jailbreak、r/emulation、r/hackios)的原帖;ios-sweet README 提到一个 r/hackios 讨论串,未读。
- Android Authority / Decrypt 原文无法访问,开发者身份、Decrypt URL 中出现的"Calif.io"与该项目的关系未确认。
- 搜索结果中的"hakiOS"(airmore.ai 指南标题)与 ios-sweet 的关系未核实。

## 4. "Windows 跑 iOS / IPA"除 lubai 外还有哪些公开项目?

### Takeaway
公开且有源码的 Windows 方案目前都是**整机路线**:ASoftware iOS(QEMU TCG 跑 XNU + 真 iOS 16/26 用户态,原生 Windows,可装已解密 IPA)和 vphone-linux 的 WSL2 用法;用户态路线只有 ib-2-3-android 上游提到的 Windows JIT 构建(仅两款 UE3 游戏)。没有找到任何公开项目达到 lubai 所称的"任意 IPA 窗口化 + 120Hz"。

### Cited Findings
- ASoftware iOS(alpersamur3/asoft-ios):在 Windows 窗口中运行 iOS 的研究预览;QEMU `-M virt`(iOS 16)与 `-M vresearch`(iOS 26、watchOS/visionOS/tvOS 27.2);iOS 16 由 TCG 纯 CPU 仿真;内核是 Apple 开源 XNU + ios-sweet 补丁 + 自有的 QEMU 虚拟硬件补丁;用户态是 iPhone X 的未修改 iOS 16.7.16。134 star、476 commits;MIT(XNU 补丁为 APSL 2.0,QEMU fork `qemu-sptm` 为 GPL v2)。 — [asoft-ios](https://github.com/alpersamur3/asoft-ios)
- 要求:iOS 16 需 Win10 1903+/4 核/16GB,无需 GPU 与 WSL;iOS 26 需 8 逻辑核、Vulkan 1.2 + `VK_EXT_external_memory_host` 的 GPU(作者在 RTX 4080 上测试;Intel UHD 630 有未解决 issue)。 — [asoft-ios](https://github.com/alpersamur3/asoft-ios)
- 可用:锁屏/主屏、控制中心、设置、Safari 打开真实网页、**安装 .ipa(必须已解密)**、快照快速启动;不可用:声音、App Store、Apple ID 服务。README 承认比真机慢,未给 fps;一个 QEMU 补丁把窗口刷新限制为最多每 30ms 一次(约 33fps 上限)。 — [asoft-ios](https://github.com/alpersamur3/asoft-ios)
- 安装耗时:iOS 16 约 1 小时,iOS 26 约 2–3 小时(作者的 i7-13700HX);发布包为未签名 exe,可能被杀软误报。README 中出现的日期:2026-10-21、2026-11-01,版本 0.3.0/0.3.1。 — [asoft-ios](https://github.com/alpersamur3/asoft-ios)
- vphone-linux 官方支持 Windows 11 经 WSL2 启动(lavapipe);社区脚本 vphone-win 实测正常启动约 7 分钟。 — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux);[vphone-win](https://github.com/Rin-ot/vphone-win)
- ib-2-3-android README 称其 Windows 构建用 JIT 翻译 arm64 代码,但只针对 IB2/IB3。 — [ib-2-3-android](https://github.com/jelqedagain/ib-2-3-android)
- 老牌 HLE 项目 touchHLE 仍只覆盖 iPhone OS 3.2 / iOS 4.0 时代的应用。(仅搜索摘要) — [Wikipedia: touchHLE](https://en.wikipedia.org/wiki/TouchHLE)

### Inferences
- lubai 自称的"120Hz 稳定"与公开整机方案(asoft-ios 刷新上限约 33fps、vphone-linux x86 上 app 冷启动 20 秒)差距悬殊。若属实,只能是用户态 + JIT/AOT 翻译(类似 x86Sim 的 dynarmic 思路搬到 Windows),而不是整机仿真。
- x86Sim 证明"Darling 式系统层 + arm64→x86-64 翻译 + metal2vulkan + Apple 真框架"在 x86-64 上是可行组合;把同一思路从 Simulator 运行时换成设备版 IPA + IPSW 的 dyld shared cache,并把宿主从 Linux 换成 Windows,是 lubai 项目的一个合理实现猜测,但没有任何来源证实。

### Gaps
- 未找到原生 Windows 上以用户态方式运行通用 IPA 的任何开源项目。
- 未核实 asoft-ios 的 release 日期与实际可用性。

## 5. 路线难易、FairPlay 加密 IPA、反作弊与封号:知情者怎么说?

### Takeaway
所有公开项目的 README 都一致要求**已解密(cryptid=0)的 IPA**,App Store 直接下载的加密包一律不能跑,且没有任何项目提供解密;关于"哪条路线更容易"以及 PUBG Mobile 类游戏的反作弊/封号,**没有找到任何有来源的知情讨论**,只能从各项目的完成度做推断。

### Cited Findings
- ioswine:需要"你有权运行的未加密 .ipa"。 — [ioswine](https://github.com/dipa-studio/ioswine)
- asoft-ios-android:App Store 下载是加密的,无法运行,只接受解密后的 ipa。 — [asoft-ios-android](https://github.com/alpersamur3/asoft-ios-android)
- asoft-ios(Windows):安装的 ipa 必须已解密;App Store 与 Apple ID 服务不可用。 — [asoft-ios](https://github.com/alpersamur3/asoft-ios)
- xnuroid:"never removes protection; the executable must already be readable";辅助 app 检查每个二进制的 `cryptid`,仍受保护则拒绝。 — [xnuroid](https://github.com/tanosshi/xnuroid)
- x86Sim:App Store 下载的应用不能运行。 — [x86Sim](https://github.com/x86sim/x86sim)
- ios-android-runtime:App Store 加密与 Apple 托管服务明确不在范围内。 — [ios-android-runtime](https://github.com/Kreijstal/ios-android-runtime)
- lubai 自己承认 Apple 支付"应该是成不了了"。(仅搜索摘要) — [大佬说](https://www.locdd.com/t/topic/116777)
- 一篇分析博文(搜索摘要,发布时间约早于调研 240 天)认为安卓跑 iOS app 需要:Linux 上的 Mach-O loader、BSD→Linux syscall 翻译层、Darwin libc 重实现、Mach port 模拟层等;并指出翻译层要么完全忽略代码签名,要么重实现 Apple 的签名校验,而后者无法合法随第三方产品分发。(仅搜索摘要,原文无法访问) — [debtman.dev](https://debtman.dev/blog/why-ios-apps-cant-run-on-android)
- 历史先例:哥伦比亚大学 2014 年的 Cider/Cycada 在安卓内核上运行 iOS 二进制,从未公开发布。(仅搜索摘要) — [Wikipedia: Cycada](https://en.wikipedia.org/wiki/Cycada_(compatibility_layer));[Cider 论文](https://www.cs.columbia.edu/~alduaij/pubs/cider-asplos2014.pdf)
- 安全性旁证:ios-sweet 为了能启动,把 AMFI 与沙盒设为 permissive、AppleKeyStore 用桩实现、无数据保护,README 警告不要存放个人数据;ioswine 警告"以 root 运行大量逆向出来的系统代码",建议用备用机。 — [ios-sweet](https://github.com/dipa-studio/ios-sweet);[ioswine](https://github.com/dipa-studio/ioswine)

### Inferences
- **整机路线(跑真固件)在"兼容性"上更省事**:内核、launchd、所有守护进程、框架都是 Apple 原装,不用逐个 app 适配,这与聊天中"直接跑 iOS 固件理论上更简单"的说法相符。公开证据:vphone-linux 与 asoft-ios 都已到主屏幕并能装 IPA,而用户态的 ioswine 只跑通一个 app。代价是性能(x86 上 TCG 全系统仿真很慢)和体积(几十 GB)。
- **用户态路线在"性能与集成度"上更好**(原生窗口、接近原生速度),但要自己替身内核 ABI 与一批系统服务,需逐 app 适配——与 lubai"只适配了几个应用"的自述一致。
- "只有指令执行层和部分直通组件依赖平台"的可移植性说法,与公开项目的分层吻合:ib-2-3-android 在安卓原生执行、Windows 用 JIT;ios-android-runtime 在 x86 Linux 换成 qemu-user;图形层统一经 metal2vulkan 落到 Vulkan。
- 关于 PUBG Mobile 等:这些环境普遍没有 AMFI/沙盒/代码签名强制,没有 Secure Enclave、DeviceCheck/App Attest 等 Apple 设备证明服务,且 Apple ID 不可用,理论上极易被越狱/环境检测识别;登录页能显示不代表能通过完整性校验。封号风险属合理担忧,但**这是我的推断,没有找到任何来源讨论实际封号案例**。

### Gaps
- 没有找到有名有姓的知情者(如 Asahi、Darling、Corellium 相关开发者)对"哪条路线更容易"的公开评论。
- 没有找到任何关于在这些环境中运行 PUBG Mobile 的反作弊检测、越狱检测或封号的讨论或案例。
- 没有找到关于在这些环境中解密 FairPlay 的讨论;所有项目都把解密排除在范围之外。
- 中文技术社区(V2EX、看雪、52pojie、知乎、Bilibili)与中文媒体(IT之家、少数派、机核)对这一波项目的报道未搜索到;IT之家仅命中反方向的"Husk 2.0 让 iPhone 运行 Android 游戏"报道。 — [凤凰网转载 IT之家](https://tech.ifeng.com/c/8xKQhVuFpya)

## 附:项目速查表(全部为 README 自述,未独立验证)

| 项目 | 路线 | 宿主 | 是否用 Apple 真框架 | Metal 处理 | 开源 | 关键日期 | 成熟度 |
|---|---|---|---|---|---|---|---|
| lubai "windows运行iPA" | 用户态 IPA + arm64→x86-64 转译(自述) | Windows x86-64 | 未知 | 未知 | 未发布 | 日期未确认 | 仅截图与自述 |
| [vphone-linux](https://github.com/YahiaAngelo/vphone-linux) | 整机(QEMU,真 IPSW) | x86-64 Linux(TCG)/ Apple Silicon Linux(KVM)/ WSL2 | 是(完整 iOS) | reims-vgpu + metal2vulkan | MIT 胶水 | iOS 27 支持 2026-10-28 合并 | iOS 27.0.1/27.1 到主屏 |
| [x86Sim](https://github.com/x86sim/x86sim) | Simulator 运行时 + Darling + dynarmic | x86-64 Linux | 是(Simulator 运行时) | metal2vulkan | GPL-3.0+ | 2026,默认 iOS 27.2 | 预发布,不跑 App Store 包 |
| [asoft-ios](https://github.com/alpersamur3/asoft-ios) | 整机(QEMU TCG + 开源 XNU) | Windows 10/11 | 是 | iOS 26 经 Vulkan | MIT | 2026-10~11,v0.3.1 | 研究预览,可装解密 IPA |
| [asoft-ios-android](https://github.com/alpersamur3/asoft-ios-android) | APK 内 QEMU + 原生 EL0 引擎 | 安卓 10+,免 root | 是 | reims-vgpu + metal2vulkan + Turnip | MIT | 2026 | iOS 16 较成熟 |
| [ioswine](https://github.com/dipa-studio/ioswine) | Wine 式用户态,seccomp 兜底 | root 安卓,需 PAC | 是(IPSW 的 shared cache) | 暂 CPU;Vulkan 路径未接通 | 源码公开(许可证未见) | 2026 | 仅 Aidoku |
| [ios-sweet](https://github.com/dipa-studio/ios-sweet) | 安卓手机裸机移植 XNU | Redmi Note 10 Pro | 是(iOS 16.7.16) | 无 GPU,CPU 渲染 | MIT | 状态 2026-10-18 | 能到主屏,不可日用 |
| [ib-2-3-android](https://github.com/jelqedagain/ib-2-3-android) | 自写框架 HLE | 安卓原生 / Windows JIT | 否 | OpenGL ES | MIT | 2026-09-29 ~ 10-19 | 仅 IB2/IB3 |
| [xnuroid](https://github.com/tanosshi/xnuroid) | 自写框架 HLE | 安卓 arm64 | 否 | Metal→GLES 3.2 | MIT | 2026-10 | 单游戏 PoC |
