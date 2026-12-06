# Legal, DRM and practical distribution barriers to running full iOS or IPA apps on Windows

This document is a research note on the legal, DRM and practical distribution barriers to running a full iOS system or IPA apps on Windows, written as of December 2026. It records what the sources said at that date. It is a compilation of information and is not legal advice.

Method and limitations (translated from the original note):

- This note is a compilation of information and does not constitute legal advice. Route A = booting real iOS firmware in an emulator/VM on Windows. Route B = running IPAs in a user-mode compatibility layer (either loading Apple's original frameworks from the dyld shared cache in an IPSW, or clean-room reimplementing the frameworks).
- Search limitations: the network policy of the research session blocked direct fetching of hosts such as www.apple.com, touchhle.org and www.infoq.com. As a result, the original text of the Apple SLA, the touchHLE FAQ and the InfoQ article could not be checked word for word; the related items come from search-engine snippets or the raw GitHub README, and each is tagged accordingly. Anything for which no source was found during this research is placed in the "Gaps" part of each section and tagged "[background knowledge, unverified]".

## 1. FairPlay DRM: how App Store IPAs are encrypted, why third-party runtimes cannot decrypt them, and the practical sources and legality of decrypted IPAs

### Takeaway

The main binary of an IPA distributed through the App Store is FairPlay-encrypted (cryptid=1 in the Mach-O encryption info command), and the key is bound to the purchasing account. A third-party runtime has no lawful way of its own to decrypt it. In practice every project that "runs IPAs on something that is not an iPhone" (touchHLE, PlayCover) accepts only **decrypted IPAs supplied by the user**. The decryption toolchain improved noticeably in 2025-2026 (tools appeared that "need a jailbroken device only once per Apple account, then decrypt offline", and tools that "decrypt by way of an Apple Silicon Mac"), but this only lowered the technical bar; it did not change the legal character of the act.

### Cited Findings

- The Mach-O header uses encryption info to record the offset, size and method of the encrypted region; cryptid=1 means FairPlay encryption. — [besthub.dev FairPlay analysis](https://www.besthub.dev/articles/analysis-of-apple-fairplay-drm-architecture-obfuscation-techniques-and-weaknesses-c81b1635f385); [decompiler.com](https://www.decompiler.com/ipa)
- The traditional approach is a "runtime memory dump": after the kernel has decrypted the app on a real device, the plaintext __TEXT is read out of memory and the cryptid of the output file is changed to 0 (this is what dumpdecrypted does). Changing cryptid from 1 to 0 without replacing the contents with plaintext does not work; conversely, if a plaintext binary is still marked cryptid=1, the kernel "decrypts" it again and it crashes. — [stefanesser/dumpdecrypted](https://www.github.com/stefanesser/dumpdecrypted/blob/master/dumpdecrypted.c); [noh.am](https://noh.am/en/posts/decrypting/)
- **ipadecrypt (londek)**: the README says it can decrypt FairPlay apps "on your computer", with "no device in the loop" in everyday use. A jailbroken device is needed only in the `bootstrap` stage, "exactly once per Apple account", to generate reusable account credentials. Offline decryption supports arm64 / arm64e / arm64_32 / 32-bit ARM and uses the page keys in `.supf`/`.v5.supf` and `.supp`/`.v4.supp` inside the IPA; if offline decryption fails it falls back to the jailbroken device. The test environment was iOS 16.7.11 (palera1n rootless, Dopamine, iPhone 8 Plus), and "iOS 10+ is expected to work for mint". At least one purchased App Store app is needed on the device to trigger FairPlay. The App Store download client is based on majd/ipatool's Apple Configurator impersonation. MIT licence; the page has no separate legal disclaimer. A search snippet says it claims to handle iOS 26 apps. — [github.com/londek/ipadecrypt](https://github.com/londek/ipadecrypt)
- **UnFairPlay (DrWhax)**: on an Apple Silicon Mac, sign in to the native Mac App Store, install and open an iPhone/iPad app once, download the corresponding encrypted IPA with the same Apple account, recover the FairPlay model from the registered Mac to decrypt it, and then build a locally signed macOS app. The README states that the author does not condone piracy, credential theft, copyright infringement or unauthorised distribution of decrypted apps. — [pkg.go.dev/github.com/DrWhax/unfairplay](https://pkg.go.dev/github.com/DrWhax/unfairplay); [unfairplay wiki](https://github.com/DrWhax/unfairplay/wiki)
- Other decryption tools: Siguza/UnFairPlay; yacd ("decrypts FairPlay apps on iOS 13.4.1 and below, no jailbreak required"); RootHide/FairFree (describes itself as "run any ipa on M1/M2 macOS without decryption"; this is the community's own description and is unverified). — [Siguza/UnFairPlay](https://github.com/Siguza/UnFairPlay); [yacd](https://github.com/derekselander/yacd); [FairFree](https://github.com/RootHide/FairFree)
- **PlayCover** (runs iOS apps on Apple Silicon Macs, macOS 12+) accepts only decrypted IPAs. In hands-on testing, encrypted IPAs of Netflix and Instagram were rejected with the message "This app is encrypted! Please use a decrypted IPA." — [applegamingwiki PlayCover](https://applegamingwiki.com/wiki/PlayCover); [machow2 review](https://machow2.com/playcover-review/)
- **touchHLE** README: "the app binary must be decrypted to be usable"; "Only use touchHLE to emulate software you have obtained legally"; "This project is not affiliated with or endorsed by Apple Inc in any way." — [touchHLE README](https://raw.githubusercontent.com/touchHLE/touchHLE/trunk/README.md)
- A popular account of the legality (media commentary, not legal opinion): decrypting your own apps for personal use and study is considered acceptable, but decrypted apps cannot lawfully be shared. — [iDownloadBlog](https://www.idownloadblog.com/?p=958490)
- Appetize.io documentation: only iOS Simulator builds (.app) are supported; device builds distributed through the App Store (.ipa) are "not supported". In other words, a commercial cloud "iOS emulation" service also sidesteps FairPlay and runs only simulator builds compiled by the developer. — [Appetize docs](https://docs.appetize.io/platform/uploading-apps/ios)

### Inferences

- For Route B: the runtime **should not include any FairPlay decryption capability** (that is the most dangerous part in the DMCA §1201 sense; see Yuzu in section 5) and should accept only plaintext Mach-O (cryptid=0). In practice the set of runnable apps is limited to: (1) purchased apps the user has decrypted with the tools above; (2) unencrypted builds supplied by developers (development / ad-hoc / enterprise signed packages exported from Xcode are plaintext before upload to the App Store; this is common industry knowledge, no authoritative citation was found in this research, see Gaps); (3) open-source apps compiled by the user. So "install it and run any app from the App Store" holds neither legally nor technically.
- For Route A: if the complete system (including the kernel FairPlay implementation, fairplayd, and the SEP/activation chain) works normally in a VM, then in theory the system decrypts apps itself. But research VMs such as vphone-cli need patches in order to boot (section 4), and there is no reliable information on whether FairPlay / the App Store can work.
- ipadecrypt ("jailbreak once per account, then decrypt offline") and UnFairPlay ("decrypt with a Mac") mean that by 2026 the bar for a user to obtain a plaintext IPA had dropped significantly, but a jailbroken iPhone or an Apple Silicon Mac is still required. A Windows user has no compliant Windows-only path.

### Gaps

- No authoritative primary source was found to confirm item by item: the field details of `LC_ENCRYPTION_INFO_64`, the precise mechanism by which keys are bound to an account (sinf / SC_Info / supp/supf), or the division of labour between fairplayd and the SEP. Searches for the three tools frida-ios-dump, bagbak and TrollDecrypt returned no results in this research ([background knowledge]: all three are on-device runtime dumping tools; the first two depend on a jailbreak plus Frida, and TrollDecrypt depends on TrollStore; the iOS versions they currently support are unverified).
- No quantitative data of any kind was found on the "share of apps available as decrypted IPAs". Whether TestFlight builds are FairPlay-encrypted, and that enterprise-signed (in-house) packages are plaintext, are both [background knowledge]; no citable source was obtained in this research.
- No case law or authoritative analysis was found on whether decrypting an app you have purchased constitutes circumvention under §1201(a)(1) in the United States, or whether an exemption covers it. Likewise no case directly addressing "an individual decrypting an IPA" was found for the EU or China.

## 2. Code signing, App Attest/DeviceCheck, jailbreak and emulator detection, anti-cheat and bans, dependence on Apple services, device activation

### Takeaway

Even if a binary loads and runs, a large number of mainstream apps will fail because of **server-side attestation**. App Attest depends on a hardware key in the Secure Enclave and is vouched for by Apple's servers; it is simply unavailable on the simulator, and servers are advised to treat "missing attestation" as a risk signal. No environment other than a real device can forge this chain of trust. This is the part that has no engineering solution, and for which a bypass should not be attempted.

### Cited Findings

- An Apple engineer explained on the developer forums that App Attest is supported on iOS/iPadOS 14+ on **devices with an SEP**; the iOS Simulator returns unavailable (`.unavailable` / `isSupported == false`), and testing must be done on a real device. — [Apple Developer Forums 732459](https://developer.apple.com/forums/thread/732459); [DCAppAttestService documentation](https://developer.apple.com/documentation/devicecheck/dcappattestservice.md)
- Apple's guidance (discussion related to Establishing Your App's Integrity): a client's self-report of "not supported" cannot be trusted, because a tampered app can simply remove the App Attest calls; missing attestation should be treated by the server as an "increasingly strong risk signal". — [Apple Developer Forums 653631](https://developer.apple.com/forums/thread/653631)
- In production, about 0.23% of real devices also report `isSupported == false` (developer report). — [Apple Developer Forums 802590](https://developer.apple.com/forums/thread/802590)
- A forum thread indicates that on macOS 27 App Attest is supported only for full Mac apps running in a user context (not available to daemons, system extensions and so on), and a developer reports that `isSupported` is always false on macOS 27. [search snippet only; the original thread was not opened] — [Apple Developer Forums 836329](https://developer.apple.com/forums/thread/836329)
- Genshin Impact's official anti-cheat policy: detected third-party software may be judged to be cheating and lead to an account ban; penalties are not transparent and the publisher does not disclose detection rates. The search returned no specific reliable report of PlayCover causing a ban. — [HoYoLAB official announcement](https://www.hoyolab.com/article/18005); [Sportskeeda overview](https://sportskeeda.com/esports/can-genshin-impact-mods-get-banned-official-guidelines-past-instances)
- In vphone-cli (which runs a virtual iPhone on an Apple Silicon Mac using Virtualization.framework), the boot ROM of a new VM comes from the community OpenAVB / OpenSEP projects, not from Apple's real SEP. This shows that in the full-system VM route the SEP is replaced/emulated. — [Lakr233/vphone-cli README](https://raw.githubusercontent.com/Lakr233/vphone-cli/main/README.md)

### Inferences

- Without a real SEP and a device identity vouched for by Apple, App Attest, DeviceCheck, Apple Pay, (very probably also) iMessage/FaceTime activation, and some iCloud features cannot pass. Banking, payment, streaming and top-tier mobile games, which are the apps users most want, are exactly the ones that depend most on attestation and anti-cheat. What a compatibility layer can make "reliably usable" is more likely to be offline apps, single-player games, and open-source / self-compiled apps.
- For games: logging in from an unofficial environment is equivalent to using "third-party software" and carries a ban risk. Project documentation must warn about this explicitly, and must not provide anti-detection or bypass features (that would slide from "interoperability" towards "circumvention and cheating tool").
- For Route B there is no lawful way at all to implement Apple ID sign-in, APNs push, StoreKit in-app purchase or Game Center (these are Apple's private service protocols plus device certificates). They can only be left out or stubbed, and apps that depend on them will be functionally incomplete.

### Gaps

- No citable source was retrieved in this research on device activation (Albert servers, activation record), APNs device certificates, IAP receipt validation, or the concrete behaviour of Game Center in virtual/emulated environments. The vphone-cli documentation site (Quick Start, research notes) could not be fetched, so its actual support for activation, the App Store and iCloud is unclear.
- No reliable source was found on the detection and ban policy of games such as PUBG Mobile towards emulated iOS environments ([background knowledge]: Tencent puts Android emulator players into a separate matchmaking pool; whether there is a corresponding iOS policy is unverified).
- The effect on a compatibility layer of common jailbreak-detection techniques (file paths, fork, dyld image checks and so on) is general engineering knowledge and was not separately evidenced.

## 3. The Apple iOS SLA and redistribution of IPSWs / the dyld shared cache / frameworks

### Takeaway

The iOS Software License Agreement licenses use only on Apple-branded devices and prohibits copying, decompiling, reverse engineering, decrypting and redistributing. The project therefore **must never distribute** an IPSW, a dyld shared cache or any Apple framework binary; it can only have users download them from Apple's CDN themselves (consistent with how console emulators handle BIOS/firmware). The user's use of these files on a PC still breaches the SLA (at the contract level); whether it also constitutes copyright infringement depends on defences such as fair use.

### Cited Findings

- Section 2(d) of the iOS 12 SLA prohibits copying, decompiling, reverse engineering, disassembling, decrypting the software, and so on; Apple and its licensors retain ownership of the iOS software. [search snippet only; the original PDF could not be fetched because of the network policy] — [Apple iOS 12 SLA](https://www.apple.com/legal/sla/docs/iOS12.pdf)
- The iOS 13 SLA grants "a limited non-exclusive license to use the Apple Software on a single Apple-branded device". [search snippet only] — [Apple iOS 13 SLA](https://www.apple.com/legal/sla/docs/iOS13.pdf)
- In Apple v. Corellium, the Eleventh Circuit characterised iOS as primarily functional software, and noted that Apple had tried to acquire Corellium for nearly USD 23 million before suing. — [11th Cir. opinion](https://media.ca11.uscourts.gov/opinions/unpub/files/202112835.pdf); [SecurityWeek](https://www.securityweek.com/appeals-court-sides-with-corellium-in-apple-copyright-case/amp/)
- After the iBoot source code leaked to GitHub in February 2018, Apple had it taken down quickly by DMCA notice, sent at least 6 notices within a week, and asked GitHub to also disable forks of the reported repositories. — [The Register 2018-02-13](https://www.theregister.co.uk/2018/02/13/apple_github_iboot); [BetaNews](https://betanews.com/2018/02/08/apple-dmca-iboot-source-code-leak)
- touchHLE's route: the emulator "itself takes the place of iOS", shipping its own reimplementations of Foundation, UIKit, OpenGL ES, OpenAL and so on, and does not run iOS. The emulated CPU executes only the app binary and a small number of libraries shipped in `touchHLE_dylibs/` (these libraries have different licence terms). — [touchHLE README](https://raw.githubusercontent.com/touchHLE/touchHLE/trunk/README.md)

### Inferences

- The two sub-options of Route B differ greatly in risk. **Clean-room reimplementation of the frameworks** (the touchHLE/Darling/Wine model) is the cleanest in copyright terms and is supported by the Google v. Oracle / Connectix line of cases. **Loading the original dyld shared cache from an IPSW** copies and executes Apple's copyrighted code on non-Apple hardware on the user's machine, breaches the SLA, and exposes the project to a claim of "inducing/contributory infringement" (in Corellium, the contributory infringement part was remanded and then ended in settlement, so no favourable precedent was formed; see section 4).
- If the original-framework option is adopted, the minimum self-protective practice is: do not host, mirror or package any Apple binary; have the downloader point only to Apple's official CDN links; have the documentation require users to confirm that they own the corresponding Apple device. This can only reduce the risk, not remove it.

### Gaps

- The exact wording of the current (iOS 26/27) SLA could not be checked (apple.com could not be fetched); that the older terms are retained unchanged is an inference. [background knowledge, unverified]: Apple's IPSWs are distributed through a public CDN without authentication, and sites such as ipsw.me only index them and link to Apple's servers.
- No specific record was found of Apple sending DMCA notices against "IPSW mirror sites" or "repositories of extracted dyld shared caches". Nothing was retrieved on the theiphonewiki keys pages, the 2019 DMCA against a jailbreak tweet, or whether ipsw.me has ever received a notice.
- No citable source was retrieved in this research on how Article 6 of the EU Software Directive 2009/24/EC (the exception for decompilation for interoperability, which contracts may not exclude) and China's Regulations on the Protection of Computer Software affect the validity of the SLA's anti-reverse-engineering terms [background knowledge, unverified].

## 4. Apple v. Corellium and the state of full-system virtualization in 2025-2026

### Takeaway

Apple v. Corellium produced a ruling that "virtualizing iOS for security research is fair use", but its scope is narrow (security research, transformative use), and the DMCA §1201 and contributory infringement questions were settled confidentially in December 2023 without a final adjudication. It cannot be read as "running iOS apps on a PC for consumers is lawful". The open-source vphone-cli of 2026 proves that iOS 26/27 can be booted as a VM, but only on Apple Silicon Macs and relying on Apple's PCC research VM infrastructure; it is not directly portable to Windows/x86.

### Cited Findings

- In December 2020 the US District Court for the Southern District of Florida granted summary judgment in Corellium's favour on the copyright claims (fair use). — [TechCrunch 2020-12-29](https://techcrunch.com/2020/12/29/apples-lawsuit-against-corellium-has-been-partly-thrown-out); [US Copyright Office case summary (S.D. Fla. 2020)](https://www.copyright.gov/fair-use/summaries/appleinc-corellium-sdfla2020.pdf)
- In May 2023 the Eleventh Circuit affirmed: Corellium's virtualization software is "transformative — it furthers scientific progress by enabling security research into important operating systems" and is protected by fair use; but it remanded the contributory infringement claim and the claims relating to icons and wallpapers to the district court. — [11th Cir. opinion](https://media.ca11.uscourts.gov/opinions/unpub/files/202112835.pdf); [US Copyright Office summary (11th Cir. 2023)](https://www.copyright.gov/fair-use/summaries/Apple-Inc-v-Corellium-LLC-21-12835-11th-Cir-2023.pdf)
- At the end of December 2019 Apple amended its complaint to add DMCA claims; Corellium accused Apple of using the lawsuit to "crack down on jailbreaking". — [MacRumors 2019-12-30](https://www.macrumors.com/2019/12/30/corellium-apple-jailbreaking-crack-down)
- Court records of 14 December 2023 show that the parties "reached a full settlement of all remaining causes of action and issues in this case"; the terms are confidential. — [The Register 2023-12-18](https://www.theregister.com/2023/12/18/apple_corellium_case_settles/)
- Cellebrite announced its acquisition of Corellium in June 2025 and completed it in December 2025: enterprise value of USD 170 million in cash (of which USD 20 million converted to equity at closing), plus an earn-out of up to USD 30 million over two years tied to performance; CFIUS cleared it on condition of a national security agreement; Cellebrite's 20-F describes Corellium as a "US provider of Arm-architecture virtualization software". — [Cellebrite 20-F FY2025 (SEC)](https://www.sec.gov/Archives/edgar/data/1854587/000162828026013790/cele-20251231.htm); [Cellebrite 6-K press release (SEC)](https://www.sec.gov/Archives/edgar/data/1854587/000121390025116965/ea026796401ex99-1_cellebrite.htm); [Calcalist](https://www.calcalistech.com/ctechnews/article/izmghyvm1)
- vphone-cli (Lakr233, MIT licence): "Run a virtual iPhone on an Apple Silicon Mac", using Apple's Virtualization.framework and the PCC (Private Cloud Compute) research VM, positioned for "security research, reverse engineering and debugging"; the boot ROM of a new VM comes from OpenAVB and OpenSEP; it credits wh1te4ever's super-tart-vphone-writeup. — [vphone-cli README](https://raw.githubusercontent.com/Lakr233/vphone-cli/main/README.md)
- InfoQ (September 2026) reported that vphone-cli can run full iOS 27 as a VM on Apple Silicon, and noted that Apple does not officially support using its iOS firmware in this way and that future PCC research releases may no longer include the required components. [search snippet only; the original article could not be fetched] — [InfoQ 2026-09](https://www.infoq.com/news/2026/09/ios-27-virtualization/)
- A site of lower credibility says the project approached 12,000 stars in less than seven months and already supports iOS 27 (the numbers should be treated with caution). — [tech-insider.org](https://tech-insider.org/vphone-cli-ios-27-virtualization-apple-silicon-2026/)
- This research **found no** report of any DMCA takedown against vphone-cli; the original repository and several forks were still visible in search results. — [github.com/Lakr233/vphone-cli](https://github.com/Lakr233/vphone-cli)
- Apple made the PCC Virtual Research Environment (VRE) public in October 2024. It requires an Apple Silicon Mac with 16GB or more of memory and is meant to let researchers analyse PCC software on their own Macs. — [Apple Security Research blog](https://security.apple.com/blog/pcc-security-research/); [BleepingComputer](https://www.bleepingcomputer.com/news/apple/apple-creates-private-cloud-compute-vm-to-let-researchers-find-bugs/)

### Inferences

- What can be drawn on from the Corellium ruling: (1) iOS is treated as a functional work; (2) a virtualization product that does not substitute for the iPhone market and adds new functionality (debugging, snapshots, introspection) can be a transformative use. What cannot be drawn on: a product aimed at ordinary consumers for "running apps / playing games" has a purpose much closer to substituting for use of a real device, so the transformativeness argument is far weaker; and the opinion is an unpublished opinion of the Eleventh Circuit with limited precedential force (the URL path is `/opinions/unpub/`).
- After Corellium was acquired by the law-enforcement forensics vendor Cellebrite, its positioning hardened further into a security/forensics tool for government and enterprise (running on ARM servers or in the cloud). It is not a consumer "iOS emulator" and has no x86 Windows version.
- On Windows, Route A requires emulating the Apple SoC peripherals, the SEP and the secure boot chain oneself, and patching the firmware. The feasibility of vphone-cli rests on PCC research firmware components that Apple itself released, with paravirtualized device support, and on the macOS Virtualization.framework; neither exists on Windows. Legally, Route A copies and modifies iOS in full on the user's machine, which is a far larger exposure than the clean-room option of Route B.

### Gaps

- The settlement terms are confidential, so it is not known whether Corellium paid Apple or accepted restrictions; the §1201 claims never received a ruling on the merits.
- No primary text was found for the licence terms of the PCC VRE and its firmware (whether they are limited to security research use).
- vphone-cli's host requirements (whether SIP/AMFI must be disabled), details of where its firmware comes from, and its support for the App Store/iCloud/activation are missing because the documentation site was not fetched. There is no information on whether Apple has taken any legal action against it.

## 5. DMCA §1201, the exemption rules, and emulator case law (Connectix, Sega, Google v. Oracle, Yuzu, Ryujinx)

### Takeaway

US case law is quite friendly to "clean-room reimplementation plus reverse engineering for interoperability" (Sega, Connectix, Google v. Oracle). The real minefield is §1201 anti-circumvention: the consent judgment in the Yuzu case states that "software that must integrate unauthorised cryptographic keys in order to operate normally" violates the ban on trafficking in circumvention tools, even when the keys are supplied by the user. The direct counterpart for an iOS project is FairPlay decryption: once a runtime includes it or depends on it, the runtime falls into the Yuzu pattern.

### Cited Findings

- **Sega v. Accolade (Ninth Circuit, 1992)**: reverse engineering that involves copying, done in order to understand the unprotected functional elements of a copyrighted program, can be fair use. — [US Copyright Office summary](https://www.copyright.gov/fair-use/summaries/segaenters-accolade-9thcir1992.pdf)
- **Sony v. Connectix (Ninth Circuit, 2000)**: Connectix reverse engineered the PlayStation BIOS to develop Virtual Game Station; the intermediate copying in that process was fair use, and the court called the use "modestly transformative"; the final product contained no infringing material. — [US Copyright Office summary](https://www.copyright.gov/fair-use/summaries/sony-connectix-9thcir2000.pdf); [Wikipedia](https://en.wikipedia.com/wiki/Sony_v._Connectix)
- **Google v. Oracle (US Supreme Court, 2021)**: assuming the Java API is copyrightable, the Court still held that Google's copying of the API declaring code was fair use. Commentary points out that Connectix's emulator was in substance a complete reimplementation of the whole of Sony's API and is the natural precedent for the case. — [CCIA amicus brief (Supreme Court docket)](https://www.supremecourt.gov/DocketPDF/18/18-956/128392/20200113145814133_18-956tsacTheComputer_CommunicationsIndustryAssociation.pdf); [Bitlaw case index](https://www.bitlaw.com/source/cases/copyright/index.html)
- **Nintendo v. Yuzu (settled March 2024)**: less than a week after being sued, Tropic Haze agreed to pay USD 2.4 million and stop distributing Yuzu. The consent judgment permanently enjoins it from distributing Yuzu or similar software that circumvents Nintendo's technical protection measures, and requires it to delete circumvention tools and Nintendo keys and hand over circumvention devices and modified hardware. — [Engadget](https://www.engadget.com/makers-of-switch-emulator-yuzu-quickly-settle-with-nintendo-for-24-million-203204698.html); [Tom's Hardware](https://www.tomshardware.com/video-games/console-gaming/developers-of-switch-emulator-yuzu-settle-with-nintendo-in-court-for-dollar24-million-less-than-a-week-after-being-sued)
- Yuzu did not ship Nintendo keys (users supply their own prod.keys), but Nintendo argued that its primary design purpose was circumvention. The consent judgment's wording is that software which, in normal operation, works only when cryptographic keys are integrated without authorisation violates the DMCA's trafficking ban. Nintendo also offered evidence that Tears of the Kingdom was playable on Yuzu a week before release and that the leaked copy was downloaded more than one million times. — [PC Gamer](https://www.pcgamer.com/au/software/nintendo-v-yuzu-switch-emulator-shut-down-settlement/); [Kotaku](https://kotaku.com/nintendo-switch-emulator-yuzu-lawsuit-settled-1851306441)
- An earlier Nintendo DMCA notice led GitHub to remove more than 8,500 repositories containing versions of Yuzu. — [TorrentFreak 2024-10-02](https://torrentfreak.com/ryujinx-switch-emulator-project-shuts-down-under-nintendo-pressure-241002/)
- **Ryujinx (shut down around 1 October 2024)**: Nintendo contacted the lead developer, gdkchan, directly and proposed an agreement to stop development and remove all related assets. There was no lawsuit and no DMCA takedown page; the project was deleted "voluntarily". — [Engadget](https://www.engadget.com/gaming/nintendo/switch-emulator-ryujinx-is-kaput-after-nintendo-pressure-211524968.html); [Tom's Hardware](https://www.tomshardware.com/video-games/nintendo/switch-emulator-ryujinx-taken-down-after-alleged-contact-with-nintendo)
- A public statement by Nintendo's head of intellectual property: whether an emulator is illegal turns on whether it amounts to infringement (for example circumventing technical protection measures, copying the console's programs, or directing users to pirated copies). — [ITHome](https://www.ithome.com/0/824/929.htm)
- **Ninth triennial §1201 rule (issued 25 October 2024, effective 28 October)**: the Librarian of Congress adopted the Register of Copyrights' recommendations in full. Every existing exemption for which a renewal petition was filed was renewed, including the category, whose renewal was petitioned by EFF, of "jailbreaking smartphones and portable all-purpose mobile computing devices" (to make the device interoperable with software applications or to remove software). The good-faith security research exemption continues. A new exemption for AI trustworthiness research was denied. — [Copyright Office announcement](https://copyright.gov/newsnet/2024/1057.html?loclr=eanco); [Federal Register 2024-24563](https://govinfo.gov/content/pkg/FR-2024-10-28/pdf/2024-24563.pdf); [EFF jailbreaking renewal petition](https://www.copyright.gov/1201/2024/petitions/renewal/Renewal%20Pet.%20-%20Jailbreaking%20Mobile%20Devices%20-%20Electronic%20Frontier%20Foundation.pdf); [IPWatchdog](https://ipwatchdog.com/2024/10/25/copyright-office-denies-proposed-ai-security-research-exemption-triennial-rulemaking-dmca/)
- The tenth triennial proceeding is already under way: the 2026 notice of proposed rulemaking says 43 renewal petitions were received, with 3 comments supporting and 8 opposing renewal; renewal of the jailbreaking category was petitioned again. [search snippet only; no final rule seen] — [Federal Register public inspection 2026-21939](https://public-inspection.federalregister.gov/2026-21939.pdf); [EFF jailbreaking renewal petition, tenth proceeding](https://www.copyright.gov/1201/2027/petitions/renewal/Renewal-Pet-Jailbreaking-Mobile-Devices-Electronic-Frontier-Foundation.pdf)

### Inferences

- The triennial exemptions exempt only the **act of circumvention itself** under §1201(a)(1) (a user jailbreaking their own phone); they do not exempt **trafficking in circumvention tools** under §1201(a)(2)/(b). This is the generally accepted legal structure (no dedicated citation was obtained in this research; see Gaps). So "a user jailbreaks their own iPhone to dump an app they bought" and "a project distributes a decryption tool" have entirely different legal standing. A compatibility-layer project should be completely separate from decryption tools in code, repositories, documentation and community.
- A survival checklist drawn from Yuzu / Ryujinx: (1) do not distribute or build in any keys, firmware or Apple binaries; (2) the runtime contains no DRM decryption logic and takes only plaintext input; (3) do not link to, or write tutorials for, piracy sources (do not say "where to download decrypted IPAs"), and strictly forbid piracy discussion in the community; (4) do not promote using unreleased or paid content; (5) do not monetise "early support for a particular popular title" through Patreon or similar (Yuzu's paid early-access builds were a focus of Nintendo's complaint; this point is [background knowledge] and was not evidenced in this research); (6) keep a record of the clean-room process (separate the reverse engineers from the implementers; do not consult leaked source code, in particular the iBoot source leaked in 2018 and similar).
- The lesson of Ryujinx: even when a project has no obvious point of illegality, the rights holder can still make it disappear by putting direct pressure on an individual developer. The individual developer's ability to withstand pressure (rather than the legal rights and wrongs) is often the deciding factor. Apple's legal resources are no weaker than Nintendo's.

### Gaps

- No case law or authoritative analysis was found on whether §1201(f) (the reverse-engineering-for-interoperability exception) can cover "circumventing FairPlay in order to make iOS apps interoperate on Windows"; the provision went untested in the Yuzu case because of the settlement.
- The verbatim text of the current 37 CFR 201.40, and whether the jailbreaking exemption is limited to "lawfully obtained software applications", could not be checked.
- The final rule of the tenth triennial proceeding (expected in 2027) has not yet been issued.

## 6. Legal posture of existing projects and Apple's takedown/enforcement history (Darling, Wine, touchHLE, PlayCover, iEmu, Cider and others)

### Takeaway

The comparable projects that survive today share a pattern: HLE/reimplementation, no Apple code, only user-supplied decrypted apps, and an explicit anti-piracy statement. Apple's public enforcement record is concentrated on leaked source code (iBoot) and commercialised virtualization (Corellium). This research found no record of Apple acting against open-source projects such as touchHLE, PlayCover or vphone-cli, but "not sued" does not mean "approved".

### Cited Findings

- touchHLE: high-level emulation (HLE), itself taking the place of iOS; supports iPhone/iPod touch/iPad apps for iPhone OS 2.x, 3.x and iOS 4.0.x; the README lists "64-bit iOS" as "Never" supported; requires the app binary to be decrypted; states "only use it to emulate software you have obtained legally" and that it is not affiliated with Apple. — [touchHLE README](https://raw.githubusercontent.com/touchHLE/touchHLE/trunk/README.md)
- Third-party reporting says touchHLE does not boot a full iOS kernel and thereby avoids the legal and technical burden of redistributing firmware, needing only the decrypted app bundle. The project's official FAQ page was last updated on 2025-06-13 (its content could not be fetched). — [Neowin](https://www.neowin.net/news/touchhle-is-a-new-iphone-os-emulator-that-lets-you-play-32-bit-iphone-games-on-windows/); [touchHLE FAQ](https://touchhle.org/faq.html)
- PlayCover: takes a decrypted iOS app, sets up an iPad-like environment for it, and hands it to macOS to run; Apple Silicon only, macOS 12+. It uses the ability of Apple Silicon Macs to run iOS binaries natively; it is not emulation. — [applegamingwiki](https://applegamingwiki.com/wiki/PlayCover); [machow2](https://machow2.com/playcover-review/)
- Apple's DMCA action over the iBoot source leak (February 2018): the notice states that "the iBoot source code is proprietary ... it is not open-source"; at least 6 notices within a week, extending to forks. — [The Register](https://www.theregister.co.uk/2018/02/13/apple_github_iboot); [TechCrunch](https://techcrunch.com/2018/02/08/apple-addresses-ios-source-code-leak-says-it-appears-to-be-tied-to-three-year-old-software/?ncid=rss)
- Apple and Corellium: Apple first tried to acquire it for nearly USD 23 million, sued in 2019 after that failed, and settled in December 2023. — [SecurityWeek](https://www.securityweek.com/appeals-court-sides-with-corellium-in-apple-copyright-case/amp/); [The Register](https://www.theregister.com/2023/12/18/apple_corellium_case_settles/)

### Inferences

- touchHLE listing 64-bit iOS as "Never" supported indirectly illustrates a fact: the framework surface that modern (arm64, iOS 11+) apps depend on is too large, and clean-room reimplementing all of modern UIKit/SwiftUI/Metal and so on is not realistic for a small team. That is exactly what makes the "load the original dyld shared cache" option tempting, and exactly why that option raises the legal risk from low (the Wine model) to medium-high (copying Apple code).
- PlayCover is less legally contentious because it runs on Apple hardware and an Apple operating system (so it does not breach "Apple-branded devices only") and contains no decryption function. A Windows project does not meet the first condition.

### Gaps

- The searches in this research returned no citable results on: the wording of the official legal positions of Darling (a macOS compatibility layer) and Wine; or whether iEmu (the 2011 Kickstarter QEMU iPhone project), Cider/Cycada (Columbia University's 2014 academic prototype running iOS apps on Android), iDOS or checkra1n ever received legal letters from Apple. [background knowledge, unverified]: Darling is GPL-licensed and is built on Apple's open-source components (parts of the Darwin/XNU source) plus its own implementations, and does not ship proprietary frameworks; the Cider paper's prototype copied Apple libraries from a real device to make some iOS libraries usable, was an academic demonstration only, and was never publicly released.
- No record was found of Apple sending a cease-and-desist letter or DMCA notice to any HLE-type iOS emulator (nor can it be shown that there was none).

## 7. Whether regulatory changes in 2024-2026 (EU DMA, Japan's MSCA and others) bring unencrypted IPAs

### Takeaway

No. Alternative distribution in the EU (from 2024), Japan (from iOS 26.2 in December 2025) and Brazil all still require Apple Notarization, and Apple states explicitly that it will **encrypt and sign** all iOS apps intended for alternative distribution. These laws change the distribution channels and payments on the iPhone; they do not make apps obtainable or runnable on non-Apple devices.

### Cited Findings

- Apple's DMA compliance notes for developers: "Apple will encrypt and sign all iOS apps intended for alternative distribution"; a notarized app is checked again at install time to confirm it has not been tampered with. — [MacRumors 2024-01-25 (quoting Apple developer documentation)](https://www.macrumors.com/2024/01/25/alternative-app-store-notarization-process/); [Apple "Complying with the DMA" white paper](https://developer.apple.com/security/complying-with-the-dma.pdf)
- Notarization is a baseline review that applies to all apps (regardless of distribution channel) and combines automated checks with human review. Alternative marketplace apps and Web Distribution apps must all pass Notarization; Web Distribution can install only from registered domains and requires iOS 17.5 / iPadOS 18 or later. — [Apple: about alternative app marketplaces](https://developer.apple.com/support/alternative-app-marketplace-in-the-eu); [Apple Support 118110](https://support.apple.com/118110)
- Only users located in **Brazil, Japan or the EU** can install apps through alternative distribution; eligibility is determined by on-device processing. — [Apple Support 118110](https://support.apple.com/118110)
- AltStore PAL is an approved alternative marketplace in the EU (launched April 2024; the first apps were Delta and Clip). The developer flow is: build, notarize, download the "alternative distribution packet (ADP)", put it on your own server. — [MacTech 2024-04-17](https://www.mactech.com/2024/04/17/altstore-pal-opens-in-the-eu-with-first-two-apps-delta-and-clip); [dev.to hands-on write-up](https://dev.to/temer/how-we-distribute-an-ios-app-outside-the-app-store-a-practical-altstore-pal-walkthrough-33li)
- Japan's Mobile Software Competition Act (MSCA): on 17 December 2025 Apple announced that from iOS 26.2 it would allow alternative app marketplaces and payments other than Apple IAP in Japan. Marketplaces must be authorised by Apple; all apps must still be notarized; a 5% core technology commission is charged on digital goods; developers must accept the updated agreement by 17 March 2026; browser and search engine choice screens are provided at the same time. — [Apple Newsroom 2025-12](https://www.apple.com/au/newsroom/2025/12/apple-announces-changes-to-ios-in-japan); [Apple Developer News](https://developer.apple.com/news/?id=074b3wzz)
- Criticism: FSFE (November 2025) argues that Notarization makes Apple once again the mandatory intermediary for every app, contrary to the intent of the DMA; a complaint by ARTICLE 19 and GFF says Apple does not allow unrestricted installation of third-party software (true sideloading). — [FSFE 2025-11-05](https://fsfe.org/news/2025/news-20251105-01.html); [Michael Tsai roundup](https://mjtsai.com/blog/?p=49994)

### Inferences

- The indirect benefit of the regulatory trend for this project is limited: more developers will offer apps outside the App Store, but the packages are still encrypted/signed by Apple. The real source of plaintext remains developers publishing unencrypted builds directly themselves (GitHub Releases of open-source projects, self-signed / enterprise packages). Things might change only if future EU enforcement forces Apple to allow "sideloading without Notarization"; no such outcome had been seen as of December 2026.
- The DMA's interoperability obligations are about "the gatekeeper opening functionality on its platform to third parties". They do not create a right for "third parties to run iOS or iOS apps on other operating systems".

### Gaps

- No technical information was found on whether the encryption of an ADP is FairPlay, whether it is bound to a device/account, or whether existing tools can decrypt it.
- Not researched this time: the effective date and legal basis of Brazil's opening of alternative distribution; the strategic market status measures against Apple under the UK's DMCC Act; the effect on distribution of the follow-up to Epic v. Apple in the United States.
- Mainland China: no regulatory measure requiring Apple to open up sideloading was found (no source retrieved, so this cannot be confirmed).

## 8. Comparison: why Android-on-Windows is lawful and feasible (the asymmetry)

### Takeaway

The fundamental reason Android-type products can exist lawfully is that AOSP is released under an open-source licence and APKs carry no DRM by default. iOS has no counterpart to either (the system is closed source, the licence is limited to Apple hardware, and apps are compulsorily FairPlay-encrypted). Even WSA, the official solution from Microsoft with an Amazon partnership, was ended in March 2025, which shows that the business is not easy even on the Android side where the legal path is clear.

### Cited Findings

- On 5 March 2024 Microsoft announced the end of Windows Subsystem for Android: the Amazon Appstore on Windows and all apps and games that depend on WSA are no longer supported from **5 March 2025**. — [TechCrunch 2024-03-05](https://techcrunch.com/2024/03/05/windows-11-to-lose-official-support-for-android-apps/); [The Register](https://www.theregister.com/2024/03/05/windows_subsystem_android/)
- Alternatives listed in the reporting: Waydroid (runs Android in a Linux container) and BlueStacks (an Android emulator on Windows/macOS). WSA never officially got Google Play. — [Phoronix](https://Phoronix.com/news/Microsoft-Dropping-WSA); [OSNews](https://www.osnews.com/story/138718/microsoft-kills-windows-subsystem-for-android/)
- The contrast: the iOS SLA licenses use only on Apple-branded devices (section 3); Apple also encrypts and signs every app intended for alternative distribution (section 7). — [Apple iOS 13 SLA](https://www.apple.com/legal/sla/docs/iOS13.pdf); [MacRumors](https://www.macrumors.com/2024/01/25/alternative-app-store-notarization-process/)

### Inferences

- The asymmetry can be summarised in four layers: (1) **source of the system**: AOSP can be freely built and redistributed, whereas iOS images cannot be redistributed and are limited to Apple hardware; (2) **source of apps**: APKs can be obtained from multiple stores or directly from developers and usually have no DRM, whereas IPAs are FairPlay-encrypted by default and bound to an account; (3) **service layer**: Google itself offers Google Play Games on PC and can license GMS, whereas Apple does not license its services to any third-party platform; (4) **hardware attestation**: both sides have it (Play Integrity / App Attest), but Google provides a recognised environment for its own PC solution, whereas for iOS there is no "recognised" environment at all on non-Apple hardware.
- iOS-on-Windows therefore cannot be made into a BlueStacks-style "store that works out of the box" product. The realistic product form can only be "a compatibility layer for developers/enthusiasts plus plaintext apps supplied by the user".

### Gaps

- The searches in this research returned no citable results on the licensing structure of Google Play Games on PC and BlueStacks (AOSP Apache 2.0, GMS licensing); the related statements above are [background knowledge, unverified].

## 9. Commercial precedents: what products that "run iOS on other platforms" actually are

### Takeaway

No product on the market lawfully runs real iOS or App Store apps on a consumer PC with non-Apple hardware. Corellium is ARM virtualization for security/forensics customers (now owned by Cellebrite). Appetize.io runs Xcode iOS Simulator builds on Macs and streams them to the browser. The remaining "iOS emulators for Windows" are essentially interface imitations or cloud services backed by real devices or Macs.

### Cited Findings

- Corellium: a provider of "Arm-architecture virtualization software"; acquired in December 2025 by the digital forensics company Cellebrite for USD 170 million (plus an earn-out of up to USD 30 million); co-founder Chris Wade became Cellebrite's CTO. — [Cellebrite 20-F (SEC)](https://www.sec.gov/Archives/edgar/data/1854587/000162828026013790/cele-20251231.htm); [Forensic Focus](https://www.forensicfocus.com/news/cellebrite-completes-acquisition-of-corellium-unveiling-the-industrys-most-advanced-ai-powered-digital-investigation-portfolio/)
- Appetize.io: supports only iOS Simulator builds (a zipped `.app` bundle, produced by compiling in Xcode with the simulator as the target) and does not support `.ipa` files distributed through the App Store. CI documentation from Bitrise, Monaca and others confirms the same flow, and a simulator build cannot be installed on a real device. — [Appetize docs](https://docs.appetize.io/platform/uploading-apps/ios); [Bitrise docs](https://docs.bitrise.io/en/bitrise-ci/deploying/ios-deployment/deploying-an-ios-app-for-simulators); [Monaca docs](https://en.docs.monaca.io/products_guide/debugger/ios_simulator_build)
- Apple's own official virtual research environment (PCC VRE) is likewise offered only on Apple Silicon Macs. — [Apple Security Research](https://security.apple.com/blog/pcc-security-research/)

### Inferences

- An iOS Simulator build is a macOS process compiled for the host CPU architecture (x86_64 or arm64 macOS) and linked against the simulator SDK; it is not an iOS device binary. The Appetize model therefore needs the source code or the developer's cooperation, and must run on a Mac (the Xcode/simulator licence is limited to Apple hardware). It is of no help at all for "running an arbitrary IPA on Windows".
- Corellium, the only company to turn real iOS virtualization into a commercial product, paid for it with four years of litigation, and its customers are research institutions and governments, not consumers.

### Gaps

- The searches in this research returned no citable sources, and all of the following are unverified: iPadian ([background knowledge]: a Windows shell that only imitates the iOS interface and cannot run iOS apps); Smartface and Electric Mobile Studio ([background knowledge]: preview tools for web apps / apps built on their own frameworks, not execution of iOS binaries); BrowserStack / Sauce Labs ([background knowledge]: remote rental of real iPhones in a data centre).
- Not researched: Corellium's current pricing, whether it still sells to individual researchers, and whether its iOS VMs require customers to supply their own IPSW.

## 10. China-related considerations (brief)

### Takeaway

No Chinese court decision was found that directly addresses "an emulator plus circumvention of technical protection measures". What can be confirmed is only that Chinese courts hold people liable for cracking and disseminating software, and that copying of content under the name of a "simulator" is held to be infringement. A project aimed at Chinese-speaking users needs to guard in particular against sharing of decrypted IPAs within its community.

### Cited Findings

- The Romance of the Three Kingdoms XIII case: a court in Beijing found that illegally cracking the game at issue and uploading it to the internet for players to download free of charge objectively obstructed the legitimate software from entering the Chinese market; liability can attach even though the game had not yet been released in China. — [36Kr](https://eu.36kr.com/zh/p/4046614681768835)
- The "Shuaitu Simulator" case (a simulator for the game known in Chinese as Shuai Tu Zhi Bin): the court found that the developer/operator had copied the text and images of Shuai Tu Zhi Bin, which constituted copyright infringement, and awarded damages of RMB 1.5 million (the case concerned copying of content, not emulator technology as such). — [Supreme People's Court website, local court news](https://www.court.gov.cn/zixun/xiangqing/463511.html)
- Commentary in China interpreting Nintendo v. Yuzu: the point of dispute is that key-based DRM prevents games from being run directly, and that it is hard for the development team to guarantee that there is no flaw at all in how it is connected with piracy. (Commentary, not a judgment.) — [Zhihu repost (bilibili)](https://www.bilibili.com/opus/909777367285628961); [Gcores](https://www.gcores.com/articles/94254)

### Inferences

- In the Chinese context, the most realistic risk is not the emulator code itself. It is liability for "providing/disseminating cracked (decrypted) apps" and for "intentionally avoiding or destroying technical measures", together with secondary circulation of decrypted IPAs in Chinese-language communities (forums, QQ groups, cloud-drive shares) implicating the project as a contributory infringer. The project should state in its Chinese documentation as well that it does not provide or discuss sources of apps.

### Gaps

- No citable authoritative interpretation or case law was retrieved on how the provisions of the Copyright Law (as amended in 2020) on technical measures (Articles 49 and 50) and Article 17 of the Regulations on the Protection of Computer Software (use in order to study and research the design ideas of software) apply specifically to this project. The article numbers above are [background knowledge, unverified].
- No record was found of Apple taking legal action in mainland China against emulators/jailbreak tools.
- Not researched: that apps in the China-region App Store also use FairPlay, and the legal status of domestic third-party "assistant" tools (such as Aisi Assistant, also known as i4 Tools) that distribute IPAs.
