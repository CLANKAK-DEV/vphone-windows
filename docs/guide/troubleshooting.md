---
title: Troubleshooting
---

| What you see | What to do |
|---|---|
| "VM folder ... has no Disk.img" (or `nvram.bin`, `ecid`, `config.plist`) | The wrong folder was chosen, or the copy was incomplete. Run "Choose VM folder" and pick the folder that contains those files. |
| "already running" | An earlier phone is still running. Use Phone > Shut down, or `vphone.cmd -Stop`. |
| The window stays black for more than a few minutes | Look at `qemu.err.log` and `serial.log` in the phone folder. A graphics card or driver without `VK_EXT_external_memory_host` is the usual cause. |
| `setup.sh` fails building `linux-apfs-rw` with "No targets specified and no makefile found" | Use this project's fork of vphone-linux. See [the section below](#setupsh-stops-with-no-targets-specified-and-no-makefile-found). |
| Anything else | Ask on [Discord](https://discord.gg/eGzEaP6TzR) or open an [issue](https://github.com/atomsprout/vphone-windows/issues), with those two log files. |

## `setup.sh` stops with "No targets specified and no makefile found"

The full output looks like this:

```text
==>  Building linux-apfs-rw for kernel 6.18.58.1-microsoft-standard-WSL2
make -C /lib/modules/6.18.58.1-microsoft-standard-WSL2/build M=...
make[1]: *** No targets specified and no makefile found.  Stop.
```

and `create-vm.sh` then reports `WARN missing: .../OpenAVB/OpenAVB.bin`,
`WARN missing: .../OpenSEP/OpenSEP.bin` and `ERROR step sanity failed`.

Cause: recent WSL kernels provide a `/lib/modules/<version>/build` directory that holds only
header files, with no Makefile. The original vphone-linux `setup.sh` sees that the directory
exists and tries to build the APFS module with it. Because `setup.sh` stops there, the boot
ROMs are never downloaded, which is what `create-vm.sh` complains about. Nothing on your system
is broken or missing.

Fix: use this project's fork, which builds the module against Microsoft's kernel source when
that Makefile is absent. In the Ubuntu terminal:

```bash
git clone -b vphone-windows https://github.com/atomsprout/vphone-linux.git ~/vphone-linux-atomsprout
```

```bash
cd ~/vphone-linux-atomsprout
```

```bash
./setup/setup.sh
```

Then run `./setup/create-vm.sh ...` from this folder as in
[Make a phone folder](phone-folder.md#3-build-the-phone-create-vmsh). The tools are built again
in the new folder; the firmware in `~/.cache/vphone` is reused if you already downloaded it.

If you already have a clone of the fork from before 2026-12-06, run `git pull` in it and then
`./setup/setup.sh` again. Verified on 2026-12-06 from a fresh clone of the fork's
`vphone-windows` branch: `setup.sh` completed end to end in 21 minutes on WSL2
(kernel 6.18.58.1, Ubuntu 26.04), with system packages and Swift already installed.
`apfs.ko` built against Microsoft's kernel source and loaded into the running kernel;
both boot ROMs were present. A first run on clean Ubuntu and `create-vm.sh` from the
fork remain unverified; the test phone was made with the original vphone-linux.

## `create-vm.sh` stops at `prepare` with a GPU driver error

There are two forms.

**"On Linux, the cloudOS GPU driver cannot be extracted with a temporary VM yet. Pass
--gpu-driver-bundle ..."** Your vphone-linux checkout is too old: its `create-vm.sh` goes from
`firmware` straight to `prepare`. Current versions have a `gpu-driver` step in between that
extracts the driver from cloudOS (20-30 minutes, once). Clone this project's fork as shown in
the section above and run the same `create-vm.sh` command from it; finished steps and
downloaded firmware are reused.

**"The GPU driver at .../AppleParavirtGPUMetalIOGPUFamily.bundle is incomplete or invalid."**
The extracted driver folder is missing one of the three files it must hold
(`AppleParavirtGPUMetalIOGPUFamily`, `Info.plist`, `_CodeSignature/CodeResources`), for example
after an interrupted extraction. The step was still recorded as done, so re-running did not
repair it. The fork handles this since 2026-12-06: update and run the same command again.

```bash
cd ~/vphone-linux-atomsprout && git pull
```

```bash
./setup/create-vm.sh --device iPhone17,3 --ios 27.0.1 --scale 2 --name ios27
```

It prints `the GPU driver is missing or incomplete: running the gpu-driver step again`, keeps
the old folder aside and extracts the driver again. The firmware does not need to be downloaded
again, whatever the error text says. This repair has been checked for syntax and its file test
only; it has not been run against a real incomplete driver. If the extraction ends with
`the driver read from the restored disk is incomplete`, report that output in an
[issue](https://github.com/atomsprout/vphone-windows/issues).

## Weather has no live data

Location Services are off in a fresh image. Turn them on, set a location with `python app/vphoned.py location <lat> <lon>` from a source checkout, and answer Weather's permission prompts once. See [Command line](../command-line.md).

![Weather with live data](/img/window-weather.png)

## Slow startup, quiet sound or blank camera

The first minutes after boot are slower because of iOS background activity. The [benchmarks](../benchmarks.md) document the measurement conditions; this remains slow compared with a real phone. Sound is quiet and has not been tuned. Camera opens but receives no frames yet.

## An app installs but does not work

Only unencrypted `.ipa` files work. OpenGL ES apps failed in testing; the two SDL2 black screens may share that cause, but this is unconfirmed. RetroArch menu taps did not register. Consult [Compatibility](../compatibility.md) before assuming an installation problem.
