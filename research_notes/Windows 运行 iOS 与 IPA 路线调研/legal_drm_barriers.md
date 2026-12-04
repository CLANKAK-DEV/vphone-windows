# 法律、DRM 与实际分发障碍(Windows 上运行 iOS 全系统 / IPA 应用,截至 2026 年 12 月)

> 说明:本笔记为信息整理,不构成法律意见。路线 A = 在 Windows 的模拟器/VM 中启动真实 iOS 固件;路线 B = 用户态兼容层运行 IPA(加载 IPSW 中 dyld shared cache 的 Apple 原版框架,或 clean-room 重写框架)。
> 检索局限:本次会话的网络策略屏蔽了 www.apple.com、touchhle.org、www.infoq.com 等主机的直接抓取,因此 Apple SLA 原文、touchHLE FAQ、InfoQ 文章未能逐字核对;相关条目来自搜索引擎摘要或 GitHub 原始 README,已逐条标注。凡未能在本次检索中找到来源的内容,一律放在各节 "Gaps" 中并注明"背景知识、未核实"。

## 1. FairPlay DRM:App Store IPA 如何加密、为何第三方运行时无法解密、解密 IPA 的实际来源与合法性

### Takeaway
App Store 分发的 IPA 主二进制被 FairPlay 加密(Mach-O 加密信息段里 cryptid=1),密钥与购买账号绑定,第三方运行时自身没有任何合法途径解密;实践中所有"在非 iPhone 上跑 IPA"的项目(touchHLE、PlayCover)都只接受**用户自行提供的已解密 IPA**。2025–2026 年解密工具链明显进步(出现"每个 Apple 账号只需越狱设备一次、之后离线解密"以及"借 Apple Silicon Mac 解密"的工具),但这只降低了技术门槛,没有改变法律性质。

