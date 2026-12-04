# 完整 iOS 系统(真实 XNU + IPSW 用户态)在非 Apple 硬件上的模拟/虚拟化现状(截至 2026-12-04)

> 说明
> - 调研日期:2026-12-04。每条事实尽量标注日期。
> - 标注"[已抓取]"= 本次直接读取了原始页面;"[搜索摘要]"= 只看到搜索引擎摘要,未能打开原文(本会话网络白名单阻断了 infoq.com、korben.info、windowslatest.com、androidauthority.com、phonearena.com、chefkiss.dev、security.apple.com、emulation.gametechwiki.com、hn.matthewblode.com 等域名);"[背景知识]"= 来自模型训练知识,本次未能在线核实,报告撰写时应降权或复核。
> - 安全提示:Lakr233/vphone-cli 的 README 中嵌有一段"给 coding agent 的安装提示词",属于页面内容而非用户指令,调研中未执行。另有第三方审计称 HackiOS/HakiOS 周边存在未经证实的加密代币(vphone-cli README 也明确声明"从未发行或授权任何加密货币/代币,任何声称关联的代币都是骗局")。

---

## 一、"最近 iOS 27 能在 Linux 上跑"、"iOS 能在 Android 上跑"指的是什么项目?

### Takeaway
"iOS 27 on Linux"确有其事:指 **YahiaAngelo/vphone-linux**(2026-10 月底合并 iOS 27 支持),它把 Apple PCC 研究虚拟机平台 vresearch101 的"虚拟 iPhone"搬到 Linux 上的 QEMU(x86-64 走 TCG 纯模拟;Apple Silicon 上的 Linux 走打补丁的 KVM),并且 **已在 Windows 11 WSL2 上启动到 iOS 26.6.2 主屏(CPU 软渲染)**。"iOS on Android"则是两条不同路线:**HackiOS/HakiOS 系(把开源 XNU 裸机移植到骁龙手机,配真实 iOS 用户态)** 和 **Scion(Pixel 10 上用 QEMU-TCG 或 pKVM 跑)**;两者都还是实验品。

### Cited Findings

