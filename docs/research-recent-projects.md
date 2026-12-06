# Research: 2026 community projects and discussions on running iOS / IPA on non-Apple platforms

This document is a research note written on 2026-12-04. It surveys community projects and discussions from 2026 (especially the second half of the year) about running iOS or IPA files on non-Apple platforms. It records what project READMEs and pages claimed at that date; none of it was independently reproduced.

> Research date: 2026-12-04.
> Important notes (how evidence was gathered, and limitations):
> - The network allowlist of the research session **could not reach** `linux.do`, `www.locdd.com`, `androidauthority.com`, `decrypt.co`, `debtman.dev`, or `hn.svelte.dev` (DNS resolution failed for all of them). Content from these sites could only be obtained indirectly through **search engine snippets**, and is marked throughout as "(search snippet only, original not read)".
> - GitHub was directly reachable. All descriptions of GitHub projects come from the **projects' own README statements** (as summarized by the fetch tool). I did not run any code and did not verify anything independently. Star counts and commit counts are the values shown on the page at fetch time.
> - Most repository pages do not show a creation date; dates are taken from test dates stated in the README or in PRs.

## 1. The "Running iPA on Windows" (lubai) post: who, where, what was said, and was any code released?

### Takeaway
The post has been located: a post with the same title exists both on LINUX DO (Development and Tuning category) and on "Dalao Shuo" (locdd.com, Development category). The original poster says, in their own words: arm64 to x86-64 instruction translation, not a virtual iOS desktop, stable 120Hz, only a few apps adapted so far, to be released after a few more days of polishing. As of this research, **no code, binary, GitHub repository, or project name was found**. Everything is the original poster's own claim and is unverified; I was unable to read the original text or the full replies on either site.

