# 不启动 iOS 内核、直接运行 iOS App（IPA / Mach-O）的兼容层 / HLE 项目调研（截至 2026-12-04）

> 调研方法说明（对报告撰写者很重要）：
> - 本会话的网络白名单只放行了 github.com；linux.do、locdd.com、touchhle.org、en.wikipedia.org、zeli.app、debtman.dev、cs.columbia.edu 等均无法直接抓取（DNS 解析失败）。因此：
>   - 标注 **[已抓取原页]** 的条目来自我直接读取的 GitHub 页面（README / ARCHITECTURE.md / Releases）。
>   - 标注 **[仅搜索摘要]** 的条目只来自搜索引擎返回的摘要，未能打开原文核对，可信度低一档。
> - "确认"= 项目自己的一手文档所述（仍是项目自述，不等于第三方复现）；"声称/未验证"= 无代码、无发布、无独立复现。
> - 所有日期均为 2026 年 12 月 4 日时点观察。

---

## 关键问题 0：各项目的架构、现状与教训（逐项目盘点）

### Takeaway
截至 2026-12，**没有任何一个公开、可下载、可独立验证的项目能在 Windows 上以兼容层方式运行现代 arm64 iOS App**；唯一成熟可用的是 touchHLE（仅 32 位、iPhone OS 2.x–iOS 4.0.x、HLE 重写框架）。2026 年新出现的几个项目（ioswine、GravAlignLabs/ipasim、HackiOS/HakiOS）全部转向"加载 Apple 真实用户态框架 + 自己补内核接口/内核"的路线，而不是重写 UIKit。

### Cited Findings

