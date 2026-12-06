---
title: 日常使用
---

从开始菜单打开 **vphone-windows**。鼠标点击、拖动和长按相当于手指操作，键盘用于输入文字。

![Windows 窗口中的设置](/img/window-settings.png)

## Phone 菜单和快捷键

| 操作 | 快捷键 |
|---|---|
| Home：返回主屏幕 | Ctrl+H |
| Lock / Wake：锁屏或唤醒 | Ctrl+L |
| Volume up：增大音量 | Ctrl+Up |
| Volume down：减小音量 | Ctrl+Down |
| Mute：静音 | Ctrl+M |
| Screenshot：截图 | Ctrl+S |

**Phone** 菜单还提供 **Open screenshot folder**（打开截图文件夹）、**Install app...**（安装应用）、**Apps...**（应用列表）和 **Shut down**（关机）。应用操作见[安装应用](install-apps.md)。

**Phone > Auto-lock** 可选 Never（永不）、2 分钟或 5 分钟，从手机下次启动起生效。

## View 菜单和状态栏

**View** 提供 Actual size（实际大小）、75%、50% 和 Fit to screen（适合屏幕）。也可以拖动窗口边缘调整大小，画面随之缩放。初始窗口会留出一部分桌面空间。

状态栏显示 iOS 启动状态、操作结果、截图保存位置、安装进度、具体失败原因及当前缩放比例。

## Help 菜单和更新

**Help** 提供网站、Discord、Telegram、报告问题、检查更新和关于。每次启动时，应用向 GitHub 的公开发布列表请求一次，检查是否有新版本；有则在状态栏显示“Version X is available”链接。**Help > Check for updates** 可手动检查。除了该请求，不发送其他信息。

## 关机与更换文件夹

关闭窗口时会先确认，再正常关闭 iOS，约需 20 秒。**Phone > Shut down** 或安装目录中的 `vphone.cmd -Stop` 也可关机。如果强制结束窗口辅助进程，iOS 仍在运行；此时使用 `vphone.cmd -Stop`。

从开始菜单打开 **Choose VM folder** 可更换手机文件夹。也可以在安装目录运行 `vphone.cmd -VM <folder>`。更多脚本操作见[命令行参考](/docs/command-line)（英文）。
