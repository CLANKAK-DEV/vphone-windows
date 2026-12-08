# vphone-windows launcher: boots a vphone VM folder with the native Windows QEMU and shows the
# iPhone screen in a window. Double-click vphone.cmd, or:
#   powershell -ExecutionPolicy Bypass -File app\vphone.ps1 [-VM <folder>] [-Qmp 4455]
# Hybrid processors use performance cores by default; -AllCores disables this pinning.
# -Smp defaults to 8, or to the number of host threads QEMU may use when that is lower.
param(
    [string]$VM   = (Join-Path $PSScriptRoot '..\_work\vm-ios27'),
    [string]$Qemu = (Join-Path $PSScriptRoot '..\_work\out\qemu-release\qemu-system-aarch64.exe'),
    [string]$Dlls = 'D:\msys64\clang64\bin',
    [int]$Smp = 8, [string]$Mem = '8G', [int]$Qmp = 4455, [switch]$Console,
    [string]$BiosDir = (Join-Path $PSScriptRoot "../external/qemu-vphone/pc-bios"),
    [int]$Vsock = 4456, [switch]$Stop, [switch]$NoBar, [string[]]$Extra = @(),
    # -Gui: started from a shortcut, so report through dialogs instead of a console.
    # -ChooseVM: ask for the VM folder again (installed copy only).
    [switch]$Gui, [switch]$ChooseVM, [switch]$AllCores, [string]$Export
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'vphone-transfer-ui.ps1')
# Resolve development defaults only; explicit paths retain their existing meaning.
if (-not $PSBoundParameters.ContainsKey('Qemu') -and -not (Test-Path -LiteralPath $Qemu -PathType Leaf)) {
    foreach ($relative in '..\_work\qemu-vphone\build-opt\qemu-system-aarch64.exe', '..\_work\qemu-vphone\build\qemu-system-aarch64.exe') {
        $candidate = Join-Path $PSScriptRoot $relative
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { $Qemu = $candidate; break }
    }
}

