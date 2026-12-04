# 在 Windows（x86-64 与 Windows on ARM）上执行 iOS arm64 代码与图形的技术积木（截至 2026-12）

> 调研日期：2026-12-04。
> **方法说明与可信度标注**：本次会话的网络白名单拦截了 learn.microsoft.com、devblogs.microsoft.com、phoronix.com、originhq.com、yuzu-mirror.github.io 等主机（DNS 解析失败），yuzu 镜像的 GitHub 源码页返回 HTTP 451。因此下列多数事实来自**搜索引擎对这些页面的摘要**而非逐页通读；能直接抓取的只有 github.com 上的 darlinghq/indium、azahar-emu/dynarmic、ChefKissInc/QEMUAppleSilicon。凡标注「（摘要）」者为搜索摘要级证据；标注「（背景知识，未在本次会话核实）」者一律放在 Inferences / Gaps，不应当作已引证事实使用。
> 「Cited Findings」中每条均带 URL；没有 URL 的内容都在 Inferences / Gaps。

---

## 1. 可嵌入的 ARM64→x86-64 用户态翻译器 / JIT（及方向相反、不可用的项目）

### Takeaway
在 x86-64 Windows 上跑 iOS arm64 代码，现实可嵌入的候选只有 **dynarmic（0BSD，A64→x86-64/AArch64，Windows 原生支持）**、**QEMU TCG 系（Unicorn / libTCG，GPL）** 与 **Ryujinx ARMeilleure（C#/.NET）**；FEX、Box64、hangover、Prism/xtajit、Rosetta 全部是 x86→ARM 方向，帮不上 CPU 翻译的忙。本次没有找到任何一份可信的「各方案占原生性能百分比」的受控基准，所有性能数字都只能当轶事。

### Cited Findings

