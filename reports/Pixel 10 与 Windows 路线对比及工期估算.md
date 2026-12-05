# Pixel 10 与 Windows 路线对比及工期估算

本文是《Windows 运行整机 iOS 的起步方案》之后的讨论整理,回答两个问题:

1. 在 Pixel 10 上运行 iOS 和在 Windows 上运行,哪个更可行。
2. Windows 路线做到可用要多长时间。

项目状态来自各项目自述,没有复现。Scion 的信息来自 2026-12-05 读取的 [Scion-Project/scion](https://github.com/Scion-Project/scion) README(状态写于 2026-10-22,另有 2026-11-17 的补充);调研笔记里引用的是它的分叉 deLiseLINO/scion,两者内容基本一致。标"推断"的是我们的判断。

## 结论

- **前提是"iOS 作为一个应用来跑,不刷机"。** 在这个前提下,Windows 仍是主线,Pixel 10 作为低成本实验。
- 如果不限形态、只求 CPU 速度,Pixel 10 的硬件虚拟化更有潜力。但它只能用开源 XNU 内核,iOS 版本停在 16.5,没有显卡加速。
- Windows 路线做到"原生 Windows、显卡渲染、不开终端也能用",一人全职约 4–7 个月,两人分工约 2.5–4 个月。"app 冷启动 5 秒"给不出时间。

## Pixel 10 上的几种做法

| 做法 | 形态 | 现状(自述) | 是否符合"不刷机" |
|---|---|---|---|
| QEMU 翻译执行(Scion 的 Pyre 后端,基于 Inferno) | Android app | 模拟 iPhone 11,iOS 14 到主屏;13、15–18、26 实验性,27 不支持;需要该版本安全芯片固件的解密密钥 | 符合 |
| 硬件虚拟化(Scion 的 AVF 后端) | Android app | 开源 XNU(来自 HackiOS)作为 pKVM 虚拟机跑在 Pixel 的 CPU 上,iOS 16.5 用户态约 80 秒到主屏,触摸还在修 | 符合:侧载的 app 经一次 adb 授权即可使用 AVF,不需要 root |
| 裸机移植(scion-frankel、HackiOS) | 手机直接启动 XNU | scion-frankel 的 iOS 27 内核目前只在 QEMU 里跑过;Galaxy S9 上自称 iOS 16.5 和 27 能跑 | 不符合,属于刷机 |
| 兼容层(ioswine 的做法) | 原生执行 app 进程 | 只跑通一个开源漫画 app,无显卡渲染;需要 root | 不符合:Pixel 上 root 通常要解锁并刷入修改过的启动镜像 |

Tensor G5 硬件(Scion README,取自 Pixel 10 内核源码):CPU 为 2 个 Cortex-A520、5 个 Cortex-A725、1 个 Cortex-X4;GPU 为 Imagination(Rogue 系列驱动)。

## app 形态下的对比

| | Pixel 10 QEMU 翻译 | Pixel 10 AVF | Windows QEMU 翻译(vphone-linux 移植) |
|---|---|---|---|
| CPU 速度 | 慢:全部翻译,手机核心弱于桌面 | 接近原生 | 慢:全部翻译 |
| 内核 | Apple 原版 | 只能用开源 XNU(Tensor 核心没有 Apple 专有指令) | Apple 原版 |
| iOS 版本 | 14 | 16.5 | 27(Linux 上有记录) |
| 虚拟设备由谁实现 | 自己 | 系统自带的 crosvm | 自己 |
| 显卡 | 无 | 受限于 crosvm 提供的设备 | 有现成链路(`apple-gfx` + metal2vulkan) |
| 和真机的一致程度 | 高 | 低:替代驱动,安全芯片等 Apple 专有部分是假的 | 高 |

Pixel 10 的 QEMU 翻译做法在每一项上都不如 Windows,不考虑。

### Pixel AVF 在 app 形态下的限制

Scion README 写明 AVF 的虚拟机跑在系统自带的 crosvm 里,不能直接替代 QEMU。推断:

- 普通 app 只能使用 crosvm 已提供的虚拟设备,不能自己添加。Windows 方案的显卡做法(在 QEMU 里实现 `apple-gfx`,让 iOS 自带驱动直接工作)在 AVF 上走不通。
- 触摸、音频、网络受同样限制。"触摸还在修"可能与此有关。
- AVF 对第三方 app 的开放程度由 Google 决定,有政策风险。
- 开源 XNU 加替代驱动,钥匙串、数据保护等依赖安全芯片的功能可能不完整。

### 性能问题在 app 形态下的出路

1. 短期:在 Windows 上按原计划做性能摸底,用快照恢复、关闭后台服务、指针认证快速算法压启动时间。
2. 长期:如果 x86 压不下来,PC 上"app 形态 + 不翻译"只剩骁龙 Windows 笔记本加 Windows 硬件虚拟化(起步方案里的 ARM 支线)。它比 Pixel AVF 好的地方是 QEMU 进程归自己,设备可以自己加。
3. Pixel 10 的作用:验证"开源 XNU + 硬件虚拟化"跑 iOS 用户态的速度和兼容性。Scion 能在 pKVM 上把 iOS 16.5 用户态跑到主屏,推断在 Pixel 上虚拟机可以使用指针认证和 16K 内存页;这对骁龙 Windows 上的同样问题是乐观的依据,但不能直接等同。

### 建议

| 结果 | 决定 |
|---|---|
| Pixel AVF 上 app 1–2 秒能打开,而 Windows 压不到 5 秒 | 主线转向"开源 XNU + 硬件虚拟化",落地到骁龙 Windows 笔记本 |
| Pixel AVF 上新版 iOS 起不来,或 app 兼容性差 | 维持 Windows 主线,Pixel 只作参考 |

## Windows 路线工期估算

前提:一名熟悉 QEMU 和 Vulkan 的工程师全职。vphone-linux 及其分叉的代码尚未读过,以下是粗估。

| 阶段 | 内容 | 估计 | 主要不确定性 |
|---|---|---|---|
| 0–2 | 准备环境,WSL2 复现 iOS 26.6.2,再换 27 | 1–2 周 | 首次启动 20 分钟以上的数据迁移,可能触发看门狗崩溃 |
| 3 | 性能摸底 | 1–2 周 | 快照恢复能否用 |
| 4 | 关卡 | 按数据决定 | |
| 5 | 原生构建,只看串口输出 | 2–4 周 | 分叉里 Linux 专用代码的多少 |
| 6 | 显卡渲染 | 1–3 个月 | 最大变数:分叉和上游的距离;`apple-gfx` 改用 Windows 的内存共享方式 |
| 7 | 窗口、触摸、键盘、一键启动、拖入 IPA 安装 | 3–6 周 | |
| 7 补充 | 把虚拟机的制作也搬到 Windows | 2–4 周 | 原计划留在 WSL2,完全"不开终端"需要原生化 |
| 合计 | | 约 4–7 个月 | 两人并行(阶段 3 与阶段 5 同时做)约 2.5–4 个月 |

性能目标:

| 目标 | 估计 |
|---|---|
| 启动到可用 30 秒 | 快照恢复可用时,阶段 3 之后再加 2–4 周;分叉新增设备不支持状态保存则需自己补,再加 1–2 个月 |
| app 热启动 5 秒 | 现状已在附近 |
| app 冷启动 5 秒 | 给不出时间:要快 1.5 到 4 倍,各手段收益要等阶段 3 数据 |

## 下一步

1. 比较 vphone-linux 的三个分叉分支与上游当前版本的差距,确认上游的 Windows 提交是否已在分叉里。不需要 Windows 机器,约 1–2 天,能把阶段 5、6 的估计收窄。
2. 按阶段 1–3 在 Linux 或 WSL2 上复现和性能摸底。
3. 有 Pixel 10 的话,复现 Scion 的 AVF 后端,测启动时间和 app 启动时间,与 Windows 数据对比。