#### A. touchHLE（HLE 重写框架，32 位，唯一成熟项目）
- [已抓取原页] 定位：高层模拟器（HLE），不模拟 iPhone 硬件、不运行 iOS；"touchHLE 自己取代 iOS，提供系统框架的自有实现"，已实现的框架包括 Foundation、UIKit、OpenGL ES、OpenAL。Rust 编写。— [touchHLE README](https://github.com/touchHLE/touchHLE)
- [已抓取原页] CPU：用 dynarmic（ARM32 JIT/dynarec）只执行 App 二进制和少量随附的 `touchHLE_dylibs`（如 libstdc++/libgcc），其余全部是宿主原生 Rust 代码。致谢里列有 SDL / rust-sdl2。— [touchHLE README](https://github.com/touchHLE/touchHLE)
- [已抓取原页] 支持的系统版本：iPhone OS 2.x、3.x、iOS 4.0.x（iPhone / iPod touch / iPad App）；长期目标：Retina、高版本 iOS 4、iOS 5.x / 6.x；路线图明确写 **"Never: 64-bit iOS"**。— [touchHLE README](https://github.com/touchHLE/touchHLE)
- [已抓取原页] 宿主平台：官方二进制为 x64 Windows、x64 macOS、AArch64 Android；自行编译"可能可用"：AArch64 macOS、x64/AArch64 Linux。— [touchHLE README](https://github.com/touchHLE/touchHLE)
- [已抓取原页] 兼容性：README 自述"多数 iOS 2.x/3.x/4.x App 仍不能运行，能运行的主要是游戏"；App 必须是已解密的；兼容性由众包数据库 appdb.touchhle.org 记录。— [touchHLE README](https://github.com/touchHLE/touchHLE)
- [已抓取原页] 发布节奏：v0.1.0（首发，2 月 2 日）→ v0.2.0（8 月 31 日，首个 Android 版，加入 App 选择器、早期 UIKit、原生 OpenGL ES 1.1 选项）→ v0.2.1（10 月 31 日，众包兼容库、多点触控）→ v0.2.2（4 月 1 日，iPhone OS 3.0 与 fat binary、AAC）→ v0.2.3（1 月 2 日，"超过 300 个 3 星以上 App"、UITextField 键盘输入、ARMv7 libstdc++）→ **v0.3.0（10 月 1 日：iPad 模式 768×1024、universal App、iOS 4.0.x 与 iPhone OS 3.2.x；线程改为协程以修复长期死锁；新增 24 个可运行 App）**。Releases 页未显示年份；没有任何一版提到 arm64 guest。— [touchHLE Releases](https://github.com/touchHLE/touchHLE/releases)
- [仅搜索摘要] Wikipedia 称 v0.3.0 发布于 2026 年 10 月；FAQ 解释不做 64 位是因为代码处处假设 32 位。— [Wikipedia: TouchHLE](https://en.wikipedia.org/wiki/TouchHLE)；[touchHLE FAQ](https://touchhle.org/faq.html)
- [已抓取原页] 规模：约 4.1k star、449 fork；开发始于 2022 年 12 月。— [touchHLE README](https://github.com/touchHLE/touchHLE)

#### B. ipasim（Jan Joneš，2019 年学士论文；Unicorn + WinObjC）
- [已抓取原页] 定位："只模拟 App 的机器码，iOS 提供的系统功能被翻译成 Windows 上的等价功能"。源码三部分：**HeadersAnalyzer**（编译期工具，生成模拟器所需的支撑/包装代码）、**IpaSimulator**（模拟器本体）、**objc**（Apple Objective-C runtime 的 Windows 移植）。— [ipasimulator/ipasim](https://github.com/ipasimulator/ipasim)
- [已抓取原页] 状态：README 自述 "only simple applications can be emulated"，未实现功能见论文结论；953 star、113 fork、1,708 次提交、MIT 许可；README 自己把 touchHLE（2023）列为替代品。— [ipasimulator/ipasim](https://github.com/ipasimulator/ipasim)
- [仅搜索摘要] 论文：Jan Joneš《Emulátor iOS pro Windows》，2019，导师 Miroslav Kratochvíl（布拉格查理大学）；摘要与 README 同义。— [NUSL 记录](https://invenio.nusl.cz/record/398506/?ln=en)
- [仅搜索摘要] GameTechWiki 称 ipasim 是 C++ 高层模拟器，使用 Microsoft 的 WinObjC；仓库最后 push 约为 2023-08-17，基本休眠。— [GameTechWiki iOS emulators](https://emulation.gametechwiki.com/index.php/iOS_emulators)；[ecosyste.ms 记录](https://awesome.ecosyste.ms/projects/github.com%2Fipasimulator%2Fipasim)
- 论文 PDF 在仓库 `docs/thesis/thesis.pdf`（Git LFS，1.1 MB），本次未能读到正文。— [thesis.pdf 文件页](https://github.com/ipasimulator/ipasim/blob/master/docs/thesis/thesis.pdf)

#### C. GravAlignLabs/ipasim（2026 年活跃 fork：arm64 + 真实 iOS 框架）
- [已抓取原页] 定位："modern ARM64 iOS compatibility on Windows"，是 ipasimulator/ipasim 的活跃 fork。— [GravAlignLabs/ipasim](https://github.com/GravAlignLabs/ipasim)
- [已抓取原页] CPU：在 Windows x64 上通过 **Unicorn** 执行真实 AArch64 代码，AAPCS64 寄存器处理，多引擎共享内存，线程用次级 guest 执行上下文。— [GravAlignLabs/ipasim](https://github.com/GravAlignLabs/ipasim)
- [已抓取原页] 框架来源：**不再用 WinObjC**；真实 iOS 框架/库文件来自一个 "RuntimeRoot"，由 GitHub 托管的 **Xcode 16.4 / iOS 18.5 Simulator runtime** 构建，存成单个 DwarFS 镜像由 Windows 直接读取。— [GravAlignLabs/ipasim](https://github.com/GravAlignLabs/ipasim)
- [已抓取原页] 接口面生成方式：从 Apple SDK 元数据（TAPI exports + Clang 头文件）批量生成 ARM64→Win64 适配记录（已生成 10,599 个 adapter，但"生成≠实现"）；语义行为需要显式批准的 provider catalog，未批准的调用 fail-closed；目前仅 11 条已批准生产路由（`_read`、`_write`、`_getpid`、`_lseek` 等）。— [GravAlignLabs/ipasim](https://github.com/GravAlignLabs/ipasim)
- [已抓取原页] 进度：只跑通合成样例 HelloBootstrap（返回 42）、HelloNative、HelloUIKit；PR #83（Mach voucher 创建）于 2026-09-08 合并，页面日期 2026-09-19；**当前卡点是 `_host_get_special_port`（为 libdispatch.dylib 应用 chained fixups 时触发）**；Darwin 线程不完整（TSD 销毁、取消、信号、kevent/workloop 缺失）；一个公开的第三方 AWS 示例 IPA 止步于 "unsupported ARM64 relocation"；页面完全没提图形。2 star。— [GravAlignLabs/ipasim](https://github.com/GravAlignLabs/ipasim)

#### D. Microsoft WinObjC / Windows Bridge for iOS（Project Islandwood，源码级重编译）
- [仅搜索摘要] WinObjC 是微软开源项目，为 Visual Studio 提供 Objective-C 开发环境与 iOS API 支持（需要 App 源码重新编译，不运行 IPA）。— [microsoft/WinObjC](https://github.com/microsoft/WinObjC)
- [仅搜索摘要] 微软 2016 年的博文承认："重现 100% 的 UIKit 特性与功能不再是理想目标"，转而尽量把 UIKit 行为映射到相应的 XAML 功能。— [Windows Developer Blog](https://blogs.windows.com/windowsdeveloper/?p=38334)；开源公告见 [Windows Bridge for iOS: Let's open this up（2015-08-06）](https://blogs.windows.com/buildingapps/2015/08/06/windows-bridge-for-ios-lets-open-this-up/)
- [仅搜索摘要] microsoft/WinObjC 仓库已于 **2025-05-28 被所有者归档**（只读）。— [microsoft/WinObjC](https://github.com/microsoft/WinObjC)

#### E. Darling（macOS App on Linux；"真实低层 + 重写高层"的混合路线）
- [已抓取原页] 架构：无 VM 的 macOS 兼容层；Mach-O 加载器 + 用户态内核服务器 **darlingserver**（在 Linux 上实现 Mach IPC、POSIX 与 Darwin syscall 接口）。低层组件（XNU 相关、libSystem、Security）基于 Apple 开源发布；高层框架为重新实现：Foundation、AppKit（基于 Cocotron）、CoreAudio、CoreFoundation。— [darlinghq/darling](https://github.com/darlinghq/darling)
- [已抓取原页] GUI："GUI application support is in active development"，有 AppKit 实现与初步的 Metal 后端（经 Vulkan 转译）；许多 CLI 工具已可用；README 示例里 Xcode 本体"还不能运行"。13.9k star、8,037 次提交、GPL-3.0。— [darlinghq/darling](https://github.com/darlinghq/darling)
- [仅搜索摘要] 2022 年最大的变化是去掉 Linux 内核模块，改为完全用户态的 darlingserver（"à la wineserver"）；对应 alpha 版 v0.1.20220704 "The darlingserver merge"。— [Darling Progress Report Q2 2023](https://blog.darlinghq.org/2023/08/21/progress-report-q2-2023)；[Darling Releases](https://github.com/darlinghq/darling/releases)
- [仅搜索摘要] iOS 计划：进度报告说团队想研究 macOS 在 Apple Silicon 上原生运行 iOS App 的机制并在 Darling 中复刻；未见具体里程碑或时间表。— [Darling Progress Report Q2 2023](https://blog.darlinghq.org/2023/08/21/progress-report-q2-2023)
- [仅搜索摘要] darling-metal：ABI 兼容的 Metal 及相关框架（MetalKit、MetalPerformanceShaders）实现。— [relatedrepos: darlinghq/darling-metal](https://relatedrepos.com/gh/darlinghq/darling-metal)
- [仅搜索摘要] Darling 早年"Mach-O transition"（2017）后加载器简化，直接交给 Apple 开源的 dyld，而不是自己重写 dyld。— [Wikipedia: Darling (software)](https://en.wikipedia.org/wiki/Darling_(software))

#### F. Cycada / Cider（哥伦比亚大学，iOS App 原生跑在 ARM Android 上；内核级方案）
- [仅搜索摘要] 论文：ASPLOS 2014，作者 Jeremy Andrus、Alexander Van't Hof、Naser AlDuaij、Christoffer Dall、Nicolas Viennot、Jason Nieh；项目先叫 Cider，后改名 Cycada。— [Cider ASPLOS 2014 PDF](https://www.cs.columbia.edu/~alduaij/pubs/cider-asplos2014.pdf)；[Cycada 项目页](https://systems.cs.columbia.edu/projects/cycada)
- [仅搜索摘要] 核心机制：Android 为 "domestic" OS、iOS 为 "foreign" OS；给内核加 **per-thread persona**，使未修改的 iOS 二进制可运行；**duct tape**：直接复用开源 XNU 内核代码粘到 Linux 内核里以减少实现量与错误；**diplomatic functions**：让 foreign App 调用 domestic 库以访问专有硬件/软件接口（如把 OpenGL ES 调用映射到 Android 的 GPU 库）。原型在 Nexus 7 上同时运行 iOS 与 Android App。— [Cider ASPLOS 2014 PDF](https://www.cs.columbia.edu/~alduaij/pubs/cider-asplos2014.pdf)；[ASPLOS 幻灯片](https://www.cs.columbia.edu/~alduaij/docs/pp-asplos2014-cider.pdf)
- [仅搜索摘要] 局限：部分设备/服务未支持，依赖它们的 iOS App 若无 fallback 路径就会失败（报道举了 Yelp 为例）。— [The Next Web, 2014-05-13](https://thenextweb.com/news/research-project-cider-brings-ios-apps-android-devices)
- [仅搜索摘要] 后续：Middleware '17（2017-12-11，Las Vegas）论文《Binary compatible graphics support in Android for running iOS apps》，提出 diplomat 使用模式、**thread impersonation**（跨 persona 共享线程特定上下文）、**dynamic library replication**，支持 WebKit / Safari 等 GPU 加速框架。相关专利文本指出：iOS 用 Apple 自有的 EAGL，Android 用 Khronos EGL；iOS 用 IOSurface 管理图形内存，方案可用 Android GraphicBuffer 作为 IOSurface 的后备内存。— [Cycada graphics middleware PDF](https://www.cs.columbia.edu/~alduaij/pubs/cycada-graphics-middleware.pdf)；[USPTO 9830176](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/9830176)

#### G. aah（作者 zydeco，不是 zhuowei；iOS arm64 → x86_64 macOS，Unicorn + libffi）
- [已抓取原页] 名称 "arm64 architecture handler"；用 unicorn + libffi 在 x86_64 macOS 上运行 iOS arm64 二进制，"成功程度不一"。— [zydeco/aah](https://github.com/zydeco/aah)
- [已抓取原页] 机制：①改 Mach-O 头的架构字段让 macOS 肯加载；②`DYLD_INSERT_LIBRARIES` 注入 `libaah.dylib`；③按头部 `reserved` 字段标记识别需模拟的镜像；④把这些镜像的可执行段设为不可执行，执行时触发 `EXC_BAD_ACCESS`；⑤信号处理器接住异常后用 unicorn 解释执行；⑥每线程一个 unicorn 实例，镜像宿主地址空间，arm64 代码在其中可执行而原生系统库不可执行，于是跑到系统库就"弹回"宿主原生执行；⑦宿主/guest 互调经 libffi，函数签名存在 `SymbolTable.plist`（Objective-C type encoding），variadic（printf/NSLog）与 `objc_msgSend` 用专门 shim。— [zydeco/aah](https://github.com/zydeco/aah)
- [已抓取原页] 关键依赖：macOS 10.15 上的 **Mac Catalyst 框架**（即宿主已有 x86_64 版 UIKit）。局限："Most things will fail to launch"，因为需要 macOS 上没有的框架/符号；要用改过的 marzipanify 重打包、optool 改库名、给缺失符号做 stub 库。示例是基于 Apple UIKitCatalog 的 TestApp。180 star、157 次提交、GPL-2.0；README 未谈性能。— [zydeco/aah](https://github.com/zydeco/aah)
- [仅搜索摘要] zhuowei 的相关工作是另一篇：《Jailbroken iOS can't run macOS apps》，结论是图形 macOS App 在 iOS 上跑不起来（WindowServer 起不来，驱动差异太大），而反方向（iOS App 在 macOS）可行。— [worthdoingbadly.com/macappsios](https://worthdoingbadly.com/macappsios/)
- [仅搜索摘要] Google Project Zero 2021 年文章《Fuzzing iOS code on macOS at native speed》讲解了 iOS App 在 Apple Silicon macOS 上运行的底层机制。— [Project Zero](https://projectzero.google/2021/05/fuzzing-ios-code-on-macos-at-native.html)

#### H. Reductant（反方向参考：macOS arm64/arm64e 二进制跑在 iOS 上）
- [已抓取原页] 在运行时翻译/打补丁，使 arm64e 或 macOS arm64 二进制跑在 arm64 iPhone 上；链接 macOS 框架的二进制需要一份 **macOS dyld_shared_cache（arm64e）** 来提供库；自带打过补丁的 macOS 11.4 dyld、定制 Dobby（hook）、mimalloc。— [SongXiaoXi/Reductant](https://github.com/SongXiaoXi/Reductant)
- [已抓取原页] 已知问题（对"搬运他系统 shared cache"路线很有参考价值）：macOS 11 cache 在 iOS 13 上 NSURLSession 报 `kCFURLErrorCannotFindHost`（iOS 14 正常）；**Metal 不可用（除 A12Z / M1 iPad），因为 shared cache 里缺所需的 AGX Metal 驱动二进制**；`fork()`/`spawn()` 不正常；libproc 只看到 `arm64_runner`。90 star、仅 1 次提交。— [SongXiaoXi/Reductant](https://github.com/SongXiaoXi/Reductant)

#### I. unidbg / Qiling（逆向用仿真框架，非"运行 App"）
- [仅搜索摘要] unidbg：README 称可模拟 Android native 库，以及"实验性的 iOS 模拟"；iOS 平台代码含 MachOLoader（加载/链接 Mach-O）、符号解析、Darwin syscall、dyld 仿真层（`_dyld` 镜像查询函数）、FixupChains（处理 arm64e chained fixups）；特性列表含 iOS objc 与 swift runtime 支持；Apple Silicon 上有 hypervisor 后端可原生速度跑 arm64 库。— [zhkl0228/unidbg](https://github.com/zhkl0228/unidbg)；[DeepWiki: unidbg iOS platform](https://deepwiki.com/zhkl0228/unidbg/4-ios-platform)

#### J. LiveContainer（iOS 上的"进程内加载另一个 App"，环境改造类参考）
- [仅搜索摘要] 机制：把 guest App 的 `__PAGEZERO` 改写为 vmaddr=0xFFFFC000 / vmsize=0x4000 以便映射进 LiveProcess；把 Mach-O 类型从 `MH_EXECUTE` 改为 `MH_DYLIB`；注入加载 TweakLoader.dylib 的 load command；hook `_NSGetExecutablePath`；然后 `dlopen` 该镜像并调用其入口，后者照常走 `UIApplicationMain`。思路源自 xpnsec 的《Restoring Dyld Memory Loading》。— [LiveContainer 架构文档](https://livecontainer.github.io/docs/development/architecture)；[LiveContainer/LiveContainer](https://github.com/LiveContainer/LiveContainer)

#### K. ioswine（2026，"Wine-style"：arm64 Android 上原生执行 + Apple 真实框架 + 重写 libsystem_kernel）
- [已抓取原页] 自述："Nothing is emulated"。App 代码直接在手机 CPU 上跑，运行在来自真实 iOS 镜像的 Apple 框架之上；ioswine 只替换最底层：内核接口、Mach IPC、以及 App 期待的系统守护进程。"`libsystem_kernel` 之上的一切都是 Apple 未修改的代码，来自你自己提供的 IPSW"。— [dipa-studio/ioswine README](https://github.com/dipa-studio/ioswine)
- [已抓取原页] 组成：`loader/`（静态、freestanding 的 Mach-O 加载器：映射 App 与 dyld shared cache、应用 fixups、用本进程 PAC key 重签 arm64e 指针、改写 TLS 访问；seccomp 过滤器兜住漏网的原始 Darwin syscall）；`libsystem_kernel/`（Apple 最底层库的替换品：BSD syscall、Mach trap 与 port、psynch 锁、workqueue、kevent 都在 Linux syscall 上重建）；`android/surface/`（原生 Android App：显示帧、送触摸/键盘、launcher）；`gpu/`（早期 Metal-over-Vulkan：AIR→SPIR-V，Adreno 上用 Turnip，**尚未接入**）。— [dipa-studio/ioswine README](https://github.com/dipa-studio/ioswine)
- [已抓取原页] README 列出的已 stub 服务：**launchd、cfprefsd、notifyd、MobileGestalt、FrontBoard、RunningBoard、BackBoard HID "以及另外几个"**。— [dipa-studio/ioswine README](https://github.com/dipa-studio/ioswine)
- [已抓取原页] 自述成果：测试 App 是开源漫画阅读器 **Aidoku**；能启动到首屏，绘制 UIKit 与 SwiftUI 内容（iOS 26 Liquid Glass 外观），接受触摸，切换 tab 并重绘。已知问题：长时间使用后随机崩溃（内存或锁 bug）、网络只有基础能力、**没有 GPU 路径，CoreAnimation 在 CPU 上渲染**。— [dipa-studio/ioswine README](https://github.com/dipa-studio/ioswine)
- [已抓取原页] 要求：已 root 的 arm64 Android 手机且 CPU 支持 pointer authentication（`/proc/cpuinfo` 有 `paca`、`pacg`），开发机为 Snapdragon 8 Gen 1（Xiaomi 12 Pro，5.10 GKI 内核，4K 页，KernelSU）；iOS 26.6.2 (23G90) iPhone17,3 的 IPSW，自行解出 shared cache；未加密的 .ipa；运行时 SELinux 临时设 permissive。PC 上可用打了 arm64e PAC prctl 补丁的 qemu 11 qemu-user 测试。— [dipa-studio/ioswine README](https://github.com/dipa-studio/ioswine)；[ARCHITECTURE.md](https://github.com/dipa-studio/ioswine/blob/main/ARCHITECTURE.md)
- [已抓取原页] ARCHITECTURE.md 技术细节：
  - 地址空间（39-bit VA）：`__PAGEZERO` 0–4GiB 不映射；主程序 `0x1_0000_0000`；**dyld shared cache 基址 `0x1_8000_0000`，不 slide，实测约 5 GB**；Darwin commpage `0xF_FFFF_C000`（16 KiB）；全部用 `MAP_FIXED_NOREPLACE`。Mach-O arm64 段按 16 KiB 对齐，所以 4K/16K 内核都能用。
  - PAC：key 每次 exec 随机，加载器解码 chained fixups 与 v5 slide info，用本进程 live key **重签 Apple 镜像里所有 authenticated pointer**；非 e 的 arm64 App 用 `prctl(PR_PAC_SET_ENABLED_KEYS, 0xf, 0)` 关掉全部用户 PAC key（PAC 指令变 NOP，与 XNU 行为一致）。
  - TLS：约 **10,640 处** `mrs Xn, tpidrro_el0` 被补丁为 `tpidr_el0`（Linux 上 EL0 无法设置 tpidrro_el0）；38 处把 `tpidr_el0` 当 Darwin CPU 号读取的被补为 `movz Xn,#0`；补丁点来自离线清单并与 cache UUID 校验。
  - shared cache 换芯：自研 arm64e `libsystem_kernel` 作为普通镜像加载，把 Apple 版 `libsystem_kernel` 的**每个导出符号覆盖成跳板**；未实现的导出指向"打印符号名并 abort"的生成 stub。SELinux `execmod` 禁止改写文件映射的可执行页，所以补丁代码放匿名拷贝。
  - Mach IPC：计划每用户会话一个原生守护进程 **`ioswine-machd`（类比 wineserver）**，持有全部 port 状态（接收者、队列、send right 引用计数、dead-name / no-senders 通知）；每 task 一条 `AF_UNIX SOCK_SEQPACKET`（fd 1000）；OOL 内存用 memfd + `SCM_RIGHTS`；task/thread/host/semaphore/clock/voucher 是 machd 侧 kobject + MIG server。bring-up 期用进程内 port 表。
  - 已实现 trap：`mach_msg`（descriptor、OOL、port set、trailer）、`mk_timer`、通知；进行中：workqueue 线程与 kevent（timer、`EVFILT_MACHPORT`、fd 经 epoll、`EVFILT_USER`）以驱动 libdispatch / CFRunLoop。
  - 技术债：M2 阶段要 eager rebase 约 750 MB；因 libobjc 的向下闭包一次加载 **619 个镜像**。
  — [ioswine ARCHITECTURE.md](https://github.com/dipa-studio/ioswine/blob/main/ARCHITECTURE.md)
- [已抓取原页] **可信度警示**：仓库只有 5 次提交、0 star、1 fork；且 README 与 ARCHITECTURE.md 互相矛盾——README 说 launchd/cfprefsd/notifyd/FrontBoard 等已 stub 且 UIKit/SwiftUI 首屏可交互，ARCHITECTURE.md 却把 launchd shim、cfprefsd、notifyd、logd、securityd 都写成"planned / not yet built"，bootstrap port 0x203 仍是无接收者占位，渲染证据只有"CoreGraphics + ImageIO 在设备上渲染了一张 1024×1024 PNG"。— [README](https://github.com/dipa-studio/ioswine) 对比 [ARCHITECTURE.md](https://github.com/dipa-studio/ioswine/blob/main/ARCHITECTURE.md)

#### L. HackiOS / HakiOS（2026；**不属于**兼容层——它启动真 XNU；作为对照）
- [已抓取原页] 内核仓库：Apple 开源 XNU（`xnu-12377.121.6`）+ 自写 loader、驱动、以及 Apple 闭源部分的替身（IOKit stand-ins）；目标是高通手机与 QEMU；目录含 `components/`（Metal、相机、声音等）、`fs/`（APFS 读写）。**Darwin 26.6.2 (23G90) 于 2026-10-31 在手机上到达主屏**；Snapdragon 780G 上主屏为软件绘制（`gpu=0`）；App 图标、Liquid Glass 等需 GPU 绘制的内容列在 "Not there"。3.0k star、534 fork、2,445 次提交。— [oosexgang/hackios-xnu-kernel](https://github.com/oosexgang/hackios-xnu-kernel)
- [已抓取原页] userland 仓库：自写 `init` 作为 PID 1；**对 backboardd（`inject.c`）、SpringBoard（`inject_sb.c`）、mediaserverd（`inject_media.c`）注入库**；自定义 launchd job；窗口服务器经 `eagl.c` 把 OpenGL ES 桥到 Mesa（`GL=1`）；Mesa 25.0.7 打补丁，含 freedreno on Darwin 与 **AIR（Metal IR）前端**；CoreAudio 输出设备插件 `audio_plugin.c`；Procursus bootstrap + Sileo。— [OspreySK/hackios-xnu-userland（oosexgang 的 fork）](https://github.com/OspreySK/hackios-xnu-userland)
- [仅搜索摘要] 首发为 iOS 16.5 用户态跑在 POCO X5 Pro 5G 上（fastboot boot 进 RAM，不刷机）；蜂窝、蓝牙、Apple ID 登录、App Store 不可用，**App 的 Metal 支持未完成**；GIGAZINE 2026-10-23 报道。— [GIGAZINE](https://gigazine.net/gsc_news/en/20261023-hackios/)；[X 上 Chris Pirillo 帖](https://x.com/ChrisPirillo/status/2117116945657208997)

#### M. lubai「windows运行iPA」帖（LINUX DO，2026-12-03；**声称/未验证**）
- [仅搜索摘要] 帖子在 LINUX DO "开发调优"板块，另在"大佬说"（locdd.com）有同题帖（含第 2 页）。— [linux.do/t/topic/3297361](https://linux.do/t/topic/3297361)；[locdd.com/t/topic/116777](https://www.locdd.com/t/topic/116777)
- [仅搜索摘要] 作者声称：实现了在 Windows 上运行 iPA；方式是把 iOS App 的 **arm64 指令转译为 x86-64**；**"非虚拟 iOS 桌面"**；目前可稳定 120Hz 运行；"还有一些适配工作需要做，细节还需要打磨"。— [linux.do/t/topic/3297361](https://linux.do/t/topic/3297361)
- [仅搜索摘要] 作者在回复中说：目前只适配了几个应用，打磨几天后会发出来；有人问 Frida 能否用，作者答"可能可以，没测过"。回复整体是惊叹加怀疑。— [linux.do/t/topic/3297361](https://linux.do/t/topic/3297361)
- [仅搜索摘要] 搜索摘要称发帖日期为 2026-12-03；搜索结果中**未出现**下载链接、源码仓库或独立测试。— [linux.do/t/topic/3297361](https://linux.do/t/topic/3297361)

#### N. 其他搜到但不可靠 / 无法核实的条目
- [仅搜索摘要] `Guacantaloupe/AppleWine`：搜索摘要称是早期 C++ 解释器，在 x64 Windows 上执行未签名 IPA 的头几条 ARM64 指令，尚未加载真实 shared cache；**我直接访问返回 404**，视为不存在或已删除。— [github.com/Guacantaloupe/AppleWine](https://github.com/Guacantaloupe/AppleWine)
- [仅搜索摘要] `Caixuxukun/WindowsiOS` 有一个名为 `winios-ipa-20261119-092010` 的 release；仓库主页我访问返回 404（私有或已删）；搜索摘要里的描述含无法核实的硬件名，不可采信。— [release 页](https://github.com/Caixuxukun/WindowsiOS/releases/tag/winios-ipa-20261119-092010)
- [仅搜索摘要] 反方向项目（Windows x86-64 游戏跑在 iOS 上）：Madeira-IPA = Wine（ARM64EC）+ FEX-Emu（x86-64→ARM64）+ DXMT（D3D11→Metal），单 Mach 进程、wineserver 作为线程。说明"转译器 + 图形 API 翻译 + Wine 式用户态"的组合在工程上成立，但方向相反。— [Notbood/Madeira-IPA](https://github.com/Notbood/Madeira-IPA)
- [仅搜索摘要] 一篇 2026 年博文《Why iOS Apps Cannot Run On Android, Even Though Both Phones Are ARM64》认为认真的移植需要：BSD→Linux syscall 层、Darwin libc、Mach port 仿真、XPC、Objective-C runtime、Swift runtime、UIKit 重实现；并指出分发 Apple 提取出的系统库有法律问题。— [debtman.dev](https://debtman.dev/blog/why-ios-apps-cant-run-on-android)

### Inferences
- 按"CPU 执行方式 × 框架来源"可把全部项目排成一张表：
  | 项目 | CPU | 框架来源 | 内核接口 | 宿主 | 成熟度 |
  |---|---|---|---|---|---|
  | touchHLE | dynarmic JIT（ARM32） | 全部重写（Rust HLE） | 无（HLE 不需要） | Win/mac x64、Android arm64 | 可用，300+ App |
  | ipasim（原版） | Unicorn（解释/TCG） | WinObjC 重写框架 + 移植 objc runtime | 无 | Windows | 仅简单样例，休眠 |
  | GravAlignLabs/ipasim | Unicorn（arm64） | **Apple 真实框架（Simulator runtime）** | 逐函数批准的 Win 实现 | Windows x64 | 卡在 libdispatch 初始化 |
  | aah | Unicorn，仅 App 代码 | 宿主原生 Catalyst 框架 | 宿主就是 XNU | macOS 10.15 x64 | 实验 |
  | Darling | 原生 | 低层 Apple 开源 + 高层重写 | darlingserver | Linux | CLI 可用，GUI 进行中 |
  | Cycada | 原生 | **Apple 真实框架** | 改 Linux 内核（persona + duct tape XNU 代码） | Android ARM | 学术原型，未开源 |
  | ioswine | 原生 | **Apple 真实框架（shared cache）** | 重写 libsystem_kernel + machd | root Android arm64（需 PAC） | 5 次提交，自述首屏可交互，未验证 |
  | HackiOS | 原生 | Apple 真实用户态全套 | **真 XNU**（非兼容层） | 高通手机 / QEMU | 到主屏，GPU 未通 |
  | lubai | 自称 arm64→x86-64 转译 | 未披露 | 未披露 | Windows | 仅帖子声明 |
- aah 的"只模拟 App 镜像，系统库原生跑"在 Windows 上不可复制：它依赖宿主已有同 ABI 语义的原生 UIKit（Catalyst）。Windows 上要么自己重写框架（ipasim/WinObjC 路线），要么把 Apple 的 arm64 框架也一并转译执行（GravAlignLabs 路线、lubai 可能的路线）。后者意味着**转译器要跑数 GB 的 shared cache 代码**，Unicorn 级别的解释/TCG 速度很难支撑 120Hz 游戏，需要 FEX/Rosetta 级别的 JIT/AOT。
- lubai 的"120Hz、非虚拟 iOS 桌面"措辞，与"不启动 SpringBoard、每个 App 一个 Windows 窗口"的兼容层形态一致，但帖子没有披露转译器、框架来源、Metal 后端中的任何一项，也无代码/二进制；在公开项目普遍还卡在 libdispatch / launchd bootstrap 的背景下，应按"未验证的个人声明"处理。
- ioswine 与 HackiOS 都把 `iOS 26.6.2 (23G90)` 作为目标版本，且都出现在 2026 年 10–11 月，说明 2026 年下半年这一方向出现了一波集中尝试；但 ioswine 的文档自相矛盾、提交极少，其"UIKit/SwiftUI 首屏可交互"的说法不能当作已确认事实。

### Gaps
- **lubai 帖子的正文全文、23 条回复的逐条内容、是否提到和平精英 / 豆包 / 弓箭类 .io 游戏、是否有截图或视频、是否有 GitHub 链接**：linux.do 与 locdd.com 不在本会话网络白名单内，无法抓取；搜索摘要里没有出现"豆包""弓箭"或具体游戏名，也没有技术细节（是否用 dyld shared cache、什么转译器、Metal→D3D/Vulkan）。需把 linux.do 加入白名单后复核。
- ipasim 论文结论章节（dylib→DLL 映射、wrapper 生成细节、性能数据、停滞原因）：PDF 为 Git LFS 文件，未能读取正文。"为何停滞"没有一手说法；可观察到的事实只有：学士论文项目、单人、依赖的 WinObjC 已于 2025-05-28 归档。
- touchHLE v0.3.0 的年份：Releases 页只给"01 Oct"，2026 年这一说法只来自搜索摘要中的 Wikipedia；未找到 touchHLE 官方 AI 政策或任何 arm64 guest 计划的一手表述（README 只有 "Never: 64-bit iOS"）。
- Qiling 的 iOS / Mach-O 支持现状：本次搜索没有返回任何相关资料。
- PlayCover、Sideloadly、Apple iOS Simulator 架构、"iOS App on Apple Silicon Mac" 的 iOSSupport 机制：本次未取得可引用来源（搜索无结果，Wikipedia / Apple 文档无法抓取）。
- Cycada 的性能数据、具体运行的 App 列表、是否商业化：论文 PDF 域名不可达，只有搜索摘要。
- Darling 最新 release 日期与 2024–2026 年进展：未能确认。
- 知乎、看雪、Bilibili、V2EX、Reddit r/emulation 上的相关讨论：均未检索到与"Windows 兼容层运行现代 IPA"直接相关的可引用内容。

---

## 关键问题 1：成功的 demo 走哪条路——HLE 重写 UIKit/Foundation，还是在翻译后的内核 ABI 上跑 Apple 真实用户态框架？

### Takeaway
两条路各有唯一的"成功样本"：对**旧 32 位游戏**，HLE 重写（touchHLE）是唯一做成产品的；对**现代 arm64 App**，所有能画出真实 UIKit/SwiftUI 界面的演示（Cycada、ioswine 自述、HackiOS）都使用 Apple 真实框架，重写框架的尝试（WinObjC、ipasim 原版、Darling 的 AppKit）都止步于"简单样例"或被官方放弃。

### Cited Findings
- touchHLE 自己实现 Foundation / UIKit / OpenGL ES / OpenAL，只让 CPU 模拟器执行 App 二进制；即便如此，README 仍承认多数 iOS 2–4 时代 App 不能运行、能跑的主要是游戏。— [touchHLE README](https://github.com/touchHLE/touchHLE)
- 微软在 WinObjC 上明确放弃了"100% 重现 UIKit"的目标，改为映射到 XAML；仓库于 2025-05-28 归档。— [Windows Developer Blog](https://blogs.windows.com/windowsdeveloper/?p=38334)；[microsoft/WinObjC](https://github.com/microsoft/WinObjC)
- ipasim 原版（WinObjC 路线）只能跑简单 App。— [ipasimulator/ipasim](https://github.com/ipasimulator/ipasim)
- 2026 年的 ipasim 活跃 fork 放弃 WinObjC，改为加载 iOS 18.5 Simulator runtime 里的真实框架，并从 SDK 元数据批量生成 10,599 个适配记录。— [GravAlignLabs/ipasim](https://github.com/GravAlignLabs/ipasim)
- ioswine："`libsystem_kernel` 之上的一切都是 Apple 未修改的代码"；替换面限定在内核接口、Mach IPC、系统守护进程。— [ioswine README](https://github.com/dipa-studio/ioswine)
- Cycada 运行未修改的 iOS 二进制与 iOS 框架，靠内核 persona + 复用 XNU 代码 + diplomatic functions 桥接专有图形库。— [Cider ASPLOS 2014](https://www.cs.columbia.edu/~alduaij/pubs/cider-asplos2014.pdf)
- Darling 是混合体：低层用 Apple 开源代码，高层（AppKit 等）重写；多年后 GUI 仍是"active development"。— [darlinghq/darling](https://github.com/darlinghq/darling)
- 真实框架路线的代价（ioswine 实测）：shared cache 约 5 GB 需映射在固定基址；因 libobjc 的向下闭包一次要加载 619 个镜像；需 eager rebase 约 750 MB；需补丁约 10,640 处 TLS 指令；arm64e 需重签全部 authenticated pointer。— [ioswine ARCHITECTURE.md](https://github.com/dipa-studio/ioswine/blob/main/ARCHITECTURE.md)
- 真实框架路线里"缺 GPU 驱动用户态"是硬伤的旁证：Reductant 把 macOS shared cache 搬到 iPhone 上时，Metal 因缺 AGX Metal 二进制而不可用。— [SongXiaoXi/Reductant](https://github.com/SongXiaoXi/Reductant)

### Inferences
- API 面对比：HLE 要覆盖的是 UIKit / Foundation / CoreAnimation / Swift runtime / SwiftUI 等数万符号且行为要逐 bug 兼容；真实框架路线要覆盖的是 libsystem_kernel 的导出（BSD syscall + Mach trap，数百个）+ 一组 MIG/XPC 服务协议 + IOKit userclient + GPU 驱动。后者符号数少两个量级，但每一项都是无文档的私有协议，且随 iOS 版本变化。
- 真实框架路线在 Windows x86-64 上额外多一层：整个 shared cache 都是 arm64(e) 代码，必须全部经过转译器；PAC、TLS 寄存器、16K 页、commpage 这些在 ioswine 里靠"原生 arm64 + 打补丁"解决的问题，在 x86-64 上要由转译器语义层面解决（PAC 可直接当 NOP/剥离处理，反而更简单；但性能成本转移到 JIT）。
- 现代 App 强依赖 Swift / SwiftUI / 系统私有行为，HLE 路线对 iOS 13+ 的 App 基本不可行；这解释了为什么 2026 年的新项目无一例外选择真实框架。
- 法律面：真实框架路线要求用户自备 IPSW / Simulator runtime（ioswine、HackiOS 都明确"仓库不含 Apple 文件"），项目本身不能分发 Apple 二进制。

### Gaps
- 没有任何公开项目给出"真实 iOS 框架经 arm64→x86-64 转译后的性能数据"；lubai 的 120Hz 是唯一的（未验证）数字。
- GravAlignLabs/ipasim 使用的是 **Simulator runtime**（其框架面向 macOS 宿主内核，且通常含 arm64 simulator slice）而非设备 IPSW 的 shared cache——两者在 Mach 服务依赖上的差异、哪一个更容易在 Windows 上托管，未找到分析资料。

---

## 关键问题 2：真实 iOS App 最少需要哪些系统守护进程 / 服务？各项目如何 stub？

### Takeaway
公开项目给出的最小集合高度一致：**launchd（bootstrap 名字服务 / XPC 检入）、cfprefsd、notifyd、MobileGestalt、FrontBoard / RunningBoard（App 生命周期）、BackBoard（HID 输入）**，再加 logd、securityd（keychain）；做法分两派——兼容层在进程内或一个 wineserver 式守护里写最小兼容实现（ioswine），真内核方案则运行 Apple 原版守护进程并对 backboardd / SpringBoard / mediaserverd 做注入补丁（HackiOS）。

### Cited Findings
- ioswine README 列出的 stub 清单：launchd、cfprefsd、notifyd、MobileGestalt、FrontBoard、RunningBoard、BackBoard HID，"and a few more"。— [ioswine README](https://github.com/dipa-studio/ioswine)
- ioswine 的服务设计（ARCHITECTURE.md）：launchd shim 放在 machd 内或独立 `ioswine-launchd`，按 XPC pipe 协议处理 bootstrap 名字查找与 check-in，服务表来自 plist 目录；cfprefsd 二选一——日后在加载器下直接跑 Apple 原版二进制，或写一个小的兼容服务器；notifyd 自己实现；logd / os_log 汇到 logcat 或 stderr；securityd / keychain 之后做最小自有实现；dyld 侧 Swift prespecialized data、version token、objc class count 等槽位仍是 stub。— [ioswine ARCHITECTURE.md](https://github.com/dipa-studio/ioswine/blob/main/ARCHITECTURE.md)
- ioswine 的 Mach 内核对象最小集：task、thread、host、semaphore、clock、voucher（machd 侧 kobject + MIG server）；libdispatch / CFRunLoop 要跑起来还必须有 workqueue 线程与 kevent（timer、`EVFILT_MACHPORT`、fd、`EVFILT_USER`）。— [ioswine ARCHITECTURE.md](https://github.com/dipa-studio/ioswine/blob/main/ARCHITECTURE.md)
- GravAlignLabs/ipasim 的实际卡点印证了顺序：Mach timing、host identity、voucher 创建做完后，下一个阻塞点是 `_host_get_special_port`（libdispatch 初始化时），之后还缺 TSD 销毁、取消、信号、kevent/workloop 投递。— [GravAlignLabs/ipasim](https://github.com/GravAlignLabs/ipasim)
- HackiOS（真 XNU）即使运行 Apple 原版守护进程，仍需对 **backboardd、SpringBoard、mediaserverd** 各注入一个库来适配非 Apple 硬件，并自写 PID 1 `init` 与自定义 launchd job、CoreAudio 输出插件。— [hackios-xnu-userland](https://github.com/OspreySK/hackios-xnu-userland)
- Darling 的对应物是 darlingserver（Mach IPC + Darwin syscall 的用户态内核服务器），项目自比 wineserver。— [Darling Progress Report Q2 2023](https://blog.darlinghq.org/2023/08/21/progress-report-q2-2023)
- ioswine 的 seccomp 兜底经验：App 里直接 `svc #0x80` 的原始 syscall（反调试代码、Go / Rust runtime）不经过 libsystem_kernel，必须用 seccomp + SIGSYS 拦截处理。— [ioswine ARCHITECTURE.md](https://github.com/dipa-studio/ioswine/blob/main/ARCHITECTURE.md)
- LiveContainer 展示了另一种"绕开守护进程"的方式：guest App 作为 dylib 被 `dlopen` 进一个已经被系统正常启动的宿主进程，于是 FrontBoard / backboardd 关系由宿主继承——但这只在真 iOS 上成立。— [LiveContainer 架构文档](https://livecontainer.github.io/docs/development/architecture)

### Inferences
- 启动一个 UIKit App 到首帧的依赖链大致是：dyld/shared cache 映射 → libSystem 初始化（commpage、TSD、host port、voucher）→ libdispatch（workqueue、kevent）→ launchd bootstrap 查名 → cfprefsd / notifyd / MobileGestalt（设备属性）→ `UIApplicationMain` 向 FrontBoard / RunningBoard 注册场景与生命周期 → CoreAnimation 把 layer tree 提交给 render server（真机上在 backboardd 内）→ BackBoard HID 事件回流。公开项目的 stub 清单与卡点顺序与此吻合。
- "非虚拟 iOS 桌面"的兼容层不需要 SpringBoard 本体，但必须有人扮演 FrontBoard 场景管理者与 CoreAnimation render server 的对端；ioswine 把前者 stub 掉、把后者改成 CPU 渲染后把帧交给 Android surface App，是最省事的做法，也是其"无 GPU 路径"的原因。
- 网络（mDNSResponder / nsurlsessiond / CFNetwork 的 Mach 服务依赖）、keychain（securityd）、推送（apsd）、内购 / 账号（akd、storekitd）在所有公开项目里都是空白或"仅基础"；商业 App（如豆包、PUBG）强依赖其中多项，这是评估 lubai 声明时最大的疑点。

### Gaps
- mediaserverd / audio（AudioToolbox → coreaudiod / mediaserverd 的 XPC 协议）在兼容层路线下如何 stub：ioswine 未提音频；仅 HackiOS 有 CoreAudio 输出插件 + mediaserverd 注入。
- configd、lsd（LaunchServices）、locationd、WebKit 多进程（WebContent / Networking XPC service）的最小实现：未找到任何公开项目的文档。
- 各守护进程 MIG / XPC 协议随 iOS 版本的稳定性：无来源。

---

## 关键问题 3：现代 Metal 游戏（Unity / Unreal）与 UIKit 重度 App 的需求差异

### Takeaway
公开项目里**没有一个打通了 App 级 Metal**：ioswine 的 Metal-over-Vulkan"尚未接入"、HackiOS 的 App Metal"未完成"、Reductant 因缺 AGX 驱动 Metal 不可用——GPU 用户态驱动是所有真实框架路线的共同瓶颈。因此"Metal 游戏比 UIKit App 更容易"目前只是推论，没有公开证据；lubai 声称的 PUBG 120Hz 若属实，将是该方向第一个公开样本。

### Cited Findings
- ioswine：`gpu/` 为早期 Metal-over-Vulkan（**AIR → SPIR-V**，Adreno 上经 Turnip），未接入；当前 CoreAnimation 走 CPU 渲染。— [ioswine README](https://github.com/dipa-studio/ioswine)
- HackiOS：Mesa 25.0.7 打补丁，加 freedreno on Darwin 与 **AIR（Metal IR）前端**；窗口服务器经 `eagl.c` 把 OpenGL ES 桥到 Mesa；主屏在 `gpu=0` 下软件绘制，GPU 绘制的图标 / Liquid Glass 缺失；App 的 Metal 支持未完成。— [hackios-xnu-userland](https://github.com/OspreySK/hackios-xnu-userland)；[hackios-xnu-kernel](https://github.com/oosexgang/hackios-xnu-kernel)；[GIGAZINE 2026-10-23](https://gigazine.net/gsc_news/en/20261023-hackios/)
- Reductant：Metal 除 A12Z / M1 iPad 外不可用，因为 shared cache 缺对应 AGX Metal 二进制。— [SongXiaoXi/Reductant](https://github.com/SongXiaoXi/Reductant)
- Darling：有"初步的 Metal 后端，经 Vulkan 转译"；darling-metal 是 ABI 兼容的 Metal / MetalKit / MPS 重实现。— [darlinghq/darling](https://github.com/darlinghq/darling)；[darling-metal](https://relatedrepos.com/gh/darlinghq/darling-metal)
- Cycada 时代（OpenGL ES）：用 diplomatic functions 把 iOS 的 GLES 调用转到 Android GPU 库；2017 年论文为支持 WebKit 等框架引入 thread impersonation 与 dynamic library replication，并用 Android GraphicBuffer 充当 IOSurface 的后备内存；EAGL 需映射到 EGL。— [Cycada graphics middleware](https://www.cs.columbia.edu/~alduaij/pubs/cycada-graphics-middleware.pdf)；[USPTO 9830176](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/9830176)
- touchHLE 的经验：早期 iOS 游戏几乎只用 OpenGL ES 1.1 + OpenAL + 极少 UIKit，所以"能跑的主要是游戏"；UIKit 支持（v0.2.0 才有"早期 UIKit"，v0.2.3 才有 UITextField 键盘输入）一直是短板。— [touchHLE README](https://github.com/touchHLE/touchHLE)；[touchHLE Releases](https://github.com/touchHLE/touchHLE/releases)
- 反方向的成熟参照：DXMT（D3D11→Metal）+ FEX + Wine 能在 iOS 上跑 Windows 游戏，说明"图形 API 翻译层 + CPU 转译"组合对游戏负载是可行的。— [Notbood/Madeira-IPA](https://github.com/Notbood/Madeira-IPA)

### Inferences
- 需求面对比（推论，基于上述架构事实）：
  - **Unity / Unreal Metal 游戏**：UIKit 面很窄（一个 UIWindow + CAMetalLayer + 触摸事件 + 少量键盘/弹窗），引擎自带渲染、音频混音、物理；主要依赖 = Metal API（含 MTLLibrary / AIR 着色器字节码）+ CAMetalLayer drawable 呈现 + AudioUnit / AVAudioSession 输出 + 文件 / 网络 / 线程。若在 Metal.framework 这一层整体替换（自写 Metal→Vulkan/D3D12，着色器走 AIR→SPIR-V/DXIL），就可以完全绕开 IOKit GPU userclient、IOSurface、AGX 驱动。两个 2026 项目都选择了 AIR 前端这条路。
  - **UIKit / SwiftUI 重度 App**：依赖 CoreAnimation 的 render server 提交路径、QuartzCore 内部对 Metal / IOSurface 的私有用法、文本栈（CoreText、字体）、WebKit 多进程、键盘 / 输入法 / 无障碍等大量守护进程。ioswine 用"CPU 渲染 CoreAnimation"绕过 GPU，说明 UIKit App 可以先不要 GPU，但帧率与特效（Liquid Glass 等）受限。
  - 结论性推论：**游戏的难点集中在一个点（Metal + 着色器翻译 + 转译器性能），UIKit App 的难点分散在很多守护进程与私有协议上**。对"Windows + arm64→x86-64 转译"而言，游戏还多一个约束：引擎主循环与 IL2CPP / 原生代码全部经 JIT，120Hz 需要高质量 dynarec。
- 商业游戏另有非图形障碍：反作弊 / 完整性校验（越狱检测、原始 `svc` 调用——ioswine 已指出需 seccomp 兜底）、FairPlay 加密（所有项目都要求已解密 IPA）、账号 / 内购 / 推送服务。PUBG Mobile 类游戏在非官方环境下通常触发反作弊，这是对 lubai 声明应保持怀疑的具体理由。

### Gaps
- 没有任何公开项目展示过 Unity / Unreal Metal 游戏在兼容层上运行；"游戏更容易"缺乏实证。
- AIR（Metal IR，基于 LLVM bitcode）→ SPIR-V / DXIL 的完成度、Metal→D3D12 的现成实现：本次未找到针对 iOS 兼容层的可用项目资料。
- lubai 方案的图形后端（Metal→D3D11/12？Vulkan？）、音频与输入实现：帖子未披露（且原帖无法抓取）。
- CAMetalLayer / CoreAnimation 在无 backboardd render server 时的呈现路径细节：ioswine ARCHITECTURE.md 明确未覆盖 CoreAnimation、帧投递、HID、IOKit。