### Cited Findings
- Post URL one: LINUX DO, title "Running iPA on Windows" (original title in Chinese), category "Development and Tuning", topic id 3297361. (search snippet only, original not read) — [LINUX DO](https://linux.do/t/topic/3297361)
- Post URL two: Dalao Shuo (locdd.com), title "Running iPA on Windows" (original title in Chinese), category "Development", topic id 116777, with at least a page 2. (search snippet only, original not read) — [Dalao Shuo](https://www.locdd.com/t/topic/116777); [page 2](https://www.locdd.com/t/topic/116777?page=2)
- Original poster's main text (paraphrased from search snippets): the work of running iOS iPA apps by translating arm64 to x86-64 instructions is done; it can run ipa files on Windows, and it is not a virtual iOS desktop; it currently runs at a stable 120hz, but adaptation and details still need polishing. — [Dalao Shuo](https://www.locdd.com/t/topic/116777)
- Original poster's follow-up replies (paraphrased from search snippets): "getting Apple payments to work is probably not going to happen"; it will be released after a few days of polishing, and only a few apps have been adapted so far. — [Dalao Shuo](https://www.locdd.com/t/topic/116777)
- Reply section (paraphrased from search snippets): someone asked whether it can be debugged with Frida, and the original poster answered "possibly, but not tested yet"; someone questioned the value of running iOS-exclusive apps on a PC; on page 2 a user said they had only run an iPhone virtual machine with vPhone on a Mac (and praised the original poster). — [LINUX DO](https://linux.do/t/topic/3297361); [Dalao Shuo page 2](https://www.locdd.com/t/topic/116777?page=2)
- The search snippets contain **no** open-source commitment, license, repository link, or download address. — [LINUX DO](https://linux.do/t/topic/3297361)
- Dalao Shuo also has another post, "I see iOS ipa has already started closed beta testing" (topic 96796). Judging by the title it is a related topic; its content was not read. — [Dalao Shuo](https://www.locdd.com/t/topic/96796)

### Inferences
- The screenshot features mentioned in the task description (an "original poster" label, device badges, 23 replies) match the Discourse forum style. LINUX DO and Dalao Shuo are both Discourse sites, which is consistent with the search results; but I cannot confirm which of the two sites the screenshot came from.
- The description "not a virtual iOS desktop + arm64 to x86-64 translation + one desktop window per app" belongs to the **user-space IPA compatibility layer** route (similar to the Wine/Darling approach), not whole-machine virtualization. Whether it is "reuse Apple's real frameworks + imitate the kernel ABI" (the ioswine/x86Sim style) or "rewrite the frameworks yourself" (the touchHLE/ib-2-3-android style) cannot be determined; the post snippets carry no information on this.
- Commercial apps such as PUBG Mobile and Doubao depend heavily on UIKit/Metal/WebKit/networking. If it is true that they reach a login page or a privacy dialog, that would be extremely hard to achieve with the "rewrite the frameworks yourself" route, and loading Apple's real frameworks (the dyld shared cache) is more likely. This is only an inference, with no source to support it.
- The screenshots only show a login page and a privacy dialog; they do not prove that a match can be entered or that anti-cheat can be passed.

### Gaps
- **Not obtained**: the exact posting date, the original poster's profile page, the original poster's other posts, GitHub/Twitter accounts, and the original text of all 23 replies. Reason: `linux.do` and `www.locdd.com` were not on the session's network allowlist; they need to be allowed in the session network settings and fetched again.
- The chat remarks mentioned in the task ("running the iOS firmware directly is theoretically simpler", "it should be portable to all platforms; only the instruction execution layer and some pass-through components depend on the platform", "running IPA on Android is simple: run arm64 bare, and intercept syscalls directly with seccomp") **were not found in any public source**. Searching for "seccomp + Android + IPA" only hit generic Android seccomp / SVC hook tutorials unrelated to this post. These remarks may come from a private chat or group chat and cannot be attributed to a specific person.
- Whether it has been released: no sign of any release was found.
- Searches tried (the original queries were in Chinese; translated here): `running iPA on windows lubai arm64 x86-64 instruction translation`; `Dalao Shuo locdd "running iPA on windows" lubai replies android seccomp instruction execution layer`; `linux.do "running iPA on windows" original poster lubai 120hz not a virtual iOS desktop replies open source release`. V2EX, Kanxue, 52pojie, Bilibili, Coolapk, Telegram, and X were not searched separately.

## 2. Which project is "iOS 27 on Linux"? What route does it take?

### Takeaway
"iOS 27 running on Linux" corresponds to two real open-source projects on different routes: **vphone-linux** (ports Lakr233's vphone-cli virtual iPhone from macOS to Linux/QEMU, boots a real IPSW as a whole machine, and reaches the home screen on iOS 27.0.1/27.1) and **x86Sim** (runs Apple's iOS 27.2 **Simulator runtime** on x86-64 Linux using Darling + dynarmic + metal2vulkan; this is not device firmware). Both share steelbrain's metal2vulkan as the Metal-to-Vulkan layer.

### Cited Findings

#### vphone-linux (whole-machine virtualization/emulation route)
- Positioning: "Run a virtual iPhone on Linux — no Mac required". Runs vphone-cli's virtual iPhone (Apple's vresearch101 platform) on Linux using QEMU + reims-vgpu + metal2vulkan. Author's GitHub account: YahiaAngelo. 372 stars, 55 forks, 260 commits. — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- QEMU: based on a fork of ChefKissInc/QEMUAppleSilicon, adding the `vresearch101` machine type and the `apple-gxf` CPU. On x86 it uses **TCG pure software emulation (8 vCPUs)**; on Apple Silicon Macs running Linux it uses **KVM** (requires the patched kernel `linux-aurora-kvm`, tested only on one M1 Pro with 16GB). — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- Graphics: reims-vgpu implements Apple's ParavirtualizedGraphics protocol on the host side and is statically linked into QEMU; metal2vulkan converts the guest's Metal work into Vulkan. — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- Host requirements: x86_64 Linux + Vulkan GPU (only NVIDIA tested) + at least 16GB RAM + about 100GB of disk. Ubuntu 24.04 is too old; Fedora 43/44, Arch, Debian 13, and Ubuntu 25.10/26.04 are supported. Windows 11 can boot it through WSL2 (lavapipe CPU rendering). — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- Tested firmware: iPhone 16 Pro (iPhone17,3) on iOS 26.6.2 and iOS 27.0.1 (24A446), both reaching the home screen; "iPhone Duo" (iPhone19,4) on iOS 27.1 reaching the home screen; the guest cloudOS is 26.4. — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- Working features: full boot to the lock screen / home screen, built-in apps drawn through the host GPU, touch, Home gesture, the vphoned daemon (vsock), installing apps built with xtool, and creating the VM on Linux without a Mac. Untested: networking, audio, multiple VMs. — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- Performance (x86, measured 2026-10-19): app cold start about 19–20 seconds, warm start 4–8 seconds; scrolling in Settings averages about 60–68 fps, with occasional stutters of 50–110 ms. — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- License: glue code is MIT; the repository states it contains no Apple software, firmware, or images. Dependencies: Lakr233/vphone-cli, steelbrain's reims-vgpu/metal2vulkan/qemu-reims-vgpu, xtool, and the OpenAVB/OpenSEP boot ROM. — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux)
- PR #5 "iOS 27 on Linux": commits from 2026-10-25, **merged 2026-10-28**. Adds QEMU support for the `AUTIASPPC/AUTIBSPPC`, `ADDPT/SUBPT/MADDPT/MSUBPT`, and FEAT_CSSC instructions; the Duo's time-to-unlock dropped from about 388 seconds to about 107 seconds; fixes 18 setup script issues. The PR description notes it was generated by Claude Code, and several commits carry AI co-author attribution; there are no human review comments. — [PR #5](https://github.com/YahiaAngelo/vphone-linux/pull/5)
- The latest release, v0.6, is dated 2026-11-25 (search snippet only). — [v0.2 release page](https://github.com/YahiaAngelo/vphone-linux/releases/tag/v0.2)
- Firmware constraint (search snippet, from a fork's guide): cloudOS 26.4 beta is the latest cloudOS that still contains the vphone600ap firmware; newer cloudOS versions cannot be used. — [vphone-ios-runner](https://github.com/sarut0bi/vphone-ios-runner)
- Derivatives: vphone-spark (a DGX Spark aarch64 port), vphone-ios-runner (drives iOS 26 on a Linux server with WebDriverAgent/Appium), and vphone-win (install scripts for Windows 11 + WSL2). — [vphone-spark](https://github.com/HemangKumawat/vphone-spark); [vphone-ios-runner](https://github.com/sarut0bi/vphone-ios-runner); [vphone-win](https://github.com/Rin-ot/vphone-win)
- vphone-win measurements (the author's single machine): runs inside WSL2 rather than on a native Windows QEMU, lavapipe CPU rendering (the RTX 3050 is not usable inside WSL), iOS 26.6.2; 16GB of RAM is "very tight"; a normal boot to unlock takes about 7 minutes, and building the VM takes about 1 hour in total; 0 stars. — [vphone-win](https://github.com/Rin-ot/vphone-win)

#### x86Sim (Simulator runtime + user-space translation route)
- Positioning: runs Apple's iOS/iPadOS/tvOS/watchOS/visionOS **Simulator** on x86-64 Linux, "unmodified", defaulting to iOS 27.2. Organization account x86sim, with no individual attribution; 232 stars, 1,937 commits; GPL-3.0-or-later; offers an AppImage and a source build. — [x86Sim](https://github.com/x86sim/x86sim)
- Architecture: **Darling** as the macOS-compatible system layer (loads Apple programs and answers their system calls, one container per device); **dynarmic** translates arm64 to x86-64, "mostly translated once ahead of time (AOT)"; **metal2vulkan** maps Metal to Vulkan; display/input/audio/network/file services are implemented with small stand-ins. — [x86Sim](https://github.com/x86sim/x86sim)
- Runtime source: downloaded to the user's own machine from Apple's public catalog (the same catalog Xcode reads), and not redistributed; iOS 27.2 is about 8GB. — [x86Sim](https://github.com/x86sim/x86sim)
- Host requirements: glibc 2.39 or later; CPU needs SSE4.1/POPCNT/CX16; Vulkan GPU optional (can draw on the CPU); 8GB RAM minimum; 45GB of disk. — [x86Sim](https://github.com/x86sim/x86sim)
- Known gaps: **apps downloaded from the App Store cannot run**; no camera/accelerometer/Apple Pencil/CarPlay; the README gives no performance benchmark numbers. — [x86Sim](https://github.com/x86sim/x86sim)
- The same README text also appears under two other repositories, `dredozubov/x86sim` and `x86code/x86code` (the search result titles are identical); the content fetched from the x86code page is the same as x86sim's. — [dredozubov/x86sim](https://github.com/dredozubov/x86sim); [x86code](https://github.com/x86code/x86code)

#### Other same-named / related repositories
- Legasitech/ios-emulator-linux: describes itself as a research framework rather than a usable emulator. Its README (2026-10-19) says that "a complete SpringBoard + Metal + sensors on pure Linux does not yet exist in open source", and that the realistic goal is to get a root shell on an iOS 26/27 kernel using jprx/darwin-vm + qemu-sptm; no logs or evidence; 1 star, 5 commits. — [ios-emulator-linux](https://github.com/Legasitech/ios-emulator-linux)
- kallmek3nny/ios-27: the search snippet says it is research only and does not implement a usable iOS 27 SpringBoard, Apple services, or App Store apps. (search snippet only) — [ios-27](https://github.com/kallmek3nny/ios-27)
- metal2vulkan (steelbrain): reads Metal AIR (metallib / AIR bitcode), compiles it stage by stage to SPIR-V, and provides a Metal API runtime on Vulkan 1.3 devices; when it cannot execute something exactly it returns a typed refusal ("FALLBACK") rather than a wrong result; dual-licensed GPL-2.0+ or LGPL-3.0+; 357 stars, 10,474 commits; beta. — [metal2vulkan](https://github.com/steelbrain/metal2vulkan)

### Inferences
- The claim in the Legasitech README that "open source has no complete SpringBoard + Metal on Linux" directly contradicts vphone-linux's own statements from the same month. The latter has specific firmware version numbers, test dates, PR records, and several independent forks, and is clearly more credible. Legasitech's conclusion should be regarded as outdated or based on incomplete information.
- What the community calls "iOS 27 on Linux" most likely refers to vphone-linux PR #5 (that is its title), dated late October 2026.
- vphone-linux on x86 is TCG full-system emulation, with app cold starts in the 20-second range. It is only suitable for research / automated testing and not for games; only an ARM64 host with KVM could come close to native speed.
- x86Sim runs apps built for the Simulator slice (requiring a recompile from source for the simulator target, or simulator build products), so it **cannot directly run device-build IPAs from the App Store**. It is not the same thing as lubai's "running IPA".
- The fact that three x86Sim repositories carry the same text (the personal account dredozubov plus two organization accounts) suggests the same author or a rename/mirror, but the README does not explain the relationship and it cannot be confirmed.

### Gaps
- No coverage of vphone-linux / x86Sim was found from Phoronix, Hackaday, 9to5Mac, The Verge, Ars Technica, ITHome, or SSPAI (the searches had no hits, which does not mean none exists).
- No corresponding Hacker News discussion thread was read in the original (`hn.svelte.dev/item/49459140` was hit by search but could not be accessed; its relevance to the topic is unconfirmed).
- x86Sim's PARITY.md / ARCHITECTURE.md, and the concrete implementation of its kernel ABI layer, were not checked.
- Whether Asahi Linux / Hector Martin, zhuowei, Saagar Jha, khanhduytran0, opa334, NyaMisty, Torrekie, and others did related experiments in 2026 was not investigated; none of these names appeared in the searches. wh1te4ever was mentioned only in the snippet of a 2026-02 blog post, as the author of the vphone VM (the post is about writing a clean-room replacement for the Metal shader compiler plugin for vphone's paravirtualized GPU). — [zeroxjf blog post](https://zeroxjf.github.io/blog/metal-patch.html)

## 3. Which projects ran iOS / IPA on Android in 2026? How does each do it?

### Takeaway
Between September and November 2026, Android projects on at least five different routes appeared: Wine-style user space (ioswine, using Apple's real frameworks + a rewritten libsystem_kernel + seccomp as a fallback), HLE with self-written frameworks (ib-2-3-android / ios-android-runtime / xnuroid), QEMU inside an APK running the whole of iOS (asoft-ios-android), and porting XNU to boot iOS 16 on bare-metal Android phone hardware (ios-sweet, which got mainstream media coverage). The public project that best matches the chat description "arm64 run bare + seccomp intercepting syscalls" is **ioswine**, but it currently runs only one open-source app, and there is no evidence that the person in the chat is its author.

### Cited Findings

#### ioswine (dipa-studio) — Wine-style, closest to the "seccomp" remark
- Positioning: runs iOS apps Wine-style on rooted arm64 Android, "Nothing is emulated"; 0 stars, 5 commits. — [ioswine](https://github.com/dipa-studio/ioswine)
- Loader: a static, freestanding Mach-O loader that maps the app and the **dyld shared cache**, performs fixups, and rewrites TLS accesses to fit Linux; it uses a **seccomp filter to catch native Darwin syscalls that slip through**. — [ioswine](https://github.com/dipa-studio/ioswine)
- Kernel ABI: rewrites Apple's lowest-level `libsystem_kernel`, rebuilding BSD syscalls, Mach traps/ports, locks, workqueues, and kevent on Linux, and provides stand-ins for boot-time services such as launchd and cfprefsd. — [ioswine](https://github.com/dipa-studio/ioswine)
- **Everything above libsystem_kernel is unmodified Apple code**, taken from an iOS IPSW the user supplies (iOS 26.6.2 / 23G90 / iPhone17,3); the repository contains no Apple binaries. — [ioswine](https://github.com/dipa-studio/ioswine)
- PAC: arm64e pointers are re-signed with the process's own PAC keys; the phone's CPU must support pointer authentication (`/proc/cpuinfo` shows `paca`, `pacg`); the development device is a Snapdragon 8 Gen 1. — [ioswine](https://github.com/dipa-studio/ioswine)
- Graphics: CoreAnimation is currently CPU-rendered; Metal-over-Vulkan (AIR to SPIR-V, using Turnip on Adreno) is early work in `gpu/` and is not yet wired up. — [ioswine](https://github.com/dipa-studio/ioswine)
- Apps that run: only Aidoku (an open-source manga reader) is named; it launches, draws through UIKit and SwiftUI, responds to touch, and switches tabs; it crashes randomly after extended use; networking is only basically usable; an **unencrypted .ipa** is required. — [ioswine](https://github.com/dipa-studio/ioswine)

#### ib-2-3-android (jelqedagain) and its fork ios-android-runtime (Kreijstal) — HLE with self-written frameworks
- ib-2-3-android: a compatibility layer for ARM64 iOS apps built on Unreal Engine 3, targeting the games IB2 and IB3 (the README uses only the abbreviations). **On Android the arm64 code runs directly on the CPU; the Windows build uses JIT translation** (which JIT is not stated). It implements its own C library, pthreads, Objective-C runtime, Foundation, and UIKit, and does not use Apple frameworks; graphics/audio/video go through OpenGL ES, AAudio, and MediaCodec. — [ib-2-3-android](https://github.com/jelqedagain/ib-2-3-android)
- Supports 720p/1080p/1440p and frame rate caps of 30/60/120; the first version, 1.2.x, was on 2026-09-29 and the latest, 1.9.7, on 2026-10-19; MIT; 27 stars; the user must supply the .ipa. — [ib-2-3-android](https://github.com/jelqedagain/ib-2-3-android)
- ios-android-runtime (fork): aims at general app support, but "cannot yet run arbitrary IPAs"; the `src/cpu_native` backend executes natively on Android/Linux arm64, and on x86-64 Linux goes through `qemu-aarch64` user mode; the README **does not mention seccomp**; Cydia 1.1.30 launches and draws its first frame; arm64e, Metal, WebKit, App Store encryption, and Apple services are all explicitly out of scope; 0 stars. — [ios-android-runtime](https://github.com/Kreijstal/ios-android-runtime)

#### xnuroid (tanosshi) — single-game PoC
- Loads an iOS arm64 Mach-O (a Unity IL2CPP game) inside an Android arm64 process. It describes itself as "not a general iOS emulator", a 24-hour PoC, built with AI assistance. Every imported function enters a shim through an assembly trampoline; Foundation/UIKit/QuartzCore/AVFoundation are "stateful fake implementations"; Metal is emulated with OpenGL ES 3.2, converting MSL to GLSL ES 3.20 at run time; arm64e/PAC is not supported; tested with only one game on one device; 2 stars; MIT. — [xnuroid](https://github.com/tanosshi/xnuroid)
- A PR dated 2026-10-30 adds an "App mode" that can run pure Objective-C / UIKit / OpenGL ES iOS apps. (search snippet only) — [xnuroid PR #1](https://github.com/tanosshi/xnuroid/pull/1)

#### asoft-ios-android (alpersamur3) — whole-machine iOS inside an APK
- Positioning: runs iOS as an ordinary app on stock Android phones that are not rooted and not unlocked. QEMU runs as a child process of the app and emulates the XNU kernel; iOS user-space processes execute directly on the phone's CPU through a "native EL0 engine" (each iOS address space is mapped into a helper process, and syscalls and page faults trap into QEMU); when the CPU lacks ARMv8.2 features it falls back to full QEMU emulation. — [asoft-ios-android](https://github.com/alpersamur3/asoft-ios-android)
- Versions: iOS 16.7 (most mature, CPU-drawn), iOS 26.6.2 (research preview; Metal goes to Vulkan through reims-vgpu + metal2vulkan, with Turnip on Adreno; Mali/Xclipse/PowerVR not supported for now), and watchOS 27.2. Apple ID and the App Store are not available. — [asoft-ios-android](https://github.com/alpersamur3/asoft-ios-android)
- iOS 26 supports "Install an .ipa…" to install an **already decrypted** ipa; the README states plainly that App Store downloads are encrypted and cannot run. MIT; the APK is about 110MB; 334 stars, 189 commits, 102 open issues. — [asoft-ios-android](https://github.com/alpersamur3/asoft-ios-android)

#### ios-sweet (dipa-studio) — booting iOS 16 on bare-metal Android phone hardware
- Ports Apple's open-source XNU (xnu-8796) to the Redmi Note 10 Pro (`sweet`, Snapdragon 732G), and runs the iPhone X's iOS 16.7.16 (20H392) user space on top of it. It describes itself as "Experimental bring-up, not a usable phone OS"; 1.4k stars, 1.1k forks; MIT; status date 2026-10-18. — [ios-sweet](https://github.com/dipa-studio/ios-sweet)
- Boot chain: stock ABL → `fastboot boot` of a bare-metal shim → XNU → UFS driver → HFS+ root → dyld / shared cache → launchd → backboardd/SpringBoard. Working: home screen, lock screen, Control Center, Settings, touch. Not working: Wi-Fi, Bluetooth, cellular, audio, camera, GPU (pure CPU software CoreAnimation); boot takes about 4 minutes; AMFI and the sandbox are relaxed, and there is no data protection. — [ios-sweet](https://github.com/dipa-studio/ios-sweet)
- Media coverage (2026-10, search snippets only): Android Authority, PhoneArena, Decrypt ("Hackers Are Running Apple's iOS on Android Phones for the First Time"), Root-Nation, and others. The coverage says there are already forks/ports for the Redmi Note 12 Pro, LG V60, Redmi Note 12 4G, POCO X5 Pro, and others; the Snapdragon 732G has no PAC, which is exactly why the iPhone X user space was chosen. — [Android Authority](https://androidauthority.com/ios-on-android-phones-3726001); [PhoneArena](https://www.phonearena.com/news/someone-successfully-booted-ios-on-an-android-device_id184233); [Decrypt](https://decrypt.co/381351/hackers-running-apple-ios-android-phones); [Root-Nation](https://root-nation.com/en/news-en/it-news-en/en-real-ios-16-now-boots-on-xiaomi-redmi-note-12-4g/)

### Inferences
- "arm64 run bare + seccomp intercepting syscalls" is technically consistent with ioswine's own description (native execution + seccomp as a fallback), but ioswine's main path is **replacing libsystem_kernel** (turning Darwin calls into Linux calls at the library level), with seccomp only catching the calls that slip through by issuing `svc` directly. The person in the chat may be describing another, unpublished implementation of the same kind.
- Only the execution layer is "simple". ioswine's own description shows that the real workload is in Mach ports / XPC, stand-ins for services such as launchd, PAC re-signing, TLS rewriting, and Metal; it currently runs only one open-source app, and not stably.
- dipa-studio owns both ios-sweet (the XNU port) and ioswine, and ios-sweet's XNU patches are reused directly by asoft-ios (Windows). This account is one of the core upstreams of the wave of projects in the second half of 2026.
- Most of these repositories show clear signs of AI-assisted development (the commit attribution in vphone-linux, "Built with AI" in xnuroid). Commit counts are large and iteration is extremely fast, but this also means the README claims need verification on real hardware.

### Gaps
- No public project or demo was found that can run commercial iOS apps such as PUBG Mobile or Doubao on Android.
- Original posts on Telegram, X/Twitter, Bilibili, Coolapk, Kanxue, and Reddit (r/jailbreak, r/emulation, r/hackios) were not searched; the ios-sweet README mentions an r/hackios discussion thread, which was not read.
- The Android Authority / Decrypt originals could not be accessed; the developer's identity, and the relationship between this project and the "Calif.io" that appears in the Decrypt URL, are unconfirmed.
- The relationship between "hakiOS" in the search results (the title of an airmore.ai guide) and ios-sweet was not verified.

## 4. Apart from lubai, what public projects run iOS / IPA on Windows?

### Takeaway
The public Windows solutions that have source code are currently all on the **whole-machine route**: ASoftware iOS (QEMU TCG running XNU + the real iOS 16/26 user space, native Windows, can install decrypted IPAs) and the WSL2 usage of vphone-linux. On the user-space route there is only the Windows JIT build mentioned by the ib-2-3-android upstream (two UE3 games only). No public project was found that reaches what lubai claims: "arbitrary IPA in a window + 120Hz".

### Cited Findings
- ASoftware iOS (alpersamur3/asoft-ios): a research preview that runs iOS in a Windows window; QEMU `-M virt` (iOS 16) and `-M vresearch` (iOS 26, and watchOS/visionOS/tvOS 27.2); iOS 16 is emulated by TCG purely on the CPU; the kernel is Apple's open-source XNU + the ios-sweet patches + its own QEMU virtual hardware patches; the user space is the iPhone X's unmodified iOS 16.7.16. 134 stars, 476 commits; MIT (the XNU patches are APSL 2.0, and the QEMU fork `qemu-sptm` is GPL v2). — [asoft-ios](https://github.com/alpersamur3/asoft-ios)
- Requirements: iOS 16 needs Win10 1903+ / 4 cores / 16GB, with no GPU and no WSL required; iOS 26 needs 8 logical cores and a GPU with Vulkan 1.2 + `VK_EXT_external_memory_host` (the author tested on an RTX 4080; there is an unresolved issue for the Intel UHD 630). — [asoft-ios](https://github.com/alpersamur3/asoft-ios)
- Working: lock screen / home screen, Control Center, Settings, Safari opening real web pages, **installing an .ipa (must already be decrypted)**, and fast boot from a snapshot. Not working: sound, the App Store, Apple ID services. The README admits it is slower than a real device and gives no fps; one QEMU patch limits window refresh to at most once every 30ms (a cap of about 33fps). — [asoft-ios](https://github.com/alpersamur3/asoft-ios)
- Installation time: about 1 hour for iOS 16 and about 2–3 hours for iOS 26 (on the author's i7-13700HX); the release package is an unsigned exe and may be falsely flagged by antivirus software. Dates appearing in the README: 2026-10-21 and 2026-11-01, versions 0.3.0/0.3.1. — [asoft-ios](https://github.com/alpersamur3/asoft-ios)
- vphone-linux officially supports booting on Windows 11 through WSL2 (lavapipe); the community script vphone-win measured a normal boot at about 7 minutes. — [vphone-linux](https://github.com/YahiaAngelo/vphone-linux); [vphone-win](https://github.com/Rin-ot/vphone-win)
- The ib-2-3-android README says its Windows build translates arm64 code with a JIT, but it targets only IB2/IB3. — [ib-2-3-android](https://github.com/jelqedagain/ib-2-3-android)
- The long-established HLE project touchHLE still covers only apps from the iPhone OS 3.2 / iOS 4.0 era. (search snippet only) — [Wikipedia: touchHLE](https://en.wikipedia.org/wiki/TouchHLE)

### Inferences
- lubai's claimed "stable 120Hz" is far from what the public whole-machine solutions do (asoft-ios has a refresh cap of about 33fps; vphone-linux on x86 has 20-second app cold starts). If true, it can only be user space + JIT/AOT translation (similar to moving x86Sim's dynarmic approach to Windows), not whole-machine emulation.
- x86Sim proves that "a Darling-style system layer + arm64 to x86-64 translation + metal2vulkan + Apple's real frameworks" is a workable combination on x86-64. Taking the same idea, swapping the Simulator runtime for device-build IPAs + the dyld shared cache from an IPSW, and swapping the host from Linux to Windows, is one reasonable guess at how lubai's project is implemented, but no source confirms it.

### Gaps
- No open-source project was found that runs general IPAs in user space on native Windows.
- The release dates and actual usability of asoft-ios were not verified.

## 5. Route difficulty, FairPlay-encrypted IPAs, anti-cheat, and account bans: what do people in the know say?

### Takeaway
The READMEs of all public projects consistently require an **already decrypted (cryptid=0) IPA**. Encrypted packages downloaded directly from the App Store cannot run in any of them, and no project provides decryption. On "which route is easier", and on anti-cheat / account bans for games like PUBG Mobile, **no sourced, informed discussion was found**; inferences can only be drawn from how complete each project is.

### Cited Findings
- ioswine: requires "an unencrypted .ipa that you have the right to run". — [ioswine](https://github.com/dipa-studio/ioswine)
- asoft-ios-android: App Store downloads are encrypted and cannot run; only decrypted ipa files are accepted. — [asoft-ios-android](https://github.com/alpersamur3/asoft-ios-android)
- asoft-ios (Windows): an installed ipa must already be decrypted; the App Store and Apple ID services are not available. — [asoft-ios](https://github.com/alpersamur3/asoft-ios)
- xnuroid: "never removes protection; the executable must already be readable"; the helper app checks the `cryptid` of each binary and refuses if it is still protected. — [xnuroid](https://github.com/tanosshi/xnuroid)
- x86Sim: apps downloaded from the App Store cannot run. — [x86Sim](https://github.com/x86sim/x86sim)
- ios-android-runtime: App Store encryption and Apple-hosted services are explicitly out of scope. — [ios-android-runtime](https://github.com/Kreijstal/ios-android-runtime)
- lubai personally admits that Apple payments are "probably not going to happen". (search snippet only) — [Dalao Shuo](https://www.locdd.com/t/topic/116777)
- An analysis blog post (search snippet; published roughly 240 days before this research) argues that running iOS apps on Android requires: a Mach-O loader on Linux, a BSD-to-Linux syscall translation layer, a reimplementation of the Darwin libc, a Mach port emulation layer, and so on. It also points out that a translation layer must either ignore code signing entirely or reimplement Apple's signature verification, and the latter cannot legally be distributed with a third-party product. (search snippet only, original could not be accessed) — [debtman.dev](https://debtman.dev/blog/why-ios-apps-cant-run-on-android)
- Historical precedent: Columbia University's Cider/Cycada (2014) ran iOS binaries on the Android kernel and was never publicly released. (search snippet only) — [Wikipedia: Cycada](https://en.wikipedia.org/wiki/Cycada_(compatibility_layer)); [Cider paper](https://www.cs.columbia.edu/~alduaij/pubs/cider-asplos2014.pdf)
- Circumstantial evidence on security: in order to boot, ios-sweet sets AMFI and the sandbox to permissive, implements AppleKeyStore as a stub, and has no data protection; its README warns against storing personal data. ioswine warns that it "runs a large amount of reverse-engineered system code as root" and recommends using a spare phone. — [ios-sweet](https://github.com/dipa-studio/ios-sweet); [ioswine](https://github.com/dipa-studio/ioswine)

### Inferences
- **The whole-machine route (running the real firmware) takes less effort on compatibility**: the kernel, launchd, all daemons, and the frameworks are Apple's originals, so there is no app-by-app adaptation. This agrees with the chat remark that "running the iOS firmware directly is theoretically simpler". Public evidence: vphone-linux and asoft-ios both reach the home screen and can install IPAs, while the user-space ioswine runs only one app. The cost is performance (TCG full-system emulation on x86 is slow) and size (tens of GB).
- **The user-space route is better on performance and integration** (native windows, near-native speed), but it must provide its own stand-ins for the kernel ABI and a set of system services, and needs app-by-app adaptation — consistent with lubai's own statement that "only a few apps have been adapted".
- The portability remark "only the instruction execution layer and some pass-through components depend on the platform" matches the layering of the public projects: ib-2-3-android executes natively on Android and uses a JIT on Windows; ios-android-runtime switches to qemu-user on x86 Linux; the graphics layer uniformly lands on Vulkan through metal2vulkan.
- On PUBG Mobile and similar: these environments generally have no enforced AMFI / sandbox / code signing, no Secure Enclave, and no Apple device attestation services such as DeviceCheck / App Attest, and Apple ID is unavailable. In theory they are very easy to identify through jailbreak / environment detection; a login page being displayed does not mean integrity checks can be passed. The risk of account bans is a reasonable concern, but **this is my inference; no source was found discussing actual ban cases**.

### Gaps
- No public comment on "which route is easier" was found from named people in the know (such as developers associated with Asahi, Darling, or Corellium).
- No discussion or case was found about anti-cheat detection, jailbreak detection, or account bans when running PUBG Mobile in these environments.
- No discussion was found about decrypting FairPlay in these environments; every project puts decryption out of scope.
- No coverage of this wave of projects was found in Chinese technical communities (V2EX, Kanxue, 52pojie, Zhihu, Bilibili) or Chinese media (ITHome, SSPAI, GCORES); ITHome only produced a hit for a report in the opposite direction, "Husk 2.0 lets iPhones run Android games". — [ifeng.com repost of ITHome](https://tech.ifeng.com/c/8xKQhVuFpya)

## Appendix: quick reference table of projects (all from README self-descriptions, not independently verified)

| Project | Route | Host | Uses Apple's real frameworks? | Metal handling | Open source | Key dates | Maturity |
|---|---|---|---|---|---|---|---|
| lubai "Running iPA on Windows" | User-space IPA + arm64 to x86-64 translation (self-described) | Windows x86-64 | Unknown | Unknown | Not released | Date unconfirmed | Screenshots and self-description only |
| [vphone-linux](https://github.com/YahiaAngelo/vphone-linux) | Whole machine (QEMU, real IPSW) | x86-64 Linux (TCG) / Apple Silicon Linux (KVM) / WSL2 | Yes (full iOS) | reims-vgpu + metal2vulkan | MIT glue code | iOS 27 support merged 2026-10-28 | iOS 27.0.1/27.1 reach the home screen |
| [x86Sim](https://github.com/x86sim/x86sim) | Simulator runtime + Darling + dynarmic | x86-64 Linux | Yes (Simulator runtime) | metal2vulkan | GPL-3.0+ | 2026, default iOS 27.2 | Pre-release, does not run App Store packages |
| [asoft-ios](https://github.com/alpersamur3/asoft-ios) | Whole machine (QEMU TCG + open-source XNU) | Windows 10/11 | Yes | iOS 26 via Vulkan | MIT | 2026-10 to 2026-11, v0.3.1 | Research preview, can install decrypted IPAs |
| [asoft-ios-android](https://github.com/alpersamur3/asoft-ios-android) | QEMU inside an APK + native EL0 engine | Android 10+, no root | Yes | reims-vgpu + metal2vulkan + Turnip | MIT | 2026 | iOS 16 fairly mature |
| [ioswine](https://github.com/dipa-studio/ioswine) | Wine-style user space, seccomp as fallback | Rooted Android, PAC required | Yes (shared cache from the IPSW) | CPU for now; Vulkan path not wired up | Source public (no license seen) | 2026 | Aidoku only |
| [ios-sweet](https://github.com/dipa-studio/ios-sweet) | XNU ported to bare-metal Android phone hardware | Redmi Note 10 Pro | Yes (iOS 16.7.16) | No GPU, CPU rendering | MIT | Status 2026-10-18 | Reaches the home screen, not usable day to day |
| [ib-2-3-android](https://github.com/jelqedagain/ib-2-3-android) | HLE with self-written frameworks | Android native / Windows JIT | No | OpenGL ES | MIT | 2026-09-29 to 2026-10-19 | IB2/IB3 only |
| [xnuroid](https://github.com/tanosshi/xnuroid) | HLE with self-written frameworks | Android arm64 | No | Metal to GLES 3.2 | MIT | 2026-10 | Single-game PoC |
