# vphone-windows

[English](README.md) | **简体中文**

**[网站](https://atomsprout.com/vphone-windows/)** · **[文档](https://atomsprout.com/vphone-windows/docs/guide/overview)** · **[工作原理](https://atomsprout.com/vphone-windows/blog/2026/12/06/how-it-works)** · **[常见问题](https://atomsprout.com/vphone-windows/docs/guide/faq)** · **[演示视频](https://www.youtube.com/shorts/Ipp85Rp3m1o)**（网站和文档为英文）

在 x86-64 的 Windows 上,以一个普通窗口应用的形式运行完整的 iOS 27 虚拟 iPhone,画面由本机显卡渲染。

<p>
  <img src="docs/images/window-home.png" width="260" alt="vphone-windows 窗口里的 iOS 27 主屏幕">
  <img src="docs/images/window-settings.png" width="260" alt="vphone-windows 窗口里的设置">
  <img src="docs/images/window-safari.png" width="260" alt="vphone-windows 窗口里的 Safari 打开维基百科">
</p>

> **状态:0.3.3,早期可行性验证。** 目前只在一台机器上能启动、能用。模拟器有安装包,但手机镜像仍要自己做。速度不快,只测了几个小时。使用前请先看[能做什么](#能做什么)和[已知限制](#已知限制)。

## 这是什么

vphone-windows 是 [vphone-linux](https://github.com/YahiaAngelo/vphone-linux) 这套方案的原生 Windows 移植。运行时不经过 WSL,也不经过 Linux 虚拟机。

| 层 | 谁来做 | 本仓库做的 Windows 工作 |
|---|---|---|
| CPU | QEMU 的 TCG 把 arm64 指令翻译成 x86-64 执行(`qemu-vphone` 分叉) | 用 MSYS2/Clang 原生构建;客户机内存改成可共享的内存段;在大小核 CPU 上自动选性能核 |
| 显卡 | `apple-gfx` 设备 → reims-vgpu → metal2vulkan → Windows 的 Vulkan 驱动 | 给两个库加 Windows 支持(内存视图、Win32 窗口表面、线程、时钟) |
| 窗口和输入 | 图形库打开的 SDL3 窗口;USB 触摸和键盘 | 启动器、QMP 辅助脚本 |
| 虚拟机镜像 | vphone-linux 的 `create-vm.sh`(固件恢复和修补) | 仍在 WSL2 里制作,做好后拷到 Windows |

本项目与 vphone-cli、vphone-linux 没有隶属关系,名字相近是因为目标相同。

## 能做什么

只在一台机器上测过:Windows 11,Intel 大小核 CPU(用 16 个性能核线程),32 GB 内存,RTX 4080 SUPER,iOS 27.0.1(iPhone17,3 镜像,2 倍缩放)。

- 约 1 分钟到锁屏;启动器随后自动对时并解锁。
- 主屏幕、设置、Safari(真实网页)、天气(真实数据)、主屏幕小组件、Safari 里播放视频。
- 声音:iOS 通过 virtio 声卡出声。音量偏小,还没调。
- 用鼠标在窗口上触摸(点按、滑动、长按),以及键盘输入。
- 状态栏电池电量:来自模拟的电池,运行中可以改电量和是否接电。
- 一个带图标的窗口:上面是菜单栏,中间是 iPhone 画面,下面是状态栏。
  - **Phone** 菜单:Home(Ctrl+H)、Lock / Wake(锁屏/唤醒,Ctrl+L)、Volume up(音量加,Ctrl+Up)、Volume down(音量减,Ctrl+Down)、Mute(静音,Ctrl+M)、Screenshot(截图,Ctrl+S)、Open screenshot folder(打开截图目录)、Shut down(关机)。
    **Phone > Auto-lock** 可选 Never(从不)、2 分钟、5 分钟,从手机下次启动起生效。
  - **View** 菜单:Actual size(原始大小)、75%、50%、Fit to screen(适应屏幕)。窗口也可以拖动边框调整大小,画面跟着缩放。窗口打开时的大小会给屏幕留出一部分空间。
  - **Help** 菜单:Website、Discord、Telegram、Report a problem(报告问题)、Check for updates(检查更新)、About。
  - 状态栏显示 iOS 当前的状态("iOS is starting"、"Ready")、操作的结果(音量大小、截图保存到哪里)、安装进度、直白的失败原因和当前缩放比例。
- 新版本检查:窗口打开时会向 GitHub 的公开发布列表查询一次有没有新版本,有的话在状态栏里显示一个 "Version X is available" 链接。Help > Check for updates 可以随时再查一次。除了这一次请求,不发送任何别的东西。
- 正常关机:关窗口时会先询问,然后正常关闭 iOS;Phone > Shut down 和 `app\vphone.cmd -Stop` 也一样(约 20 秒)。
- **速度:比真手机慢。** 用 `tools/bench.py` 在开机 6 分钟后、精简后台服务、QEMU 绑定性能核的条件下,从启动调用开始计时,应用约 3.5–5 秒出现,已打开的应用滚动约 70 帧/秒。早期数字的测法不同:从点击开始计时,开机不久、默认服务、未绑定性能核。精简服务后主屏幕空闲占用 0.4–0.6 个主机核(此前 0.58–0.69 个)。启动时间是近似范围：设置应用曾达到 5.53 秒。开机后的前几分钟更慢。

<p>
  <img src="docs/images/home-weather.jpg" width="200" alt="主屏幕:电池和天气小组件">
  <img src="docs/images/weather.jpg" width="200" alt="天气">
  <img src="docs/images/video.jpg" width="200" alt="Safari 里的视频">
</p>

当前测量见 [docs/benchmarks.md](docs/benchmarks.md),早期记录见 [docs/experiment-log.md](docs/experiment-log.md)(英文)。

## 游戏和应用

十个应用在测试机上的结果见[应用和游戏兼容性](docs/compatibility.md)(英文)。它们都安装成功。
Metal 应用在已测试的范围内可以工作,包括通过 MoltenVK 使用 Metal 的 RetroArch;OpenGL ES 应用不能工作。
两个 SDL2 应用黑屏很可能也是这个原因,但尚未确认。从 0.3.0 起,窗口自动将启动看门狗的倍率设为 10,
从手机下次启动起生效;调整后 osu! 和 RetroArch 都能启动。没有完整玩过任何游戏:
RetroArch 菜单点按没有反应,实际游玩时的速度仍然未知。

## 已知限制

- **声音偏小。** 音量还没调。机器选项 `sound=off` 可以关掉声卡,`audiodev=<id>` 指定 QEMU 的音频后端。
- **相机能打开,但没有画面。** 还没有给它送图像。
- **开机后头几分钟偏慢。** iOS 的后台服务会占用好几个核,这段时间帧率大约低三分之一。
- **新镜像里定位服务是关的。** 天气需要打开定位并设置一个位置(见 `app/vphoned.py location`),再点一次它弹出的授权。
- **安装包里没有手机镜像。** 里面是模拟器,不含 iOS。做镜像仍然需要 WSL2 和几个小时。
- **安装包只在一台机器上测过。**
- **窗口由一个辅助进程绘制。** 如果这个辅助进程被强行关掉,画面会消失,但 iOS 还在运行。这时 `vphone.cmd -Stop` 仍然可以正常关机。
- **没测长时间稳定性。**
- 图形库里的 Windows 代码是新写的,只审过一部分。

## 用脚本控制手机

镜像里的 iOS 运行着一个控制守护进程(vphoned,来自 vphone-cli)。QEMU 把它暴露在本机的一个 TCP 端口上,有两个小客户端:

- `app\vphone-ctl.ps1`(无依赖):`-Button home`、`-Unlock`、`-Clock`、`-Screenshot f.jpg`、`-Stop`、`-Rpc <方法> -Params '<json>'`。`-Attend` 和 `-Bar` 打开手机的窗口(菜单栏、画面、状态栏),启动器用的就是它们。
- `app/vphoned.py`(Python):以上功能,另有 `location <纬度> <经度>`、`top`(iOS 里最忙的进程)、`methods`(守护进程支持的全部方法)。

电池通过 QEMU 的控制接口设置,例如 `qom-set /machine/battery charge 80`、`qom-set /machine/battery connected false`。

## 怎么跑起来

### 安装和第一次启动

分两部分:程序本身,是一个普通安装包;还有一个装着 iOS 的**手机目录**,需要你自己做一次。程序不会让你选固件文件,你也不用手动挑固件:制作手机目录的脚本会自己从 Apple 下载对应的固件。

**需要:** Windows 10/11 x64;支持 Vulkan 和 `VK_EXT_external_memory_host` 的显卡(只在 NVIDIA 上测过);内存至少 16 GB;WSL2。使用制作手机目录按钮时，WSL 中至少需要 100 GiB 空闲空间，Windows 目标盘至少需要 70 GiB。Windows 10 尚未验证。

**1. 安装程序。** 从[发布页](https://github.com/atomsprout/vphone-windows/releases/latest)下载 `vphone-windows-<版本>-setup.exe` 并运行。安装包没有代码签名,SmartScreen 会警告:点"更多信息",再点"仍要运行"。它只为当前用户安装,不需要管理员权限,装到 `%LOCALAPPDATA%\Programs\vphone-windows`,并在开始菜单里加快捷方式("vphone-windows"、"Choose VM folder"、README、Uninstall)。

没有现成的手机目录可下载：里面会包含苹果的 iOS，本项目无权分发，原因见[为什么没有现成的手机](https://atomsprout.com/vphone-windows/docs/guide/why-no-phone-image)（英文）。

**2. 制作手机目录(只做一次,几个小时,大部分时间在等)。** 这一步在 WSL2 里用[本项目的 vphone-linux 分叉](https://github.com/atomsprout/vphone-linux/tree/vphone-windows) 完成,它把 Apple 的固件恢复到一个磁盘镜像上,并打补丁让它能在模拟器里启动。

打开程序，点击 **Choose phone folder...** 旁的 **Make a phone folder...**。
先安装 WSL2，并将 Ubuntu 25.04 或更新版本设为默认发行版，再选择一个空的 Windows
目录并点击 **Start**。默认目录是 `%LOCALAPPDATA%\vphone-windows\phone`。
WSL 中至少需要 100 GiB 空闲空间，Windows 目标盘至少需要 70 GiB；耗时几个小时，
固件下载约 13.5 GB，另外还要下载工具和源码。窗口会显示实时日志，**Cancel** 可以停止制作；
再次选择相同目录并开始，会接着已完成的步骤继续。成功后程序自动选择并记住手机目录，
无需再手动复制。程序在本次运行期间临时授予 Linux 用户免密码 sudo 权限,结束后移除。
日志会显示每个步骤的耗时。在源码仓库中可用 `app\vphone-make.ps1 -Distro NAME` 选择 WSL 发行版；否则使用默认发行版。

也可以使用以下手动步骤：

在管理员 PowerShell 里安装 Ubuntu 25.04 或更新版本(24.04 太旧),然后重启:

```powershell
wsl --install -d Ubuntu
```

在 Ubuntu 终端里:

```bash
git clone -b vphone-windows https://github.com/atomsprout/vphone-linux.git
```

```bash
cd vphone-linux
```

```bash
./setup/setup.sh
```

```bash
./setup/create-vm.sh --device iPhone17,3 --ios 27.0.1 --scale 2 --name ios27 --no-first-boot
```

`setup.sh` 安装依赖并编译工具(会问你的 Linux 密码;不要用 `sudo` 运行它)。`create-vm.sh` 下载固件、做出手机,通过 `--no-first-boot` 将首次启动留给 Windows。iPhone17,3 配 iOS 27.0.1 是本项目测试用的组合,没有特别理由就用它。脚本出错的话,先看它自己的 [README](https://github.com/atomsprout/vphone-linux/tree/vphone-windows#readme)。

2026-12-07，制作工具在一台机器（i9-14900F、NVIDIA、WSL2 内核 6.18.58.1）上，
使用从未使用过的全新 Ubuntu 26.04，从零制作了手机。排查和修复问题期间曾多次停止并恢复，
并非一次不间断运行。安装软件包和构建工具约用 20 分钟。最后一次恢复运行：设置检查
2 分 24 秒，恢复及固件安装 1 小时 43 分 52 秒，复制及检查 4 分 21 秒。
从头到尾不间断运行、在第二台电脑打开复制的目录、AMD/Intel 显卡及其他 CPU 仍未验证。
详见[手机目录指南](docs/guide/phone-folder.md)（英文）。

固件直接来自 Apple 的服务器。`create-vm.sh` 会自己下载下面两个文件(合计约 13.5 GB),放在 `~/.cache/vphone` 里;把地址列在这里,是为了让你清楚下载的到底是什么:

- iPhone 固件,iPhone17,3,iOS 27.0.1 (24A446),12.3 GB:
  <https://updates.cdn-apple.com/2026FallFCS/38dca0ee-bb5d-4132-ad13-62d57bcd6d32/iPhone17,3_27.0.1_24A446_Restore.ipsw>
- cloudOS 26.4,1.2 GB(图形驱动取自它):
  <https://updates.cdn-apple.com/private-cloud-compute/c0ecdb4b310cf5239ab2b248dd3098eec297dc5aa3bbe6ada27273262b0b8b64>

没有现成的手机目录可以下载:里面是 Apple 的 iOS,本项目无权再分发。

**3. 把手机目录拷到 Windows。** 使用 `--no-first-boot` 时，制作结束后手机处于停止状态。如果手动在 WSL2 中启动过，请先停止，再把目录拷到 Windows 盘上，例如:

```bash
mkdir -p /mnt/c/vphone
```

```bash
cp -r --sparse=always ~/vphone-setup-work/devices/ios27 /mnt/c/vphone/
```

目录里有 `Disk.img`（逻辑大小为 64 GB）、`nvram.bin`、`ecid`、`config.plist`、`SEPStorage` 和启动 ROM。这些文件要放在一起。

制作工具将 Disk.img 复制为稀疏文件：逻辑大小为 64 GB，只有已使用的部分占空间。小文件完整比较，磁盘检查大小并抽样比较 256 处、每处 1 MB，不比较整个磁盘。

**4. 启动。** 从开始菜单打开 "vphone-windows"。第一次会弹出对话框让你选手机目录:选刚拷过来的那个(例子里是 `C:\vphone\ios27`),也就是直接包含 `Disk.img` 的那一层目录。选过之后会记住。首次在 Windows 启动时，窗口等待 iOS 准备数据，然后跳过设置助理，将 Auto-lock 设为 Never 并解锁。2026-12-07 在测试机上约用 13 分钟。已测试手机的后续启动约需一分钟。

**日常使用。** 从开始菜单启动。鼠标点击和拖动相当于手指,键盘可以直接打字。**Phone** 菜单里有 Home、Lock / Wake、音量、Screenshot 和 Shut down;**Phone > Auto-lock** 可选 Never(从不)、2 分钟、5 分钟,从手机下次启动起生效；Auto-lock 菜单尚未手动点击验证。**Phone > Background services > Fewer (no Siri, Wallet, Find My, App Store...)** 应用精简服务配置，保留 Weather 和 `com.apple.generativeexperiencesd`；**All** 恢复已禁用的服务。两者从下次启动起生效。**View** 菜单调窗口大小。关窗口时会先询问,然后让 iOS 正常关机。要换手机目录,运行开始菜单里的 "Choose VM folder"。命令行用法:在安装目录里运行 `vphone.cmd -VM <目录>` 和 `vphone.cmd -Stop`。

**安装应用。** 选 **Phone > Install app...**,或把 `.ipa` 拖到窗口上。也可以在安装目录里运行 `python vphoned.py install APP.ipa`。只有未加密的应用文件能用。**Phone > Apps...** 可以查看已安装的应用并移除它们。
状态栏会显示安装进度和直白的失败原因。把文件拖到手机画面上和 Apps 对话框仍未手动测试。

**启动不了时**

| 现象 | 处理 |
|---|---|
| 提示 "VM folder ... has no Disk.img"(或 `nvram.bin`、`ecid`、`config.plist`) | 选错了目录,或者拷贝不完整。运行 "Choose VM folder",选包含这些文件的那一层目录。 |
| 提示 "already running" | 上一台手机还在运行。用 Phone > Shut down,或 `vphone.cmd -Stop`。 |
| 窗口黑屏超过几分钟 | 看手机目录里的 `qemu.err.log` 和 `serial.log`。最常见的原因是显卡或驱动不支持 `VK_EXT_external_memory_host`。 |
| `setup.sh` 构建 `linux-apfs-rw` 失败，提示 "No targets specified and no makefile found" | 新版 WSL 可能把 `/lib/modules/<release>/build` 挂载为只有 `include/`、没有 Makefile 的目录。上游只检查目录是否存在；机器上没有丢失或删除文件。用[本项目的分叉](https://github.com/atomsprout/vphone-linux/tree/vphone-windows)制作手机目录可避免此问题：没有该 Makefile 时，它会改用 Microsoft 的内核源码构建。制作工具会更新本项目的分叉，并保留原版检出不动。 |
| `create-vm.sh` 在 `prepare` 步骤因 GPU 驱动报错（"cannot be extracted with a temporary VM yet" 或 "is incomplete or invalid"） | vphone-linux 的检出太旧，或提取出的驱动文件夹缺文件。改用本项目的分叉并更新到最新，见[排错页](https://atomsprout.com/vphone-windows/docs/guide/troubleshooting)（英文）。 |
| 找不到 usbip，或恢复卡住并提示 "Unable to send data to ASR" | 更新分叉和程序。设置脚本现在会沿 linux-tools 符号链接找到 Ubuntu 的 usbip。制作工具会停止所有运行中的 WSL 发行版内残留的 USB 辅助进程；它们共享网络和内核。见[排错页](docs/guide/troubleshooting.md)（英文）。 |
| 其他情况 | 带上这两个日志,到 [Discord](https://discord.gg/eGzEaP6TzR) 问,或者开一个 [issue](https://github.com/atomsprout/vphone-windows/issues)。 |

运行后,程序每次启动会联系 GitHub 一次,检查有没有新版本(见[能做什么](#能做什么))。模拟器和两个图形库的源码以 `<组件>-<版本>-source.tar.gz` 的形式附在每个发布里。

### 从源码构建

Windows 源码由 `external/` 下的子模块固定版本，无需应用补丁。
源码和构建产物合计预留约 **7 GB**（不含工具、打包输出和手机镜像）。
**首次构建需要几十分钟；以后只重新构建有变化的部分**。
2026-12-06 已在 Windows 11 上验证 release 构建和安装包。
完整步骤、选项和故障排查见 [docs/build.md](docs/build.md)（英文）。

**1. 安装工具。** 安装 MSYS2，通过 Windows rustup 安装 Rust；需要制作安装包时，
还要安装 NSIS。从开始菜单打开 **MSYS2 CLANG64**，不要用 Git Bash 或 PowerShell。
运行 `pacman -Syu`，按提示重新打开 CLANG64 并再次运行，然后安装
[第 1 步中的软件包](docs/build.md#step-1-install-tools)。在 CLANG64 中运行：

```bash
export PATH="$(cygpath -u "$USERPROFILE")/.cargo/bin:$PATH"
```

```bash
rustup toolchain install nightly-2026-11-03 --profile minimal
```

```bash
rustup target add --toolchain nightly-2026-11-03 x86_64-pc-windows-gnullvm
```

依赖清单只在已经装齐工具的机器上使用过，尚未验证全新机器的安装流程。
如果某一步因缺少软件包而失败，请开一个
[issue](https://github.com/atomsprout/vphone-windows/issues)，注明缺少的软件包名称。

**2. 获取源码。** 在 CLANG64 中，先进入打算存放仓库的目录，再运行：

```bash
git clone https://github.com/atomsprout/vphone-windows.git
```

```bash
cd vphone-windows
```

```bash
git submodule update --init --depth 1
```

**3. 构建。** 在 CLANG64 中的仓库根目录运行：

```bash
bash build/build.sh
```

产物是 `_work\out\qemu-release\qemu-system-aarch64.exe`。
用 `--debug` 保留断言，用 `--out /d/builds/vphone` 指定其他输出目录。
输出路径不能有空格，也不能位于 `external/` 中。

**4. 不安装直接运行。** 打开 **Windows PowerShell**，进入同一个仓库根目录，
把示例手机目录替换成你自己的：

```powershell
.\app\vphone.cmd -VM "C:\vphone\ios27"
```

这会使用刚构建的 release 可执行文件。构建不会生成手机镜像；
仍需按[手机目录指南](#安装和第一次启动)，在 WSL2 中制作一次。

**5. 制作安装包。** 安装 NSIS 后，在 **Windows PowerShell** 中的仓库根目录运行
（如果 MSYS2 不在 `D:\msys64`，先将 `MSYS2_ROOT` 设为实际安装目录）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File installer\build.ps1
```

便携目录、安装包和三个源码归档生成在 `dist/` 下，版本号取自 `app/VERSION`。
使用自定义输出或 debug 可执行文件时，要向启动器和安装包脚本传入 `-Qemu`，
用法见[完整指南](docs/build.md)。

## 目录结构

| 路径 | 内容 |
|---|---|
| `app/` | Windows 启动器(`vphone.cmd`、`vphone.ps1`)、控制工具(`vphone-ctl.ps1`、`vphoned.py`)、打包脚本(`package.ps1`) |
| `installer/` | NSIS 安装包脚本和构建脚本 |
| `build/` | 统一构建脚本和构建说明 |
| `external/` | 固定版本的 atomsprout 分叉：vphone-linux、QEMU、reims-vgpu、metal2vulkan |
| `experiments/E-graphics-port` | 图形移植笔记 |
| `experiments/F-native-build` | QEMU 原生构建和音频笔记 |
| `experiments/G-vk-hostptr-probe` | 探针:把共享内存段导入 Vulkan |
| `tools/` | 基准测试(`bench.py`)和按线程统计 CPU(`thread-cpu.ps1`) |
| `docs/experiment-log.md` | 实验记录:做法、数据和结论(英文) |
| `docs/research-*.md` | 调研笔记和早期方案(英文) |
| `docs/` | 指南、参考文档、路线图、许可证说明和图片；索引见 [docs/README.md](docs/README.md) |
| `AGENTS.md` | 给编码代理和贡献者的工作规则 |
| `website/` | Docusaurus 英文站点、首页视频、博客和网站图片；构建方法见 [docs/site.md](docs/site.md) |

## 路线图

各版本的规划、现实预期和待办事项见 [docs/ROADMAP.md](docs/ROADMAP.md)(英文)。目标是:性能、安装应用(0.2 已完成)、游戏。

- **0.3.3,已完成:** 修复全新 Ubuntu 的 usbip 和跨发行版 USB 冲突，重试下载和恢复，首次启动留给 Windows，稀疏复制检查及后台服务菜单。在一台机器上通过多次停止和恢复，从零制作了手机。
- **0.3.2,已完成:** 修复在新版 WSL 上制作手机时的几处失败;在 WSL 里没完成的首次启动改由 Windows 完成;文档网站。
- **0.3.1,已完成:** 固定版本分叉、统一 Windows 构建，以及相应的打包和启动器路径更新。
- **0.3.0,已完成:** 兼容性结果、制作手机目录按钮、安装状态、Auto-lock 和自动设置启动看门狗倍率。该版本发布时，按钮只实际走过第 1–4 步。
- **0.4,把设置流程变短。** 提供预编译的 WSL 工具,用户不再需要编译;提供现成的 WSL 环境;验证不间断制作;测试把手机目录搬到另一台电脑和其他硬件;向上游提交修复;安装包签名;调研不依赖 WSL 的制作方式。苹果固件仍然在你自己的机器上下载和恢复。
- **0.5,性能:单线程。** 剖析并优化应用启动路径,让虚拟机常驻,把编译过的着色器留到下次。目标是重复启动 2.5 秒(现在 3.3 秒),不保证做到。测量 osu! 一首歌和 RetroArch 一个核心在实际游玩时的帧率;菜单不是瓶颈。
- **0.6,游戏:把够得着的做到能玩。** Metal 游戏有实现可玩性的可能;OpenGL ES 游戏要等 OpenGL ES 问题解决。先调查系统 OpenGL ES 能否在半虚拟化 GPU 上工作,或将其记录为无法跨越的限制:对第三方二进制应用,无法注入 ANGLE 的 Metal 后端或把它编进应用。然后修复 RetroArch 触摸,再做多点触控、按键映射、手柄、横屏、动作输入和声音。

不在计划内:登录 Apple ID、App Store、iMessage。虚拟手机过不了苹果的设备验证,目前没有可行的办法。

安装指的是未加密的应用文件。App Store 下载的应用受 FairPlay 保护,本项目不做解除。

## 法律

- 不分发任何 Apple 的文件。固件由使用者自己从 Apple 下载。
- 没有 App Store,也没有 Apple ID 登录。
- 本仓库自己写的代码用 MIT 许可证([LICENSE](LICENSE))。`external/` 下各分叉的改动沿用各自项目的许可证,见 [docs/LICENSING.md](docs/LICENSING.md)。

## 致谢

本项目直接建立在 [vphone-linux](https://github.com/YahiaAngelo/vphone-linux) 及其 QEMU 分叉、[vphone-cli](https://github.com/Lakr233/vphone-cli)、[reims-vgpu](https://github.com/steelbrain/reims-vgpu)、[metal2vulkan](https://github.com/steelbrain/metal2vulkan) 和 QEMU 之上。

感谢 weishu（[@weishu1024](https://x.com/weishu1024)）在项目前期与我们的大量讨论，以及我们的讨论带来的见解和想法。
