# vphone-ctl: talk to vphoned (the control daemon inside iOS) from Windows.
#
#   vphone-ctl.ps1 -Button home|power|wake|volume-up|volume-down|mute
#   vphone-ctl.ps1 -Unlock
#   vphone-ctl.ps1 -Clock            set the guest clock from this PC
#   vphone-ctl.ps1 -Stop             shut iOS down cleanly; QEMU exits by itself
#   vphone-ctl.ps1 -Screenshot out.jpg
#   vphone-ctl.ps1 -Rpc method -Params '{"k":"v"}'
#   vphone-ctl.ps1 -Attend           wait for boot, sync the clock, unlock, show the button bar
#   vphone-ctl.ps1 -Bar              show only the button bar
#
# QEMU's virtio-vsock-user-pci listens on 127.0.0.1:<Port>; a connection starts
# with "CONNECT 1339`n" and then carries plain HTTP to vphoned.
param(
    [int]$Port = 4456,
    [string]$Button, [switch]$Unlock, [switch]$Clock, [switch]$Stop,
    [string]$Screenshot, [string]$Rpc, [string]$Params = '{}',
    [switch]$Attend, [switch]$Bar, [int]$QemuPid = 0
)
$ErrorActionPreference = 'Stop'

function Invoke-VphonedHttp([string]$Method, [string]$Path, [string]$Body, [int]$TimeoutMs = 40000) {
    $c = New-Object Net.Sockets.TcpClient
    $c.NoDelay = $true
    $c.Connect('127.0.0.1', $Port)
    try {
        $s = $c.GetStream(); $s.ReadTimeout = $TimeoutMs; $s.WriteTimeout = $TimeoutMs
        $hello = [Text.Encoding]::ASCII.GetBytes("CONNECT 1339`n")
        $s.Write($hello, 0, $hello.Length)
        $line = New-Object Text.StringBuilder
        while ($true) {
            $b = $s.ReadByte()
            if ($b -lt 0) { throw 'the guest did not accept the connection (vphoned not up yet?)' }
            if ($b -eq 10) { break }
            [void]$line.Append([char]$b)
        }
        if (-not $line.ToString().StartsWith('OK')) { throw "bridge said: $line" }
        $head = "$Method $Path HTTP/1.1`r`nHost: localhost`r`nConnection: close`r`n"
        $data = [byte[]]@()
        if ($Body) {
            $data = [Text.Encoding]::UTF8.GetBytes($Body)
            $head += "Content-Type: application/json`r`nContent-Length: $($data.Length)`r`n"
        }
        # One write, and no half-close: vphoned drops a connection whose write side is shut.
        $req = [Text.Encoding]::ASCII.GetBytes($head + "`r`n") + $data
        $s.Write($req, 0, $req.Length)
        $ms = New-Object IO.MemoryStream
        $buf = New-Object byte[] 65536
        while ($true) {
            try { $n = $s.Read($buf, 0, $buf.Length) } catch [IO.IOException] { if ($ms.Length) { break } else { throw } }
            if ($n -le 0) { break }
            $ms.Write($buf, 0, $n)
        }
        $text = [Text.Encoding]::UTF8.GetString($ms.ToArray())
        $i = $text.IndexOf("`r`n`r`n")
        if ($i -lt 0) { throw 'no HTTP reply' }
        return $text.Substring($i + 4)
    } finally { $c.Close() }
}

function Invoke-Vphoned([string]$Name, $Arguments = @{}, [int]$TimeoutMs = 40000) {
    $body = @{ method = $Name; params = $Arguments; id = 1 } | ConvertTo-Json -Depth 8 -Compress
    $r = Invoke-VphonedHttp 'POST' '/v1/rpc' $body $TimeoutMs | ConvertFrom-Json
    if ($r.error) { throw "${Name}: $($r.error.message)" }
    return $r.result
}

function Test-VphonedReady {
    try { return ((Invoke-VphonedHttp 'GET' '/v1/health' $null 8000 | ConvertFrom-Json).status -eq 'ok') } catch { return $false }
}

function Save-VphoneScreenshot([string]$Path) {
    $r = Invoke-Vphoned 'screen.screenshot'
    [IO.File]::WriteAllBytes($Path, [Convert]::FromBase64String($r.data))
}

function Sync-VphoneClock {
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() / 1000.0
    Invoke-Vphoned 'time.clock' @{ time = $now }
}