function Show-Note([string]$Text, [string]$Icon = 'Information') {
    Add-Type -AssemblyName System.Windows.Forms
    [void][Windows.Forms.MessageBox]::Show($Text, 'vphone-windows', 'OK', $Icon)
}
function Show-MakePhone($Owner) {
    $f = New-Object Windows.Forms.Form
    $f.Text = 'Make a phone folder'; $f.StartPosition = 'CenterParent'
    $f.ClientSize = New-Object Drawing.Size(660, 440); $f.AutoScaleMode = 'Dpi'
    $f.Font = New-Object Drawing.Font('Segoe UI', 10)
    $intro = New-Object Windows.Forms.Label
    $intro.SetBounds(12, 12, 636, 48)
    $intro.Text = 'Needs WSL2; no Ubuntu setup needed. Needs 150 GiB free on one drive while it is made. Takes a few hours; about 13.5 GB of firmware plus tools.'
    $destination = New-Object Windows.Forms.TextBox
    $destination.SetBounds(12, 66, 530, 28); $destination.Text = Join-Path $env:LOCALAPPDATA 'vphone-windows\phone'
    $browse = New-Object Windows.Forms.Button; $browse.Text = 'Browse...'; $browse.SetBounds(550, 64, 98, 30)
    $browse.Add_Click({
        $picker = New-Object Windows.Forms.FolderBrowserDialog
        try { if ($picker.ShowDialog($f) -eq 'OK') { $destination.Text = $picker.SelectedPath } }
        finally { $picker.Dispose() }
    })
    $remove = New-Object Windows.Forms.CheckBox; $remove.SetBounds(12, 100, 636, 26)
    $remove.Text = 'Remove the build environment afterwards (frees about 60 GB)'
    $progress = New-Object Windows.Forms.Label; $progress.SetBounds(12, 130, 636, 42)
    $progress.Text = 'Choose an empty Windows folder. Start again with the same folder to resume.'
    $tail = New-Object Windows.Forms.TextBox; $tail.SetBounds(12, 176, 636, 204)
    $tail.Multiline = $true; $tail.ReadOnly = $true; $tail.ScrollBars = 'Both'; $tail.WordWrap = $false
    $start = New-Object Windows.Forms.Button; $start.Text = 'Start'; $start.SetBounds(440, 394, 100, 32)
    $cancel = New-Object Windows.Forms.Button; $cancel.Text = 'Cancel'; $cancel.SetBounds(548, 394, 100, 32)
    $job = @{ process = $null; folder = $null; log = $null; cancel = $false; killer = $null }
    $maker = Join-Path $PSScriptRoot 'vphone-make.ps1'
    $start.Add_Click({
        try {
            $job.folder = [IO.Path]::GetFullPath($destination.Text)
            $job.log = Join-Path $env:TEMP ('vphone-make-' + [guid]::NewGuid().ToString('N') + '.log')
            $args = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$maker`"", '-Destination', ('"' + $job.folder.TrimEnd('\') + '"'), '-Log', "`"$($job.log)`"")
            if ($remove.Checked) { $args += '-RemoveDistro' }
            $job.process = Start-Process powershell.exe -WindowStyle Hidden -ArgumentList $args -PassThru
            [void]$job.process.Handle
            $start.Enabled = $false; $browse.Enabled = $false; $destination.Enabled = $false; $remove.Enabled = $false
            $progress.Text = 'Checking WSL prerequisites...'
        } catch { $progress.Text = $_.Exception.Message; $job.process = $null }
    })
    $stop = {
        if ($job.process -and -not $job.process.HasExited) {
            if (-not $job.cancel) {
                $job.cancel = $true
                Set-Content -LiteralPath ($job.log + '.cancel') -Value 'cancel' -Encoding ASCII
                $progress.Text = 'Stopping the build process tree...'
                $job.killer = [Diagnostics.Stopwatch]::StartNew()
            }
            return
        }
        $job.folder = $null; $f.Close()
    }
    $cancel.Add_Click($stop)
    $f.Add_FormClosing({
        param($sender, $e)
        if ($job.process -and -not $job.process.HasExited) { $e.Cancel = $true; & $stop }
    })
    $timer = New-Object Windows.Forms.Timer; $timer.Interval = 500
    $timer.Add_Tick({
        if (-not $job.process) { return }
        try {
            if (Test-Path -LiteralPath $job.log) {
                $lines = @(Get-Content -LiteralPath $job.log -Tail 120 -Encoding UTF8)
                $tail.Text = $lines -join "`r`n"; $tail.SelectionStart = $tail.TextLength; $tail.ScrollToCaret()
                $status = @($lines | Where-Object { $_ -match '^(STEP |PROGRESS |DONE |FAILED )' })
                if ($status.Count -and -not $job.cancel) { $progress.Text = $status[-1] }
            }
            if ($job.cancel -and -not $job.process.HasExited -and $job.killer.Elapsed.TotalSeconds -gt 10) {
                [void](Start-Process taskkill.exe -WindowStyle Hidden -ArgumentList @('/PID', $job.process.Id, '/T', '/F') -PassThru)
                $job.killer.Restart()
            }
            if (-not $job.process.HasExited) { return }
            $success = $job.process.ExitCode -eq 0 -and -not $job.cancel
            $job.process.Dispose(); $job.process = $null
            if ($success) {
                foreach ($name in 'Disk.img', 'nvram.bin', 'ecid', 'config.plist') {
                    if (-not (Test-Path -LiteralPath (Join-Path $job.folder $name) -PathType Leaf)) { $success = $false }
                }
            }
            if ($success) { $f.DialogResult = 'OK'; $f.Close(); return }
            $progress.Text = "Stopped. See the log below and $($job.log). Start again to resume."
            $job.folder = $null; $job.cancel = $false
            $start.Enabled = $true; $browse.Enabled = $true; $destination.Enabled = $true; $remove.Enabled = $true
        } catch { $progress.Text = $_.Exception.Message }
    })
    $f.Controls.AddRange(@($intro, $destination, $browse, $remove, $progress, $tail, $start, $cancel))
    $timer.Start()
    $f.Show(); $f.Hide()
    try { if ($f.ShowDialog($Owner) -eq 'OK') { return $job.folder } }
    finally { $timer.Stop(); $timer.Dispose(); $f.Dispose() }
}
# First start of the installed copy: say what a phone folder is, where to get one, and let the
# user choose it. Returns the folder, or nothing if the user closed the window.
function Show-FirstStart {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    [Windows.Forms.Application]::EnableVisualStyles()
    $guide = 'https://atomsprout.com/vphone-windows/docs/guide/install'
    $ipsw  = 'https://updates.cdn-apple.com/2026FallFCS/38dca0ee-bb5d-4132-ad13-62d57bcd6d32/iPhone17,3_27.0.1_24A446_Restore.ipsw'
    $f = New-Object Windows.Forms.Form
    $f.Text = 'vphone-windows: choose your phone folder'; $f.StartPosition = 'CenterScreen'
    $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false
    $f.Font = New-Object Drawing.Font('Segoe UI', 10); $f.AutoScaleMode = 'Dpi'
    $f.ClientSize = New-Object Drawing.Size(560, 460); $f.Padding = New-Object Windows.Forms.Padding(18)
    $ico = Join-Path $PSScriptRoot 'vphone.ico'
    if (Test-Path -LiteralPath $ico) { $f.Icon = New-Object Drawing.Icon($ico) }
    $p = New-Object Windows.Forms.FlowLayoutPanel
    $p.Dock = 'Fill'; $p.FlowDirection = 'TopDown'; $p.WrapContents = $false
    $add = {
        param($text, $bold, $url)
        $l = if ($url) { New-Object Windows.Forms.LinkLabel } else { New-Object Windows.Forms.Label }
        $l.Text = $text; $l.AutoSize = $true; $l.MaximumSize = New-Object Drawing.Size(520, 0)
        $l.Margin = New-Object Windows.Forms.Padding(0, 0, 0, 10)
        if ($bold) { $l.Font = New-Object Drawing.Font('Segoe UI', 12, [Drawing.FontStyle]::Bold) }
        if ($url) { $l.Tag = $url; $l.Add_LinkClicked({ Start-Process $this.Tag }) }
        $p.Controls.Add($l)
    }
    & $add 'One more thing before iOS can start' $true
    & $add 'This app is the emulator. iOS itself is not included: it runs from a phone folder that you make once on your own PC, from firmware that Apple publishes.'
    & $add 'If you already have a phone folder, choose it below. It is the folder that has Disk.img, nvram.bin, ecid and config.plist directly inside.'
    & $add 'If you do not have one yet, use Make a phone folder below (WSL2, a few hours, about 13.5 GB of firmware). The guide also has manual steps.'
    & $add 'Open the step-by-step guide' $false $guide
    & $add "Apple's firmware file this project is tested with (iPhone17,3, iOS 27.0.1, about 12 GB)" $false $ipsw
    $bar = New-Object Windows.Forms.FlowLayoutPanel
    $bar.Dock = 'Bottom'; $bar.FlowDirection = 'RightToLeft'; $bar.AutoSize = $true
    $bar.WrapContents = $true
    $state = @{ folder = $null }
    $close = New-Object Windows.Forms.Button; $close.Text = 'Close'; $close.AutoSize = $true
    $close.Add_Click({ $f.Close() })
    $pick = New-Object Windows.Forms.Button; $pick.Text = 'Choose phone folder...'; $pick.AutoSize = $true
    $pick.Add_Click({
        $dlg = New-Object Windows.Forms.FolderBrowserDialog
        $dlg.Description = 'Choose the phone folder: the one with Disk.img directly inside.'
        $dlg.ShowNewFolderButton = $false
        if ($dlg.ShowDialog($f) -ne 'OK') { return }
        $missing = @('Disk.img', 'nvram.bin', 'ecid', 'config.plist' | Where-Object { -not (Test-Path -LiteralPath (Join-Path $dlg.SelectedPath $_)) })
        if ($missing) {
            [void][Windows.Forms.MessageBox]::Show($f, "That folder is not a phone folder: it has no $($missing -join ', ').`n`nChoose the folder that contains Disk.img itself, not the one above it.", 'vphone-windows', 'OK', 'Warning')
            return
        }
        $state.folder = $dlg.SelectedPath; $f.Close()
    })
    $make = New-Object Windows.Forms.Button; $make.Text = 'Make a phone folder...'; $make.AutoSize = $true
    $make.Add_Click({
        $folder = Show-MakePhone $f
        if ($folder) { $state.folder = $folder; $f.Close() }
    })
    $open = New-Object Windows.Forms.Button; $open.Text = 'Open an exported phone...'; $open.AutoSize = $true
    $open.Add_Click({
        $zip = New-Object Windows.Forms.OpenFileDialog; $zip.Filter = 'Exported phone (*.zip)|*.zip'
        $target = New-Object Windows.Forms.FolderBrowserDialog; $target.Description = 'Choose a new empty folder for the imported phone.'
        try {
            if ($zip.ShowDialog($f) -ne 'OK' -or $target.ShowDialog($f) -ne 'OK') { return }
            if (Show-PhoneTransfer $f 'Import' $target.SelectedPath $zip.FileName) { $state.folder = $target.SelectedPath; $f.Close() }
        } finally { $zip.Dispose(); $target.Dispose() }
    })
    $bar.Controls.AddRange(@($close, $make, $pick, $open))
    $f.Controls.Add($p); $f.Controls.Add($bar); $f.AcceptButton = $pick
    # Started hidden from a shortcut, the first show of a window is swallowed; spend it here.
    $f.Show(); $f.Hide()
    [void]$f.ShowDialog()
    $state.folder
}
trap { if ($Gui){ Show-Note "$_" 'Error' }; break }
$ctl = Join-Path $PSScriptRoot 'vphone-ctl.ps1'
if ($Stop) { & $ctl -Port $Vsock -Stop; exit $LASTEXITCODE }
$packagedQemu = Join-Path $PSScriptRoot 'bin\qemu-system-aarch64.exe'
if (Test-Path -LiteralPath $packagedQemu -PathType Leaf) {
    if (-not $PSBoundParameters.ContainsKey('Qemu')) { $Qemu = $packagedQemu }
    if (-not $PSBoundParameters.ContainsKey('Dlls')) { $Dlls = Join-Path $PSScriptRoot 'bin' }
    if (-not $PSBoundParameters.ContainsKey('BiosDir')) { $BiosDir = Join-Path $PSScriptRoot 'share' }
    # The installed copy remembers the VM folder; -VM overrides and replaces it.
    $saved = Join-Path $env:APPDATA 'vphone-windows\vm-folder.txt'
    if ($PSBoundParameters.ContainsKey('VM')) {
        $VM = (Resolve-Path -LiteralPath $VM).Path
    } else {
        $VM = if (Test-Path -LiteralPath $saved) { (Get-Content -LiteralPath $saved -Raw).Trim() } else { '' }
        if ($ChooseVM -or -not $VM -or -not (Test-Path -LiteralPath (Join-Path $VM 'Disk.img'))) {
            if (-not $Gui) {
                throw 'A VM folder is required. Run: vphone.cmd -VM "C:\path\to\your VM folder" (containing Disk.img, nvram.bin, ecid, config.plist and the Apple boot ROMs).'
            }
            $VM = Show-FirstStart
            if (-not $VM) { exit 1 }
        }
    }
    [void](New-Item -ItemType Directory -Force -Path (Split-Path $saved -Parent))
    Set-Content -LiteralPath $saved -Value $VM -Encoding UTF8
    if ($ChooseVM) { exit 0 }
}
if ($Export) {
    if (Show-PhoneTransfer $null 'Export' $VM $Export) { exit 0 }
    exit 1
}
if (Get-Process qemu-system-aarch64 -ErrorAction SilentlyContinue) {
    $msg = 'vphone-windows is already running. Stop it with the Shut down button, or: vphone.cmd -Stop'
    if ($Gui) { Show-Note $msg 'Warning' } else { $msg }
    exit 1
}
$VM = (Resolve-Path -LiteralPath $VM).Path.Replace([char]92, [char]47)
$Qemu = (Resolve-Path -LiteralPath $Qemu).Path
foreach ($f in 'Disk.img', 'nvram.bin', 'ecid', 'config.plist') {
    if (-not (Test-Path "$VM/$f")) { throw "VM folder $VM has no $f" }
}
$ecid = (Get-Content "$VM/ecid" -Raw).Trim()
[xml]$plist = Get-Content "$VM/config.plist"
$rom = 'AVPBooter.vresearch1.bin'; $seprom = 'AVPSEPBooter.vresearch1.bin'
$keys = $plist.plist.dict.ChildNodes
for ($i = 0; $i -lt $keys.Count; $i++) {
    if ($keys[$i].Name -eq 'key' -and $keys[$i].InnerText -eq 'romImages') {
        $d = $keys[$i + 1].ChildNodes
        for ($j = 0; $j -lt $d.Count; $j++) {
            if ($d[$j].InnerText -eq 'avpBooter') { $rom = $d[$j + 1].InnerText }
            if ($d[$j].InnerText -eq 'avpSEPBooter') { $seprom = $d[$j + 1].InnerText }
        }
    }
}
$res = if (Test-Path "$VM/gfx-res") { (Get-Content "$VM/gfx-res" -Raw).Trim() } else { '860x1864' }