### Cited Findings
- Mach-O 头用加密信息记录加密区的偏移、大小和方式,cryptid=1 表示 FairPlay 加密。— [besthub.dev FairPlay 分析](https://www.besthub.dev/articles/analysis-of-apple-fairplay-drm-architecture-obfuscation-techniques-and-weaknesses-c81b1635f385);[decompiler.com](https://www.decompiler.com/ipa)
- 传统做法是"运行时内存转储":应用在真机上由内核解密后,从内存读出明文 __TEXT,再把输出文件的 cryptid 改为 0(dumpdecrypted 即如此)。仅把 cryptid 从 1 改 0 而不替换明文是无效的;反之明文二进制若仍标 cryptid=1,内核会再次"解密"导致崩溃。— [stefanesser/dumpdecrypted](https://www.github.com/stefanesser/dumpdecrypted/blob/master/dumpdecrypted.c);[noh.am](https://noh.am/en/posts/decrypting/)
- **ipadecrypt(londek)**:README 称可"在你的电脑上"解密 FairPlay 应用,日常使用"no device in the loop";越狱设备只在 `bootstrap` 阶段"每个 Apple 账号恰好需要一次",用来生成可复用的账号凭据;离线解密支持 arm64 / arm64e / arm64_32 / 32 位 ARM,使用 IPA 内 `.supf`/`.v5.supf`、`.supp`/`.v4.supp` 中的页密钥;离线失败时回退到越狱设备。测试环境为 iOS 16.7.11(palera1n rootless、Dopamine,iPhone 8 Plus),"iOS 10+ 预期可用于 mint"。设备上需至少一个已购 App Store 应用来触发 FairPlay。App Store 下载客户端基于 majd/ipatool 的 Apple Configurator 伪装。MIT 许可,页面无单独法律免责声明。搜索摘要称其声称可处理 iOS 26 应用。— [github.com/londek/ipadecrypt](https://github.com/londek/ipadecrypt)
- **UnFairPlay(DrWhax)**:在 Apple Silicon Mac 上登录原生 Mac App Store、安装并打开一次某 iPhone/iPad 应用,用同一 Apple 账号下载对应加密 IPA,从已注册的 Mac 恢复 FairPlay 模型来解密,再构建本地签名的 macOS 应用;README 声明作者不纵容盗版、凭据盗窃、版权侵权或未经授权分发解密应用。— [pkg.go.dev/github.com/DrWhax/unfairplay](https://pkg.go.dev/github.com/DrWhax/unfairplay);[unfairplay wiki](https://github.com/DrWhax/unfairplay/wiki)
- 其他解密工具:Siguza/UnFairPlay、yacd("iOS 13.4.1 及以下无需越狱解密 FairPlay 应用")、RootHide/FairFree(自称"无需解密即可在 M1/M2 macOS 上运行任意 ipa",属社区自述、未验证)。— [Siguza/UnFairPlay](https://github.com/Siguza/UnFairPlay);[yacd](https://github.com/derekselander/yacd);[FairFree](https://github.com/RootHide/FairFree)
- **PlayCover**(Apple Silicon Mac 上运行 iOS 应用,macOS 12+)只接受解密 IPA;实测中 Netflix、Instagram 的加密 IPA 被拒,提示 "This app is encrypted! Please use a decrypted IPA."。— [applegamingwiki PlayCover](https://applegamingwiki.com/wiki/PlayCover);[machow2 评测](https://machow2.com/playcover-review/)
- **touchHLE** README:"the app binary must be decrypted to be usable";"Only use touchHLE to emulate software you have obtained legally";"This project is not affiliated with or endorsed by Apple Inc in any way."— [touchHLE README](https://raw.githubusercontent.com/touchHLE/touchHLE/trunk/README.md)
- 关于合法性的通俗说法(媒体评论,非法律意见):为个人使用解密自己的应用并研究被认为可接受,但不能合法分享解密后的应用。— [iDownloadBlog](https://www.idownloadblog.com/?p=958490)
- Appetize.io 文档:只支持 iOS Simulator 构建(.app),"不支持 App Store 分发的设备构建(.ipa)"——即商业云端"iOS 模拟"服务也绕开 FairPlay,只跑开发者自己编译的模拟器版本。— [Appetize docs](https://docs.appetize.io/platform/uploading-apps/ios)

### Inferences
- 对路线 B:运行时**不应内置任何 FairPlay 解密能力**(那是 DMCA §1201 意义上最危险的部分,见第 5 节 Yuzu),只接受明文 Mach-O(cryptid=0)。可运行的应用集合在实践中只有:(1) 用户用上述工具自行解密的已购应用;(2) 开发者提供的未加密构建(Xcode 导出的 development / ad-hoc / enterprise 签名包在上传 App Store 之前是明文的——此点为业内常识,本次未找到权威引用,见 Gaps);(3) 开源应用自行编译。因此"装上就能跑 App Store 里的任何应用"在法律和技术上都不成立。
- 对路线 A:若完整系统(含内核 FairPlay 实现、fairplayd、以及 SEP/激活链)能在 VM 中正常工作,理论上由系统自身解密;但 vphone-cli 等研究型 VM 需要打补丁才能启动(第 4 节),FairPlay / App Store 能否工作缺乏可靠资料。
- "每账号越狱一次即可离线解密"的 ipadecrypt 和"用 Mac 解密"的 UnFairPlay 意味着用户侧获取明文 IPA 的门槛在 2026 年已显著降低,但仍需要一台越狱 iPhone 或一台 Apple Silicon Mac——Windows 用户没有纯 Windows 的合规路径。

### Gaps
- 未找到权威一手资料逐条确认:`LC_ENCRYPTION_INFO_64` 的字段细节、密钥按账号绑定的精确机制(sinf / SC_Info / supp/supf)、fairplayd 与 SEP 的分工;frida-ios-dump、bagbak、TrollDecrypt 三个工具本次搜索未返回结果(背景知识:三者均为真机运行时转储类工具,前两者依赖越狱+Frida,TrollDecrypt 依赖 TrollStore;未核实当前支持的 iOS 版本)。
- "已解密 IPA 可用份额"的任何量化数据均未找到;TestFlight 构建是否 FairPlay 加密、企业签名(in-house)包为明文——均属背景知识,本次未取得可引用来源。
- 解密自己已购应用在美国是否构成 §1201(a)(1) 规避、是否有豁免覆盖,未找到判例或权威分析;欧盟/中国同样没有找到直接针对"个人解密 IPA"的案例。

## 2. 代码签名、App Attest/DeviceCheck、越狱与模拟器检测、反作弊与封号、Apple 服务依赖、设备激活

### Takeaway
即使二进制能加载运行,大量主流应用会因**服务端证明**而失败:App Attest 依赖 Secure Enclave 硬件密钥并由 Apple 服务器背书,在模拟器上直接不可用,服务端被建议把"缺少证明"当作风险信号。任何非真机环境都无法伪造这一信任链,这是工程上无解、也不应尝试绕过的部分。

### Cited Findings
- Apple 工程师在开发者论坛说明:App Attest 在 iOS/iPadOS 14+ 且**带 SEP 的设备**上受支持;iOS 模拟器返回不可用(`.unavailable` / `isSupported == false`),必须用真机测试。— [Apple Developer Forums 732459](https://developer.apple.com/forums/thread/732459);[DCAppAttestService 文档](https://developer.apple.com/documentation/devicecheck/dcappattestservice.md)
- Apple 的指导(Establishing Your App's Integrity 相关讨论):客户端自报"不支持"不可信,被篡改的应用可以直接移除 App Attest 调用;缺少证明应被服务端视为"越来越强的风险信号"。— [Apple Developer Forums 653631](https://developer.apple.com/forums/thread/653631)
- 生产环境中约 0.23% 的真机也会报告 `isSupported == false`(开发者报告)。— [Apple Developer Forums 802590](https://developer.apple.com/forums/thread/802590)
- 论坛帖子显示 macOS 27 上 App Attest 仅支持在用户上下文运行的完整 Mac 应用(daemon、系统扩展等不可用),且有开发者报告 `isSupported` 在 macOS 27 上恒为 false。(搜索摘要,未打开原帖)— [Apple Developer Forums 836329](https://developer.apple.com/forums/thread/836329)
- 《原神》官方反作弊政策:检测到第三方软件可能被判定为作弊并封号;处罚不透明,官方不公布检出率。搜索未返回 PlayCover 导致封号的具体可靠报道。— [HoYoLAB 官方公告](https://www.hoyolab.com/article/18005);[Sportskeeda 综述](https://sportskeeda.com/esports/can-genshin-impact-mods-get-banned-official-guidelines-past-instances)
- vphone-cli(在 Apple Silicon Mac 上用 Virtualization.framework 跑虚拟 iPhone)新 VM 的启动 ROM 来自社区的 OpenAVB / OpenSEP 项目,而不是 Apple 真 SEP——说明全系统 VM 路线里 SEP 是被替代/模拟的。— [Lakr233/vphone-cli README](https://raw.githubusercontent.com/Lakr233/vphone-cli/main/README.md)

### Inferences
- 没有真实 SEP 与 Apple 背书的设备身份,App Attest、DeviceCheck、Apple Pay、(很可能还有)iMessage/FaceTime 激活、部分 iCloud 功能都无法通过;银行、支付、流媒体、头部手游这类最有用户需求的应用,恰恰是最依赖证明与反作弊的,兼容层能"稳定可用"的更可能是离线应用、单机游戏、开源/自编译应用。
- 对游戏:在非官方环境登录等同于使用"第三方软件",有封号风险;项目文档必须显式警告,且不得提供反检测/绕过功能(那会从"互操作"滑向"规避与作弊工具")。
- 路线 B 完全不存在 Apple ID 登录、APNs 推送、StoreKit 内购、Game Center 的合法实现途径(这些是 Apple 私有服务协议 + 设备证书);只能缺省/桩实现,依赖它们的应用会功能残缺。

### Gaps
- 设备激活(Albert 服务器、activation record)、APNs 设备证书、IAP 收据校验、Game Center 在虚拟/模拟环境中的具体行为,本次没有检索到可引用来源;vphone-cli 文档站(Quick Start、研究笔记)未能抓取,不清楚其对激活、App Store、iCloud 的实际支持情况。
- PUBG Mobile 等游戏针对 iOS 模拟环境的检测与封号政策,未找到可靠来源(背景知识:腾讯对 Android 模拟器玩家采取独立匹配池,未核实是否有 iOS 对应政策)。
- 越狱检测的常见手法(文件路径、fork、dyld 镜像检查等)对兼容层的影响属工程常识,未单独取证。

## 3. Apple iOS SLA、IPSW / dyld shared cache / 框架的再分发

### Takeaway
iOS 软件许可协议只许可在 Apple 品牌设备上使用,并禁止复制、反编译、逆向、解密和再分发;因此项目方**绝不能分发** IPSW、dyld shared cache 或任何 Apple 框架二进制,只能让用户自行从 Apple CDN 下载(与主机模拟器对 BIOS/固件的处理一致)——而用户在 PC 上使用这些文件本身仍然违反 SLA(合同层面),是否同时构成版权侵权取决于合理使用等抗辩。

### Cited Findings
- iOS 12 SLA 第 2(d) 条禁止复制、反编译、逆向工程、反汇编、解密软件等;Apple 及其许可方保留 iOS 软件所有权。(搜索摘要;原 PDF 因网络策略未能抓取)— [Apple iOS 12 SLA](https://www.apple.com/legal/sla/docs/iOS12.pdf)
- iOS 13 SLA 授予"在单台 Apple 品牌设备上使用 Apple 软件的有限非独占许可"。(搜索摘要)— [Apple iOS 13 SLA](https://www.apple.com/legal/sla/docs/iOS13.pdf)
- Apple v. Corellium 中,第十一巡回法院把 iOS 定性为主要是功能性软件,并指出 Apple 曾在起诉前试图以近 2300 万美元收购 Corellium。— [11th Cir. 意见书](https://media.ca11.uscourts.gov/opinions/unpub/files/202112835.pdf);[SecurityWeek](https://www.securityweek.com/appeals-court-sides-with-corellium-in-apple-copyright-case/amp/)
- 2018 年 2 月 iBoot 源码泄露到 GitHub 后,Apple 通过 DMCA 通知迅速下架,一周内发出至少 6 份通知,并要求 GitHub 连带禁用被举报仓库的 fork。— [The Register 2018-02-13](https://www.theregister.co.uk/2018/02/13/apple_github_iboot);[BetaNews](https://betanews.com/2018/02/08/apple-dmca-iboot-source-code-leak)
- touchHLE 的路线:模拟器"自身取代 iOS",自带 Foundation、UIKit、OpenGL ES、OpenAL 等的重新实现,不运行 iOS;模拟 CPU 只执行应用二进制和少量随附在 `touchHLE_dylibs/` 的库(这些库许可条款不同)。— [touchHLE README](https://raw.githubusercontent.com/touchHLE/touchHLE/trunk/README.md)

### Inferences
- 路线 B 的两个子方案风险差异很大:**clean-room 重写框架**(touchHLE/Darling/Wine 模式)在版权上最干净,受 Google v. Oracle / Connectix 一线判例支持;**加载 IPSW 中的原版 dyld shared cache** 则在用户机器上复制并执行 Apple 受版权保护的代码于非 Apple 硬件,违反 SLA,且项目方有被主张"诱导/帮助侵权"的风险(Corellium 案中帮助侵权部分被发回重审后以和解告终,没有形成有利先例,见第 4 节)。
- 若采用原版框架方案,最低限度的自保做法:不托管、不镜像、不打包任何 Apple 二进制;下载器只指向 Apple 官方 CDN 链接;文档要求用户确认自己拥有对应 Apple 设备。这只能降低而不能消除风险。

### Gaps
- 当前(iOS 26/27)SLA 的确切措辞未能核对(apple.com 无法抓取);旧版条款是否原样保留为推断。背景知识(未核实):Apple 的 IPSW 通过公开 CDN 无鉴权分发,ipsw.me 等站点只做索引、链接到 Apple 服务器。
- 未找到 Apple 针对"IPSW 镜像站"或"dyld shared cache 提取物仓库"发出 DMCA 通知的具体记录;theiphonewiki 密钥页、2019 年针对越狱推文的 DMCA、ipsw.me 是否收到过通知等均未检索到。
- 欧盟《软件指令》2009/24/EC 第 6 条(为互操作而反编译的例外、合同不得排除)与中国《计算机软件保护条例》对 SLA 禁止逆向条款效力的影响,本次未检索到可引用来源(背景知识、未核实)。

## 4. Apple v. Corellium 及 2025–2026 的全系统虚拟化现状

### Takeaway
Apple v. Corellium 给了"为安全研究而虚拟化 iOS 属于合理使用"的判决,但范围窄(安全研究、转化性用途),DMCA §1201 与帮助侵权问题未获终局裁判就在 2023 年 12 月保密和解;它不能被读成"面向消费者在 PC 上跑 iOS 应用合法"。2026 年开源的 vphone-cli 证明 iOS 26/27 可以作为 VM 启动,但只在 Apple Silicon Mac 上、依托 Apple 的 PCC 研究 VM 基础设施,对 Windows/x86 没有直接可移植性。

### Cited Findings
- 2020 年 12 月,佛州南区联邦地区法院就版权主张作出有利于 Corellium 的简易判决(合理使用)。— [TechCrunch 2020-12-29](https://techcrunch.com/2020/12/29/apples-lawsuit-against-corellium-has-been-partly-thrown-out);[美国版权局案例摘要(S.D. Fla. 2020)](https://www.copyright.gov/fair-use/summaries/appleinc-corellium-sdfla2020.pdf)
- 2023 年 5 月,第十一巡回法院维持:Corellium 的虚拟化软件"具有转化性——通过支持对重要操作系统的安全研究而促进科学进步",受合理使用保护;但把帮助侵权以及图标、壁纸相关主张发回地区法院重审。— [11th Cir. 意见书](https://media.ca11.uscourts.gov/opinions/unpub/files/202112835.pdf);[美国版权局摘要(11th Cir. 2023)](https://www.copyright.gov/fair-use/summaries/Apple-Inc-v-Corellium-LLC-21-12835-11th-Cir-2023.pdf)
- 2019 年 12 月底 Apple 修改诉状加入 DMCA 主张;Corellium 指责 Apple 借诉讼"打击越狱"。— [MacRumors 2019-12-30](https://www.macrumors.com/2019/12/30/corellium-apple-jailbreaking-crack-down)
- 2023 年 12 月 14 日法庭记录显示双方"就本案所有剩余诉因和争点达成全面和解",条款保密。— [The Register 2023-12-18](https://www.theregister.com/2023/12/18/apple_corellium_case_settles/)
- Cellebrite 于 2025 年 6 月宣布、2025 年 12 月完成对 Corellium 的收购:企业价值 1.7 亿美元现金(其中 2000 万美元在交割时转为股权),另有最多 3000 万美元的两年业绩对赌;CFIUS 以国家安全协议为条件放行;Cellebrite 的 20-F 把 Corellium 描述为"美国的 Arm 架构虚拟化软件提供商"。— [Cellebrite 20-F FY2025(SEC)](https://www.sec.gov/Archives/edgar/data/1854587/000162828026013790/cele-20251231.htm);[Cellebrite 6-K 新闻稿(SEC)](https://www.sec.gov/Archives/edgar/data/1854587/000121390025116965/ea026796401ex99-1_cellebrite.htm);[Calcalist](https://www.calcalistech.com/ctechnews/article/izmghyvm1)
- vphone-cli(Lakr233,MIT 许可):"Run a virtual iPhone on an Apple Silicon Mac",利用 Apple Virtualization.framework 与 PCC(Private Cloud Compute)研究 VM,定位为"安全研究、逆向工程和调试";新 VM 的启动 ROM 来自 OpenAVB 与 OpenSEP;致谢 wh1te4ever 的 super-tart-vphone-writeup。— [vphone-cli README](https://raw.githubusercontent.com/Lakr233/vphone-cli/main/README.md)
- InfoQ(2026 年 9 月)报道 vphone-cli 可把完整 iOS 27 作为 VM 运行于 Apple Silicon,并指出 Apple 官方并不支持以这种方式使用其 iOS 固件,未来的 PCC 研究版本可能不再包含所需组件。(搜索摘要;原文未能抓取)— [InfoQ 2026-09](https://www.infoq.com/news/2026/09/ios-27-virtualization/)
- 一篇可信度较低的站点称该项目不到七个月内接近 12,000 star 并已支持 iOS 27(数字需谨慎对待)。— [tech-insider.org](https://tech-insider.org/vphone-cli-ios-27-virtualization-apple-silicon-2026/)
- 本次检索**没有发现**任何针对 vphone-cli 的 DMCA 下架报道;原仓库及多个 fork 在搜索结果中仍可见。— [github.com/Lakr233/vphone-cli](https://github.com/Lakr233/vphone-cli)
- Apple 于 2024 年 10 月公开 PCC Virtual Research Environment(VRE),要求 Apple Silicon Mac 且 16GB 以上内存,用于让研究者在 Mac 上自行分析 PCC 软件。— [Apple Security Research 博客](https://security.apple.com/blog/pcc-security-research/);[BleepingComputer](https://www.bleepingcomputer.com/news/apple/apple-creates-private-cloud-compute-vm-to-let-researchers-find-bugs/)

### Inferences
- Corellium 判决的可借鉴点:(1) iOS 被视为功能性作品;(2) 不替代 iPhone 市场、加入了新功能(调试、快照、内省)的虚拟化产品可构成转化性使用。不可借鉴点:面向普通消费者"跑应用/玩游戏"的产品目的更接近替代真机使用,转化性论证弱得多;且该案为第十一巡回法院未公开发表(unpublished)意见,先例效力有限(URL 路径为 `/opinions/unpub/`)。
- Corellium 被执法取证厂商 Cellebrite 收购后,其定位进一步固化为面向政企的安全/取证工具(ARM 服务器或云上运行),不是消费级"iOS 模拟器",也没有 x86 Windows 版。
- 路线 A 在 Windows 上需要自行模拟 Apple SoC 外设 + SEP + 安全启动链,并对固件打补丁;vphone-cli 的可行性建立在 Apple 自己放出的、带半虚拟化设备支持的 PCC 研究固件组件和 macOS Virtualization.framework 之上,这两者在 Windows 上都不存在。法律上,路线 A 在用户机器上完整复制并修改 iOS,比路线 B 的 clean-room 方案暴露面大得多。

### Gaps
- 和解条款保密,Corellium 是否向 Apple 付费或接受限制不得而知;§1201 主张从未获得实体裁判。
- PCC VRE 及其固件的许可条款(是否限定安全研究用途)未找到一手文本。
- vphone-cli 的宿主要求(是否需关闭 SIP/AMFI)、固件来源细节、对 App Store/iCloud/激活的支持,因文档站未抓取而缺失;Apple 是否对其采取过任何法律行动,无资料。

## 5. DMCA §1201、豁免规则与模拟器判例(Connectix、Sega、Google v. Oracle、Yuzu、Ryujinx)

### Takeaway
美国判例对"clean-room 重实现 + 为互操作而逆向"相当友好(Sega、Connectix、Google v. Oracle),真正的雷区是 §1201 反规避:Yuzu 案的同意判决写明"正常运行必须整合未经授权的加密密钥的软件"即违反贩运规避工具禁令,哪怕密钥由用户自备。对 iOS 项目的直接对应物就是 FairPlay 解密——运行时一旦内置或依赖它,就落入 Yuzu 模式。

### Cited Findings
- **Sega v. Accolade(第九巡回法院,1992)**:为了解受版权保护程序中不受保护的功能性要素而进行的、包含复制的逆向工程,可构成合理使用。— [美国版权局摘要](https://www.copyright.gov/fair-use/summaries/segaenters-accolade-9thcir1992.pdf)
- **Sony v. Connectix(第九巡回法院,2000)**:Connectix 逆向 PlayStation BIOS 以开发 Virtual Game Station,过程中的中间复制属合理使用,法院称其使用"适度转化性(modestly transformative)";最终产品不含侵权材料。— [美国版权局摘要](https://www.copyright.gov/fair-use/summaries/sony-connectix-9thcir2000.pdf);[Wikipedia](https://en.wikipedia.com/wiki/Sony_v._Connectix)
- **Google v. Oracle(美国最高法院,2021)**:假定 Java API 可受版权保护,仍认定 Google 复制 API 声明代码属合理使用;评论指出 Connectix 的模拟器实质上是对 Sony 全部 API 的完整重实现,是该案的自然先例。— [CCIA 法庭之友意见书(最高法院案卷)](https://www.supremecourt.gov/DocketPDF/18/18-956/128392/20200113145814133_18-956tsacTheComputer_CommunicationsIndustryAssociation.pdf);[Bitlaw 案例索引](https://www.bitlaw.com/source/cases/copyright/index.html)
- **Nintendo v. Yuzu(2024 年 3 月和解)**:Tropic Haze 在被诉不到一周后同意支付 240 万美元并停止分发 Yuzu;同意判决永久禁止其分发 Yuzu 或类似的规避任天堂技术保护措施的软件,并要求删除规避工具和任天堂密钥、交出规避设备和改装硬件。— [Engadget](https://www.engadget.com/makers-of-switch-emulator-yuzu-quickly-settle-with-nintendo-for-24-million-203204698.html);[Tom's Hardware](https://www.tomshardware.com/video-games/console-gaming/developers-of-switch-emulator-yuzu-settle-with-nintendo-in-court-for-dollar24-million-less-than-a-week-after-being-sued)
- Yuzu 并不随附任天堂密钥(用户自备 prod.keys),但任天堂主张其主要设计目的就是规避;同意判决表述为:在正常运行中只有在未经授权整合加密密钥时才能工作的软件,违反 DMCA 的贩运禁令。任天堂还举证《王国之泪》在发售前一周即可在 Yuzu 上游玩、泄露版被下载超过一百万次。— [PC Gamer](https://www.pcgamer.com/au/software/nintendo-v-yuzu-switch-emulator-shut-down-settlement/);[Kotaku](https://kotaku.com/nintendo-switch-emulator-yuzu-lawsuit-settled-1851306441)
- 任天堂此前的一份 DMCA 通知导致 GitHub 移除了 8,500 多个含 Yuzu 版本的仓库。— [TorrentFreak 2024-10-02](https://torrentfreak.com/ryujinx-switch-emulator-project-shuts-down-under-nintendo-pressure-241002/)
- **Ryujinx(2024 年 10 月 1 日前后关停)**:任天堂直接联系主开发者 gdkchan,提出停止开发并移除全部相关资产的协议;没有诉讼,也没有 DMCA 下架页,项目是"自愿"删除的。— [Engadget](https://www.engadget.com/gaming/nintendo/switch-emulator-ryujinx-is-kaput-after-nintendo-pressure-211524968.html);[Tom's Hardware](https://www.tomshardware.com/video-games/nintendo/switch-emulator-ryujinx-taken-down-after-alleged-contact-with-nintendo)
- 任天堂知识产权负责人的公开表态:模拟器是否违法,关键看是否构成侵权(例如规避技术保护措施、复制主机程序、引导至盗版)。— [IT之家](https://www.ithome.com/0/824/929.htm)
- **第九次 §1201 三年期规则(2024 年 10 月 25 日签发、10 月 28 日生效)**:国会图书馆馆长全盘采纳版权局长建议;凡提交了续期申请的既有豁免全部续期,其中包括 EFF 申请续期的"越狱智能手机及便携式通用移动计算设备"类别(使设备能与软件应用互操作或移除软件);善意安全研究豁免继续存在;AI 可信性研究的新豁免被否决。— [Copyright Office 公告](https://copyright.gov/newsnet/2024/1057.html?loclr=eanco);[Federal Register 2024-24563](https://govinfo.gov/content/pkg/FR-2024-10-28/pdf/2024-24563.pdf);[EFF 越狱续期申请书](https://www.copyright.gov/1201/2024/petitions/renewal/Renewal%20Pet.%20-%20Jailbreaking%20Mobile%20Devices%20-%20Electronic%20Frontier%20Foundation.pdf);[IPWatchdog](https://ipwatchdog.com/2024/10/25/copyright-office-denies-proposed-ai-security-research-exemption-triennial-rulemaking-dmca/)
- 第十次三年期程序已在进行:2026 年的拟议规则公告称收到 43 份续期申请、3 份支持和 8 份反对续期的意见;越狱类别再次被申请续期。(搜索摘要;未见最终规则)— [Federal Register public inspection 2026-21939](https://public-inspection.federalregister.gov/2026-21939.pdf);[第十次程序 EFF 越狱续期申请](https://www.copyright.gov/1201/2027/petitions/renewal/Renewal-Pet-Jailbreaking-Mobile-Devices-Electronic-Frontier-Foundation.pdf)

### Inferences
- 三年期豁免只豁免 §1201(a)(1) 的**规避行为本身**(用户越狱自己的手机),不豁免 §1201(a)(2)/(b) 的**贩运规避工具**——这是公认的法律结构(本次未取得专门引用,见 Gaps)。因此"用户越狱自己的 iPhone 来转储自己买的应用"与"项目方分发解密工具"的法律地位截然不同;兼容层项目应与解密工具在代码、仓库、文档和社区上完全分离。
- 从 Yuzu / Ryujinx 得出的生存清单:(1) 不分发、不内置任何密钥、固件、Apple 二进制;(2) 运行时不含 DRM 解密逻辑,只吃明文输入;(3) 不链接、不教程化盗版来源(不提"去哪下 decrypted IPA"),社区内严禁盗版讨论;(4) 不在未发售/付费内容上做宣传;(5) 不通过 Patreon 等对"抢先支持某热门作品"变现(Yuzu 的付费早期版本是任天堂诉状的重点——此点为背景知识,本次未取证);(6) clean-room 流程留痕(逆向者与实现者分离、不参考泄露源码,尤其是 2018 年泄露的 iBoot 等)。
- Ryujinx 的教训是:即便项目没有明显违法点,权利人仍可通过直接对个人开发者施压使项目消失;个人开发者的抗压能力(而非法律是非)往往是决定因素。Apple 的法务资源不弱于任天堂。

### Gaps
- §1201(f)(互操作逆向工程例外)能否覆盖"为让 iOS 应用在 Windows 上互操作而规避 FairPlay",未找到判例或权威分析;该条款在 Yuzu 案中因和解未经检验。
- 37 CFR 201.40 现行条文的逐字内容、越狱豁免是否限定"lawfully obtained software applications",未能核对。
- 第十次三年期程序的最终规则(预计 2027 年)尚未出台。

## 6. 现有项目的法律姿态与 Apple 的下架/执法历史(Darling、Wine、touchHLE、PlayCover、iEmu、Cider 等)

### Takeaway
目前存活的同类项目有共同模式:HLE/重实现、不含 Apple 代码、只接受用户自备的解密应用、明确反盗版声明。Apple 的公开执法记录集中在泄露源码(iBoot)和商业化虚拟化(Corellium)上,本次未发现它对 touchHLE、PlayCover、vphone-cli 这类开源项目采取行动的记录——但"未被起诉"不等于"被认可"。

### Cited Findings
- touchHLE:高层模拟(HLE),自身取代 iOS;支持 iPhone OS 2.x、3.x 和 iOS 4.0.x 的 iPhone/iPod touch/iPad 应用;README 把"64 位 iOS"列为"Never(永不)"支持;要求应用二进制已解密;声明"只用于模拟你合法获得的软件"、与 Apple 无关联。— [touchHLE README](https://raw.githubusercontent.com/touchHLE/touchHLE/trunk/README.md)
- 第三方报道称 touchHLE 不启动完整 iOS 内核,从而回避了固件再分发的法律与技术负担,只需要解密的应用包;项目官方 FAQ 页最后更新于 2025-06-13(内容未能抓取)。— [Neowin](https://www.neowin.net/news/touchhle-is-a-new-iphone-os-emulator-that-lets-you-play-32-bit-iphone-games-on-windows/);[touchHLE FAQ](https://touchhle.org/faq.html)
- PlayCover:接收解密的 iOS 应用,为其搭建类似 iPad 的环境并交给 macOS 运行;仅限 Apple Silicon、macOS 12+。它利用的是 Apple Silicon Mac 原生运行 iOS 二进制的能力,而不是模拟。— [applegamingwiki](https://applegamingwiki.com/wiki/PlayCover);[machow2](https://machow2.com/playcover-review/)
- Apple 对 iBoot 源码泄露的 DMCA 行动(2018 年 2 月):通知声明"iBoot 源码是专有的……不是开源的";一周内至少 6 份通知并波及 fork。— [The Register](https://www.theregister.co.uk/2018/02/13/apple_github_iboot);[TechCrunch](https://techcrunch.com/2018/02/08/apple-addresses-ios-source-code-leak-says-it-appears-to-be-tied-to-three-year-old-software/?ncid=rss)
- Apple 对 Corellium:先尝试以近 2300 万美元收购,失败后于 2019 年起诉,2023 年 12 月和解。— [SecurityWeek](https://www.securityweek.com/appeals-court-sides-with-corellium-in-apple-copyright-case/amp/);[The Register](https://www.theregister.com/2023/12/18/apple_corellium_case_settles/)

### Inferences
- touchHLE 把 64 位 iOS 列为"永不"支持,侧面说明一个事实:现代(arm64、iOS 11+)应用依赖的框架面过于庞大,clean-room 重写全部现代 UIKit/SwiftUI/Metal 等对小团队不现实——这正是"加载原版 dyld shared cache"方案的诱因,也正是它把法律风险从低(Wine 模式)拉高到中高(复制 Apple 代码)的原因。
- PlayCover 之所以法律争议较小,是因为它运行在 Apple 硬件和 Apple 操作系统上(不违反"仅限 Apple 品牌设备"),且不含解密功能;Windows 项目不具备第一个条件。

### Gaps
- Darling(macOS 兼容层)与 Wine 的官方法律立场文字、iEmu(2011 年 Kickstarter 的 QEMU iPhone 项目)、Cider/Cycada(哥伦比亚大学 2014 年在 Android 上运行 iOS 应用的学术原型)、iDOS、checkra1n 是否收到过 Apple 法律函件——本次搜索均未返回可引用结果。背景知识(未核实):Darling 采用 GPL、基于 Apple 开源组件(Darwin/XNU 部分源码)加自行实现,不随附专有框架;Cider 论文原型为使部分 iOS 库可用而复制了真机上的 Apple 库,仅作学术演示、从未公开发布。
- 未找到 Apple 对任何 HLE 类 iOS 模拟器发出停止函或 DMCA 通知的记录(也无法证明没有)。

## 7. EU DMA、日本 MSCA 等 2024–2026 监管变化是否带来未加密 IPA

### Takeaway
没有。欧盟(2024 年起)、日本(2025 年 12 月 iOS 26.2 起)以及巴西的替代分发都仍然要求 Apple 公证(Notarization),并且 Apple 明确表示会对所有用于替代分发的 iOS 应用**加密并签名**;这些法规改变的是 iPhone 上的分发渠道和支付,而不是让应用可以在非 Apple 设备上获得或运行。

### Cited Findings
- Apple 的 DMA 合规开发者说明:"Apple will encrypt and sign all iOS apps intended for alternative distribution";经公证的应用在安装时会再次校验未被篡改。— [MacRumors 2024-01-25(引述 Apple 开发者文档)](https://www.macrumors.com/2024/01/25/alternative-app-store-notarization-process/);[Apple《Complying with the DMA》白皮书](https://developer.apple.com/security/complying-with-the-dma.pdf)
- 公证是适用于所有应用(不论分发渠道)的基线审查,结合自动检查与人工审核;替代市场应用和 Web Distribution 应用都必须通过公证,Web Distribution 只能从已注册域名安装,需 iOS 17.5 / iPadOS 18 以上。— [Apple:替代应用市场说明](https://developer.apple.com/support/alternative-app-marketplace-in-the-eu);[Apple Support 118110](https://support.apple.com/118110)
- 只有位于**巴西、日本或欧盟**的用户能通过替代分发安装应用;资格由设备端处理判定。— [Apple Support 118110](https://support.apple.com/118110)
- AltStore PAL 是欧盟获批的替代市场(2024 年 4 月上线,首批应用为 Delta 和 Clip);开发者流程为:构建 → 公证 → 下载"alternative distribution packet (ADP)" → 放到自己的服务器。— [MacTech 2024-04-17](https://www.mactech.com/2024/04/17/altstore-pal-opens-in-the-eu-with-first-two-apps-delta-and-clip);[dev.to 实操记录](https://dev.to/temer/how-we-distribute-an-ios-app-outside-the-app-store-a-practical-altstore-pal-walkthrough-33li)
- 日本《移动软件竞争法》(MSCA):Apple 于 2025 年 12 月 17 日宣布自 iOS 26.2 起在日本允许替代应用市场和 Apple IAP 之外的支付;市场须经 Apple 授权;所有应用仍须公证;对数字商品收取 5% 核心技术佣金;开发者须在 2026 年 3 月 17 日前接受更新后的协议;同时提供浏览器/搜索引擎选择界面。— [Apple Newsroom 2025-12](https://www.apple.com/au/newsroom/2025/12/apple-announces-changes-to-ios-in-japan);[Apple Developer News](https://developer.apple.com/news/?id=074b3wzz)
- 批评意见:FSFE(2025 年 11 月)认为公证使 Apple 重新成为每个应用的强制中介,违背 DMA 意图;ARTICLE 19 与 GFF 的申诉称 Apple 不允许不受限制的第三方软件安装(真正的侧载)。— [FSFE 2025-11-05](https://fsfe.org/news/2025/news-20251105-01.html);[Michael Tsai 汇总](https://mjtsai.com/blog/?p=49994)

### Inferences
- 监管趋势对本项目的间接利好有限:更多开发者会在 App Store 之外提供应用,但包仍是 Apple 加密/签名的。真正的明文来源仍是开发者自己直接发布未加密构建(开源项目的 GitHub Release、自签/企业包)。如果未来欧盟执法迫使 Apple 放开"无公证侧载",情况才可能变化——截至 2026 年 12 月未见此类结果。
- DMA 的互操作义务针对的是"守门人在其平台上向第三方开放功能",不产生"第三方有权在其他操作系统上运行 iOS 或 iOS 应用"的权利。

### Gaps
- ADP 的加密是否为 FairPlay、是否按设备/账号绑定、能否用现有工具解密,未找到技术资料。
- 巴西开放替代分发的生效时间与法律依据、英国 DMCC 法下对 Apple 的战略市场地位措施、美国 Epic v. Apple 后续对分发的影响,本次未检索。
- 中国大陆:未发现要求 Apple 开放侧载的监管措施(未检索到来源,无法确认)。

## 8. 对照:Android-on-Windows 为何合法可行(不对称性)

### Takeaway
Android 类产品之所以能合法存在,根本原因是 AOSP 以开源许可发布、APK 默认不加 DRM;iOS 没有任何对应物(系统闭源、许可限定 Apple 硬件、应用强制 FairPlay 加密)。连微软这样有 Amazon 合作的官方方案 WSA 也已在 2025 年 3 月终止,说明即使在合法通畅的 Android 一侧,这门生意也不轻松。

### Cited Findings
- 微软于 2024 年 3 月 5 日宣布终止 Windows Subsystem for Android:Windows 上的 Amazon Appstore 及所有依赖 WSA 的应用和游戏自 **2025 年 3 月 5 日**起不再受支持。— [TechCrunch 2024-03-05](https://techcrunch.com/2024/03/05/windows-11-to-lose-official-support-for-android-apps/);[The Register](https://www.theregister.com/2024/03/05/windows_subsystem_android/)
- 报道列举的替代方案:Waydroid(基于 Linux 容器运行 Android)与 BlueStacks(Windows/macOS 上的 Android 模拟器)。WSA 从未正式获得 Google Play。— [Phoronix](https://Phoronix.com/news/Microsoft-Dropping-WSA);[OSNews](https://www.osnews.com/story/138718/microsoft-kills-windows-subsystem-for-android/)
- 对照面:iOS SLA 仅许可在 Apple 品牌设备上使用(第 3 节);Apple 对用于替代分发的应用也一律加密并签名(第 7 节)。— [Apple iOS 13 SLA](https://www.apple.com/legal/sla/docs/iOS13.pdf);[MacRumors](https://www.macrumors.com/2024/01/25/alternative-app-store-notarization-process/)

### Inferences
- 不对称性可概括为四层:(1) **系统来源**——AOSP 可自由构建与再分发,iOS 镜像不可再分发且限 Apple 硬件;(2) **应用来源**——APK 可从多商店或开发者处直接获得、通常无 DRM,IPA 默认 FairPlay 加密且绑定账号;(3) **服务层**——Google 自己提供 Google Play Games on PC 并可授权 GMS,Apple 不向任何第三方平台授权其服务;(4) **硬件证明**——两边都有(Play Integrity / App Attest),但 Google 为自家 PC 方案提供了被认可的环境,iOS 在非 Apple 硬件上不存在任何"被认可"的环境。
- 因此 iOS-on-Windows 不可能做成 BlueStacks 式的"开箱即用商店"产品;现实的产品形态只能是"面向开发者/爱好者的兼容层 + 用户自备明文应用"。

### Gaps
- Google Play Games on PC、BlueStacks 的许可结构(AOSP Apache 2.0、GMS 授权)本次搜索未返回可引用结果,上述相关表述为背景知识、未核实。

## 9. 商业先例:"在其他平台上跑 iOS"的产品实际上是什么

### Takeaway
市面上没有任何产品在非 Apple 硬件的消费级 PC 上合法运行真实 iOS 或 App Store 应用:Corellium 是面向安全/取证客户的 ARM 虚拟化(已归 Cellebrite);Appetize.io 是在 Mac 上跑 Xcode 的 iOS Simulator 构建并串流到浏览器;其余"Windows 上的 iOS 模拟器"基本是界面仿制品或基于真机/Mac 的云服务。

### Cited Findings
- Corellium:"Arm 架构虚拟化软件"提供商,2025 年 12 月被数字取证公司 Cellebrite 以 1.7 亿美元(另加最多 3000 万美元对赌)收购,联合创始人 Chris Wade 出任 Cellebrite CTO。— [Cellebrite 20-F(SEC)](https://www.sec.gov/Archives/edgar/data/1854587/000162828026013790/cele-20251231.htm);[Forensic Focus](https://www.forensicfocus.com/news/cellebrite-completes-acquisition-of-corellium-unveiling-the-industrys-most-advanced-ai-powered-digital-investigation-portfolio/)
- Appetize.io:只支持 iOS Simulator 构建(压缩的 `.app` 包,用 Xcode 以模拟器为目标编译得到),不支持 App Store 分发的 `.ipa`;Bitrise、Monaca 等 CI 文档印证了同一流程,且模拟器构建无法安装到真机。— [Appetize docs](https://docs.appetize.io/platform/uploading-apps/ios);[Bitrise docs](https://docs.bitrise.io/en/bitrise-ci/deploying/ios-deployment/deploying-an-ios-app-for-simulators);[Monaca docs](https://en.docs.monaca.io/products_guide/debugger/ios_simulator_build)
- Apple 自己的官方虚拟研究环境(PCC VRE)同样只在 Apple Silicon Mac 上提供。— [Apple Security Research](https://security.apple.com/blog/pcc-security-research/)

### Inferences
- iOS Simulator 构建是为宿主 CPU 架构(x86_64 或 arm64 macOS)编译、链接模拟器 SDK 的 macOS 进程,不是 iOS 设备二进制;所以 Appetize 模式要求源码或开发者配合,且必须在 Mac 上运行(Xcode/模拟器许可限 Apple 硬件),对"在 Windows 上跑任意 IPA"毫无帮助。
- 商业上唯一做成真实 iOS 虚拟化的 Corellium 付出了四年诉讼的代价,而且客户是研究机构和政府,不是消费者。

### Gaps
- iPadian(背景知识:仅仿 iOS 界面的 Windows 外壳,不能运行 iOS 应用)、Smartface、Electric Mobile Studio(背景知识:面向 Web/自有框架应用的预览工具,非 iOS 二进制执行)、BrowserStack / Sauce Labs(背景知识:远程租用机房中的真实 iPhone)——本次搜索未返回可引用来源,均未核实。
- Corellium 当前的定价、是否仍向个人研究者销售、其 iOS VM 是否需要客户自备 IPSW,未检索。

## 10. 中国相关考量(简要)

### Takeaway
未找到中国法院直接处理"模拟器 + 技术保护措施规避"的判决;能确认的只是中国法院对破解并传播软件的行为会追责,以及"模拟器"名义下的内容抄袭会被判侵权。面向中文用户的项目尤其要防范社区内的解密 IPA 分享。

### Cited Findings
- 《三国志13》案:北京的法院认定,非法破解涉案游戏并上传互联网供玩家免费下载的行为,客观上阻碍了正版软件进入中国市场——即使该游戏尚未在国内发行也可追责。— [36氪](https://eu.36kr.com/zh/p/4046614681768835)
- 《率土模拟器》案:法院认定开发运营方抄袭《率土之滨》的文字与图片,构成著作权侵权,判赔 150 万元(该案涉及内容抄袭,并非模拟器技术本身)。— [最高人民法院网站·地方法院新闻](https://www.court.gov.cn/zixun/xiangqing/463511.html)
- 国内对 Nintendo v. Yuzu 的评论性解读:争议点在于基于密钥的 DRM 使游戏无法直接运行,而开发组很难保证在与盗版的关联上毫无纰漏。(评论,非判决)— [知乎转载(bilibili)](https://www.bilibili.com/opus/909777367285628961);[机核](https://www.gcores.com/articles/94254)

### Inferences
- 在中国语境下,最现实的风险点不是模拟器代码本身,而是"提供/传播破解(解密)应用"与"故意避开或破坏技术措施"的责任,以及中文社区(论坛、QQ 群、网盘)里解密 IPA 的二次传播把项目方牵连为帮助侵权。项目应在中文文档中同样写明不提供、不讨论应用来源。

### Gaps
- 《著作权法》(2020 修正)关于技术措施的条文(第四十九、五十条)及《计算机软件保护条例》第十七条(为学习研究软件设计思想而使用)对本项目的具体适用,未检索到可引用的权威解读或判例;上述条文编号为背景知识、未核实。
- Apple 在中国大陆对模拟器/越狱工具采取法律行动的记录,未找到。
- 中国区 App Store 应用同样使用 FairPlay、国内第三方"助手"类工具(爱思助手等)分发 IPA 的法律状态,未检索。