function Show-VphoneBar {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    [Windows.Forms.Application]::EnableVisualStyles()
    $f = New-Object Windows.Forms.Form
    $f.Text = 'vphone'; $f.FormBorderStyle = 'FixedToolWindow'; $f.TopMost = $true
    $f.StartPosition = 'Manual'; $f.ShowInTaskbar = $false
    $f.ClientSize = New-Object Drawing.Size(96, 300)
    $wa = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $f.Location = New-Object Drawing.Point(($wa.Right - 140), ($wa.Top + 120))
    $status = New-Object Windows.Forms.Label
    $status.SetBounds(4, 276, 88, 20); $status.Font = New-Object Drawing.Font('Segoe UI', 7.5)
    $f.Controls.Add($status)
    $run = {
        param($what)
        try { & $what; $status.Text = '' } catch { $status.Text = 'not ready' }
    }
    $y = 6
    $add = {
        param($text, $action)
        $b = New-Object Windows.Forms.Button
        $b.Text = $text; $b.SetBounds(6, $script:y, 84, 30); $b.Tag = $action
        $b.Add_Click({ & $run $this.Tag }.GetNewClosure())
        $f.Controls.Add($b); $script:y += 34
    }
    $script:y = $y
    & $add 'Home' {
        $locked = (Invoke-Vphoned 'notify.state' @{ name = 'com.apple.springboard.lockstate' }).state
        if ($locked) { [void](Invoke-Vphoned 'screen.unlock') } else { [void](Invoke-Vphoned 'input.button' @{ name = 'home' }) }
    }
    & $add 'Lock / Wake' {
        $off = (Invoke-Vphoned 'notify.state' @{ name = 'com.apple.springboard.hasBlankedScreen' }).state
        [void](Invoke-Vphoned 'input.button' @{ name = $(if ($off) { 'wake' } else { 'power' }) })
    }
    & $add 'Volume +' { [void](Invoke-Vphoned 'input.button' @{ name = 'volume-up' }) }
    & $add 'Volume -' { [void](Invoke-Vphoned 'input.button' @{ name = 'volume-down' }) }
    & $add 'Mute' { [void](Invoke-Vphoned 'input.button' @{ name = 'mute' }) }
    & $add 'Screenshot' {
        $dir = Join-Path ([Environment]::GetFolderPath('MyPictures')) 'vphone'
        [void](New-Item -ItemType Directory -Force $dir)
        Save-VphoneScreenshot (Join-Path $dir ("vphone-{0:yyyyMMdd-HHmmss}.jpg" -f (Get-Date)))
    }
    & $add 'Shut down' {
        if ([Windows.Forms.MessageBox]::Show('Shut iOS down?', 'vphone', 'OKCancel') -eq 'OK') {
            [void](Invoke-Vphoned 'system.shutdown' @{ force = $true })
        }
    }
    # Keep the guest clock right, and close the bar when QEMU goes away.
    $t = New-Object Windows.Forms.Timer
    $t.Interval = 3000; $script:ticks = 0
    $t.Add_Tick({
        if ($QemuPid -and -not (Get-Process -Id $QemuPid -ErrorAction SilentlyContinue)) { $f.Close(); return }
        $script:ticks++
        if ($script:ticks % 20 -eq 0) { try { [void](Sync-VphoneClock) } catch {} }
    }.GetNewClosure())
    $t.Start()
    [Windows.Forms.Application]::Run($f)
}

if ($Attend) {
    $deadline = (Get-Date).AddMinutes(10)
    while (-not (Test-VphonedReady)) {
        if ((Get-Date) -gt $deadline) { exit 1 }
        if ($QemuPid -and -not (Get-Process -Id $QemuPid -ErrorAction SilentlyContinue)) { exit 1 }
        Start-Sleep -Seconds 3
    }
    try { [void](Sync-VphoneClock) } catch {}
    for ($i = 0; $i -lt 10; $i++) {
        try { if (-not (Invoke-Vphoned 'screen.unlock').locked) { break } } catch {}
        Start-Sleep -Seconds 2
    }
    Show-VphoneBar
}
elseif ($Bar) { Show-VphoneBar }
elseif ($Button) { Invoke-Vphoned 'input.button' @{ name = $Button } | ConvertTo-Json -Compress }
elseif ($Unlock) { Invoke-Vphoned 'screen.unlock' | ConvertTo-Json -Compress }
elseif ($Clock) { Sync-VphoneClock | ConvertTo-Json -Compress }
elseif ($Screenshot) { Save-VphoneScreenshot $Screenshot; "saved $Screenshot" }
elseif ($Rpc) {
    $p = @{}; ($Params | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $p[$_.Name] = $_.Value }
    Invoke-Vphoned $Rpc $p | ConvertTo-Json -Depth 8
}
elseif ($Stop) {
    $q = Get-Process qemu-system-aarch64 -ErrorAction SilentlyContinue
    if (-not $q) { 'vphone is not running.'; exit 0 }
    try { [void](Invoke-Vphoned 'system.shutdown' @{ force = $true }) }
    catch { "Could not reach iOS ($($_.Exception.Message)); it may still be booting. Nothing was stopped."; exit 1 }
    'iOS is shutting down...'
    if ($q.WaitForExit(90000)) { 'vphone stopped.' } else { 'Still running after 90 s; close it with: taskkill /IM qemu-system-aarch64.exe /F'; exit 1 }
}
else { Get-Content $PSCommandPath -TotalCount 11 | ForEach-Object { $_ -replace '^# ?', '' } }