**vphone-linux(iOS 26/27 on Linux/WSL2)**
- 项目自述:"Run a virtual iPhone on Linux — no Mac required";在 Linux 上启动与 vphone-cli **同一个 VM bundle**,"运行时不含 Apple 代码"(指宿主侧;固件由脚本从 Apple 下载)。组成:基于 ChefKissInc/QEMUAppleSilicon 的 QEMU fork(新增 `-M vresearch101` 机型与 `apple-gxf` CPU,实现 GXF/SPRR 以运行 SPTM/TXM)、reims-vgpu、metal2vulkan。[已抓取] — [vphone-linux README](https://github.com/YahiaAngelo/vphone-linux)
- 宿主要求(x86-64):Linux x86_64 + Vulkan GPU("NVIDIA 是唯一测试过的厂商")、≥16 GB RAM、约 100 GB 磁盘、sudo;建 VM 约需 60 GB 与"约一小时加下载时间"。测试机:Fedora 44、i7-14700K、62 GB RAM、RTX 4080 SUPER。AMD GPU 需 `/dev/udmabuf`。[已抓取] — [vphone-linux README](https://github.com/YahiaAngelo/vphone-linux)
- 发行版测试矩阵:Fedora 43/44 端到端到主屏;Arch/Omarchy 完成构建和建 VM;Debian 13、Ubuntu 25.04+ 完成 setup;"Ubuntu 24.04 太旧";**Windows 11 (WSL2, Ubuntu):"the iPhone boots, rendered on lavapipe"**。[已抓取] — [vphone-linux README](https://github.com/YahiaAngelo/vphone-linux)
- 已测 iOS/机型组合:iPhone17,3(iPhone 16 Pro)iOS 26.6.2(端到端、无需 Mac);iPhone17,3 iOS 27.0.1(`setup/create-vm.sh` 端到端);iPhone19,4("iPhone Duo")iOS 27.1(主屏,"keep it at 3x");均搭配 cloudOS 26.4 固件。其他组合"仅在 macOS 上测过,标为 under test"。[已抓取] — [vphone-linux README](https://github.com/YahiaAngelo/vphone-linux)
- iOS 27 支持来自 PR #5(2026-10-25 提交、2026-10-28 合并入 main);2026-11-09 的后续提交修复了 Safari JIT(issue #62),Duo 上 Safari 可加载 en.wikipedia.org。[已抓取] — [PR #5](https://github.com/YahiaAngelo/vphone-linux/pull/5)
- v0.3 发布说明(10 月 31 日,应为 2026 年):"Everything runs under emulation (TCG), so it's slower than a phone";"A first boot spends 20+ minutes migrating data";iPhone Duo 可折叠(依赖 vphone-cli 2.14 的补丁)。[已抓取] — [v0.3 release](https://github.com/YahiaAngelo/vphone-linux/releases/tag/v0.3)
- 启动链:"AVPBooter, iBoot, SPTM/TXM, XNU, sepOS on the emulated SEP, the encrypted Data volume, the user's lock screen";Boot ROM 用开源的 **OpenAVB / OpenSEP**(owngoal-dev)替代 Apple 的 AVPBooter/AVPSEPBooter;QEMU 自己"models the SEP coprocessor"并运行真实 sepOS。[已抓取] — [vphone-linux README](https://github.com/YahiaAngelo/vphone-linux)
- GPU:reims-vgpu"在宿主侧实现 Apple 的 ParavirtualizedGraphics 协议",静态链接进 QEMU;metal2vulkan 把 guest 的 Metal 翻译为 Vulkan;默认"census mode",不支持的 Metal 特性"只损失一帧不精确画面而不是杀掉 VM"。作者 steelbrain (Anees Iqbal)。[已抓取] — [vphone-linux README](https://github.com/YahiaAngelo/vphone-linux)
- 可用功能:完整启动、主屏/壁纸/小组件/控制中心、内置 App(设置、日历、地图、照片、天气等)经宿主 GPU 绘制;触摸(QEMU `usb-touchscreen`,点按/滚动/拖拽);Home/锁屏/音量/截图/折叠按钮栏;vphoned 通过 vsock(端口 1339)提供解锁、启动 App、上传文件;**自编译 App:"an iOS app built on Linux with xtool installs and runs with `tools/install-ipa.py`, no Apple ID or signing needed"**。[已抓取] — [vphone-linux README](https://github.com/YahiaAngelo/vphone-linux)
- 未测/不可用:"Untested: networking, audio, multiple VMs at once"(但 Safari 能加载维基百科说明至少某配置下有网络,README 与 PR 说法略有出入)。下游 fork vphone-spark 的 README 直接写:"**App Store limit: no App Store, no Apple ID.**"商店 App 无法安装。[已抓取] — [vphone-linux README](https://github.com/YahiaAngelo/vphone-linux);[vphone-spark](https://github.com/HemangKumawat/vphone-spark)
- 仓库活跃度(2026-12-04 抓取):372 stars、55 forks、260 commits;搜索摘要显示最近提交 2026-11-25;胶水代码 MIT,子模块各自许可(QEMU 部分为 GPL)。[已抓取] — [vphone-linux README](https://github.com/YahiaAngelo/vphone-linux)
- **WSL2 细节**:测试环境 Windows 11 + WSL2(Ubuntu 26.04,i7-14700K);建议 `.wslconfig` 设 `memory=24GB`、`processors=24`;WSL2 **没有宿主 GPU 的原生 Vulkan 驱动**(NVIDIA WSL 驱动只给 CUDA 与 D3D12),Mesa `dzn` 在 RTX 4080 SUPER 上测试"缺少所需扩展",所以用 **lavapipe(CPU Vulkan)**,限 4 线程;完整建机流程在 WSL2 上跑通,到达**已解锁的 iOS 26.6.2 主屏(1x 缩放)**,显示走 WSLg。已知问题:首次启动可能因太慢触发 "userspace panic: datamigrator plugin SpringBoard.migrator hang"(重跑 create-vm.sh 续上);无法做 CPU 绑核;文件必须放 Linux 文件系统而非 `/mnt/c`。[已抓取] — [docs/WSL.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/WSL.md)
- **KVM 细节(仅 Apple Silicon)**:只在一台 M1 Pro(16 GB,Omarchy-M,`linux-aurora` 内核)上测试过,"M2 should work in principle";需给宿主内核打补丁 `0001-kvm-arm64-userspace-exits-for-apple-guests.patch`,增加对 "Apple's own system registers (Op0 3, CRn 11/15)" 的退出、`struct kvm_arm_apple_fast` 快路径(世界切换、PAC key、SPRR 读、TTBR0 切换、JIT 的 SPRR 翻转在内核内处理);GXF/SPRR 与 Apple PAC 仍由 QEMU 模拟;能力号 253–256 与 **ChefKiss Inferno 的 KVM ABI 相同**。KVM 下约 60 秒 vphoned 就绪、"主屏约一分钟";GPU 走 Asahi 的 Honeykrisp Vulkan 驱动;已知问题:约每 15–20 次启动有一次 vphoned 事件循环卡死、不支持 guest 重启、电池供电慢约 40%。[已抓取] — [docs/KVM.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/KVM.md)
- **非 Apple 的 ARM64 宿主**:fork **HemangKumawat/vphone-spark** 把它移植到 NVIDIA DGX Spark(GB10,aarch64,Ubuntu 24.04.4,内核 6.17-nvidia),**默认仍用 TCG**:iOS 26.6.2 到主屏"约 3 分钟解锁";一台 20 核机器上用 btrfs reflink 克隆 14 台虚拟 iPhone(每台空闲占约 3.4–3.5 核,14 台约 87 GB RSS);"experimental native KVM (`ACCEL=kvm`) on 4 KiB-page Spark kernels"在 `kvm-spark` 分支,README 未说明是否能到主屏。[已抓取] — [vphone-spark](https://github.com/HemangKumawat/vphone-spark)

**iOS on Android**
- **HackiOS / HakiOS**(主仓库 oosexgang/hakios-xnu-kernel,3.0k stars、534 forks、2,445 commits):基于 Apple 开源 XNU(`xnu-12377.121.6`,"the kernel of Darwin 26 and 27")加自写 loader、驱动和 Apple 闭源部分的替身,目标是在高通手机和 QEMU 上启动 Darwin;不附带任何 Apple 固件。状态表:Darwin 27.2 (24B119,用 iPhone12,1 的文件构建) 在 **Snapdragon 780G 手机上到主屏,"从 RAM 加载、GPU 关闭、软件绘制"**;Darwin 26.6.2 (23G90) 于 **2026-10-31** 首次到主屏;QEMU 中到锁屏。GPU 关闭时"应用图标、Liquid Glass"等依赖 GPU 的内容画不出来;蓝牙等"尚未在手机上验证"。许可:自有部分 MIT,扩展 Apple 内核部分 APSL 2.0。[已抓取] — [hakios-xnu-kernel](https://github.com/oosexgang/hakios-xnu-kernel)
- 早期版本:基于 xnu-8796.121.2(iOS 16.5 内核)在 POCO X5 Pro 5G 上通过 `fastboot boot` 启动 UEFI、整个系统驻留 RAM、重启即回 Android;社区移植到 Redmi Note 10 Pro、Pixel 4、LG V60 等;"骁龙机会大,联发科基本不行"。早期报道称 Wi-Fi/蓝牙/蜂窝均不可用。[搜索摘要] — [hackios.net](https://hackios.net/en);[Korben](https://korben.info/en/hakios-boot-real-ios-android-smartphone.html);[Android Authority](https://www.androidauthority.com/ios-on-android-phones-3726001/)
- **Surface Duo 2 "iPhone Duo"**(2026-10-27 报道):开发者 SmuOS(None24)称在骁龙 888 的 Surface Duo 2 上原生启动 iOS 26,仓库 UniXNU-zeta(基于 UniXNU);报道一处说"双屏和触摸可用",另一处说"目前只有一块屏可用";难点是 Adreno 660 不支持 Metal,需要翻译层。单一媒体来源,且不同页面对"是否已在真机确认"说法冲突。[搜索摘要] — [Windows Latest](https://www.windowslatest.com/2026/10/27/ios-26-can-run-on-an-android-phone-and-a-developer-proved-it-on-microsofts-abandoned-surface-duo-by-turning-it-into-an-iphone-duo/)
- **Scion**(Scion-Project/scion,此处读取的是 deLiseLINO fork):"Android app that runs iOS in a virtual machine or an emulator on a Google Pixel 10",实验性、"尚无给其他机主的现成安装包"、不含 Apple 软件。两个后端:(1) QEMU 后端 "Pyre":把 Inferno 交叉编译成 `libqemu-system-aarch64.so`,模拟 iPhone 11 (t8030),iOS 14.x 到 SpringBoard,需用户提供 IPSW 且"需要该确切版本的 SEP 固件解密密钥",慢——"每条 Apple CPU 指令都经过 QEMU 的 TCG JIT";(2) AVF 后端:开源 XNU(经 HackiOS)"runs as a pKVM guest on the Pixel's own CPU cores",iOS 16.5 用户态约 80 秒到主屏,"Touch is still being fixed"。README 明确:**Apple 专有 CPU 指令在 Tensor 核心上不存在,所以 AVF 不是 QEMU 的直接替代**。许可 AGPL-3.0。[已抓取] — [scion](https://github.com/deLiseLINO/scion)

### Inferences
- 用户听到的"iOS 27 在 Linux 上运行"= vphone-linux(2026-10-28 起);"iOS 在 Android 上运行"最可能 = HackiOS/HakiOS 系(2026 年在 Android 圈刷屏、3k stars),其次是 Scion 与 Surface Duo 2 的演示。
- 两类技术路线本质不同:vphone-linux 运行的是 **未改的 Apple 内核 + SPTM/TXM + sepOS**(靠在 QEMU 里模拟 Apple 专有 CPU 扩展),保真度高但 x86 上只能 TCG;HackiOS 是 **自己从开源 XNU 编译内核 + 替身驱动**,能在普通 ARMv8 核心上原生/pKVM 跑,但需为每款 SoC 写驱动、没有 Metal GPU、离日常可用更远。
- 对"Windows 上跑 iOS"而言,vphone-linux 的 WSL2 路径是截至 2026-12 **唯一有文档记录、能在 Windows PC 上启动到现代 iOS(26.x)主屏的开源方案**,但它是 TCG + CPU 软渲染,仅适合研究/演示。

### Gaps
- 未找到 V2EX / linux.do / 52pojie / 看雪 上的对应讨论帖(搜索未返回中文论坛结果),不代表不存在。
- vphone-linux 网络是否稳定可用存在矛盾(README 写"未测试",PR 写 Safari 能打开维基百科)。
- `kvm-spark` 分支(非 Apple ARM64 上 KVM)的真实进度未知。
- Surface Duo 2 / UniXNU-zeta 的真实状态无法从一手来源核实。
- InfoQ(2026-09)关于 vphone-cli 跑 iOS 27 的文章未能打开原文。

---

## 二、Apple 自家的虚拟 iOS:PCC VRE 与 vphone(vphone-cli、super-tart-vphone)如何工作?能否移植出 macOS?

### Takeaway
2025 年底 Apple 在 PCC 的 cloudOS 26 固件里加入了 vphone600ap(虚拟 iPhone 研究机)组件;2026 年 1–2 月社区(wh1te4ever → Lakr233/vphone-cli)用 Virtualization.framework 私有接口 + 混合 cloudOS/iPhone 固件 + 约数十处启动链补丁,在 Apple Silicon Mac 上跑起了 iOS 26(后续到 27)。2026 年 10 月起它已被 vphone-linux 移植出 macOS(靠在 QEMU 中重实现 vresearch101 平台、SEP、ParavirtualizedGraphics)。

### Cited Findings
- 发现过程:"Apple had newly added vphone600ap-related components to PCC firmware, starting with cloudOS 26"(2025 年底被注意到);约 2026-01 有推文展示虚拟 iPhone 启动;wh1te4ever 于 2026-01-31 开始项目,截图日期 2026-02-24/25。基础是 Apple 开源的 security-pcc 中的 `vrevm`,它使用 Virtualization.framework 的私有方法。[已抓取] — [super-tart-vphone-writeup](https://github.com/wh1te4ever/super-tart-vphone-writeup)
- VM 配置:platform version 3、board ID 0x90、ISA 2;Boot ROM 为 `AVPBooter.vresearch1.bin`,SEP ROM 为 `AVPSEPBooter.vresearch1.bin` + SEPStorage 文件;添加 USB 键盘与 USB 触摸屏;内核版本字符串 `RELEASE_ARM64_VRESEARCH1`。[已抓取] — [super-tart-vphone-writeup](https://github.com/wh1te4ever/super-tart-vphone-writeup)
- 固件混搭:cloudOS 26.1 (23B85) + iOS 26.1 (iPhone17,3, 23B85);SystemVolume、OS、StaticTrustCache、RestoreRamDisk 等取自 iPhone 16 镜像,其余取自 PCC vphone 文件。补丁:AVPBooter/iBSS/iBEC/LLB 的 `image4_validate_property_callback` 置 0(绕过签名校验);TXM 三处补丁让未注册二进制视为已在 trustcache;kernelcache 绕过 SSV(`_apfs_vfsop_mount`、`_authapfs_seal_is_broken`、`_bsd_init`)。用 idevicerestore 经 DFU 恢复,再用 SSH ramdisk 手工装 Cryptex。[已抓取] — [super-tart-vphone-writeup](https://github.com/wh1te4ever/super-tart-vphone-writeup)
- Metal:最初不可用;把 PCC 里的 `AppleParavirtGPUMetalIOGPUFamily.bundle` 拷入后 `MTLCreateSystemDefaultDevice` 可用,还需从 PCC shared cache 逆向补出缺失的 `libAppleParavirtCompilerPluginIOGPUFamily.dylib`。即 guest 使用 Apple 的 **半虚拟化 GPU(AppleParavirtGPU)**,宿主由 macOS 的 ParavirtualizedGraphics.framework 提供。[已抓取] — [super-tart-vphone-writeup](https://github.com/wh1te4ever/super-tart-vphone-writeup)
- 宿主:仅 Apple Silicon;需关闭 SIP 与 AMFI;已确认 M3/16 GB/macOS 15.7.4 与 M1 Pro/32 GB/macOS 26.3。[已抓取] — [super-tart-vphone-writeup](https://github.com/wh1te4ever/super-tart-vphone-writeup)
- **vphone-cli(Lakr233)**:"runs iOS with Apple's Virtualization.framework and PCC research virtual machines",用途为安全研究/逆向/调试;MIT 许可;新 VM 使用 owngoal-dev 的 OpenAVB/OpenSEP 开源 Boot ROM;配套 Launchpad GUI、vphoned 自动化 API。[已抓取] — [vphone-cli README](https://raw.githubusercontent.com/Lakr233/vphone-cli/main/README.md)
- 需 macOS 15+(PV=3 虚拟化所需)、关闭 SIP/AMFI、必须物理机(不支持嵌套)。InfoQ(2026-09)报道其已能运行完整 iOS 27,并提供 root SSH 与 VNC;同文指出"尚不清楚未来 PCC VRE 是否继续包含运行 iOS VM 所需组件"。[搜索摘要] — [InfoQ](https://www.infoq.com/news/2026/09/ios-27-virtualization/);[Lakr233/vphone-cli](https://github.com/Lakr233/vphone-cli)
- App Store App:第三方工具 **vphone-apps**"searches the App Store, downloads an app, removes its FairPlay encryption and installs it on a running vphone",Apple ID 登录发生在 **Mac 端**(与 ipatool 共享会话),不是在 guest 内登录;"Only macOS on Apple Silicon (arm64) is supported"。[已抓取] — [vphone-apps](https://github.com/securityvoid/vphone-apps)
- 局限(第三方描述):"Download or installation success does not guarantee launch, login or runtime compatibility";"vphone SEP limitations also affect Apple ID / iCloud";"App compatibility is patchy"。[搜索摘要] — [easy-vphone](https://github.com/dikeckaan/easy-vphone);[vphone-pentest](https://github.com/NonBytes/vphone-pentest)
- PCC VRE 本体:Apple 于 2024-10 公布,面向 Apple Silicon Mac(16 GB+、macOS 15.1+),含虚拟 SEP 与半虚拟化图形,用 `csrutil allow-research-guests` 开启。[背景知识,security.apple.com 本次被阻断未核实] — [Apple Security Research](https://security.apple.com/blog/pcc-security-research/)

### Inferences
- vphone 之所以可行,是因为 Apple 官方为 PCC 研究提供了"无需真实 SEP 硬件、无需真实 AGX GPU"的 **虚拟平台**(虚拟 SEP + AppleParavirtGPU + virtio 类设备),绕开了以往 QEMU 路线里最难的两块(SEP、GPU)。
- "能否移植出 macOS":已被 vphone-linux 证明可以,但代价是在 QEMU 里重写 Apple 的 hypervisor 侧:GXF/SPRR/Apple PAC CPU 模型、SEP 协处理器模型、ParavirtualizedGraphics 宿主端 + Metal→Vulkan 翻译。
- 该路线依赖 Apple 持续在 cloudOS 固件中发布 vphone 组件;Apple 可随时移除或加检测(第三方评论同样指出此风险),长期可持续性不确定。
- 该路线跑的是研究固件 + 打补丁的启动链(签名校验、SSV、trustcache 被绕过),对"正常用户登录 Apple ID / iCloud / App Store"并不友好。

### Gaps
- vphone-cli 官方文档站(lakr233.github.io/vphone-cli)未读取,具体支持版本表、guest 内 Apple ID / iCloud 登录是否可行没有一手结论。
- Apple 对 vphone-cli 的官方态度/是否有封堵动作:未找到来源。
- vphone-apps 的 FairPlay 解密在 vphone-linux(非 Mac 宿主)上是否可用:文档明确只支持 macOS,Linux 上未见报告。

---

## 三、QEMU 系 iOS 模拟的现状(QEMU-iOS、qemu-t8030、Inferno、xnu-qemu-arm64、Corellium 及后继)

### Takeaway
传统 QEMU 路线里,公开可用且能到 SpringBoard 的只有:devos50 的 QEMU-iOS(iPod touch 1G/2G,iPhone OS 1.x–3.x 级别)和 ChefKiss Inferno(iPhone 11/t8030,iOS 14.x 有文档;更高版本为实验性);Inferno 的 GitHub 仓库已于 2026-11-01 归档并迁往自建 Git,但其代码成为 vphone-linux 与 Scion 的共同基座。Corellium 仍是唯一商业化、覆盖 iOS 26/iPhone 17 的方案,但只跑在 ARM 服务器/云上。

### Cited Findings
- **QEMU-iOS(devos50)**:支持 iPod Touch 1G 与 2G;2G 运行 iOS 2.1.1,多点触控驱动可用,FOSDEM 2024 幻灯片称重点是 2G 稳定性;当时 2G 的联网与 USB(iTunes)未解决。fork samhenrigold/qemu-ios 报告 iPod touch 2G 跑 iOS 3.1.3 到可用主屏、能联网、能跑解密 App。[搜索摘要] — [devos50/qemu-ios](https://github.com/devos50/qemu-ios);[devos50 blog](https://devos50.github.io/blog/2023/ipod-touch-2g-qemu);[samhenrigold fork](https://github.com/samhenrigold/qemu-ios/releases)
- **ChefKiss Inferno**(原名 QEMUAppleSilicon,fork 自 TrungNguyen1909/qemu-t8030):"derivative of the QEMU project which provides Apple ARM device guest support";GitHub 上 4.0k stars、333 forks;**仓库"archived by the owner on Nov 1, 2026"**,README 写明"moved to https://git.chefkiss.dev/AppleHax/Inferno";许可 GPL-3.0(另含 AGPL-3.0 等文件);topics 含 `iphone-11`、`springboard`、`secure-enclave-processor`。[已抓取] — [ChefKissInc/Inferno](https://github.com/ChefKissInc/QEMUAppleSilicon)
- Inferno 版本支持(据 Scion 文档转述 Inferno 现状,2026 年末):iOS 14.x"Supported,有文档可到 SpringBoard";iOS 13、15–18、26"Experimental,能否到 UI 无文档";iOS 27"Unsupported";只有 iPhone 11(iPhone12,1 / n104ap)"能在 Inferno 里走到 UI";需用户提供 IPSW 以及"该确切版本的 SEP 固件解密密钥"。[已抓取] — [scion README](https://github.com/deLiseLINO/scion)
- 2025 年 HN 讨论中有评论称 Inferno"iOS 18 已经能跑、26 在路上"(传闻级)。[搜索摘要] — [HN 44258670](https://hn.svelte.dev/item/44258670)
- Inferno 自带一套 KVM ABI(能力号 253–256 + `KVM_ARM_SET_WRITE_PROTECT`),被 vphone-linux 的内核补丁沿用,说明 Inferno 也在做"Apple Silicon 宿主上的 KVM 加速"。[已抓取] — [vphone-linux docs/KVM.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/KVM.md)
- 非官方 iPhone 端前端 Inferno-iOS(MakrSas)存在,需要按 ChefKiss 指南自建越狱 guest 镜像。[搜索摘要] — [Inferno-iOS v0.3](https://newreleases.io/project/github/MakrSas/Inferno-iOS/release/v0.3)
- **qemu-t8030(TrungNguyen1909)**:iPhone 11 / iOS 14(NixOS wiki 记"iPhone 11 with iOS 14.0 beta 5"),是 Inferno 的上游,原仓库已基本停滞。[搜索摘要] — [NixOS wiki](https://wiki.nixos.org/wiki/IOS_Emulation);[qemu-t8030 wiki](https://github.com/TrungNguyen1909/qemu-t8030/wiki/USB-and-Restore)
- **alephsecurity/xnu-qemu-arm64**:早期(2019–2020)研究项目,模拟 iPhone 6s Plus 跑 iOS 12.1 内核到 shell 级别,无完整 SpringBoard/图形,已停更;Docker-eyeOS 是其容器封装。[背景知识 + 搜索摘要] — [xnu-qemu-arm64](https://github.com/alephsecurity/xnu-qemu-arm64/blob/master);[Docker-eyeOS](https://www.GitHub.com/sickcodes/Docker-eyeOS)
- 2025-04 Hackaday 报道过(eShard)在 QEMU 上模拟 iPhone 11 跑 iOS 14 到 SpringBoard 的工作,图形为软件渲染。[搜索摘要/背景知识,细节未核实] — [Hackaday](https://hackaday.com/2025/04/06/emulating-iphone-on-qemu)
- **Corellium(商业)**:2025-06 被 Cellebrite 以 2 亿美元收购(1.7 亿现金 + 最多 3000 万对赌);7.7 版本支持 iPhone 17 机型与 iOS 26.0.x 虚拟测试;入门价"begins at $9,995 USD",另有 Solo 按设备小时计费;可云端或本地部署(本地为定制 Arm 设备);2026-03-31 Cellebrite Spring Release 把 Corellium 带到 Google Cloud(公开预览)。[搜索摘要] — [Corellium blog](https://www.corellium.com/blog/corellium-introduces-ios-26-support-and-newest-mobile-device-models);[9to5Mac](https://9to5mac.com/2025/06/05/cellebrite-acquires-corellium-for-200-million/);[Cellebrite Spring Release](https://www.nasdaq.com/press-release/cellebrite-spring-release-new-industry-leading-device-access-and-multi-cloud)

### 各项目 Windows 宿主可行性一览(综合上述来源的判断)

| 项目 | iOS 版本 / 到 SpringBoard | GPU | 宿主 | Windows 宿主可行性 | 许可 / 活跃度(2026-12) |
|---|---|---|---|---|---|
| vphone-linux | iOS 26.6.2、27.0.1、27.1 到主屏 | reims-vgpu + metal2vulkan(Vulkan);WSL2 下 lavapipe 软渲染 | Linux x86-64 (TCG)、Asahi 系 Linux on M1 (KVM)、WSL2 | **可行但慢**:WSL2 文档化跑通 26.6.2 主屏@1x;无原生 Windows 版 | MIT 胶水 + GPL QEMU;非常活跃(2026-11 仍在提交) |
| vphone-cli | iOS 26.x、27 | Apple ParavirtualizedGraphics(原生 Metal) | 仅 Apple Silicon Mac | 不可行(依赖 Virtualization.framework) | MIT;活跃 |
| Inferno (ChefKiss) | iOS 14.x 有文档;13/15–18/26 实验 | 无 Metal 硬件加速的公开记录(见 Gaps) | Linux/macOS(源码树含 win32 文件但无支持声明) | 理论上经 WSL2 以 TCG 运行;无官方 Windows 支持声明 | GPL-3.0;GitHub 2026-11-01 归档,迁至自建 Git |
| QEMU-iOS (devos50) | iPhone OS 1.x–2.1.1(fork 到 3.1.3) | 老式软件帧缓冲 | 标准 QEMU 宿主 | 较可行(32 位 ARM 老设备,TCG 足够快),但只是怀旧系统 | GPL;低活跃 |
| qemu-t8030 / xnu-qemu-arm64 | iOS 14 / iOS 12.1(无完整 UI) | 无 | Linux/macOS | 无实用价值 | 停滞 |
| Corellium | 至 iOS 26.0.x、iPhone 17 | 自研(闭源) | 自家 ARM 服务器/云(浏览器访问) | 可从 Windows 浏览器使用云端实例;不在 Windows 本机运行 | 商业,$9,995 起 |
| HackiOS/HakiOS | Darwin 26.6.2 / 27.2 主屏(软件绘制) | GPU 关闭;Adreno Metal 在研 | 骁龙手机裸机、QEMU(锁屏) | 与 Windows 无关(除非在 QEMU 里跑,仅到锁屏) | MIT + APSL;很活跃 |
| Scion | iOS 14(QEMU)、16.5(pKVM) | — | Pixel 10 | 无关 | AGPL-3.0;实验 |

### Inferences
- 2026 年的重心已从"模拟真实 iPhone 硬件(t8030)"转向"模拟 Apple 官方的虚拟研究平台(vresearch101)":后者不需要逆向 AGX GPU、真实 SEP 硬件、基带等,因此直接跨到了 iOS 26/27。Inferno 的 CPU/SEP 模拟成果被复用,而不是被淘汰。
- 对新版 iOS,老路线(Inferno/t8030)要到 SpringBoard 仍然只有 iOS 14 有可靠文档,且需要特定 SEP 固件密钥,门槛高于 vphone 路线。

### Gaps
- chefkiss.dev 文档站与新 Git 站被阻断,Inferno 当前(2026-12)的官方支持矩阵、是否有 GPU 加速、是否支持 Windows 构建均未能从一手来源确认;表中 Inferno 的描述部分来自第三方(Scion README)。
- devos50/qemu-ios 2025–2026 的提交活跃度未核实。
- Corellium 本地部署硬件价格、是否支持 iOS 27:未找到。
- 未发现其他 2025–2026 年"在 x86 Windows 原生运行完整 iOS"的可信项目;市面上自称"iOS emulator for Windows"的多为模拟器外观的 UI 仿制或云串流(本主题外,未展开)。

---

## 四、完整系统路线的硬性障碍

### Takeaway
最硬的障碍是 **CPU 架构与 Apple 专有扩展**(x86 宿主只能 TCG;ARM 宿主的 KVM/WHPX 也不认识 GXF/SPRR/Apple PAC,需要改内核级 hypervisor),其次是 **GPU(Windows 上目前只有 CPU 软渲染可用)** 与 **Apple 服务(无 App Store / Apple ID)**;SEP 与启动链签名在 vphone 路线下已基本被"虚拟 SEP + 开源 Boot ROM + 补丁"解决。

### Cited Findings
- **x86 无硬件虚拟化**:"On x86 the guest's arm64e code runs under TCG (there is no hardware virtualization of arm64 on x86)"。[已抓取] — [vphone-linux README](https://github.com/YahiaAngelo/vphone-linux)
- **Apple 专有 CPU 扩展**:即使在 Apple Silicon 宿主上用 KVM,也需补丁内核以捕获"Apple's own system registers (Op0 3, CRn 11/15)",GXF/SPRR 与 Apple PAC 仍在 QEMU 中模拟;SPTM/TXM 依赖 GXF/SPRR。Scion 文档:Apple 专有 CPU 指令在 Tensor 核心上不存在,pKVM 不能直接替代 QEMU。[已抓取] — [docs/KVM.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/KVM.md);[scion](https://github.com/deLiseLINO/scion)
- **新指令集持续追加**:iOS 27 用到 FEAT_CSSC、`AUTIASPPC/AUTIBSPPC`、`ADDPT/SUBPT/MADDPT/MSUBPT` 等新指令;TCG 实现前 iOS 27.1 首次启动"crawled at a trap per CSSC instruction",实现后 Duo 解锁时间从约 388 s 降到约 107 s。[已抓取] — [PR #5](https://github.com/YahiaAngelo/vphone-linux/pull/5)
- **SEP**:vphone 路线在"emulated SEP"上运行真实 sepOS,配开源 OpenSEP Boot ROM 与 SEPStorage 文件;老的 Inferno/t8030 路线需要"该确切版本的 SEP 固件解密密钥"。第三方称"vphone SEP limitations also affect Apple ID / iCloud"。[已抓取/搜索摘要] — [vphone-linux README](https://github.com/YahiaAngelo/vphone-linux);[scion](https://github.com/deLiseLINO/scion);[easy-vphone](https://github.com/dikeckaan/easy-vphone)
- **GPU/Metal**:guest 侧是 AppleParavirtGPU;宿主侧需重实现 ParavirtualizedGraphics 并把 Metal 翻译成 Vulkan;仅 NVIDIA 测试过;**WSL2 无宿主 Vulkan 驱动(NVIDIA WSL 驱动只有 CUDA/D3D12,Mesa dzn 缺扩展),只能 lavapipe CPU 渲染**。HackiOS 裸机路线则是"GPU off、软件绘制",图标与 Liquid Glass 画不出。[已抓取] — [docs/WSL.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/WSL.md);[hakios-xnu-kernel](https://github.com/oosexgang/hakios-xnu-kernel)
- **启动链/完整性**:需绕过 image4 签名校验、SSV 封印、TXM trustcache(详见第二节补丁清单)。[已抓取] — [super-tart-vphone-writeup](https://github.com/wh1te4ever/super-tart-vphone-writeup)
- **App Store / Apple ID / FairPlay**:vphone-spark README:"no App Store, no Apple ID";Mac 上的 vphone-apps 用"宿主端登录 + FairPlay 脱壳 + 侧载"绕行,仅支持 macOS,且"安装成功不保证能启动/登录/运行"。Linux 侧只记录了自编译 App(xtool)免签安装。[已抓取] — [vphone-spark](https://github.com/HemangKumawat/vphone-spark);[vphone-apps](https://github.com/securityvoid/vphone-apps);[vphone-linux README](https://github.com/YahiaAngelo/vphone-linux)
- **QEMU WHPX on ARM64**:"WHPX support for Arm"补丁系列自 2025-07 RFC 迭代到 2026-02-05 的 v22("hopefully the last revision, should be ready to merge");QEMU master 文档已描述 WHPX 支持 x86_64 与 arm64 Windows,并提到 QEMU 11.0;arm64 最低要求 Windows 11 24H2(2025-04/05 更新),不支持 SVE/SME。[搜索摘要] — [patchew v22](https://patchew.org/QEMU/20260205152432.78208-1-mohamed@unpredictable.fr);[QEMU WHPX docs](https://www.qemu.org/docs/master/system/whpx.html)
- **资源与稳定性**:WSL2 上建议 24 GB 内存分配;首次启动数据迁移 20+ 分钟且可能看门狗 panic;恢复流程中 USB 阶段可能挂起需重试。[已抓取] — [docs/WSL.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/WSL.md);[v0.3 release](https://github.com/YahiaAngelo/vphone-linux/releases/tag/v0.3)

### Inferences
- **Snapdragon X(Windows on ARM)笔记本并不能"白捡"硬件加速**:WHPX-arm64 是通用 ARMv8 虚拟化接口,无法像 vphone-linux 的 KVM 补丁那样在 hypervisor 内加 Apple 系统寄存器陷入与快路径(需要改 Hyper-V 本身);因此在 Windows on ARM 上现实选项仍是 TCG(ARM-on-ARM 的 TCG 仍是二进制翻译,不是原生执行)。这是基于 KVM.md 的补丁需求做出的推断,未找到任何人在 WHPX 上跑 Apple guest 的报告。
- 16K 页:Apple guest 使用 16K 页;vphone-spark 特别注明其 KVM 实验针对"4 KiB-page Spark kernels",暗示宿主页大小/stage-2 映射是需要专门处理的问题;TCG 下页大小由软件 MMU 处理,不构成障碍(推断)。
- PAC:Snapdragon X / Cortex-X925 等 ARMv8.3+/v9 核心有标准 PAC,但 Apple 使用带专有扩展的 PAC(KVM.md 称 "Apple PAC are emulated in QEMU"),标准 PAC 不能直接透传(推断)。
- 激活/iCloud/推送:研究固件 + 伪造序列号/ECID("AAAAAA1337")的虚拟机不具备 Apple 签发的设备身份,正常激活与 iCloud 登录预计不可用或受限;目前只见"侧载"而非"guest 内登录 App Store"的成功记录(推断 + 上述来源)。
- 法律层面:IPSW 许可只允许在 Apple 品牌硬件上运行 iOS;各项目均不分发 Apple 固件并提示用户自行遵守 Apple 协议(Scion README 明示)。在非 Apple 硬件(含 Windows PC)上运行属于许可范围外的研究用途。

### Gaps
- 没有找到任何关于"WHPX-arm64 + Apple guest"或"Snapdragon X 上跑 vphone-linux"的实测报告。
- WSL2 on ARM 是否暴露 KVM、能否加载打补丁内核跑 `ACCEL=kvm`:无来源。
- guest 内 Apple ID / iCloud / iMessage / 推送在 vphone(任一宿主)上的确切可用性没有一手文档;DRM 流媒体、银行类 App 的环境检测结果亦无数据。
- 音频、相机、传感器、蜂窝在 vphone-linux 上的状态:README 仅写"audio 未测试",其余未提及。

---

## 五、性能:x86-64 上 QEMU TCG 全系统模拟 ARM64 到底多慢?与 ARM64 宿主 KVM/WHPX 对比

### Takeaway
在顶级桌面 CPU(i7-14700K + RTX 4080 SUPER)上,TCG 下的虚拟 iPhone 冷启动到解锁约 1–5 分钟(优化后约 1–3 分钟),冷启动 App 约 13–20 秒、热启动 2–8 秒,滚动可达约 60 fps 但有卡顿,空闲时 8 个 vCPU 约 80% 占用——"能用于研究,远慢于真机";Apple Silicon 上 KVM 约 1 分钟到主屏。WSL2 因 CPU 软渲染更慢。没有找到权威的"慢 N 倍"统一系数。

### Cited Findings
- x86 TCG(i7-14700K,8 vCPU)启动:较早测量"vphoned up after 66–107 s, unlocked after 186–282 s";后续 TCG 优化后到解锁 171–187 s;2026-11-09 release check:冷缓存到解锁约 65 s,热运行 62/62/86 s(旧版 v0.4 为 155/121/72 s);PR #5 实验机:vphoned 68 s、解锁 167 s。[已抓取] — [docs/PERFORMANCE.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/PERFORMANCE.md);[PR #5](https://github.com/YahiaAngelo/vphone-linux/pull/5)
- App 启动:点按打开约 19–20 s 冷(日历、照片)、4–8 s 热(2026-10-19 测量);另一组:日历 13.6 s 冷/4.8 s 热,地图 7.1 s 冷/1.7 s 热;iPhone Duo(iOS 27.1)首次开日历 12.7–19.6 s(优化前 22.6 s 至超时)。[已抓取] — [docs/PERFORMANCE.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/PERFORMANCE.md)
- 帧率:设置页滚动优化后"about 60–68 frames/s on average, with occasional 50–110 ms stalls"(优化前约 37);主屏翻页热态 24–38 fps;冷缓存"about 20 frames/s"。[已抓取] — [docs/PERFORMANCE.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/PERFORMANCE.md)
- CPU 开销构成:"all 8 vCPUs were about 80% busy at rest";主屏翻页时 QEMU 自身 60%、guest 内核 15%、guest 用户态 24%;间接跳转查找约占 vCPU 时间三分之一("about 27 million per second during app launches");TCG 线程落在 E-core 上更慢。[已抓取] — [docs/PERFORMANCE.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/PERFORMANCE.md)
- 首次启动:"A first boot spends 20+ minutes migrating data"(TCG)。[已抓取] — [v0.3 release](https://github.com/YahiaAngelo/vphone-linux/releases/tag/v0.3)
- ARM64 宿主 + TCG(DGX Spark,20 核):到主屏约 3 分钟解锁;每台空闲虚拟机占约 3.4–3.5 核。[已抓取] — [vphone-spark](https://github.com/HemangKumawat/vphone-spark)
- Apple Silicon + KVM(M1 Pro):vphoned 约 60 s 就绪、"home screen in about a minute";Boot ROM/LLB/iBoot/SPTM/TXM/XNU/sepOS"run natively under KVM instead of TCG";残余开销:GIC CPU 接口退出"still about 38% of QEMU's exit time"、影子页表导致"~110k/s TLB flushes";16 次启动 × 每次 6 次 Safari 启动的浸泡测试通过;电池供电慢约 40%。[已抓取] — [docs/KVM.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/KVM.md)
- Pixel 10(Tensor G5)+ pKVM 跑 HackiOS XNU + iOS 16.5 用户态:约 80 秒到主屏;同机 QEMU-TCG 跑 iPhone 11/iOS 14 被描述为"slow"。[已抓取] — [scion](https://github.com/deLiseLINO/scion)
- WSL2:lavapipe"draws on the CPU",帧率低于 GPU 且占用本可给 guest 的核心;建议 1x 缩放、`LP_NUM_THREADS` 调低;首启曾因太慢触发 SpringBoard.migrator 看门狗 panic。未给出具体 fps。[已抓取] — [docs/WSL.md](https://github.com/YahiaAngelo/vphone-linux/blob/main/docs/WSL.md)

### Inferences
- 以"冷启动 App 13–20 s vs 真机约 1 s 以内"粗估,x86 高端桌面 TCG 的体感慢约一个数量级(10× 上下);通用经验值里 QEMU TCG 跨架构全系统模拟常见 5–20× 的减速 [背景知识,未找到本次可引用的基准]。这里额外叠加了 PAC/GXF/SPRR 的软件模拟与 Metal→Vulkan 翻译开销。
- 该性能数字的前提是 14 代 i7 的 8 个 P 核 + 独显 Vulkan;普通笔记本(4–6 个性能核、核显)会明显更差;WSL2 再叠加 CPU 光栅化,只能算"能启动、能点"。
- KVM 相对 TCG 在启动时间上的优势在最新版本里并不悬殊(约 60 s vs 约 65–170 s),但 KVM 下 CPU 密集型负载(JIT、Safari)应有数量级差距(推断;文档未给直接对比)。
- 对"Windows 上日常使用 iOS App"的目标:完整系统路线在 2026-12 的状态是 **技术上可启动、实用上不可用**(慢、无 App Store、无 GPU 加速于 WSL2、稳定性靠重试)。

### Gaps
- 无 Geekbench 类 guest 内基准,无"相对真机 N 倍慢"的一手数据。
- 无 Snapdragon X + WHPX/KVM 的任何实测数字。
- 无 AMD/Intel 核显、非 NVIDIA 显卡下的性能数据。
- Corellium 的性能指标未调研到公开数据。