**dynarmic**
- README（azahar-emu 分支）列出的 guest 架构：ARMv3/v4/v4T/v5TE/v6K/v6T2/v7A、「32-bit v8」和「64-bit v8」；host 架构为 x86-64 与 AArch64，并声明「没有支持任何 32 位 host 的计划」 — [azahar-emu/dynarmic](https://github.com/azahar-emu/dynarmic)
- 同一 README：原生支持 Windows、macOS、Linux、FreeBSD、OpenBSD、NetBSD、Android；许可证 0BSD（捆绑 biscuit、catch、fmt、mcl/oaknut、robin-map、xbyak、zydis 等各自许可证的第三方库） — [azahar-emu/dynarmic](https://github.com/azahar-emu/dynarmic)
- 同一 README 的已知限制：只模拟用户态；FPSR 状态是近似的；部分未对齐 load/store 不会 trap；exclusive monitor 行为可能与真实硬件不一致；「未做形式化验证，也未做安全评估」；「为了速度，省略了一些不常被依赖的行为」。设计特性：JIT、C++20、可插桩、可注入代码、**自带内存系统由嵌入方提供**（bring-your-own memory） — [azahar-emu/dynarmic](https://github.com/azahar-emu/dynarmic)
- README **未提及** pointer authentication（PAC）支持与否 — [azahar-emu/dynarmic](https://github.com/azahar-emu/dynarmic)
- dynarmic v6.7.0 起 `fastmem_pointer` 允许为 nullptr（fastmem arena 处理方式变更，不向后兼容）（摘要） — [gitea 镜像 ywhb/dynarmic](https://gitea.com/ywhb/dynarmic)
- 存在 Vita3K 自己维护的 dynarmic 分支，以及带 Windows MSVC 构建修复的 Rust 绑定 `dynarmic-sys-mythrax`（摘要） — [Vita3K/dynarmic](https://www.github.com/Vita3K/dynarmic)；[dynarmic-sys-mythrax 0.2.8](https://docs.rs/crate/dynarmic-sys-mythrax/0.2.8)
- touchHLE 用 dynarmic 作 CPU 后端，但只跑 32 位：其 README 把 64-bit iOS 列为「Never」目标，FAQ 称代码处处假设 32 位、同时支持 32/64 位会让很多事情变复杂；模拟 CPU 只执行 App 二进制和少量库（其余为 HLE）（摘要） — [touchHLE FAQ](https://touchhle.org/faq.html)；[touchHLE releases](https://github.com/hikari-no-yume/touchHLE/releases)
- touchHLE 最新稳定版据 HandWiki 为 0.2.3（2026-01-02）；未发现任何 2026 年官方版本加入 arm64 支持（摘要，二手来源） — [HandWiki: touchHLE](https://handwiki.org/wiki/Software:TouchHLE)

**QEMU TCG / Unicorn**
- 一份 2021-03 的论坛非正式基准：dynarmic 比原生慢 52×–500×，Unicorn 比原生慢 18×–195×（单一负载、发帖人自己也表示意外，**不可当定论**）（摘要） — [GBAtemp: How fast are CPU emulators](https://gbatemp.net/threads/how-fast-are-cpu-emulators.584147/)
- Unicorn 用户报告：64×64 矩阵乘法 Unicorn 平均 0.618 s，QEMU 0.028 s（约 22× 差距）；发帖人怀疑 Unicorn 的翻译缓存没生效，并指出 Unicorn 基于较旧的 QEMU/TCG（摘要） — [unicorn-engine discussion #2278](https://github-users.yhajoa.workers.dev/unicorn-engine/unicorn/discussions/2278)
- 一篇 arXiv 论文指出 TCG 的中间表示方案增加了翻译管线步骤、降低性能；其「不经 IR」的原型最高比 QEMU TCG 快 35×（摘要） — [arXiv 2501.03427](https://arxiv.org/pdf/2501.03427)
- 已有先例 `aah`：用 unicorn + libffi 在 x86_64 macOS 上运行 iOS arm64 二进制（摘要中仅一句提及，未核实其完成度） — [emulation.gametechwiki: iOS emulators](https://emulation.gametechwiki.com/index.php/iOS_emulators)

**Ryujinx ARMeilleure / Switch 模拟器（最接近的架构先例）**
- ARMeilleure 是 Ryujinx 自研 JIT，把 ARM64（及 ARM32）guest 代码运行时翻译成 x86-64 或 ARM64 host 代码（摘要，来自第三方镜像文档而非官方） — [mirror-ryujinx: ARMeilleure](https://www.mintlify.com/yakushabb/mirror-ryujinx/architecture/armeilleure)
- Ryujinx 于 2024-10-01 停止开发，由 ryujinx-mirror、Ryubing 等分支延续，仍提供 Windows/macOS/Linux 构建（摘要） — [Ryubing 快照](https://lavaforge.org/preserve-emulation/Ryubing)
- yuzu 的 NCE（Native Code Execution）后端：在 ARM64 Android/Linux 上**直接原生执行** Switch 的 arm64 游戏代码而不经重编译器；由 GPUCode 与 byte[] 在 Skyline 的做法基础上实现；官方称帧率通常提升 20–100%；并非所有游戏可用（摘要） — [yuzu Progress Report Nov 2023](https://yuzu-mirror.github.io/entry/yuzu-progress-report-nov-2023)；[HotHardware](https://hothardware.com/news/yuzu-emulator-nce-boost)
- NCE 的实现提交新增 `arm/nce` 目录（`arm_nce.cpp`、`patch.cpp`、汇编文件），线程开始运行时把 guest 的 `tpidrro_el0` 值复制进每线程参数，并从 guest 上下文暴露 SVC 号（摘要） — [yuzu commit 9f91ba1（镜像）](https://git.morozoff.pro/aiden/yuzu/commit/9f91ba1f7357c61dd2c7c3b437ea203d467fd400)
- yuzu 分支 Citron 的 NCE patcher 头文件声明了：写入 load/save context、lock/unlock context、按模块目标标签与 SVC ID 写入 **SVC trampoline**，以及 **MRS handler**；指令定义里有 `TpidrEl0 = 0x5E82`、`TpidrroEl0 = 0x5E83`，SVC 立即数从指令字中解码（摘要） — [Citron patcher.h](https://sillymon.ch/cgit/Citron/tree/src/core/arm/nce/patcher.h?h=master)；[Citron instructions.h](https://sillymon.ch/cgit/Citron/tree/src/core/arm/nce/instructions.h?h=master)
- Skyline（Android 上的 Switch 模拟器）已于 2023 年停止开发（摘要） — [emulation.gametechwiki: Skyline](https://emulation.gametechwiki.com/index.php/Skyline)

**方向相反的项目（确认）**
- Hangover 是「Wine + FEX/Box64」组合，用于在 **ARM64 Linux 上运行 x86 Windows 程序**；Hangover 11.0（2026-01）因 FEX、Box64 更优而移除了 QEMU 支持，相对上游 Wine 只剩约十个补丁（摘要） — [Phoronix: Hangover 11.0](https://phoronix.com/news/hangover-11.0-released)；[AndreRH/hangover](https://github.com/AndreRH/hangover)
- FEX 2608（2026-08）加入混合 WoW64/ARM64EC 处理；FEX 2607（2026-07）修复 Arm64ec Proton 下的若干游戏——均为「x86_64 二进制跑在 ARM64 上」方向（摘要） — [Phoronix: FEX 2608](https://phoronix.com/news/FEX-2608-Released)；[FEX-Emu/FEX](https://github.com/FEX-Emu/FEX)
- 2026-09 有 ReactOS 开发者把实验性 ReactOS ARM64 构建与 FEX 配对来跑 x64 程序（摘要） — [Phoronix: ReactOS FEX](https://phoronix.com/news/ReactOS-FEX-ARM64-Stacking)

**完整系统模拟路线（参照）**
- ChefKiss Inferno（原 QEMUAppleSilicon）是提供 Apple ARM 设备 guest 的 QEMU 衍生品，仓库 topics 指向 iPhone 11 / t8030 / SEP / SpringBoard；GitHub 仓库于 **2026-11-01 被所有者归档**并迁往 git.chefkiss.dev；许可证为 GPL-3.0（项目自有代码 AGPL-3.0） — [ChefKissInc/QEMUAppleSilicon](https://github.com/ChefKissInc/QEMUAppleSilicon)
- NixOS wiki 称该项目支持模拟 iPhone 11 + iOS 14.0 beta 5；HN 帖称 ChefKiss 团队已让 iPhone 11 在 QEMU 中一路启动到 SpringBoard（iOS 14 + sepOS）（摘要） — [NixOS wiki: iOS Emulation](https://wiki.nixos.org/wiki/IOS_Emulation)；[HN 44258670](https://hn.svelte.dev/item/44258670)
- eShard 2025 年基于 qemu-t8030 分支的文章：SpringBoard 能启动但黑屏、打开 App 会崩，并讨论了「要不要 Metal」的取舍（摘要） — [eShard: Emulating iOS 14 with QEMU part 2](https://www.eshard.com/blog/emulating-ios-14-with-qemu-part2)

### Inferences
- **许可证是硬约束**：dynarmic 的 0BSD 可随意静态链接进闭源/任意许可证项目；QEMU/Unicorn/libTCG 系是 GPL，Inferno 是 GPL-3.0/AGPL-3.0，嵌入后整体受传染。若项目希望宽松许可证，dynarmic 几乎是唯一的现成 JIT。
- **dynarmic 的「bring-your-own memory」+ fastmem 模型**与「HLE 式 iOS 用户态运行时」契合：嵌入方控制地址空间布局、把 `svc` 当回调处理——这正是 Switch 模拟器在 x86-64 Windows 上的结构（arm64 用户态代码 + HLE 内核）。
- 论坛基准里「dynarmic 比 Unicorn 慢」与业界共识（dynarmic 是为全速游戏模拟设计的优化 JIT，Unicorn 每次进出有很重的 hook/上下文开销）相矛盾，该基准很可能测的是极短代码片段的启动/回调开销而非稳态吞吐；**不要据此选型**，应自己用 iOS 典型负载（objc_msgSend 密集、NEON 密集）跑基准。
- 「JIT 约为原生 30–70%、解释器约 1–5%」这类常见说法（背景知识，未在本次会话核实）本次没有找到可引用的来源，只能作为量级预期。
- NCE 是 WoA 路线的直接蓝本：它证明「同架构原生执行 + 把 `svc` 和 TLS 寄存器访问静态改写成跳板」在工程上可行，且收益可观（官方说 20–100%）。

### Gaps
- **没有找到 dynarmic A64 对 ARMv8.3 PAC 指令（PACIA/AUTIA/BLRAA/RETAB 等）的支持状态**；README 未提。需要读 `src/dynarmic/frontend/A64/translate/impl/` 源码确认。
- dynarmic 上游仓库归属（merryhime/dynarmic 在 2024 年 yuzu 下架事件后的状态、哪个分支算「主线」）本次未核实；Eden/suyu/Citron 各自带的 dynarmic 版本差异未知。
- 没有找到 dynarmic / ARMeilleure / QEMU TCG 在同一负载上的受控对比，也没有「占原生百分比」的可信数字。
- 没有找到 libTCG 独立库化分支的现状与 Windows 可用性资料。
- Rosetta、Microsoft Prism/xtajit 方向（x86→ARM）本次未取得可引用来源，按背景知识两者均为 x86→ARM 且不可嵌入第三方进程做反向翻译（未核实）。
- vita3k 使用 dynarmic 仅由「Vita3K/dynarmic 分支存在」间接印证，未读其文档。
- Ryujinx 在 macOS 上用 Apple Hypervisor.framework 原生执行 guest 的做法：搜索未返回相关结果，未能引证。

---

## 2. iOS 二进制的特殊问题（PAC、页大小、TLS、sysreg、Mach-O/dyld、JIT、内存序、SIMD）

### Takeaway
最硬的两个结构性问题是 **TPIDRRO_EL0（Darwin 用它放线程 TSD 基址，而 Windows 用它放 CPU 号且用户态不可写）** 和 **dyld shared cache（App 依赖的系统 framework 只存在于 IPSW 里的缓存中）**；页大小（16K→4K）是「容易的方向」，Windows 的 64K 分配粒度可用 placeholder API 绕开。第三方 iOS App 基本不能自行 JIT，自修改代码不是普遍问题。

### Cited Findings
- Windows ARM64 ABI：x18 是保留的平台寄存器——内核态指向当前处理器的 KPCR，**用户态指向 TEB**（摘要，微软官方文档） — [Overview of ARM64 ABI conventions](https://learn.microsoft.com/cpp/build/arm64-windows-abi-conventions)
- 同一文档：`TPIDR_EL0` 为「Reserved」，`TPIDRRO_EL0`「包含当前处理器的 CPU 号」，`TPIDR_EL1` 指向 KPCR（摘要） — [Overview of ARM64 ABI conventions](https://learn.microsoft.com/cpp/build/arm64-windows-abi-conventions)
- dav1d 的合并请求说明：x18 在 **Windows 和 Darwin 上都是保留寄存器、用户代码不应修改**，在 Linux 上则是自由寄存器（摘要） — [dav1d MR !986](https://code.videolan.org/videolan/dav1d/-/merge_requests/986)
- Wine 的改动记录：在 Apple Silicon 上，x18 会在 CPU 首次执行新代码页时被清零，TPIDR_EL0 会在 macOS 递送信号时被重置（摘要） — [wine-gitlab 邮件列表](https://list.winehq.org/hyperkitty/list/wine-gitlab@list.winehq.org/thread/KFIKY4FPELQQMU45N65AJ4IETWPSZIN7/)
- Phoronix（FEX 2611，2026-11）：Linux 上 TPIDRRO_EL0 恒为 0，而 **Windows on ARM 与 macOS 用它保存当前 CPU 核心索引**；FEX 在等 Linux 内核对齐该行为，Will Deacon 则表示这样用会妨碍该寄存器将来的其他用途（摘要） — [Phoronix: FEX 2611](https://phoronix.com/news/FEX-2611-Released)
- Windows 地址空间分配粒度是 64KB 而页是 4KB；历史原因追溯到 Alpha AXP 上 DLL 重定位的 fixup 成本（摘要） — [The Old New Thing: Why is address space allocation granularity 64KB?](https://devblogs.microsoft.com/oldnewthing/20031008-00/?p=42223/)
- Windows 10 1803 引入 virtual memory placeholder：可用 `VirtualFree(MEM_PRESERVE_PLACEHOLDER)` 拆分保留区，再用 `MapViewOfFile3` / `VirtualAlloc2` 加 `MEM_REPLACE_PLACEHOLDER` 精确替换；替换必须与 placeholder 的位置和大小完全一致（摘要） — [The Old New Thing 2024-02-01](https://devblogs.microsoft.com/oldnewthing/20240201-00/?p=109346)；[VirtualAlloc2 文档](https://learn.microsoft.com/windows/win32/api/memoryapi/nf-memoryapi-virtualalloc2)
- Wine 邮件列表的补丁/bug 报告称：带 `MEM_REPLACE_PLACEHOLDER` 时，Offset 与 BaseAddress **只需页对齐（4K），不再要求 64K 对齐**（社区观察到的行为，官方文档未明说）（摘要） — [wine-gitlab 邮件列表 / bug 56161](https://list.winehq.org/mailman3/hyperkitty/list/wine-gitlab@winehq.org/message/SEH65HYL4IHIHMOVDZ5C53ZYYQ7R35ZI)
- Windows 上的 PAC：微软 2022 年宣布 Windows 11 利用 Snapdragon 8cx Gen 3 的硬件为**返回地址**生成并校验 PAC（摘要） — [Windows Experience Blog, MWC 2022](https://blogs.windows.com/windowsexperience/2022/02/28/mwc-2022-the-next-microsoft-pluton-device-pac-technology/)
- Origin HQ（2025-10，第三方研究）：在 Windows 11 24H2/25H2 预览构建上，用户态 PAC 受特性开关 `Feature_Pointer_Auth_User__private_featureState` 控制；启用后每个用户态进程无条件 opt-in；Windows 目前只对「instruction pointers」使用 PAC（摘要；预览构建信息，现状可能已变） — [Origin HQ: Windows ARM64 Internals – Deconstructing Pointer Authentication](https://www.originhq.com/research/windows-arm64-internals-deconstructing-pointer-authentication)
- Raymond Chen：用户态代码不能直接读 PAC 密钥寄存器，只能请求用它对指针编码/解码（摘要） — [The Old New Thing 2022-08-19](https://devblogs.microsoft.com/oldnewthing/20220819-00/?p=107020)
- Qualcomm 文档称 Snapdragon X 符合 ARMv8.7-A；Wikipedia 称第一代 Oryon 实现 ARMv8.7-A；有分析称 Oryon 不支持 SVE/SVE2（摘要） — [Qualcomm 架构文档](https://docs.qualcomm.com/doc/80-78185-2/topic/architecture.html)；[Wikipedia: Oryon](https://en.wikipedia.org/wiki/Oryon)；[hwcooling: Oryon 架构分析](https://www.hwcooling.net/en/oryon-arm-core-in-snapdragon-x-cpus-architecture-analysis/)
- iOS 上的 JIT 限制：普通 App 需要 `dynamic-codesigning` entitlement 才能 JIT，Apple 只把它授予需要 JavaScriptCore 高性能层级的系统进程；内核仅在进程持有该 entitlement 且传 `MAP_JIT` 时允许这类映射（摘要，二手技术文章） — [Jailed Just-in-Time Compilation on iOS](https://hacklines.com/en/editions/171078/click)
- Apple 开发者论坛回复：iOS 不允许普通 App 运行时生成代码，已知例外只有第三方浏览器；Apple DTS 建议把相关工具移植到 iOS 时关闭 JIT（摘要） — [Apple Developer Forums 858626](https://developer.apple.com/forums/thread/858626)；[Apple Developer Forums 759238](https://developer.apple.com/forums/thread/759238)
- WebKit 的 WebContent 进程有独立的 entitlements 文件（即 JIT 发生在独立进程中） — [WebContent-iOS.entitlements（Apple 开源）](https://opensource.apple.com/source/WebKit2/WebKit2-7601.3.9/Configurations/WebContent-iOS.entitlements.auto.html)
- Darling 文档：Mach 系统调用使用**负的系统调用号**，Linux 上不存在，主要由用户态内核服务器 darlingserver 实现（它接管了旧内核模块的工作）（摘要） — [Darling docs: System call emulation](https://docs.darlinghq.org/internals/basics/system-call-emulation.html)；[Darling docs: Mach ports](https://docs.darlinghq.org/internals/macos-specifics/mach-ports.html)
- Darling 2023 Q2 进度报告把 arm64 Linux（以 Apple Silicon 设备为主要目标）列为目标；Phoronix 另报道 Darling 已推出初步 ARM64 支持（该报道在搜索结果中无日期）（摘要） — [Darling Progress Report Q2 2023](https://blog.darlinghq.org/2023/08/21/progress-report-q2-2023)；[Phoronix: Darling Using AI](https://phoronix.com/news/Darling-Using-AI-macOS-Linux)
- Cycada（原 Cider，Columbia）：让 Android 内核为线程采用「persona」来模仿 iOS 的二进制接口以运行未修改的 iOS 二进制；引入 **diplomatic functions**（让外来 App 调用本地库以触达专有接口）和编译期代码适配；2017 年的后续论文为 GLES 差异新增三种兼容机制（摘要） — [Cycada 项目页](https://systems.cs.columbia.edu/projects/cycada)；[Cider ASPLOS 2014](https://www.cs.columbia.edu/~alduaij/pubs/cider-asplos2014.pdf)；[Cycada graphics, Middleware 2017](https://www.cs.columbia.edu/~alduaij/pubs/cycada-graphics-middleware.pdf)
- ipasim：面向 Windows 的 iOS 模拟器（MIT），由编译期 HeadersAnalyzer、IpaSimulator 本体、以及移植到 Windows 的 Apple Objective-C runtime 三部分组成；一份 wiki 称它借助微软 WinObjC；只能跑非常基础的 App，最后一次推送已超过两年（摘要） — [ipasimulator/ipasim](https://github.com/ipasimulator/ipasim)；[emulation.gametechwiki: iOS emulators](https://emulation.gametechwiki.com/index.php/iOS_emulators)
- 微软 WinObjC（为 Visual Studio 提供 Objective-C 环境与 iOS API 支持）仓库已于 **2025-05-28 归档**为只读（摘要） — [microsoft/WinObjC](https://github.com/microsoft/WinObjC)

### Inferences
- **TLS 是原生执行路线的头号障碍**：Darwin arm64 的线程 TSD 基址放在 TPIDRRO_EL0（低位复用为 CPU 号）（背景知识，未在本次会话核实），libpthread / objc / `os_unfair_lock` 等的内联快路径直接 `mrs xN, tpidrro_el0`。Windows 把该寄存器用作 CPU 号且 EL0 不可写，所以在 WoA 上原生执行时每一处 `mrs tpidrro_el0` 都必须改写（NCE 式 MRS handler 跳板）或靠 WHP 虚拟机自己掌控 EL0 可见的寄存器。在 JIT 路线里这只是一个回调，没有难度。
- **x18 两边都保留是利好但不完整**：iOS 代码不会用 x18，所以 Windows 的 TEB 指针不会被 guest 破坏，宿主回调可以直接跑；但反过来 Darwin 并不保证 x18 的值，iOS 代码也不依赖它，故无冲突。
- **页大小**：iOS arm64 二进制按 16K 对齐段，16K 是 4K 的整数倍，段保护边界在 4K 主机上都能精确表达——这是容易的方向（反方向——Asahi 上 16K 内核跑 4K 程序——才是难题）。风险只在于 guest 代码通过 `vm_page_size`/`getpagesize` 得到的值：HLE 层应继续报告 16K 并让 `mmap`/`vm_allocate` 按 16K 取整。Windows 侧用 placeholder 预留整块 guest 地址空间再按 4K/16K 切分，可绕开 64K 粒度。
- **arm64e/PAC**：App Store 的第三方 App 以普通 arm64（非 arm64e）切片发布（背景知识，未核实），PAC 主要出现在系统库（shared cache 是 arm64e）。因此「只跑 App 二进制 + 自己重写系统库（HLE）」的路线基本可以回避 PAC；而「加载真实 iOS shared cache」的路线必须完整处理 PAC：JIT 中可把 PAC/AUT 实现为 no-op 或软件 QARMA；WoA 原生执行则受制于 Windows 是否在用户态启用了全部密钥（见上，证据显示 Windows 只用于返回地址且曾受特性开关控制），且密钥由 Windows 管理、不可由用户态设定——与 Darwin 的 A/B 密钥、带 diversifier 的签名指针语义不兼容，需当作高风险项。
- **内存序**：ARM（弱序）→ x86（TSO）是容易方向——x86 的每次普通 load/store 都满足 ARM 代码能合法依赖的任何顺序，无需像 x86→ARM 那样到处插屏障或依赖硬件 TSO 位；只需把 LL/SC（LDXR/STXR）与 LSE 原子指令映射到 `lock cmpxchg` 等，注意 LL/SC→CAS 的 ABA 语义差异（dynarmic README 也承认 exclusive monitor 行为与硬件不完全一致）。此条为推理，未找到专门来源。
- **NEON→SSE/AVX**：128 位 NEON 与 SSE 寄存器宽度一致，多数整数/浮点向量运算有直接对应；难点是饱和/舍入移位、`TBL/TBX`、多项式乘法、FP 异常与 NaN 传播的精确语义（dynarmic 声明 FPSR 仅近似）。Oryon 无 SVE 无关紧要，因为 iOS App 也不使用 SVE（背景知识）。
- **Mach-O/dyld/shared cache**：两种策略——(a) HLE：自己写 Mach-O 加载器 + chained fixups 解析器，用宿主原生代码重新实现 App 导入的 framework（touchHLE、ipasim/WinObjC 的做法，覆盖面是无底洞）；(b) LLE：从 IPSW 提取 shared cache，在 guest 内运行真实的 dyld/libSystem/Foundation/UIKit，只在 `libsystem_kernel` 的 syscall/Mach trap 边界与 IOKit user client 处截断（Darling 的做法，工作量转移到 XNU 语义 + 数百个 Mach 服务守护进程）。ipasim 和 WinObjC 的停滞是 (a) 路线在现代 iOS 上难以为继的旁证。
- **自修改/JIT 代码**：由于第三方 App 拿不到 `dynamic-codesigning`，App 进程内几乎不存在运行时生成代码；JavaScriptCore 在 App 进程内只跑解释器，WKWebView 的 JIT 在独立 WebContent 进程。翻译器因此可以激进地做 AOT/持久化翻译缓存，代码页写保护失效只需兜底实现。

### Gaps
- 未取得 Apple 关于 commpage（`_COMM_PAGE_*` 固定地址）、Apple 专有 sysreg（如 `S3_x` 系列、APRR/SPRR、`ACTLR_EL1.TSO`）在用户态可见范围的一手来源；按背景知识第三方 App 代码基本不直接读 Apple 私有 sysreg，但系统库会读 commpage——需自行核实。
- 未找到「16K 对齐 Mach-O 在 4K 页主机上加载」的公开踩坑记录（Darling arm64 端口本应有，但其 2026 状态未查到）。
- 未找到 chained fixups（`LC_DYLD_CHAINED_FIXUPS`）与 shared cache 提取工具链（如 ipsw、dyld-shared-cache-extractor）的引证；属本领域常识但本次未核实。
- 未核实「App Store 第三方 App 为 arm64 而非 arm64e」这一关键前提的当前（iOS 26 时代）状态。
- Windows 用户态 PAC 在 2026 年正式版上的启用状态、启用了哪些密钥、Snapdragon X 上是否默认开启——仅有 2025-10 第三方文章，且该页本次无法直接打开。
- Objective-C/Swift runtime：未取得专门资料；LLE 路线下它们就是 shared cache 里的普通 arm64(e) 代码，HLE 路线下需移植开源的 objc4 / swift runtime（ipasim 已示范前者）。

---

## 3. Windows on ARM（Snapdragon X）：能否不翻译、原生执行 iOS arm64 代码？

### Takeaway
原理上可行且有 yuzu NCE 这一强先例，但 Windows 缺少 seccomp/SUD 式的 syscall 拦截，现实选项只有三类：**静态/加载期改写 `svc` 与 `mrs tpidrro_el0`**（NCE 模式）、**替换 `libsystem_kernel.dylib`**（Darling 模式）、或 **把 guest 用户态放进 WHP 轻量虚拟机**（gVisor-KVM 模式；WHP 的 arm64 支持直到 2026 年才随 QEMU 11.0 成熟）。

### Cited Findings
- x18 在 Windows（TEB）与 Darwin 上都保留 — [arm64 Windows ABI](https://learn.microsoft.com/cpp/build/arm64-windows-abi-conventions)；[dav1d MR !986](https://code.videolan.org/videolan/dav1d/-/merge_requests/986)
- Windows 用户态 TPIDRRO_EL0 = CPU 号，TPIDR_EL0 保留（摘要） — [arm64 Windows ABI](https://learn.microsoft.com/cpp/build/arm64-windows-abi-conventions)
- yuzu NCE：原生执行 + patcher 写入 SVC trampoline 与 MRS handler（见第 1 节） — [Citron patcher.h](https://sillymon.ch/cgit/Citron/tree/src/core/arm/nce/patcher.h?h=master)；[yuzu commit 9f91ba1](https://git.morozoff.pro/aiden/yuzu/commit/9f91ba1f7357c61dd2c7c3b437ea203d467fd400)
- QEMU 文档现称 WHPX 可在 **x86_64 与 arm64 Windows** 上提供硬件加速，并给出 arm64 启动示例；arm64 上尚不支持 SVE 与 SME（摘要） — [QEMU docs: Windows Hypervisor Platform](https://www.qemu.org/docs/master/system/whpx.html)
- 「WHPX support for Arm」补丁系列由 Mohamed Mediouni 开发，从 2025-07 的 RFC 迭代到 2026-02 的 v22（封面信称应可合并）；2026-03 的 pull request 把文档里 WHPX 一行更新为「Arm, x86」；WHPX 文档补丁提到某问题「在 QEMU 11.0、Windows 11 平台上已解决」，Windows 10 不支持（摘要） — [PATCH v22 00/22 WHPX support for Arm](https://patchew.org/QEMU/20260205152432.78208-1-mohamed@unpredictable.fr)；[PULL 11/14 docs: mention that WHPX supports Arm too](https://patchew.org/QEMU/20260312110451.685161-1-pbonzini@redhat.com/20260312110451.685161-12-pbonzini@redhat.com)；[docs: add WHPX section](https://patchew.org/QEMU/20260326152622.92334-1-mohamed@unpredictable.fr)
- KVM Forum 2024 有「QEMU support for Windows on Arm」演讲 — [KVM Forum 2024 slides](https://kvm-forum.qemu.org/2024/Qemu_support_for_Windows_on_Arm_GgKlLjf.pdf)
- crosvm 的 hypervisor 后端列表包含 WHPX、HAXM 等（除 KVM 外）（摘要） — [crosvm ARCHITECTURE.md](https://chromium.googlesource.com/crosvm/crosvm/+show/refs/heads/main/ARCHITECTURE.md)
- ARM 架构：`svc` 触发 Supervisor Call 异常，ESR_ELx 的 EC=0x15 并记录立即数（摘要） — [Stanford ARM64 svc 参考](https://www.scs.stanford.edu/~zyedidia/arm64/svc.html)
- Raymond Chen：`svc` 的立即数由 OS 自行决定用途，Linux 不用它存 syscall 号（摘要；该文讲 Thumb-2） — [The Old New Thing 2021-06-18](https://devblogs.microsoft.com/oldnewthing/20210618-00/?p=105324)
- 第三方工具文档（SysWhispers4）展示的 Windows ARM64 stub 是「服务号装入 w8 后 `svc #0`」（摘要；二手、未经核实，见 Gaps 的矛盾说明） — [SysWhispers4 architecture support](https://www.mintlify.com/JoasASantos/SysWhispers4/concepts/architecture-support)

### Inferences
- **VEH 拦不住 `svc`**：在 Windows ARM64 上，`svc` 直接陷入 NT 内核的系统服务分发，不会作为异常回到用户态；iOS 的 `svc #0x80`（x16 放调用号）（背景知识）会被 NT 当成某个（很可能非法的）系统调用处理并返回错误码，或更糟——命中一个真实的 NT 服务。所以「向量化异常处理捕获 svc」不可行，**必须在执行前消除所有 guest `svc`**。
- 可行拦截方案排序：
  1. **替换 `libsystem_kernel.dylib`**：iOS 上 syscall/Mach trap 封装集中在该 dylib（背景知识；Darling 正是在此边界接管）。LLE 路线下提供自制的 `libsystem_kernel`，把每个封装改成调用宿主运行时。零运行时开销，但需处理 shared cache 内部已绑定/内联的调用，以及少数自己内联 `svc` 的代码（Go runtime 的旧版本、混淆/反调试壳）。
  2. **加载期二进制改写（NCE 模式）**：扫描可执行段，把 `svc` 与 `mrs/msr tpidr*_el0` 替换为 `b trampoline`。AArch64 定长 4 字节指令使改写简单可靠；±128MB 跳转范围要求在每个镜像附近预留跳板区。由于第三方 App 不能 JIT，静态扫描基本完备。代码签名页哈希无需保持（我们是加载器）。
  3. **WHP 轻量 VM**：把 guest 用户态放进 EL0，自写极小 EL1 stub 把 `svc`、数据中止转成 VM exit。优点：完全掌控 TPIDRRO_EL0、页表（可直接给 guest 16K 颗粒度的 stage-1 页表）、PAC 密钥（取决于 WHP 是否向 guest 暴露 PAC——未核实）、任意 commpage 地址；缺点：每次 syscall 一次 VM exit（微秒级），宿主 GPU/窗口调用都要跨 VM 边界，且需用户启用 Hyper-V 平台特性。WHP arm64 在 2026 年才被 QEMU 主线稳定使用，说明 API 可用但生态年轻。
- **TPIDRRO_EL0 比 svc 更麻烦**：`svc` 集中在一个 dylib，而 `mrs tpidrro_el0` 被内联在 libpthread、libobjc、libdispatch、Swift runtime 以及任何使用 `pthread_getspecific` 快路径或 `thread_local` 的静态链接代码里；必须全量改写，且热路径上每次变成跳板调用（可把 TSD 基址缓存在 Windows TEB 的某个槽，通过 x18 两条指令取回，开销很小）。
- **x86-64 Windows 与 WoA 可共用 90% 的栈**：若把「CPU 后端」抽象成接口（dynarmic JIT / 原生+改写 / WHP），其上的 Mach-O 加载、XNU syscall/Mach IPC 仿真、图形桥接都相同——这正是 yuzu 同时拥有 dynarmic 与 NCE 两个后端的结构。

### Gaps
- **Windows ARM64 syscall stub 的确切形式存在矛盾**：搜索摘要引用的 SysWhispers4 文档说是「w8 + `svc #0`」，而本人背景知识是 ntdll 的 stub 为「`svc #<服务号>`; `ret`」，服务号编码在立即数中。两者未能在本次会话用一手来源裁决；需要直接反汇编 ARM64 `ntdll.dll` 确认。无论哪种，结论「guest `svc` 不会变成可捕获的用户态异常」不变，但它决定了误执行 `svc #0x80` 的具体后果。
- WHP arm64 分区是否向 guest 暴露 PAC、是否允许 16K stage-1 颗粒度（取决于 `ID_AA64MMFR0_EL1.TGran16`，Oryon 是否支持未查到）、每次 VM exit 的实际开销——均无来源。
- Windows 是否存在可用的「进程级 syscall 回调」（如 `ProcessInstrumentationCallback`、pico process/minimal process）供第三方使用：按背景知识 pico provider 需内核驱动且仅微软（WSL1）使用，instrumentation callback 只在 syscall **返回**时触发，均不构成 seccomp 等价物——本次未取得来源。
- 未找到任何公开项目在 WoA 上原生执行 Darwin arm64 代码的先例。

---

## 4. Linux/Android 上「原生执行 + 捕获 syscall」的机制，以及 Windows 等价物

### Takeaway
Linux 的三件套是 seccomp（SIGSYS/user-notify）、ptrace、Syscall User Dispatch（SUD，x86 5.11 起）；**arm64 的 SUD 截至 2026-09 仍未合入主线**（依赖 arm64 转 generic entry 的补丁系列，已迭代到 v18）。Windows 上没有对等的受支持机制，只能靠二进制改写、库替换或 WHP。

### Cited Findings
- 内核文档：SUD 面向兼容层，用于「快速捕获应用中非原生部分发出的系统调用，同时不影响进程中 Linux 原生区域」；seccomp 在按内存区域过滤 syscall 上支持有限，且不支持移除过滤器；selector 字节可设为 `SYSCALL_DISPATCH_FILTER_ALLOW` 或 `SYSCALL_DISPATCH_FILTER_BLOCK`，其他值会以 SIGSYS 终止程序（摘要） — [kernel.org: Syscall User Dispatch](https://docs.kernel.org/next/admin-guide/syscall-user-dispatch.html)
- FEX 的 Ryan Houdek 于 2021-05 提交 4 个补丁「arm64: Implement userspace syscall dispatch」，通过 `PR_SET_SYSCALL_USER_DISPATCH` 设置 `TIF_SYSCALL_USER_DISPATCH`、经 SIGSYS 分发，声称与 x86-64 功能对等；动机是 arm64 当时不走通用 syscall entry 路径（摘要） — [lore: arm64 userspace syscall dispatch](https://lore.kernel.org/all/20210529081620.164422-1-Houdek.Ryan@fex-emu.org/)
- 「arm64: entry: Convert to Generic Entry」系列的目标之一是为 SUD 等后续工作铺路，并新增 `arch_syscall_is_vdso_sigreturn()` 以支持 SUD；v13 基于 v7.0-rc3，v15 基于 v7.1-rc1，搜索到的最新版 **v18 封面信日期为 2026-09**；未见合并公告（摘要） — [PATCH v15 00/11](https://lkml.iu.edu/2605.1/04264.html)；[PATCH v12 00/13](https://lkml.iu.edu/hypermail/linux/kernel/2602.0/03326.html)；[LWN 1092198](https://lwn.net/Articles/1092198/)
- yuzu NCE 走的是另一条路：不拦截 `svc`，而是把它改写为跳板（见第 1 节） — [Citron patcher.h](https://sillymon.ch/cgit/Citron/tree/src/core/arm/nce/patcher.h?h=master)
- Darling：大多数 BSD syscall 在其替换的 libsystem_kernel 中直接转成 Linux 调用，Mach syscall 等需调用用户态内核服务器 darlingserver（摘要） — [Darling docs: System call emulation](https://docs.darlinghq.org/internals/basics/system-call-emulation.html)
- Cycada：在内核内为线程提供 iOS persona（即内核级 ABI 兼容，而非用户态拦截） — [Cycada 项目页](https://systems.cs.columbia.edu/projects/cycada)

### Inferences
- 机制对照表（Linux → Windows）：
  - seccomp `RET_TRAP`/SUD（SIGSYS，同线程内处理，~1µs 级）→ **无等价物**。
  - ptrace `PTRACE_SYSEMU`（跨进程，慢）→ 调试 API 同样看不到 syscall 入口，**无等价物**。
  - 内核 persona / binfmt（Cycada、WSL1 pico provider）→ 需要签名内核驱动 + 未公开的 pico 接口，第三方不现实。
  - KVM 平台（gVisor）→ **WHP**，是唯一「通用且受支持」的拦截点。
  - 库替换 / 二进制改写（Darling、NCE）→ 与 OS 无关，Windows 上同样适用，**是最务实的选择**。
- 由于 arm64 Linux 连 SUD 都还没有，Linux 上的同类项目（FEX 的 thunk、Darling arm64、NCE）事实上也都落在「改写/替换」而非「捕获」上——这降低了 Windows 缺少 seccomp 的相对劣势。
- Wine 在 x86-64 上用 SUD 捕获 Windows 程序里内联的 `syscall` 指令（背景知识，未核实）：这说明「绝大多数走库、少数内联 syscall 走慢路径捕获」是成熟模式；在 Windows 上少数内联 `svc` 的兜底只能是加载期全段扫描改写。

### Gaps
- 题目中提到的「limbo」项目：未能确定所指（搜索无相关结果），**无可靠来源**。
- Wine 使用 SUD、box64 的 syscall 处理细节：本次搜索未返回可引用结果。
- arm64 generic entry / SUD 在 2026-09 之后是否已合入（如 7.2/7.3）未知。
- Darling 是否使用 seccomp 作为兜底：未查到。

---

## 5. 图形：在 Windows 上实现 Metal（及旧 OpenGL ES）

### Takeaway
「Metal→Vulkan」方向确有一个开源起点：**Darling 的 Indium（Metal on Vulkan 1.3，0BSD）及其着色器翻译库 Iridium（AIR→SPIR-V，附 `mtl2spv`）**，但它是内部库、不是 ABI 兼容的 Metal.framework；本次**没有发现任何 Metal→D3D12 层**，也没有成熟的全功能反向 MoltenVK。主流工程全都在相反方向（MoltenVK、KosmicKrisp、D3DMetal、vkd3d 的 MSL 输出）。结论：必须**整体替换 Metal.framework**（HLE），而不是模拟 IOGPU/AGX user client。

### Cited Findings
- Indium 是基于 Vulkan 的 Metal 实现，提供「类似官方 Metal C++ API」的 C++ API，定位为供某个 ABI 兼容 Metal 实现内部使用的库，**不是**现有代码库里 Metal 的 drop-in 替代 — [darlinghq/indium](https://github.com/darlinghq/indium)
- Indium 目标 Vulkan 1.3，并要求 timeline semaphore；用 `VK_EXT_extended_dynamic_state`/`_state2` 扩展替代 1.3 的路径尚未实现 — [darlinghq/indium](https://github.com/darlinghq/indium)
- Indium 的 API 用 `std::vector`/`std::string`/`std::function`/`shared_ptr` 取代 Foundation 类型、block 和手动引用计数；descriptor 结构不是共享对象 — [darlinghq/indium](https://github.com/darlinghq/indium)
- Iridium 可独立于 Indium 使用，把预编译的 Metal 着色器（AIR 格式）翻译为 SPIR-V；Indium 在运行时用它翻译着色器；带 CLI 工具 `mtl2spv`；有翻译结果与 Vulkan pipeline cache 的磁盘缓存；翻译器 ID 包含构建和加载的 libLLVM 版本（即依赖 libLLVM） — [darlinghq/indium](https://github.com/darlinghq/indium)
- 仓库数据（抓取时）：许可证 0BSD，main 分支 542 次提交，69 star，17 fork，5 个 open issue；fork 自 iglunix/indium（后者自述为「尽量贴近 Metal 的 C API」）；页面无项目完成度声明 — [darlinghq/indium](https://github.com/darlinghq/indium)；[iglunix/indium](https://github.com/iglunix/indium)
- zhuowei 的文章：`.metallib` 里的 AIR 文件是**标准 LLVM bitcode**（常规 magic），原版 LLVM 能读取并编译为 x86-64/ARM64 汇编；但 Metal API 实际加载的是外层容器（摘要） — [Worth Doing Badly: metalbitcode](https://worthdoingbadly.com/metalbitcode)；[zhuowei/MetalShaderTools](https://github.com/zhuowei/MetalShaderTools)
- YuAo/MetalLibraryArchive：逆向 metallib 容器的 Swift 库，可取出库类型、目标平台、各函数及其 bitcode（可用 `llvm-dis` 反汇编）；配套 MetalLibraryExplorer；找到的发布版日期为 2023 年（摘要） — [YuAo/MetalLibraryArchive](https://www.github.com/YuAo/MetalLibraryArchive)
- Metal.jl 文档：`.metallib` 容器没有官方文档但已被理解到足以实现；最完整的第三方参考是 MetalLibraryArchive 与 floor 项目的 `metallib-dis`（摘要） — [Metal.jl hacking FAQ](https://metal.juliagpu.org/dev/faq/hacking/)
- 其他 AIR 相关资料：gfx-rs/naga wiki 的 Metallib 文件格式页、gzorin/LLAIR、Zig 的 Metal 后端 RFC（称 AIR 是基于 LLVM IR 的未公开格式且前向兼容）（摘要） — [naga wiki: Metallib file format](https://redirect.github.com/gfx-rs/naga/wiki/Metallib-file-format)；[gzorin/LLAIR](https://github.com/gzorin/LLAIR)；[Zig issue 36797](https://codeberg.org/ziglang/zig/issues/36797)
- Apple 的 Metal shader converter 是 DXIL→Metal 方向（官方页面） — [Apple: Metal shader converter](https://developer.apple.com/metal/shader-converter)
- 相反方向的主流项目：KosmicKrisp 是 Mesa 的 Vulkan-on-Metal 驱动，基于 Metal 4、需要 macOS 26+，已达 Vulkan 1.4 一致性，目前只针对 macOS 而非 iOS；vkd3d 1.14 加入了初步的 MSL 输出（摘要） — [Mesa docs: KosmicKrisp](https://docs.mesa3d.org/drivers/kosmickrisp.html)；[Phoronix: KosmicKrisp Vulkan 1.4](https://www.phoronix.com/news/KosmicKrisp-Vulkan-1.4-2026)；[Phoronix: VKD3D 1.14](https://phoronix.com/news/VKD3D-1.14-Released)
- QEMU `apple-gfx`：最初由 Alexander Graf（Amazon）2023 年为 vmapple 编写，后由 Phil Dennis-Jordan 拆为 `apple-gfx-vmapple`（新机型所需）与 `apple-gfx-pci`（可为 x86-64 macOS guest 提供 3D 加速）；**仅限 macOS 宿主**，因为 ParavirtualizedGraphics.framework 是实现该设备绝大部分逻辑的黑盒；设备通过 `id<PGDevice>` 驱动该框架；框架只附带 x86 变体的头文件（摘要） — [qemu-devel cover letter 2024-11](https://patchwork.kernel.org/project/qemu-devel/cover/20241110215519.49150-1-phil@philjordan.eu/mbox)；[apple-gfx.m](https://qemu.googlesource.com/qemu/+/560375cff3ccedabf1fe5ca1bc7a31b13fdc68e5/hw/display/apple-gfx.m)；[2023 原始补丁](https://patchwork.kernel.org/project/qemu-devel/patch/20230614225734.806-2-graf@amazon.com)
- Asahi：Mesa 附带一个仅 macOS 的 `wrap.dylib`，包裹 macOS 上 AGX UABI 用到的关键 IOKit 入口点，记录内核调用并 dump 提交的工作，用于逆向；AGX 几乎完全经由运行 Apple 固件的 ASC 协处理器中介；GPU 驱动负责人 Alyssa Rosenzweig 于 2025-08 离开项目（摘要） — [Mesa docs: Asahi](https://docs.mesa3d.org/drivers/asahi.html)；[Asahi docs: AGX](https://asahilinux.org/docs/hw/soc/agx/)；[The Register 2026-09-25](https://theregister.com/os-platforms/2026/09/25/asahi-fork-embraces-llms-and-lands-linux-on-the-m4-mac-mini/5298931)
- Cycada 的图形做法：通过 diplomatic functions 让 iOS App 调用 Android 本地 GLES 库，并用三种新机制桥接两平台 GLES 实现差异（摘要） — [Cycada graphics, Middleware 2017](https://www.cs.columbia.edu/~alduaij/pubs/cycada-graphics-middleware.pdf)
- eShard 的 QEMU iOS 14 工作在图形上卡在黑屏并需抉择「Metal or not Metal」（摘要） — [eShard part 2](https://www.eshard.com/blog/emulating-ios-14-with-qemu-part2)

### Inferences
- **三条图形路线的可行性**：
  1. *模拟 AGX 硬件/IOGPU user client，让真实 Metal.framework + AGXMetal 驱动在 guest 里跑*：需要把 Apple 私有 GPU 命令流（且经 ASC 固件中介）翻译到宿主 GPU，Asahi 花了数年才反过来写出驱动；不可行。
  2. *半虚拟化（PGDevice 协议）*：协议实现锁死在 macOS 的闭源 ParavirtualizedGraphics.framework，Windows 上无法复用；除非逆向其 guest↔host 协议，仍不现实。
  3. *替换 Metal.framework（API 级 HLE）*：实现 `MTLDevice`/`MTLCommandBuffer`/… 的 Objective-C 协议对象，后端调 Vulkan 或 D3D12；着色器走 AIR(LLVM bitcode)→SPIR-V(/DXIL)。这是唯一现实路线，Indium+Iridium 是唯一现成的起点。
- **着色器是确定性最高的一环**：App 包内的 `default.metallib` 是预编译 AIR，即 LLVM bitcode + 元数据——不需要 MSL 前端；用匹配版本的 LLVM 读入后做 IR→SPIR-V 降级即可（Iridium 的做法）。运行期用 `newLibraryWithSource:` 编译 MSL 源码的 App（部分引擎）则另需一个 MSL(C++14 方言) 前端，工作量大得多，可先不支持或借 clang 改造。AIR 的 bitcode 版本随 Xcode/LLVM 演进，Iridium 把 libLLVM 版本纳入缓存 ID 即反映了这种耦合。
- **Vulkan vs D3D12 后端**：既然 Iridium 输出 SPIR-V，Windows 上直接用 Vulkan（三大厂商驱动均支持 1.3）最省事；D3D12 后端需再加 SPIR-V→DXIL/HLSL 一步，除非目标是没有 Vulkan 驱动的环境（如部分 WoA 设备上 Adreno 的 Vulkan 驱动质量——未核实）。
- **Metal 之上的层才是更大的坑**：UIKit 的一切显示都经 CoreAnimation → `backboardd`/render server（进程外合成，CAContext/IOSurface/Mach port 传递）。LLE 路线要么在 guest 内跑一个改造的 render server（它自己又依赖 Metal/IOSurface/IOMobileFramebuffer），要么把 QuartzCore 也在 CALayer 树边界上 HLE 掉。IOSurface 需要映射到宿主的共享纹理（Vulkan external memory / D3D shared handle）。这部分本次没有找到任何现成开源实现可引证。
- **OpenGL ES**：老 App 的 GLES 2/3 可经 ANGLE（→D3D11/Vulkan）承接，EAGL 层需自写（touchHLE、Cycada 的先例都在 GLES 而非 Metal 上）；iOS 上 OpenGL ES 自 iOS 12 起被弃用（背景知识），新 App 以 Metal 为主。
- 纹理格式：iOS App 大量使用 ASTC/PVRTC 压缩纹理，桌面 GPU 多不原生支持 ASTC/PVRTC（背景知识）→ 需要运行时转码，Switch 模拟器对 ASTC 有成熟的 GPU compute 解码实现可借鉴。

### Gaps
- Indium 的实际完成度（支持哪些 Metal 特性、能跑什么）、最后活跃时间：仓库页未给出，未能核实；Darling 自身的 Metal.framework ABI 层进度未知。
- **未找到任何 Metal→D3D12 实现**，也未找到 Indium 以外的 Metal→Vulkan 实现（「air2spirv」这一名称未检索到对应项目）。
- 未取得 touchHLE 用 ANGLE 实现 GLES1 的直接来源（属其公开设计，但本次未核实）；MetalANGLE（GLES on Metal，方向相反）未检索。
- CoreAnimation render server、IOSurface、IOMobileFramebuffer 在非 Apple 平台的重实现：无来源。
- QEMU `apple-gfx` 最终合入哪个 QEMU 版本未在结果中确认（补丁到 2024-12 为 v14）；按背景知识为 QEMU 10.0（未核实）。
- Apple Game Porting Toolkit / D3DMetal 的内部结构对「反向」是否有参考价值：未检索。

---

## 6. 音频 / 输入 / 网络（简述）

### Takeaway
相对图形与内核仿真而言工作量小且无结构性障碍；本次未专门检索，以下基本为推断。

### Cited Findings
- touchHLE 的模式可作参照：模拟 CPU 只执行 App 二进制和少量库，其余系统 framework 由宿主代码实现（摘要） — [touchHLE FAQ](https://touchhle.org/faq.html)
- Darling 把多数 BSD syscall（含 socket 类）直接转给宿主内核（摘要） — [Darling docs: System call emulation](https://docs.darlinghq.org/internals/basics/system-call-emulation.html)

### Inferences
- 音频：在 AudioUnit/AudioQueue（RemoteIO）边界 HLE，后端接 WASAPI；采样格式转换与低延迟回调线程是主要细节。LLE 路线则需仿真 `mediaserverd`/`audiomxd` 的 Mach 服务，成本陡增——建议即使走 LLE 也在 AudioToolbox 边界截断。
- 输入：触摸事件在 iOS 上经 IOHIDEvent → backboardd → UIKit；HLE 可直接合成 `UITouch`/IOHIDEvent 注入；鼠标→单点触摸简单，多点触控与陀螺仪需映射方案（参考 Android 模拟器的键位映射）。
- 网络：BSD socket → Winsock 映射成熟（WSL1、Cygwin 先例）；`kqueue`→IOCP/`WSAPoll`、`SO_NOSIGPIPE`、Network.framework/NSURLSession 依赖的 `nsurlsessiond`、`mDNSResponder`、`configd` 等守护进程是 LLE 路线下的长尾。TLS 证书信任库需桥接到 Windows 证书存储或自带。
- 真正的非技术障碍在别处：FairPlay 加密的 App Store IPA 需解密（法律/DRM 风险）、Keychain/SEP、推送（apsd）、iCloud/GameCenter 账户服务、DeviceCheck/App Attest——属于其他研究分支的范围。

### Gaps
- 本节无专门来源；若报告需要引证，应另行检索 touchHLE 的音频（OpenAL Soft）实现与 Darling 的 CoreAudio 实现。

---

## 7. 架构取舍的先例：Switch 模拟器、Android 翻译层、WSL1 vs WSL2

### Takeaway
先例一分为二：**游戏主机式（封闭、小 API 面）适合 HLE 内核 + 用户态 JIT/原生执行**（yuzu/Ryujinx）；**通用 OS 式（巨大且变动的 syscall/服务面）最终都走向「真内核跑在 VM 里」**（WSL2、WSA、Google Play Games PC 都依赖 Hyper-V/WHP）。iOS 介于两者之间但更像后者，且缺少可合法获得、可在通用 hypervisor 上启动的内核，这是与 Android/Linux 最大的不同。

### Cited Findings
- 微软 2019 年宣布 WSL 2 时称：实现全部 Linux 系统调用很有挑战，导致部分应用无法在 WSL 1 运行；WSL 2 随 Windows 附带真实 Linux 内核，使**完整系统调用兼容**成为可能；内核更新也可以直接跟进而无需重新实现（摘要） — [Announcing WSL 2](https://devblogs.microsoft.com/commandline/announcing-wsl-2)
- 微软文档：WSL 1 是把 Linux 系统调用翻译为 NT 内核操作的兼容层，并非所有 syscall 都已实现；WSL 2 在受管 VM 中运行真实内核；**跨 OS 文件系统性能 WSL 1 更快**（摘要） — [Comparing WSL versions](https://learn.microsoft.com/windows/wsl/compare-versions)；[About WSL 2](https://learn.microsoft.com/windows/wsl/wsl2-about)
- Windows Subsystem for Android：微软 2024-03-05 宣布弃用，自 **2025-03-05** 起 Amazon Appstore on Windows 及所有依赖 WSA 的应用不再受支持；微软未给出原因（摘要） — [The Register 2024-03-05](https://www.theregister.com/2024/03/05/windows_subsystem_android/)；[Windows Central](https://www.windowscentral.com/software-apps/windows-11/microsoft-is-killing-support-for-running-android-apps-on-windows-11)
- Google Play Games on PC：要求开启 **Windows Hypervisor Platform**（安装时提示开启并重启）；自 2022-11-11 起不再支持 HAXM 作为替代；最低配置含 Windows 10 v2004、8GB 内存与硬件虚拟化；开启该设置后其他某些模拟器可能无法工作（摘要） — [Google 支持：安装与设置](https://support.google.com/googleplay/answer/11358888?hl=en)；[Google 支持：关闭 WHP](https://support.google.com/googleplay/answer/11913190?hl=en)；[Google 支持：PC 要求](https://support.google.com/googleplay/answer/11358071?hl=en)
- crosvm 是 Rust 编写的轻量 VMM，专注 virtio 等半虚拟化设备而非模拟真实硬件；Linux 上首选 KVM，后端列表也含 WHPX/HAXM；Intel 文章报告 ChromeOS 上 crosvm VM 内的 Steam 游戏负载相对原生平均有 5%–35% 的性能差距（摘要） — [crosvm README](https://chromium.googlesource.com/crosvm/crosvm/+/refs/heads/main/README.md)；[Intel: Gaming performance optimizations on VMs](https://www.intel.com/content/www/us/en/developer/articles/technical/gaming-performance-optimizations-on-vms.html)
- yuzu 同时拥有 dynarmic JIT 与 NCE 原生两个 CPU 后端，其上为 HLE 的 Horizon OS（见第 1 节） — [yuzu commit 9f91ba1](https://git.morozoff.pro/aiden/yuzu/commit/9f91ba1f7357c61dd2c7c3b437ea203d467fd400)
- Cycada 选择了内核内 persona + 复用外来开源 OS 代码以减少实现量与错误（摘要） — [Cider ASPLOS 2014](https://www.cs.columbia.edu/~alduaij/pubs/cider-asplos2014.pdf)
- 完整系统模拟路线的现状参照：Inferno 启动 iOS 14 到 SpringBoard，但仓库 2026-11 归档迁移；eShard 复现停在黑屏（见第 1 节） — [ChefKissInc/QEMUAppleSilicon](https://github.com/ChefKissInc/QEMUAppleSilicon)；[eShard part 2](https://www.eshard.com/blog/emulating-ios-14-with-qemu-part2)

### Inferences
- **WSL1→WSL2 的教训直接适用**：syscall 翻译层的问题不是「做不出来」，而是长尾兼容永远追不完、且语义不匹配处（fork、文件系统、信号）性能差。XNU 的面更宽——BSD syscall + Mach trap + MIG + IOKit user client + 上百个 launchd 服务（XPC）——全部 HLE 的工作量远超 Horizon OS，也超过 WSL1 面对的 Linux。
- **但 iOS 无法照搬 WSL2/WSA 的解法**：Android/Linux 有开源、可在 virtio 机型上启动的内核和 x86 用户态；iOS 内核是闭源 arm64(e) 镜像，强绑定 Apple SoC 外设（AIC、SEP、AGX、DART…），在 x86-64 上还得全系统 TCG 模拟（慢一个量级以上），在 WoA 上即便用 WHP 也需要模拟整套 Apple 外设并处理 Apple 专有 CPU 特性——Inferno 多年工作仍停留在 iOS 14 + 无 GPU 加速，说明这条路成本极高。
- **折中架构（推荐评估）**：「LLE 用户态 + HLE 内核与 GPU」——即 Darling 模式：真实 dyld/libSystem/Foundation/UIKit（来自 IPSW 的 shared cache）在 guest 中运行，自写 XNU 仿真服务器（BSD+Mach+必要的 IOKit user client 桩），Metal/CoreAnimation/Audio 在 framework 边界替换为宿主实现。CPU 后端可插拔：x86-64 用 dynarmic，WoA 用原生+改写或 WHP。这样既避免重写 UIKit（HLE 路线的死因，见 WinObjC/ipasim），又避免模拟 Apple 硬件。
- **Android 侧的启示**：WSA（Hyper-V VM + 真 Android）与 Google Play Games（WHP VM）都选 VM，是因为它们**有**可用的 guest 内核；BlueStacks 等的经验表明用户对「必须开启 Hyper-V/WHP」有摩擦（与其他模拟器/反作弊冲突——Google 文档也承认冲突）。若 WoA 路线选 WHP，需接受同样的部署摩擦。
- Switch 模拟器「全速」的前提是 guest 代码 CPU 负载本就为低功耗 ARM 核设计、且 GPU 命令流在 HLE 层被直接翻译；iOS 游戏同理，但 UI 类 App 的瓶颈在 objc_msgSend/CoreAnimation/系统服务往返，JIT 下的体感取决于 HLE 边界选得多靠上。

### Gaps
- WSA 的内部架构（Hyper-V 轻量 VM、Intel Bridge Technology 做 ARM→x86 翻译）是公开常识，但本次搜索结果未包含可引证段落。
- Google Play Games PC 是否基于 crosvm、是否只跑 x86 Android 镜像/如何处理 ARM-only 游戏：搜索未返回一手来源，**无可靠引证**。
- BlueStacks（Hyper-V 模式）、Waydroid（LXC 容器共享宿主 Linux 内核）、Android Translation Layer（ATL，在 Linux 上以库重实现方式原生运行 APK、无 VM）：本次未取得来源，仅背景知识；它们分别对应「VM」「容器/共享内核」「API 重实现」三种范式。
- 没有找到任何公开的、针对现代 iOS（15+）的「Darling 式」用户态 LLE 项目在非 Apple 硬件上的运行报告。
- Apple 自家路径（Xcode Simulator 用 x86/arm64 macOS 原生编译的 framework；Apple Silicon Mac 原生运行 iOS App；2026 年出现的基于 Virtualization.framework 的虚拟 iPhone 研究环境）均依赖 macOS 宿主，本次未检索，交由相邻研究分支覆盖。
