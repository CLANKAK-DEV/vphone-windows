---
title: 故障排查
---

## 手机无法启动

| 现象 | 处理方法 |
|---|---|
| 提示手机文件夹缺少 `Disk.img`、`nvram.bin`、`ecid` 或 `config.plist` | 选错了目录，或复制不完整。运行 Choose VM folder，选择直接包含这些文件的文件夹。 |
| 提示 already running | 之前的手机还在运行。使用 Phone > Shut down 或 `vphone.cmd -Stop`。 |
| 黑屏持续数分钟以上 | 查看手机文件夹中的 `qemu.err.log` 和 `serial.log`。常见原因是显卡或驱动不支持 `VK_EXT_external_memory_host`。 |
| `setup.sh` 构建 linux-apfs-rw 时提示 No targets specified and no makefile found | 新版 WSL 可能把 `/lib/modules/<release>/build` 挂载为只有 `include/`、没有 Makefile 的目录。上游只检查目录是否存在，并不是机器上有文件丢失或被删。使用[本项目的分支](https://github.com/atomsprout/vphone-linux/tree/vphone-windows)制作手机文件夹：缺少 Makefile 时，它会改用 Microsoft 内核源码构建。已有上游检出不会自动更新。 |
| 其他问题 | 带上上述两个日志文件，到 [Discord](https://discord.gg/eGzEaP6TzR) 询问或提交 [issue](https://github.com/atomsprout/vphone-windows/issues)。 |

## 天气没有实时数据

新镜像默认关闭定位服务。开启定位后，在源码仓库中执行 `python app/vphoned.py location <lat> <lon>` 设置位置，并回答一次天气的权限提示。详见[命令行参考](/docs/command-line)。

![实时天气](/img/window-weather.png)

## 启动后很慢、声音小或相机没有画面

刚启动的几分钟内，iOS 后台任务会影响速度。[性能测量](/docs/benchmarks)说明了测试条件；整体仍比真机慢。声音偏小，尚未调校。相机能打开，但还没有帧输入。

## 应用安装成功但不能用

只有未加密 `.ipa` 可用。测试中的 OpenGL ES 应用失败；两个 SDL2 应用黑屏可能也是这个原因，尚未证实。RetroArch 菜单点击没有响应。请先查看[兼容性记录](/docs/compatibility)。
