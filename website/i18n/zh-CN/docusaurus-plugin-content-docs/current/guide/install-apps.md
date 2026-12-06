---
title: 安装应用
---

选择 **Phone > Install app...**，或将 `.ipa` 拖到窗口上。在安装目录的终端中，也可运行：

```powershell
python vphoned.py install APP.ipa
```

**只有未加密的应用文件可用。** 安装进度和具体失败原因会显示在状态栏。

**Phone > Apps...** 列出已安装应用，可打开应用，删除前会要求确认。向手机画面拖放文件和 Apps 对话框仍未经过手动测试。

## 哪些应用能运行

App Store 文件使用 Apple FairPlay 加密，并绑定账户，不能在这里运行。项目不提供移除该保护的工具。

十个测试过的未加密应用都安装成功，但安装成功不代表能够显示画面或游玩。测试过的 Metal 应用能显示画面，OpenGL ES 应用不能正常工作；没有完整试玩任何游戏。具体版本和结果见[兼容性](/docs/compatibility)（英文）。

从 0.3.0 起，窗口会自动将 SpringBoard 的 `FBLaunchWatchdogScale` 设为 10，从手机下次启动起生效。这会给启动较慢的应用更多时间；调整后 osu! 和 RetroArch 能够启动。

脚本安装和文件传输见[命令行参考](/docs/command-line)。
