# vphone-windows launcher: boots a vphone VM folder with the native Windows QEMU and shows the
# iPhone screen in a window. Double-click vphone.cmd, or:
#   powershell -ExecutionPolicy Bypass -File app\vphone.ps1 [-VM <folder>] [-Qmp 4455]
param(
    [string]$VM   = (Join-Path $PSScriptRoot '..\_work\vm-ios27'),
    [string]$Qemu = (Join-Path $PSScriptRoot '..\_work\qemu-vphone\build\qemu-system-aarch64.exe'),
    [string]$Dlls = 'D:\msys64\clang64\bin',
    [int]$Smp = 8, [string]$Mem = '8G', [int]$Qmp = 4455, [switch]$Console,
    [string]$BiosDir = (Join-Path $PSScriptRoot "../_work/qemu-vphone/pc-bios"),
    [int]$Vsock = 4456, [switch]$Stop, [switch]$NoBar, [string[]]$Extra = @(),
    # -Gui: started from a shortcut, so report through dialogs instead of a console.
    # -ChooseVM: ask for the VM folder again (installed copy only).
    [switch]$Gui, [switch]$ChooseVM
)
$ErrorActionPreference = 'Stop'
function Show-Note([string]$Text, [string]$Icon = 'Information') {
    Add-Type -AssemblyName System.Windows.Forms
    [void][Windows.Forms.MessageBox]::Show($Text, 'vphone-windows', 'OK', $Icon)
}
trap { if ($Gui) { Show-Note "$_" 'Error' }; break }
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
            Add-Type -AssemblyName System.Windows.Forms
            $dlg = New-Object Windows.Forms.FolderBrowserDialog
            $dlg.Description = 'Choose your vphone VM folder: the one with Disk.img, nvram.bin, ecid and config.plist. iOS is not included; README.txt explains how to make this folder.'
            $dlg.ShowNewFolderButton = $false
            if ($dlg.ShowDialog() -ne 'OK') { exit 1 }
            $VM = $dlg.SelectedPath
        }
    }
    [void](New-Item -ItemType Directory -Force -Path (Split-Path $saved -Parent))
    Set-Content -LiteralPath $saved -Value $VM -Encoding UTF8
    if ($ChooseVM) { exit 0 }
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
$env:REIMS_VGPU_WINDOW = '1'; $env:REIMS_VGPU_WINDOW_TITLE = 'vphone-windows'
$env:Path = "$Dlls;$env:Path"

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
if ($Vsock -gt 0 -and -not $NoBar) {
    # Waits for iOS, sets its clock, unlocks it and shows the Home/Lock/Volume bar.
    Start-Process powershell -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass',
        '-File', "`"$ctl`"", '-Attend', '-Port', $Vsock, '-QemuPid', $p.Id)
}
if ($Gui) {
    Show-Note "iOS is booting. The iPhone window appears in about a minute, and the button bar a little after that.`n`nTo turn it off, use Shut down on the button bar."
} else {
    "vphone-windows started (pid $($p.Id)); the iPhone window appears in about a minute."
    "Stop it with: vphone.cmd -Stop"
}
