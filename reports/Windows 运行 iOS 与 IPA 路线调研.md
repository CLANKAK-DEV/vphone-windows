# 整机先跑通,兼容层才有未来

截至 2026 年 12 月 4 日,"在 Windows 上运行 iOS"两派路线里,**整机路线已经有公开、可下载、能到主屏幕的实现,用户态 IPA 兼容层在 Windows 上还没有任何可独立验证的通用实现**——所以"哪条更容易"的答案取决于终点:要"先看到 iOS 在 Windows 里亮起来",整机路线容易得多(ASoftware iOS 原生跑在 Windows 上,vphone-linux 经 WSL2 启动到 iOS 26.6.2 主屏);要"日常可用的速度",x86-64 上的整机路线被全系统二进制翻译拖住(顶级桌面 CPU 上 App 冷启动仍需 13–20 秒),只有用户态兼容层有希望,但它的难点不在指令执行,而在 Mach IPC、系统守护进程和 Metal。用户"两派都偏解释器"的猜测前提不成立:整机派用的 QEMU TCG 本身就是 JIT,Android 上的兼容层则是原生裸跑;但结论有一半是对的——在 Windows 上 JIT 不是"更简单的选项",而是 x86-64 上唯一的选项,在 Windows on ARM 上也是比"原生执行 + 拦截系统调用"更稳妥的起点,因为 Windows 没有 seccomp 的等价物。聊天线索里"直接跑固件更简单""只有执行层和直通组件依赖平台"与公开项目的分层吻合,"Android 跑 IPA 很容易"只对执行层成立。两条路线共同的硬墙是法律与 DRM:所有公开项目都只接受已解密 IPA,App Store、Apple ID、App Attest 一律不可用。推荐的起步方式是先复现整机路线作为参照环境,再做"Apple 真实框架 + 自写内核接口 + 替换 Metal + 可插拔 CPU 后端"的兼容层。lubai 的"120Hz 运行 IPA"至今只有帖子自述,没有代码、二进制或第三方复现。

## 证据分三档,读数字前先看标签

