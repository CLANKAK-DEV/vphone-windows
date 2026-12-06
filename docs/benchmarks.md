# Benchmarks

Intel Core i9-14900F (8 performance cores + 16 efficiency cores, 32 logical
processors), NVIDIA graphics, iOS 27.0.1, and 8 guest CPUs by default.
The 6- and 4-CPU runs below override that default.

From the repository root in Windows PowerShell 5.1, start a fresh phone with
frame statistics enabled, then benchmark it:

```powershell
$env:REIMS_VGPU_STATS = '1'
app\vphone.cmd -VM <folder>
python tools/bench.py --vm <folder> --label baseline --settle 360 --runs 3
```

Use launcher switch `-AllCores` to compare unrestricted host affinity, or `-Smp 6`
or `-Smp 4` to compare guest CPU counts. Results are saved to
`_work/bench/<label>.json`. The benchmark measures Home-screen idle CPU over 30 s,
five app launches and relaunches after termination, and 10-second Settings scrolls.
Use a fresh boot for first launches unused since boot; the affinity comparisons
marked no reboot did not do this. `--runs N` repeats scrolling (default 1),
reporting each run and the mean.

The fixed benchmark samples the screen through QMP while a worker sends the launch
RPC. It reports `first` (first screen change), `settled` (last change before 1.5 s
of stillness), and `rpc` (control call return), in seconds from starting the call.
Screen sampling itself costs CPU.

These saved runs are from December 5-6, 2026. Idle cores means host CPU time per
wall-clock second (1 = one fully occupied logical processor). Scroll average and
minimum are frames/s. App cells are settled seconds: first / again after termination.

**In these runs the launch numbers include the control call's own delay: screen
sampling began only after the RPC returned. This bug is now fixed in tools/bench.py.
The recorded launch times are an upper bound and insensitive to changes; idle and
scroll measurements are sound. Rerun launches before judging small differences.**

| Label | Note | Idle cores | Scroll avg | Scroll min | Settings, s | Safari, s | Notes, s | Calendar, s | Maps, s |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| baseline-1 | 0.1.1 defaults, about 6 minutes after boot | 0.69 | 65.3 | 30.0 | 6.3 / 6.08 | 5.43 / 6.56 | 5.45 / 7.61 | 5.42 / 4.63 | 4.89 / 4.52 |
| allcores-a | all 32 logical processors, no reboot | 0.6 | 64.0 | 9.0 | 4.97 / 5.24 | 11.86 / 4.86 | 5.5 / 5.58 | 4.64 / 4.5 | 9.87 / 4.66 |
| pcores-a | pinned to 16 performance-core threads, no reboot | 0.84 | 72.0 | 70.0 | 4.62 / 4.61 | 7.34 / 6.07 | 5.89 / 6.21 | 4.73 / 4.67 | 5.33 / 4.79 |
| allcores-b | all 32 logical processors, no reboot | 0.39 | 68.3 | 38.0 | 4.64 / 4.57 | 10.34 / 9.02 | 7.0 / 5.99 | 4.72 / 4.55 | 7.7 / 4.68 |
| pcores-b | pinned to 16 performance-core threads, no reboot | 0.7 | 71.8 | 67.0 | 4.64 / 4.5 | 8.55 / 7.58 | 5.56 / 6.06 | 4.85 / 4.58 | 7.43 / 4.54 |
| smp8-6m | 8 guest CPUs, 6 minutes after boot | 0.58 | 69.9 | 38.0 | 5.41 / 4.6 | 4.72 / 6.87 | 5.36 / 5.46 | 5.92 / 6.05 | 4.73 / 6.21 |
| smp6-6m | 6 guest CPUs, 6 minutes after boot | 1.19 | 74.1 | 73.0 | 5.56 / 4.55 | 5.99 / 9.79 | 7.12 / 7.14 | 5.65 / 6.21 | 4.83 / 4.89 |
| smp4-6m | 4 guest CPUs, 6 minutes after boot | 0.36 | 74.0 | 71.9 | 5.41 / 4.72 | 9.31 / 7.61 | 8.97 / 6.63 | 6.49 / 5.01 | 4.49 / 9.68 |
| untrimmed-12m | default services, 12 minutes after boot | 0.58 | 73.9 | 71.0 | 6.17 / 4.74 | 5.66 / 8.62 | 5.71 / 6.87 | 5.83 / 6.04 | 4.47 / 4.36 |

Pinning QEMU to the 16 performance-core threads is adopted by default. In the
paired affinity runs, scroll averages rose from 64.0-68.3 to 71.8-72.0 frames/s,
and the slowest second rose from 9-38 to 67-70. Recorded launches show no clear
improvement, subject to the caveat above. `-AllCores` disables pinning; non-hybrid
CPUs, multiple processor groups, and detection failures keep the existing affinity.

Reducing the guest to 6 or 4 CPUs is not adopted: no faster launches overall, and
some slower. For example, Notes first launch was 5.36 s with 8 CPUs, 7.12 with 6,
and 8.97 with 4. The default stays at 8; the launch caveat still applies.

For trimmed services, run `python app/vphoned.py services trimmed`, reboot, and
wait at least 12 minutes before benchmarking so background activity can settle.
Generativeexperiencesd and Weather are kept by default; `--allow LABEL ...` keeps
additional daemons, and `--no-weather` removes Weather from the default allow list.
`python app/vphoned.py services none` restores disabled daemons at the next boot.

TRIMMED-RESULT: Reviewer: add trimmed-12m.json, its table row, and a comparison with untrimmed-12m before drawing a conclusion.
