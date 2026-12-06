---
title: Command line
---

Run launcher commands from the installed app folder, or prefix them with `app\` from a source checkout. Python commands require Python; the PowerShell client has no additional dependencies.

## vphone.cmd

```powershell
.\vphone.cmd -VM "C:\vphone\ios27"
.\vphone.cmd -Stop
```

| Switch | Purpose |
|---|---|
| `-VM <folder>` | Choose the folder containing `Disk.img` |
| `-ChooseVM` | Choose and remember a VM folder |
| `-Gui` | Open the graphical first-start flow |
| `-Qemu <exe>` | Select a custom or debug QEMU executable |
| `-AllCores` | Disable default performance-core pinning |
| `-Smp 6` / `-Smp 4` | Override the default eight guest CPUs for comparisons |
| `-Stop` | Shut the phone down cleanly |

The remembered folder is stored in `%APPDATA%\vphone-windows\vm-folder.txt`. Non-hybrid CPUs, multiple processor groups and detection failures keep the existing affinity. See the [launcher source](https://github.com/atomsprout/vphone-windows/blob/main/app/vphone.ps1) for the full parameter list.

## vphone-ctl.ps1

`-Button home`, `-Unlock`, `-Clock`, `-Screenshot f.jpg` and `-Stop` control the phone. `-Rpc <method> -Params '<json>'` calls a daemon method. `-Attend` and `-Bar` open the phone window; the launcher uses them.

```powershell
.\vphone-ctl.ps1 -Install APP.ipa -Launch BUNDLE_ID
```

## vphoned.py

```powershell
python vphoned.py install APP.ipa --launch BUNDLE_ID
python vphoned.py location <lat> <lon>
python vphoned.py top 8
python vphoned.py methods
```

| Commands | Purpose |
|---|---|
| `button home`, `unlock`, `clock`, `screenshot f.jpg`, `shutdown` | Buttons, unlock, clock sync, screenshot and shutdown |
| `install APP.ipa [--launch BUNDLE_ID]` | Upload and install an unencrypted app, optionally launch it |
| `apps`, `uninstall BUNDLE_ID` | List or remove installed apps |
| `put LOCAL GUEST`, `get GUEST LOCAL` | Transfer files |
| `location LAT LON` | Set location; enable Location Services and answer permissions separately |
| `top 8` | Sample the busiest iOS processes |
| `methods`, `rpc METHOD [JSON]` | Discover or call daemon methods |
| `services trimmed`, `services none` | Apply or undo the trimmed service profile; reboot for it to take effect |

The trimmed profile keeps Weather by default. See [Benchmarks](benchmarks.md) for its measurement conditions.

## QEMU control and tools

Battery state is set through QEMU's control socket: `qom-set /machine/battery charge 80` and `qom-set /machine/battery connected false`. Machine options `sound=off` and `audiodev=<id>` disable sound or choose a QEMU audio backend.

- [tools/bench.py](https://github.com/atomsprout/vphone-windows/blob/main/tools/bench.py): idle CPU, app launch and scrolling measurements; see [Benchmarks](benchmarks.md).
- [tools/thread-cpu.ps1](https://github.com/atomsprout/vphone-windows/blob/main/tools/thread-cpu.ps1): host CPU time by QEMU thread name.
- [tools/try-app.py](https://github.com/atomsprout/vphone-windows/blob/main/tools/try-app.py): install, open and observe an app.
- [tools/crash-summary.py](https://github.com/atomsprout/vphone-windows/blob/main/tools/crash-summary.py): list or summarize crash reports. See [Compatibility](compatibility.md).

Client sources: [vphone-ctl.ps1](https://github.com/atomsprout/vphone-windows/blob/main/app/vphone-ctl.ps1), [vphoned.py](https://github.com/atomsprout/vphone-windows/blob/main/app/vphoned.py).
