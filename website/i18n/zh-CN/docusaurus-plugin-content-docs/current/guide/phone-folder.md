---
title: 制作手机文件夹
---

手机文件夹在 WSL2 中用[本项目的 vphone-linux 分支](https://github.com/atomsprout/vphone-linux/tree/vphone-windows)制作。脚本将 Apple 固件恢复到磁盘镜像，并应用启动模拟器所需的修改。你不需要手动挑选固件文件。

## 使用按钮

打开应用，点击 **Choose phone folder...** 旁的 **Make a phone folder...**。先配置好 WSL2，并将 Ubuntu 25.04 或更新版本设为默认发行版，然后选择一个空的 Windows 目标文件夹，点击 **Start**。默认位置是 `%LOCALAPPDATA%\vphone-windows\phone`。

WSL 内至少需要 100 GiB 可用空间，Windows 目标位置至少需要 70 GiB。过程需数小时，下载约 13.5 GB 固件，此外还需下载工具和源码。窗口会显示实时日志；**Cancel** 停止构建。使用同一目标位置重新开始，可跳过已完成的步骤。

完成后应用会自动选择并记住文件夹，无需手动复制。运行期间，应用临时允许 Linux 用户免密码使用 sudo，结束后移除该权限。

**验证范围：**测试机器上只执行过按钮流程的第 1–4 步，没有通过按钮跑完整个数小时构建及复制过程。

## 手动制作

在管理员 PowerShell 中安装 Ubuntu 25.04 或更新版本（24.04 太旧），然后重启：

```powershell
wsl --install -d Ubuntu
```

在 Ubuntu 终端中执行：

```bash
git clone -b vphone-windows https://github.com/atomsprout/vphone-linux.git && cd vphone-linux
./setup/setup.sh
./setup/create-vm.sh --device iPhone17,3 --ios 27.0.1 --scale 2 --name ios27
```

`setup.sh` 安装软件包并构建工具，会要求输入 Linux 密码；不要用 `sudo` 启动这个脚本。`create-vm.sh` 下载固件、制作手机，并在 WSL2 中启动一次。iPhone17,3 配合 iOS 27.0.1 是本项目测试过的组合。脚本失败时，先查阅该分支的 [README](https://github.com/atomsprout/vphone-linux/tree/vphone-windows#readme)。

固件直接来自 Apple 服务器，脚本自动下载并缓存在 `~/.cache/vphone`：

- iPhone17,3 的 iOS 27.0.1（24A446），12.3 GB：[固件文件](https://updates.cdn-apple.com/2026FallFCS/38dca0ee-bb5d-4132-ad13-62d57bcd6d32/iPhone17,3_27.0.1_24A446_Restore.ipsw)。
- cloudOS 26.4，1.2 GB，提供图形驱动：[固件文件](https://updates.cdn-apple.com/private-cloud-compute/c0ecdb4b310cf5239ab2b248dd3098eec297dc5aa3bbe6ada27273262b0b8b64)。

本项目不能提供制作好的手机文件夹供下载，因为其中含有 Apple 的 iOS。

## 复制到 Windows

先停止 `create-vm.sh` 在 WSL2 中留下的手机进程，方法见 vphone-linux README。然后复制到 Windows 磁盘，例如：

```bash
mkdir -p /mnt/c/vphone
cp -r --sparse=always ~/vphone-setup-work/devices/ios27 /mnt/c/vphone/
```

文件夹内有 `Disk.img`（手机存储，最多 64 GB）、`nvram.bin`、`ecid`、`config.plist`、`SEPStorage` 和启动 ROM。请将它们保存在一起。

## 打开手机

打开 **vphone-windows**，选择直接包含 `Disk.img` 的 Windows 文件夹。使用按钮制作时，完成后会自动选中。接着阅读[安装](install.md)和[日常使用](daily-use.md)。