# The translation-engine switches vphone-linux's run-vphone.sh sets.
$env:VPHONE_TARGET_PAGE_BITS = '14'; $env:VPHONE_TLB_RANGE_PAGES = '1'
$env:VPHONE_XPAGE_LINKS = '1'; $env:VPHONE_RET_PREFETCH = '2'; $env:QEMU_TLB_UNSYNCED = '2'
$env:VPHONE_XHCI_NONREMOVABLE = '0x1fe'
# The graphics library keeps its record of used pipelines below HOME and prepares them at the next
# start. Windows does not set HOME for a program started from the Start menu.
if (-not $env:HOME) { $env:HOME = $env:USERPROFILE }
$env:REIMS_VGPU_WINDOW = '1'; $env:REIMS_VGPU_WINDOW_TITLE = 'vphone-windows'
# Ask Windows for an unused loopback port. Release it for the window's listener.
$controlListener = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 0)
try {
    $controlListener.Start()
    $controlPort = $controlListener.LocalEndpoint.Port
} finally { $controlListener.Stop() }
$env:REIMS_VGPU_WINDOW_CONTROL = "tcp:127.0.0.1:$controlPort"
$dropFile = Join-Path $env:TEMP ("vphone-drop-{0}.txt" -f [guid]::NewGuid())
$env:VPHONE_DROP_FILE = $dropFile
$env:Path = "$Dlls;$env:Path"

