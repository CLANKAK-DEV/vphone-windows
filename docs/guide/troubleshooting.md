---
title: Troubleshooting
---

| What you see | What to do |
|---|---|
| "VM folder ... has no Disk.img" (or `nvram.bin`, `ecid`, `config.plist`) | The wrong folder was chosen, or the copy was incomplete. Run "Choose VM folder" and pick the folder that contains those files. |
| "already running" | An earlier phone is still running. Use Phone > Shut down, or `vphone.cmd -Stop`. |
| The window stays black for more than a few minutes | Look at `qemu.err.log` and `serial.log` in the phone folder. A graphics card or driver without `VK_EXT_external_memory_host` is the usual cause. |
| `setup.sh` fails building `linux-apfs-rw` with "No targets specified and no makefile found" | Newer WSL can mount `/lib/modules/<release>/build` with only `include/` and no Makefile. Upstream checked only whether the directory exists; nothing was missing or deleted on the machine. Make a phone folder with [this project's fork](https://github.com/atomsprout/vphone-linux/tree/vphone-windows): it builds against Microsoft's kernel source when that Makefile is absent. Existing upstream checkouts are accepted as is; they are not updated automatically. |
| Anything else | Ask on [Discord](https://discord.gg/eGzEaP6TzR) or open an [issue](https://github.com/atomsprout/vphone-windows/issues), with those two log files. |

## Weather has no live data

Location Services are off in a fresh image. Turn them on, set a location with `python app/vphoned.py location <lat> <lon>` from a source checkout, and answer Weather's permission prompts once. See [Command line](../command-line.md).

![Weather with live data](/img/window-weather.png)

## Slow startup, quiet sound or blank camera

The first minutes after boot are slower because of iOS background activity. The [benchmarks](../benchmarks.md) document the measurement conditions; this remains slow compared with a real phone. Sound is quiet and has not been tuned. Camera opens but receives no frames yet.

## An app installs but does not work

Only unencrypted `.ipa` files work. OpenGL ES apps failed in testing; the two SDL2 black screens may share that cause, but this is unconfirmed. RetroArch menu taps did not register. Consult [Compatibility](../compatibility.md) before assuming an installation problem.