本报告的材料来自五份调研笔记,取证条件有限:调研会话只能直接打开 GitHub,linux.do、locdd.com、微软文档、Phoronix、Apple 官网等只拿到搜索引擎摘要。因此全文把陈述分成三档。**"一手页面"**指调研者直接读到的 GitHub README、PR、文档,内容仍是项目自己的说法,没有人独立运行验证。**"仅摘要"**指只看到搜索摘要、未读到原文。**"推断"**指调研者或本报告根据前两类材料作出的判断。没有任何一个项目的声明经过本次调研的实机复现;这一波 2026 年下半年的仓库普遍带有 AI 辅助开发痕迹(vphone-linux 的 iOS 27 PR 注明由 Claude Code 生成,xnuroid 自述"AI 协助构建"),提交多、迭代快,README 的声明需要实机验证后才能当作事实使用([PR #5](https://github.com/YahiaAngelo/vphone-linux/pull/5);[xnuroid](https://github.com/tanosshi/xnuroid))。

用户提供的开发者聊天("直接运行 iOS 固件理论上更简单""只有指令执行层和一些直通组件依赖平台""android 跑 ipa 很容易,arm64 裸跑,seccomp 拦截系统调用")**没有找到任何公开出处**,无法归属到具体的人,下文只把它当作待检验的假设逐条对照。

## 整机派已经把 iOS 27 带出 Mac,代价是全系统翻译

### "Linux 上跑 iOS 27"指的是 vphone-linux,源头是 Apple 自己的虚拟 iPhone

整机路线 2026 年的突破不是有人逆向了 iPhone 硬件,而是 Apple 自己提供了一个虚拟平台。2025 年底,社区发现 Apple 在 Private Cloud Compute 的 cloudOS 26 固件里加入了 vphone600ap(虚拟 iPhone 研究机)组件;wh1te4ever 从 2026 年 1 月 31 日起用 Virtualization.framework 的私有接口、混搭 cloudOS 与 iPhone 16 Pro 固件,并对启动链打补丁(绕过 image4 签名校验、SSV 封印、TXM trustcache),在 Apple Silicon Mac 上启动了 iOS 26([super-tart-vphone-writeup](https://github.com/wh1te4ever/super-tart-vphone-writeup))。Lakr233 的 vphone-cli 把它做成了工具,定位是安全研究与逆向,需要 macOS 15+、关闭 SIP/AMFI、只支持 Apple Silicon 物理机([vphone-cli README](https://raw.githubusercontent.com/Lakr233/vphone-cli/main/README.md))。这个平台的价值在于它自带虚拟 SEP 和半虚拟化 GPU(AppleParavirtGPU),绕开了老 QEMU 路线最难的两块。

**vphone-linux**(YahiaAngelo)把同一个 VM 搬到了 Linux 的 QEMU 上:它在 ChefKiss Inferno 的 QEMU fork 里新增 `vresearch101` 机型和 `apple-gxf` CPU(实现 GXF/SPRR 以运行 SPTM/TXM),用 reims-vgpu 在宿主侧重新实现 Apple 的 ParavirtualizedGraphics 协议,再用 metal2vulkan 把 guest 的 Metal 翻译成 Vulkan;Boot ROM 用开源的 OpenAVB/OpenSEP 替代。**iOS 27 支持来自 PR #5,2026 年 10 月 28 日合并**;README 列出的已测组合是 iPhone 16 Pro 的 iOS 26.6.2 与 27.0.1、以及"iPhone Duo"的 iOS 27.1,均到主屏([vphone-linux README](https://github.com/YahiaAngelo/vphone-linux);[PR #5](https://github.com/YahiaAngelo/vphone-linux/pull/5))。这些是一手页面上的项目自述,佐证是具体的固件版本号、测试日期和多个独立 fork。

社区口中的"iOS 27 on Linux"还有第二个所指:**x86Sim**。它不启动 iOS 内核,而是在 x86-64 Linux 上用 Darling 充当系统层、dynarmic 把 arm64 翻译成 x86-64("大部分提前翻译一次")、metal2vulkan 处理图形,运行 Apple 的 **iOS 27.2 Simulator 运行时**;README 明说 App Store 下载的应用不能运行,也没有给性能数字([x86Sim](https://github.com/x86sim/x86sim))。它属于第二派,下文再谈。

### "Android 上跑 iOS"是至少三种不同的东西

第一种是把 Apple 开源的 XNU 裸机移植到骁龙手机,再配真实 iOS 用户态。笔记里出现了两个这类仓库:HackiOS/HakiOS(oosexgang/hakios-xnu-kernel,3.0k star)自述 Darwin 26.6.2 于 2026 年 10 月 31 日首次在手机上到主屏,Snapdragon 780G 上"从 RAM 加载、GPU 关闭、软件绘制",图标和 Liquid Glass 画不出来([hakios-xnu-kernel](https://github.com/oosexgang/hakios-xnu-kernel));ios-sweet(dipa-studio,1.4k star)自述在 Redmi Note 10 Pro 上启动 iPhone X 的 iOS 16.7.16,Wi-Fi、蓝牙、蜂窝、音频、GPU 均不可用,启动约 4 分钟,自称"不是可用的手机系统"([ios-sweet](https://github.com/dipa-studio/ios-sweet))。两者的关系未核实。第二种是在 Android App 里跑虚拟机:Scion 在 Pixel 10 上提供 QEMU-TCG(iPhone 11、iOS 14)和 pKVM(开源 XNU + iOS 16.5 用户态,约 80 秒到主屏)两个后端,并明确指出 **Apple 专有 CPU 指令在 Tensor 核心上不存在,所以硬件虚拟化不能直接替代 QEMU**([scion](https://github.com/deLiseLINO/scion));asoft-ios-android 则在未 root 的手机上用 QEMU 模拟内核、让 iOS 用户态进程经"native EL0 engine"直接在手机 CPU 上执行([asoft-ios-android](https://github.com/alpersamur3/asoft-ios-android))。第三种才是不启动内核的兼容层(ioswine 等),属于第二派。

### Windows 上的整机方案:两个能跑,都慢

**ASoftware iOS(asoft-ios)是笔记中唯一原生跑在 Windows 上的开源整机方案**:QEMU 的 `-M virt` 跑 iOS 16(开源 XNU + ios-sweet 补丁 + iPhone X 的未修改用户态,纯 TCG,无需 GPU 与 WSL),`-M vresearch` 跑 iOS 26;自述可到锁屏/主屏、Safari 能打开真实网页、能安装已解密的 .ipa;没有声音、App Store 和 Apple ID;一个补丁把窗口刷新限制在最多每 30 毫秒一次,README 承认比真机慢且未给帧率([asoft-ios](https://github.com/alpersamur3/asoft-ios))。其发布日期与实际可用性未核实。**vphone-linux 经 WSL2** 是另一条:文档记录在 Windows 11 + i7-14700K 上启动到已解锁的 iOS 26.6.2 主屏,但 WSL2 里没有宿主 GPU 的原生 Vulkan 驱动(NVIDIA 的 WSL 驱动只提供 CUDA 与 D3D12,Mesa dzn 缺扩展),只能用 lavapipe 在 CPU 上渲染,首次启动还可能因太慢触发看门狗 panic([docs/WSL.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/WSL.md))。社区脚本 vphone-win 的单机实测是 16GB 内存"很紧",正常启动到解锁约 7 分钟([vphone-win](https://github.com/Rin-ot/vphone-win))。

其余整机项目与 Windows 关系不大。Inferno(原 QEMUAppleSilicon)只有 iOS 14.x 有到 SpringBoard 的文档,GitHub 仓库已于 2026 年 11 月 1 日归档并迁往自建 Git,但它的 CPU/SEP 模拟代码成了 vphone-linux 与 Scion 的共同基座([Inferno](https://github.com/ChefKissInc/QEMUAppleSilicon);[scion](https://github.com/deLiseLINO/scion))。Corellium 是唯一商业方案,只跑在 ARM 服务器或云上,2025 年被取证厂商 Cellebrite 收购([Cellebrite 20-F](https://www.sec.gov/Archives/edgar/data/1854587/000162828026013790/cele-20251231.htm))。

### 整机路线的硬障碍排序:CPU 扩展第一,GPU 第二,Apple 服务第三

x86 宿主没有任何硬件捷径:"On x86 the guest's arm64e code runs under TCG"([vphone-linux README](https://github.com/YahiaAngelo/vphone-linux))。ARM 宿主也不能白捡加速:即使在 Apple Silicon 上用 KVM,也要给宿主内核打补丁以捕获 Apple 专有系统寄存器,GXF/SPRR 与 Apple PAC 仍由 QEMU 模拟;而且 iOS 每年追加新指令——iOS 27 用到 FEAT_CSSC 等,TCG 实现前 iOS 27.1 的解锁时间约 388 秒,实现后降到约 107 秒([docs/KVM.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/KVM.md);[PR #5](https://github.com/YahiaAngelo/vphone-linux/pull/5))。

这直接决定了 **Windows on ARM 的处境**。QEMU 的 WHPX 后端在 2026 年已支持 arm64 Windows(补丁系列迭代到 v22,文档提到 QEMU 11.0,仅摘要)([patchew v22](https://patchew.org/QEMU/20260205152432.78208-1-mohamed@unpredictable.fr);[QEMU WHPX 文档](https://www.qemu.org/docs/master/system/whpx.html))。但笔记的推断是:WHPX 是通用 ARMv8 虚拟化接口,无法像 KVM 补丁那样在 hypervisor 内加 Apple 寄存器陷入与快路径(那需要改 Hyper-V 本身),所以 Snapdragon X 笔记本跑未修改的 Apple 内核,现实选项仍是 TCG。这是推断,**没有找到任何人在 WHPX 或 Snapdragon X 上跑 Apple guest 的实测**。一个值得注意的例外方向是"自编译开源 XNU"的路线(HackiOS、Scion 的 pKVM 后端):它不依赖 Apple 专有 CPU 扩展,理论上更适合 WHPX,但同样没有 Windows 上的先例。

第三个障碍对两派相同:vphone-spark 的 README 写得最直白——"no App Store, no Apple ID"([vphone-spark](https://github.com/HemangKumawat/vphone-spark))。此外,这条路线依赖 Apple 持续在 cloudOS 固件里发布 vphone 组件;一份 fork 指南称 cloudOS 26.4 beta 是仍含 vphone600ap 固件的最新版本(仅摘要),InfoQ 也指出未来的 PCC 研究版本可能不再包含所需组件(仅摘要)([vphone-ios-runner](https://github.com/sarut0bi/vphone-ios-runner);[InfoQ](https://www.infoq.com/news/2026/09/ios-27-virtualization/))。

## 兼容层派卡在内核接口与守护进程,而不是指令执行

### 现代 App 的兼容层全部改用 Apple 真实框架

第二派内部又分两支。**自己重写框架(HLE)**只在老系统或单款游戏上成立:touchHLE 是唯一成熟的产品,用 dynarmic JIT 执行 32 位 App、用 Rust 重写 Foundation/UIKit/OpenGL ES,支持 iPhone OS 2.x 到 iOS 4.0.x,README 把 64 位 iOS 列为"Never"([touchHLE](https://github.com/touchHLE/touchHLE));微软的 WinObjC 公开承认"重现 100% 的 UIKit 不再是理想目标",仓库于 2025 年 5 月 28 日归档(仅摘要)([microsoft/WinObjC](https://github.com/microsoft/WinObjC));基于 WinObjC 的 ipasim 原版只能跑简单样例([ipasim](https://github.com/ipasimulator/ipasim))。2026 年的 HLE 新项目都把范围收得极窄:ib-2-3-android 只针对两款 Unreal Engine 3 游戏,xnuroid 自称"不是通用 iOS 模拟器"、只测过一款游戏([ib-2-3-android](https://github.com/jelqedagain/ib-2-3-android);[xnuroid](https://github.com/tanosshi/xnuroid))。

面向现代 App 的项目无一例外选择了**加载 Apple 真实框架、只替换最底层**。ioswine 的表述最清楚:"`libsystem_kernel` 之上的一切都是 Apple 未修改的代码,来自你自己提供的 IPSW"([ioswine](https://github.com/dipa-studio/ioswine))。ipasim 的 2026 年活跃 fork(GravAlignLabs)也放弃了 WinObjC,改为加载 iOS 18.5 Simulator runtime 里的真实框架([GravAlignLabs/ipasim](https://github.com/GravAlignLabs/ipasim))。原因是 API 面的量级差:重写路线要逐 bug 兼容 UIKit、SwiftUI、CoreAnimation 的数万符号,真实框架路线要覆盖的是数百个 BSD 系统调用与 Mach trap,外加一组无文档的服务协议——符号少两个量级,但每一项都是私有协议(推断)。

### "Android 跑 IPA 很容易"只对执行层成立

聊天线索里的描述与 **ioswine** 的自述最吻合:App 代码直接在手机 CPU 上跑,"Nothing is emulated"。但 ioswine 的主路径是**替换 `libsystem_kernel`**,在库的层面把 Darwin 调用改成 Linux 调用;seccomp 只用来兜住不经过这个库、直接执行 `svc #0x80` 的漏网调用(反调试代码、Go/Rust 运行时)([ioswine ARCHITECTURE.md](https://github.com/dipa-studio/ioswine/blob/main/ARCHITECTURE.md))。没有证据表明聊天者就是其作者,聊天描述的也可能是另一个未公开实现。

"执行层又快又简单"这句话可以成立,但 ioswine 自己的文档说明了真正的工作量在哪里:dyld shared cache 约 5GB,要映射在固定基址;因 libobjc 的依赖闭包,一次要加载 619 个镜像;约 10,640 处读取线程指针寄存器的指令要打补丁;arm64e 的认证指针要用本进程的 PAC key 全部重签;Mach IPC 需要一个类似 wineserver 的守护进程持有全部 port 状态([ioswine ARCHITECTURE.md](https://github.com/dipa-studio/ioswine/blob/main/ARCHITECTURE.md))。成果是只跑通一个开源漫画阅读器 Aidoku,长时间使用后随机崩溃,没有 GPU 路径。**而且这个项目本身可信度有限**:仓库只有 5 次提交、0 star,README 说 launchd、cfprefsd 等已有替身且 UIKit/SwiftUI 首屏可交互,ARCHITECTURE.md 却把这些服务写成"planned / not yet built",渲染证据只有一张 1024×1024 的 PNG。

Windows 上的同类尝试进度更靠前地暴露了卡点顺序:GravAlignLabs/ipasim 用 Unicorn 在 Windows x64 上执行真实 arm64 框架,只跑通三个合成样例,当前卡在 libdispatch 初始化时的 `_host_get_special_port`,页面完全没提图形([GravAlignLabs/ipasim](https://github.com/GravAlignLabs/ipasim))。公开项目给出的最小服务集合高度一致:launchd(名字服务)、cfprefsd、notifyd、MobileGestalt、FrontBoard/RunningBoard(生命周期)、BackBoard(输入),再加 logd 与 securityd。网络守护进程、钥匙串、推送、内购在所有公开项目里都是空白或"仅基础"。

### 最接近"x86 上可行"的证据是 x86Sim,不是任何跑 IPA 的项目

x86Sim 把"Darling 式系统层 + dynarmic 翻译 + metal2vulkan + Apple 真实框架"的组合在 x86-64 Linux 上跑了起来,这是第二派在 x86 上最有分量的公开存在证明([x86Sim](https://github.com/x86sim/x86sim))。但它跑的是 Simulator 运行时,需要 Simulator 构建的 App,**不能直接运行设备版 IPA**;其内核接口层的实现细节也未核实。把同一思路换成设备版 IPA 加 IPSW 的 shared cache、再把宿主从 Linux 换成 Windows,是对 lubai 项目的一个合理猜测,但没有任何来源证实。

### 图形:metal2vulkan 是 2026 年最重要的共用积木

App 级 Metal 是兼容层公开项目的共同空白:ioswine 的 Metal-over-Vulkan"尚未接入",HackiOS 的 App Metal"未完成"。可行的做法只有一种——整体替换 Metal.framework,着色器从预编译的 AIR(标准 LLVM bitcode)翻译到 SPIR-V,而不是去模拟 Apple 的 GPU 驱动接口(推断)。现成组件有两个:steelbrain 的 **metal2vulkan**(读取 AIR 编译为 SPIR-V,在 Vulkan 1.3 上提供 Metal API 运行时,GPL-2.0+ 或 LGPL-3.0+ 双许可,beta),已被 vphone-linux、x86Sim、asoft-ios-android 共用([metal2vulkan](https://github.com/steelbrain/metal2vulkan));以及 Darling 的 Indium/Iridium(Metal on Vulkan 与 AIR→SPIR-V,0BSD,完成度未知)([darlinghq/indium](https://github.com/darlinghq/indium))。笔记之间有一处需要澄清:技术积木那份笔记称"未找到 Indium 以外的 Metal→Vulkan 实现",这与项目盘点笔记找到的 metal2vulkan 不一致,应以后者为准。**Metal→D3D12 的实现没有找到**。

对"游戏是否比普通 App 容易"这个问题,笔记的推断是:游戏的难点集中在一处(Metal、着色器翻译、翻译器性能),UIKit 重度 App 的难点分散在大量守护进程与私有协议上。但**没有任何公开项目展示过 Unity 或 Unreal 的 Metal 游戏在通用兼容层上运行**,这仍是没有实证的推论。

### lubai 的帖子:形态可信,内容无从验证

同名帖"windows运行iPA"同时存在于 LINUX DO 与"大佬说"两个论坛,搜索摘要显示发帖日期为 2026 年 12 月 3 日。楼主自述:把 iOS App 的 arm64 指令转译为 x86-64,"不是虚拟 iOS 桌面",稳定 120Hz,目前只适配了几个应用,打磨几天后发布;还承认"完成 Apple 支付应该是成不了了"([LINUX DO](https://linux.do/t/topic/3297361);[大佬说](https://www.locdd.com/t/topic/116777))。**两个站点的原文和完整回复调研者都没能读到,以上全部是搜索摘要的转述;没有找到代码、二进制、仓库或第三方复现。**

能确定的只有形态:这是第二派(每个 App 一个 Windows 窗口、不启动 SpringBoard)。它用真实框架还是自写框架,帖子摘要里没有信息。两种解读都有公开参照物。若是真实框架路线,x86Sim 证明了组合可行,"只适配了几个应用"与该路线需要逐 App 补服务的特点一致。若是窄范围 HLE,ib-2-3-android 恰好同时具备"Windows 构建用 JIT 翻译 arm64"和"30/60/120 帧率上限"两个特征([ib-2-3-android](https://github.com/jelqedagain/ib-2-3-android))——这只是本报告注意到的巧合,不构成关联证据。评估这个声明时最大的疑点是服务依赖:商业 App 强依赖网络守护进程、钥匙串、账号与反作弊,而这些在所有公开项目里都是空白;截图里出现登录页或隐私弹窗,不能说明能通过完整性校验或进入实际使用。120Hz 是该方向唯一的性能数字,也未经验证。

## 没有哪一派是解释器,真正的差别是翻译的范围

### 正面回应:"都偏解释器,Windows 上用 JIT 或许更简单"

这个猜测的前提需要修正,结论则部分成立。

**前提不成立。**整机派在 x86 上用的 QEMU TCG 是动态二进制翻译,不是解释器——Scion 的文档原话是"每条 Apple CPU 指令都经过 QEMU 的 TCG JIT"([scion](https://github.com/deLiseLINO/scion))。它慢,是因为翻译的范围是整台机器。兼容层派在 Android 上根本不翻译,arm64 代码原生执行;在 x86 上,x86Sim 用 dynarmic 做 JIT 加提前翻译,ib-2-3-android 的 Windows 版用 JIT。真正接近"解释器级别"性能的只有用 Unicorn 的研究型项目(GravAlignLabs/ipasim、aah),而 Unicorn 底层也是较旧的 TCG,慢在每次进出的钩子与上下文开销。

**结论的一半成立。**在 x86-64 Windows 上,JIT 不是可选项而是必选项,不存在"更简单的原生执行"可供比较。在 Windows on ARM 上,原生执行原理上可行,但 Android 那套"裸跑 + seccomp 拦截"搬不过来,原因有三。其一,Windows 没有 seccomp 或 Syscall User Dispatch 的等价物,`svc` 指令会直接陷入 NT 内核,不会变成可在用户态捕获的异常(推断;Windows ARM64 系统调用桩的确切形式在笔记中有未裁决的矛盾,但不影响这一结论)。其二,Darwin 把线程数据基址放在 `TPIDRRO_EL0`,而 Windows on ARM 用这个寄存器保存 CPU 核心号且用户态不可写(仅摘要)([arm64 Windows ABI](https://learn.microsoft.com/cpp/build/arm64-windows-abi-conventions);[Phoronix: FEX 2611](https://phoronix.com/news/FEX-2611-Released))。其三,真实框架是 arm64e 代码,依赖 PAC,而 Windows 的用户态 PAC 密钥由系统管理,据 2025 年的第三方研究只用于返回地址(仅摘要,现状未核实)([Origin HQ](https://www.originhq.com/research/windows-arm64-internals-deconstructing-pointer-authentication))。这三个问题在 JIT 里都退化成一个回调或一条空操作:系统调用是回调,线程指针是虚拟寄存器,PAC 可以直接当空操作处理(推断)。所以"在 Windows 上 JIT 更简单"作为工程判断是对的,**dynarmic 同时支持 x86-64 与 AArch64 宿主、原生支持 Windows、许可证为 0BSD**,可以让两种 Windows 共用同一个后端先跑起来([dynarmic](https://github.com/azahar-emu/dynarmic))。需要先确认的一个未知数是 dynarmic 对 PAC 指令的支持状态,其 README 没有提及。

JIT 在这个方向上还有几项天然便利(均为推断):arm64 的弱内存序翻译到 x86 的强内存序是容易的方向,不需要到处插屏障;iOS 的 16K 页是 Windows 4K 页的整数倍,也是容易的方向;iOS 第三方 App 拿不到 JIT 权限,进程内几乎没有运行时生成的代码,翻译器可以激进地提前翻译并持久化缓存。

**"简单"不等于"快"。**Windows on ARM 上,原生执行仍是值得追求的第二阶段。Switch 模拟器 yuzu 的 NCE 后端是直接蓝本:它不拦截 `svc`,而是在加载期把 `svc` 和线程寄存器访问改写成跳板,官方称帧率通常提升 20%–100%(仅摘要)([yuzu 进度报告](https://yuzu-mirror.github.io/entry/yuzu-progress-report-nov-2023);[Citron patcher.h](https://sillymon.ch/cgit/Citron/tree/src/core/arm/nce/patcher.h?h=master))。ioswine 在 Linux 上给 shared cache 打一万多处补丁,做的是同一件事。

### 性能数字:整机 TCG 慢一个量级,兼容层没有可信数据

整机路线有相当详细的一手数字。在 i7-14700K、8 个 vCPU、RTX 4080 SUPER 上,vphone-linux 经多轮优化后冷启动到解锁约 65 秒(早期版本为 186–282 秒);App 冷启动 13–20 秒、热启动 2–8 秒;设置页滚动平均 60–68 帧,偶有 50–110 毫秒卡顿;空闲时 8 个 vCPU 约 80% 忙碌;主屏翻页时 QEMU 自身占 60% 的时间,间接跳转查找约占 vCPU 时间的三分之一([docs/PERFORMANCE.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/PERFORMANCE.md))。对比之下,M1 Pro 上用 KVM 约一分钟到主屏([docs/KVM.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/KVM.md));一台 20 核 ARM64 机器(DGX Spark)用 TCG 约 3 分钟解锁,说明 ARM 宿主上的 TCG 同样是翻译,不是原生执行([vphone-spark](https://github.com/HemangKumawat/vphone-spark))。按 App 冷启动粗估,高端桌面上的体感比真机慢一个数量级上下——这是推断,**没有 guest 内基准,也没有"慢 N 倍"的一手数据**。普通笔记本和 WSL2 软渲染只会更差。

兼容层一侧**没有任何公开的性能数据**:x86Sim 未给基准,lubai 的 120Hz 未验证。翻译器之间也没有可信的受控对比;笔记里的两个论坛基准(Unicorn 比 QEMU 慢约 22 倍;某帖称 dynarmic 比 Unicorn 还慢)负载单一、结论互相矛盾,不能用于选型。"JIT 约为原生的 30%–70%"这类常见说法在本次调研中没有找到可引用的来源。

为什么同样是 JIT,用户态翻译有希望比整机快得多?原因是结构性的(推断):整机 TCG 要翻译内核、所有守护进程和每个 App,要用软件模拟内存管理单元,还要模拟 PAC、GXF、SPRR 这些 Apple 专有机制;用户态 JIT 只翻译一个进程,访存可以直接映射宿主内存,系统调用和图形在边界上交给原生代码。代价是真实框架路线下整个 5GB 的 shared cache 也要经过翻译器,所以翻译质量和缓存策略决定体验。

| 执行方式 | 代表项目 | 适用宿主 | 性能证据 | 主要代价 |
|---|---|---|---|---|
| 整机 TCG(全系统 JIT) | vphone-linux、asoft-ios | x86-64、ARM64 皆可 | App 冷启动 13–20 秒(顶级桌面 CPU) | 慢一个量级;每年要补新指令 |
| 整机硬件虚拟化 | vphone-linux KVM、Scion pKVM | 仅 ARM64,且需改 hypervisor 或换用开源 XNU | 约 1 分钟到主屏 | Windows 上无先例 |
| 用户态 JIT/AOT | x86Sim(dynarmic)、ib-2-3-android Windows 版 | x86-64、ARM64 | 无公开数据 | 整个 shared cache 都要翻译 |
| 用户态原生 + 改写 | ioswine、yuzu NCE(Switch) | 仅 ARM64 | NCE 比 JIT 快 20%–100%(Switch,仅摘要) | Windows 无 seccomp,需全量改写 |
| Unicorn | GravAlignLabs/ipasim、aah | 任意 | 无 | 只适合研究与调试 |

## 法律与 DRM 是两派共同的天花板

**FairPlay 是第一道墙。**App Store 分发的 IPA 主二进制被 FairPlay 加密,密钥与购买账号绑定;笔记盘点的所有项目——ioswine、asoft-ios、xnuroid、x86Sim、touchHLE——都只接受已解密的 IPA,没有一个内置解密([asoft-ios](https://github.com/alpersamur3/asoft-ios);[xnuroid](https://github.com/tanosshi/xnuroid);[touchHLE README](https://raw.githubusercontent.com/touchHLE/touchHLE/trunk/README.md))。这不只是技术选择。Nintendo v. Yuzu 的同意判决写明,正常运行必须整合未经授权加密密钥的软件即违反 DMCA 的贩运禁令,哪怕密钥由用户自备;Yuzu 支付 240 万美元并停止分发([PC Gamer](https://www.pcgamer.com/au/software/nintendo-v-yuzu-switch-emulator-shut-down-settlement/);[Engadget](https://www.engadget.com/makers-of-switch-emulator-yuzu-quickly-settle-with-nintendo-for-24-million-203204698.html))。运行时一旦内置或依赖 FairPlay 解密,就落入同一模式。2025–2026 年用户侧的解密工具有进步(如 ipadecrypt 自述每个 Apple 账号只需越狱设备一次),但仍需要一台越狱 iPhone 或一台 Apple Silicon Mac,Windows 用户没有纯 Windows 的路径,法律性质也没有改变([ipadecrypt](https://github.com/londek/ipadecrypt))。欧盟、日本的替代分发同样不带来明文包:Apple 明确表示会对所有用于替代分发的 iOS 应用加密并签名([MacRumors](https://www.macrumors.com/2024/01/25/alternative-app-store-notarization-process/))。

**第二道墙是服务端证明。**App Attest 依赖 Secure Enclave 的硬件密钥并由 Apple 服务器背书,连 Apple 自己的 iOS 模拟器都返回"不可用";Apple 建议服务端把缺少证明视为风险信号([Apple Developer Forums 732459](https://developer.apple.com/forums/thread/732459);[Apple Developer Forums 653631](https://developer.apple.com/forums/thread/653631))。任何非真机环境都没有这条信任链。由此推断:银行、支付、流媒体、头部手游这些需求最大的应用,恰恰最依赖证明与反作弊;在非官方环境登录游戏有封号风险,但**没有找到任何关于 PUBG Mobile 等在这类环境中被检测或封号的来源**。Apple ID、推送、内购、Game Center 是 Apple 私有协议加设备证书,两派都没有合法的实现途径。

**第三道墙是 Apple 的许可与固件。**iOS 软件许可协议只许可在 Apple 品牌设备上使用,并禁止复制、逆向与再分发(旧版条款,仅摘要;iOS 26/27 的确切措辞未核对)([Apple iOS 13 SLA](https://www.apple.com/legal/sla/docs/iOS13.pdf))。这一点上两派差别不大:整机路线要完整的 IPSW,真实框架的兼容层要 IPSW 里的 shared cache 或 Simulator 运行时,二者都让 Apple 的受版权保护代码在非 Apple 硬件上运行。各项目的通行做法是仓库不含任何 Apple 文件、由用户自行从 Apple 下载。版权上最干净的是完全重写框架的路线(Sega v. Accolade、Sony v. Connectix、Google v. Oracle 一线判例支持),但前文已说明它对现代 App 不可行。

Apple v. Corellium 给了"为安全研究而虚拟化 iOS 属于合理使用"的判决,但范围窄,DMCA 与帮助侵权问题未获终局裁判就在 2023 年 12 月保密和解,且第十一巡回法院的意见未公开发表([11th Cir. 意见书](https://media.ca11.uscourts.gov/opinions/unpub/files/202112835.pdf);[The Register](https://www.theregister.com/2023/12/18/apple_corellium_case_settles/))。它不能被读成"面向消费者在 PC 上跑 iOS 应用合法"。本次调研没有发现 Apple 对 vphone-cli、touchHLE、PlayCover 这类开源项目采取行动的记录,但没有被起诉不等于被认可;Ryujinx 的先例是,权利人不经诉讼、直接联系个人开发者就让项目消失([Engadget](https://www.engadget.com/gaming/nintendo/switch-emulator-ryujinx-is-kaput-after-nintendo-pressure-211524968.html))。以上是信息整理,不构成法律意见。

由此得到的项目边界很具体:不分发、不镜像任何 Apple 二进制;运行时只接受明文 Mach-O,不含任何 DRM 解密逻辑;文档与社区不提供、不讨论解密应用的来源;不做反检测与反作弊绕过;定位为面向开发者和研究者的工具,测试对象优先选开源 App 和自编译 App(vphone-linux 已记录用 xtool 在 Linux 上构建的 App 免签安装运行)。

## 判断与路线:先用整机拿到参照,再做兼容层

### 哪条更容易,取决于"容易"指什么

**到"能启动、能看到主屏、能装一个明文 IPA"为止,整机路线明显更容易**,而且已经有人做完了。这印证了聊天里"直接运行 iOS 固件理论上会更简单"的说法:内核、launchd、全部守护进程和框架都是 Apple 原装,不需要逐 App 适配。公开证据是 vphone-linux 与 asoft-ios 都到了主屏并能装 IPA,而用户态的 ioswine 只跑通一个 App、GravAlignLabs/ipasim 还卡在 libdispatch。"只有指令执行层和一些直通组件依赖平台"也与公开项目的分层吻合:同一套 QEMU 机型在 x86 Linux、WSL2、ARM64 Linux、Android 上运行,变的只是 TCG 或 KVM 后端与 GPU 直通层;兼容层一侧,ib-2-3-android 在 Android 上原生执行、在 Windows 上换成 JIT。

**到"速度可用"为止,判断反过来。**x86-64 上的整机路线没有硬件加速的出路,性能上限由全系统翻译决定;Windows on ARM 上要么等一个没有先例的 WHPX 方案,要么仍是 TCG。兼容层是唯一在架构上允许接近原生速度的路线,但它要补的是一个宽度超过 WSL1 所面对的 Linux 的内核接口面。微软自己的经历是警示:WSL1 的系统调用翻译因长尾兼容追不完而让位于 WSL2 的真内核(仅摘要)([Announcing WSL 2](https://devblogs.microsoft.com/commandline/announcing-wsl-2))。iOS 没有可合法获得、能在通用虚拟机上启动的内核,所以无法照搬这个解法——这正是两派各自存在的理由。

**到"像安卓模拟器那样装上就能用 App Store"为止,两条路线都到不了**,障碍不在工程。

### 四条可行路径

**路径一:整机参照环境(推荐作为起步,周期以周计)。**在 Windows 上复现 asoft-ios(原生 QEMU)与 vphone-linux(WSL2),得到一个行为正确的 iOS 26/27 环境。它的价值不在于成为产品,而在于充当兼容层开发的对照组:任何系统调用、Mach 消息、服务协议的真实行为都可以在里面抓取。可做的增量贡献是把 vphone-linux 的 QEMU、reims-vgpu 与 metal2vulkan 原生移植到 Windows,用宿主 GPU 的 Vulkan 驱动取代 WSL2 里的 lavapipe——asoft-ios 的 iOS 26 模式已要求 Vulkan 1.2 的 GPU,说明这条路是通的。许可证上要接受 QEMU 的 GPL。

**路径二:x86-64 Windows 上的真实框架兼容层(主线,周期以季度到年计)。**架构是"真实用户态 + 自写内核接口 + 替换图形":自写 Mach-O 加载器映射 App 与用户自备的 shared cache;用 dynarmic 执行全部 arm64 代码;替换 `libsystem_kernel` 的导出符号,把 BSD 调用落到 Win32/NT,把 Mach IPC 交给一个 wineserver 式的守护进程;在 Metal.framework 边界接 metal2vulkan 或 Indium;音频在 AudioToolbox 边界接 WASAPI。ioswine 的 ARCHITECTURE.md 是目前最详细的公开设计蓝图,x86Sim 是同一组合在 x86 上的存在证明,Darling 的 darlingserver 是内核接口层的参考实现。Windows 侧的地址空间布局可以用 placeholder API 绕开 64KB 分配粒度(仅摘要)([VirtualAlloc2 文档](https://learn.microsoft.com/windows/win32/api/memoryapi/nf-memoryapi-virtualalloc2))。这条路径上一个待决的选择是用设备 IPSW 的 shared cache 还是 Simulator 运行时:前者能跑设备版 IPA 但全是 arm64e、需要处理 PAC;后者有 x86Sim 的先例但只能跑 Simulator 构建。两者在服务依赖上的差异没有找到分析资料。

**路径三:Windows on ARM 的原生后端(路径二的延伸)。**把 CPU 后端抽象成接口,先用 dynarmic 的 AArch64 宿主后端让整套栈在 Snapdragon X 上跑通,再增加 NCE 式的"原生执行 + 加载期改写"后端。yuzu 同时拥有 dynarmic 与 NCE 两个后端,其上的系统层完全共用,说明这种结构成立。把 guest 用户态放进 WHP 轻量虚拟机是第三种后端,能完全掌控线程寄存器与页表,代价是每次系统调用一次虚拟机退出、且要求用户开启 Hyper-V 平台特性;WHP 是否向 guest 暴露 PAC、是否支持 16K 页表粒度都没有来源。**没有找到任何公开项目在 Windows on ARM 上原生执行 Darwin 代码的先例**,这条路径的风险最高。

**路径四:窄范围 HLE(最快出演示,上限最低)。**只针对某一个游戏引擎或某几款游戏,自写最小的 Foundation/UIKit 外壳,让引擎自带的渲染与音频直接落到宿主。ib-2-3-android 用这种方式在三周内从 1.2 迭代到 1.9.7,并提供 Windows JIT 构建。它不需要 Apple 的任何二进制,法律上最干净,但每支持一款 App 都是一次单独的移植,不可能通向通用兼容。

### 推荐路线与里程碑

推荐的组合是**路径一起步、路径二为主线、路径三后置**,路径四只在需要尽快拿出可演示成果时并行。下表的阶段划分依据公开项目实际暴露的卡点顺序(GravAlignLabs 卡在 libdispatch、ioswine 卡在服务与 GPU),各阶段的验收对象都选用开源或自编译的明文 App。阶段顺序是本报告的推断,不是任何项目验证过的计划。

| 阶段 | 目标 | 验收标准 | 主要复用组件 |
|---|---|---|---|
| M0 参照环境 | 在 Windows 上复现整机 iOS | asoft-ios 或 vphone-linux(WSL2)到主屏,能安装并启动一个自编译 App | asoft-ios、vphone-linux、xtool |
| M1 加载与执行 | Mach-O 加载器 + shared cache 映射 + dynarmic | 命令行 arm64 程序经真实 libSystem 输出文字;确认 dynarmic 的 PAC 处理方案 | dynarmic、ioswine 的加载器设计 |
| M2 内核接口 | 替换 libsystem_kernel,Mach IPC 守护进程,workqueue 与 kevent | libdispatch 与 CFRunLoop 正常运转(越过 GravAlignLabs 当前的卡点) | Darling darlingserver、ioswine ARCHITECTURE.md |
| M3 首帧 | launchd、cfprefsd、notifyd、MobileGestalt、FrontBoard 的最小替身;CoreAnimation CPU 渲染到 Windows 窗口 | 一个开源 UIKit/SwiftUI App 显示首屏并响应点击 | ioswine 的服务清单 |
| M4 Metal | 替换 Metal.framework,AIR→SPIR-V | 一个自编译的 Metal 示例以宿主 GPU 渲染;测得首个可信的帧率数据 | metal2vulkan、Indium/Iridium |
| M5 外围 | 音频、网络、文件、输入映射 | 开源游戏或阅读器类 App 可持续使用 | WASAPI、Winsock |
| M6 WoA 原生 | NCE 式改写后端 | 同一 App 在 Snapdragon X 上原生执行,与 JIT 后端对比性能 | yuzu NCE 的 patcher 设计 |

选型上有两处需要提前定夺。许可证方面,dynarmic 与 Indium 是 0BSD,可以进入任意许可证的项目;metal2vulkan 是 GPL/LGPL 双许可,QEMU 系、Darling、x86Sim 是 GPL,借用代码会带来传染。固件依赖方面,整机路线押注于 Apple 继续发布 vphone 组件,兼容层则要跟随每个 iOS 版本的私有协议变化,两者都应锁定一个固定的 iOS 版本(公开项目普遍选 26.6.2 / 23G90)再推进。

## Conclusion

2026 年下半年这波项目改变的不是"iOS 能不能离开 Apple 硬件"——Corellium 早已证明可以——而是成本结构:Apple 为 PCC 研究放出的虚拟 iPhone 平台,加上 metal2vulkan 这样的共用图形层,让个人开发者第一次能在几个月内把 iOS 27 启动到 x86 的 Linux 和 Windows 上。这也重新界定了两派的关系。整机路线不再是兼容层的竞争者,而是它的测量仪器:兼容层最缺的恰恰是私有协议的真实行为样本,而一个能在 Windows 上启动、可随意插桩的 iOS 27 正好提供这个。两派之间还出现了第三种形态——asoft-ios-android 那种"内核在模拟器里、用户态进程原生执行"的混合结构——它在 Windows on ARM 上是否可行没有任何资料,值得作为独立问题探索。

对想动手的人,最需要校准的预期有两点。第一,性能问题与"解释器还是 JIT"无关,而与翻译范围有关:选择整机就接受一个量级的减速,选择兼容层就接受以年计的接口补全。第二,即使工程全部成功,产品边界也已被 FairPlay 和 App Attest 划定为"明文、不依赖 Apple 服务的 App"。lubai 的帖子如果兑现,将是 Windows 兼容层方向的第一个公开样本,届时最值得核查的三件事是:框架从哪里来,用什么翻译器,Metal 落到什么后端。在那之前,它应当被当作一个未验证的个人声明,而不是路线选择的依据。