# The performance-core threads of a hybrid CPU as an affinity mask, 0 where pinning does not
# apply: -AllCores, a non-hybrid CPU, several processor groups, or any detection failure.
$perfMask = [long]0
if (-not $AllCores) {
    # Optional optimization: unsupported topology or any failure leaves affinity alone.
    try {
        if (-not ('VPhoneCores' -as [type])) {
            Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class VPhoneCores {
    [DllImport("kernel32.dll", SetLastError=true)]
    static extern bool GetLogicalProcessorInformationEx(int rel, IntPtr buf, ref int len);
    [DllImport("kernel32.dll")]
    static extern ushort GetActiveProcessorGroupCount();
    public static long Performance() {
        if (IntPtr.Size != 8 || GetActiveProcessorGroupCount() != 1) return 0;
        int len = 0;
        GetLogicalProcessorInformationEx(0, IntPtr.Zero, ref len);
        if (len <= 0) return 0;
        IntPtr buf = Marshal.AllocHGlobal(len);
        try {
            if (!GetLogicalProcessorInformationEx(0, buf, ref len)) return 0;
            long best = 0; int top = -1, off = 0; bool mixed = false;
            while (off < len) {
                if (len - off < 48) return 0;
                int size = Marshal.ReadInt32(buf, off + 4);
                if (size < 48 || size > len - off || Marshal.ReadInt32(buf, off) != 0) return 0;
                byte cls = Marshal.ReadByte(buf, off + 9);
                short groups = Marshal.ReadInt16(buf, off + 30);
                long mask = Marshal.ReadInt64(buf, off + 32);
                short group = Marshal.ReadInt16(buf, off + 40);
                if (groups != 1 || group != 0) return 0;
                if (top >= 0 && cls != top) mixed = true;
                if (cls > top) { top = cls; best = mask; }
                else if (cls == top) best |= mask;
                off += size;
            }
            return mixed ? best : 0;
        } finally { Marshal.FreeHGlobal(buf); }
    }
}
'@ -ErrorAction Stop
        }
        $perfMask = [VPhoneCores]::Performance()
    } catch { }
}
# More guest CPUs than host threads stall the start: iOS spins on locks whose holders are not
# running (issue 3; with eight guest CPUs held to four host threads the phone was not up after
# 20 minutes, and answered 19 seconds after the limit was lifted).
# Without an explicit -Smp the default is the number of threads QEMU may use when that is lower
# than eight, and never fewer than two. An explicit -Smp is used as given.
if (-not $PSBoundParameters.ContainsKey('Smp')) {
    $threads = [Environment]::ProcessorCount
    if ($perfMask) {
        $threads = 0
        for ($bit = 0; $bit -lt 64; $bit++) { if (($perfMask -shr $bit) -band 1) { $threads++ } }
    }
    if ($threads -lt $Smp) { $Smp = [Math]::Max(2, $threads) }
}
# QEMU pins itself to the performance cores as well (os-win32.c); -AllCores must turn that off too.
if ($AllCores) { $env:VPHONE_CPUS = 'all' }

