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
            # Stop at the declared length: the other side may keep the connection open for a
            # long time after it has answered.
            $got = [Text.Encoding]::ASCII.GetString($ms.GetBuffer(), 0, [int]$ms.Length)
            $end = $got.IndexOf("`r`n`r`n")
            if ($end -ge 0 -and $got.Substring(0, $end) -match '(?im)^Content-Length:\s*(\d+)' -and
                $ms.Length -ge $end + 4 + [int]$Matches[1]) { break }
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

function Show-VphoneBar([switch]$Wait) {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    # Work in real pixels, so the bar can be placed against the phone window on scaled displays;
    # sizes below are multiplied by $k by hand.
    Add-Type -Namespace VPhone -Name Dpi -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();'
    [void][VPhone.Dpi]::SetProcessDPIAware()
    [Windows.Forms.Application]::EnableVisualStyles()
    $f = New-Object Windows.Forms.Form
    $f.AutoScaleMode = 'None'
    $g = $f.CreateGraphics(); $k = $g.DpiX / 96.0; $g.Dispose()
    $px = { param($v) [int][math]::Round($v * $k) }
    # No frame and not always-on-top: the bar is docked to the phone window (see the dock timer).
    $f.Text = 'vphone'; $f.FormBorderStyle = 'None'; $f.TopMost = $false
    $f.StartPosition = 'Manual'; $f.ShowInTaskbar = $false
    $f.BackColor = [Drawing.Color]::FromArgb(32, 32, 36)
    $f.ClientSize = New-Object Drawing.Size((& $px 96), (& $px 268))
    $wa = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $f.Location = New-Object Drawing.Point(($wa.Right - 140), ($wa.Top + 120))
    $status = New-Object Windows.Forms.Label
    $status.SetBounds((& $px 4), (& $px 246), (& $px 88), (& $px 18)); $status.Font = New-Object Drawing.Font('Segoe UI', 7.5)
    $status.ForeColor = [Drawing.Color]::Gainsboro
    $f.Controls.Add($status)
    # ready: iOS answers. unlock: unlock attempts left after boot. icons: kept alive for the window.
    $st = @{ phone = [IntPtr]::Zero; last = ''; ready = (-not $Wait); unlock = 0; icons = @() }
    $icoPath = Join-Path $PSScriptRoot 'vphone.ico'
    if (Test-Path -LiteralPath $icoPath) {
        $st.icons = @((New-Object Drawing.Icon($icoPath, 256, 256)), (New-Object Drawing.Icon($icoPath, (& $px 16), (& $px 16))))
        $f.Icon = $st.icons[0]
    }
    $run = {
        param($what)
        try { & $what; $status.Text = '' } catch { $status.Text = 'not ready' }
    }
    $y = 6
    $add = {
        param($text, $action)
        $b = New-Object Windows.Forms.Button
        $b.Text = $text; $b.SetBounds((& $px 6), (& $px $script:y), (& $px 84), (& $px 30)); $b.Tag = $action
        $b.Font = New-Object Drawing.Font('Segoe UI', 9); $b.UseVisualStyleBackColor = $true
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
    if ($Wait) {
        # Shown from the start so it can be found; the buttons come alive when iOS answers.
        foreach ($c in $f.Controls) { if ($c -is [Windows.Forms.Button]) { $c.Enabled = $false } }
        $status.Text = 'iOS is starting'
    }
    # Setting the clock can take iOS half a minute to answer, so it runs in its own process
    # instead of holding up this window.
    $clockArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Port', "$Port", '-Clock')
    $clock = { Start-Process powershell -WindowStyle Hidden -ArgumentList $clockArgs }.GetNewClosure()
    # Wait for iOS, keep the guest clock right, and close the bar when QEMU goes away.
    $t = New-Object Windows.Forms.Timer
    $t.Interval = 3000; $script:ticks = 0
    $t.Add_Tick({
        if ($QemuPid -and -not (Get-Process -Id $QemuPid -ErrorAction SilentlyContinue)) { $f.Close(); return }
        if (-not $st.ready) {
            # A short timeout: this runs on the window's thread.
            try { $up = (Invoke-VphonedHttp 'GET' '/v1/health' $null 1200 | ConvertFrom-Json).status -eq 'ok' } catch { $up = $false }
            if (-not $up) { return }
            & $clock
            $st.ready = $true; $st.unlock = 10
            foreach ($c in $f.Controls) { $c.Enabled = $true }
            $status.Text = ''
        }
        if ($st.unlock -gt 0) {
            $st.unlock--
            try { if (-not (Invoke-Vphoned 'screen.unlock' @{} 5000).locked) { $st.unlock = 0 } } catch {}
        }
        $script:ticks++
        if ($script:ticks % 200 -eq 0) { & $clock }
    }.GetNewClosure())
    $t.Start()

    # Dock: sit against the phone window's right edge (left edge when there is no room), follow
    # it as it moves, hide with it, and stay just above it instead of above everything.
    Add-Type -Namespace VPhone -Name Win -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
[DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")] public static extern IntPtr SetWindowLongPtr(IntPtr h, int i, IntPtr v);
[DllImport("user32.dll", EntryPoint = "SendMessageW")] public static extern IntPtr SendMessage(IntPtr h, int m, IntPtr w, IntPtr l);
[DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int a, out RECT r, int size);
public struct RECT { public int L, T, R, B; }
'@
    $dock = New-Object Windows.Forms.Timer
    $dock.Interval = 50
    $dock.Add_Tick({
        if ($st.phone -eq [IntPtr]::Zero) {
            $q = if ($QemuPid) { Get-Process -Id $QemuPid -ErrorAction SilentlyContinue }
                 else { Get-Process qemu-system-aarch64 -ErrorAction SilentlyContinue | Select-Object -First 1 }
            if (-not $q -or $q.MainWindowHandle -eq [IntPtr]::Zero) { return }
            $st.phone = $q.MainWindowHandle
            # Owned by the phone window: always directly above it, minimised and restored with it.
            [void][VPhone.Win]::SetWindowLongPtr($f.Handle, -8, $st.phone)
            # Give the phone window (and so its taskbar button) our icon instead of QEMU's.
            if ($st.icons.Count) {
                [void][VPhone.Win]::SendMessage($st.phone, 0x80, [IntPtr]1, $st.icons[0].Handle)
                [void][VPhone.Win]::SendMessage($st.phone, 0x80, [IntPtr]0, $st.icons[1].Handle)
            }
        }
        $h = $st.phone
        if (-not [VPhone.Win]::IsWindowVisible($h)) { $st.phone = [IntPtr]::Zero; return }
        if ([VPhone.Win]::IsIconic($h)) { return }
        $r = New-Object VPhone.Win+RECT
        # The visible frame, without the invisible resize border GetWindowRect includes.
        if ([VPhone.Win]::DwmGetWindowAttribute($h, 9, [ref]$r, 16) -ne 0) { [void][VPhone.Win]::GetWindowRect($h, [ref]$r) }
        $key = "$($r.L),$($r.T),$($r.R),$($r.B)"
        if ($key -eq $st.last) { return }
        $st.last = $key
        $area = [Windows.Forms.Screen]::FromHandle($h).WorkingArea
        $x = $r.R + 2
        if ($x + $f.Width -gt $area.Right) {
            # No room on the right: the left side, or inside the right edge when the window is that wide.
            $x = if ($r.L - $f.Width - 2 -ge $area.Left) { $r.L - $f.Width - 2 } else { $r.R - $f.Width - (& $px 8) }
        }
        $f.Location = New-Object Drawing.Point($x, ($r.T + (& $px 32)))
    }.GetNewClosure())
    $dock.Start()
    [Windows.Forms.Application]::Run($f)
}

if ($Attend) { Show-VphoneBar -Wait }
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
