---
title: 安装
---

需要准备两部分：Windows 应用，以及包含 iOS 的**手机文件夹**。安装应用不会自动得到手机文件夹。

## 安装 Windows 应用

从[最新发布页](https://github.com/atomsprout/vphone-windows/releases/latest)下载 `vphone-windows-<version>-setup.exe` 并运行。尚未做代码签名，SmartScreen 会警告；选择“更多信息”，再选“仍要运行”。

应用安装在当前用户的 `%LOCALAPPDATA%\Programs\vphone-windows`，不需要管理员权限。开始菜单会增加 vphone-windows、Choose VM folder、README 和 Uninstall 快捷方式。

## 第一次启动

从开始菜单打开 **vphone-windows**。如果还没有手机文件夹，请按[制作手机文件夹](phone-folder.md)操作：可以用首次启动页面的按钮，也可以在 WSL2 中手动制作。

如果已有文件夹，选择直接包含 `Disk.img` 的那一层，例如 `C:\vphone\ios27`。其中还应有 `nvram.bin`、`ecid` 和 `config.plist`。应用会记住选择。约一分钟后出现主屏幕；刚启动的几分钟会更慢。

以后可从开始菜单打开 **Choose VM folder** 更换文件夹。接着阅读[日常使用](daily-use.md)；遇到问题见[故障排查](troubleshooting.md)。