$machine = "vresearch101,ecid=$ecid,sep-rom=$VM/$seprom," +
           "gfx-device=apple-gfx-mmio,memory-backend=ram0,gfx-modes=$res@60"
$a = @(
    '-M', $machine, '-accel', 'tcg,tb-size=2048',
    '-smp', "$Smp,maxcpus=$($Smp + 1)", '-m', $Mem, '-bios', "$VM/$rom",
    '-drive', "file=$VM/nvram.bin,if=pflash,format=raw,offset=16384,file.locking=off",
    '-drive', "file=$VM/Disk.img,if=pflash,format=raw,file.locking=off",
    '-drive', "file=$VM/Disk.img,if=none,id=root-pci,format=raw,file.locking=off",
    '-drive', "file=$VM/nvram.bin,if=none,id=aux-pci,format=raw,offset=16384,file.locking=off",
    '-object', "memory-backend-ram,id=ram0,size=$Mem,share=on",
    '-global', "apple-gfx-mmio.resolution=$res",
    '-serial', "file:$VM/serial.log", '-monitor', 'none', '-display', 'none',
    '-qmp', "tcp:127.0.0.1:$Qmp,server=on,wait=off"
)
if (Test-Path "$VM/SEPStorage") {
    $a += @('-drive', "file=$VM/SEPStorage,if=none,id=sep-storage,format=raw,file.locking=off")
}
if (Test-Path -LiteralPath $BiosDir) { $a += @('-L', (Resolve-Path -LiteralPath $BiosDir).Path.Replace([char]92, [char]47)) }
if ($Vsock -gt 0) { $a += @("-device", "virtio-vsock-user-pci,guest-cid=3,host-port=$Vsock") }
$a += $Extra
$style = if ($Console) { 'Normal' } else { 'Hidden' }
# Start-Process joins ArgumentList with spaces. Quote each argument using the
# Windows CRT rules so VM/firmware paths (and -Extra values) survive that join.
$quotedArgs = foreach ($arg in $a) {
    '"' + ([regex]::Replace([regex]::Replace([string]$arg, '(\\*)"', '$1$1\"'), '(\\+)$', '$1$1')) + '"'
}
$p = Start-Process -FilePath $Qemu -ArgumentList $quotedArgs -WindowStyle $style -PassThru `
    -RedirectStandardError "$VM/qemu.err.log" -RedirectStandardOutput "$VM/qemu.out.log"
if ($perfMask) {
    # Optional optimization: a failure leaves affinity alone.
    try { $p.ProcessorAffinity = [IntPtr]$perfMask } catch { }
}
if ($Vsock -gt 0 -and -not $NoBar) {
    # Waits for iOS, sets its clock, unlocks it and shows the Home/Lock/Volume bar.
    Start-Process powershell -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass',
        '-File', "`"$ctl`"", '-Attend', '-Control', $controlPort, '-Port', $Vsock, '-Qmp', $Qmp, '-QemuPid', $p.Id, '-VM', ('"' + $VM + '"'), '-DropFile', "`"$dropFile`"")
}
if (-not $Gui) {
    "vphone-windows started (pid $($p.Id)); the iPhone window appears in about a minute."
    "Stop it with: vphone.cmd -Stop"
}
