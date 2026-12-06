# vphone-ctl: talk to vphoned (the control daemon inside iOS) from Windows.
#
#   vphone-ctl.ps1 -Button home|power|wake|volume-up|volume-down|mute
#   vphone-ctl.ps1 -Unlock
#   vphone-ctl.ps1 -Clock            set the guest clock from this PC
#   vphone-ctl.ps1 -Stop             shut iOS down cleanly; QEMU exits by itself
#   vphone-ctl.ps1 -Screenshot out.jpg
#   vphone-ctl.ps1 -Rpc method -Params '{"k":"v"}'
#   vphone-ctl.ps1 -Attend           the phone's window: menu bar, picture, status bar; waits for
#                                    boot, then syncs the clock and unlocks
#   vphone-ctl.ps1 -Bar              the same window for a phone that is already running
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

function Show-VphoneShell([switch]$Wait) {
    # One window for the phone: a menu bar on top, the iPhone picture in the middle, a status bar
    # below. The picture is QEMU's own window, with its frame taken off, owned by this one and
    # kept exactly over the middle area; the graphics library scales the picture to whatever
    # size that window has. It stays a window of its own (not a child) so that neither process
    # ever waits on the other.
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    Add-Type -Namespace VPhone -Name Win -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string id);
[DllImport("user32.dll", EntryPoint = "SendMessageW")] public static extern IntPtr SendMessage(IntPtr h, int m, IntPtr w, IntPtr l);
[DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool repaint);
[DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr h, int cmd);
[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, uint flags);
[DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")] public static extern IntPtr GetWindowLongPtr(IntPtr h, int i);
[DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")] public static extern IntPtr SetWindowLongPtr(IntPtr h, int i, IntPtr v);
public struct RECT { public int L, T, R, B; }
'@
    [void][VPhone.Win]::SetProcessDPIAware()
    # Its own taskbar button and icon, not PowerShell's.
    [void][VPhone.Win]::SetCurrentProcessExplicitAppUserModelID('AtomSprout.vphone-windows')
    [Windows.Forms.Application]::EnableVisualStyles()

    # ready: iOS answers. unlock: unlock attempts left after boot. native: the picture's own size.
    $st = @{ phone = [IntPtr]::Zero; ready = (-not $Wait); unlock = 0; native = @(860, 1864); closing = $false; pid = $QemuPid }

    $f = New-Object Windows.Forms.Form
    $f.Text = 'vphone-windows'; $f.AutoScaleMode = 'None'; $f.StartPosition = 'Manual'
    $f.BackColor = [Drawing.Color]::Black
    $icoPath = Join-Path $PSScriptRoot 'vphone.ico'
    $icons = @()
    if (Test-Path -LiteralPath $icoPath) {
        $icons = @((New-Object Drawing.Icon($icoPath, 256, 256)), (New-Object Drawing.Icon($icoPath, 32, 32)))
        $f.Icon = $icons[1]
    }
    # The bars do not follow the display's scaling by themselves, so their fonts are set in pixels.
    $g = $f.CreateGraphics(); $k = $g.DpiX / 96.0; $g.Dispose()
    $font = New-Object Drawing.Font('Segoe UI', [single](12 * $k), [Drawing.FontStyle]::Regular, [Drawing.GraphicsUnit]::Pixel)

    $menu = New-Object Windows.Forms.MenuStrip
    $bar = New-Object Windows.Forms.StatusStrip
    $bar.SizingGrip = $false; $bar.Font = $font; $menu.Font = $font
    $bar.BackColor = [Drawing.SystemColors]::Control; $bar.ForeColor = [Drawing.SystemColors]::ControlText
    $state = New-Object Windows.Forms.ToolStripStatusLabel
    $state.Spring = $true; $state.TextAlign = 'MiddleLeft'
    $zoom = New-Object Windows.Forms.ToolStripStatusLabel
    $news = New-Object Windows.Forms.ToolStripStatusLabel
    $news.IsLink = $true; $news.Visible = $false
    $news.Add_Click({ Start-Process 'https://github.com/atomsprout/vphone-windows/releases/latest' })
    [void]$bar.Items.Add($state); [void]$bar.Items.Add($news); [void]$bar.Items.Add($zoom)

    # New-version check: one request to GitHub's public release list when the window opens (and
    # when asked from the Help menu). It sends nothing but the request itself. The answer is
    # picked up by the timer below, so a slow network never holds up the window.
    $verFile = Join-Path $PSScriptRoot 'VERSION'
    $version = if (Test-Path -LiteralPath $verFile) { (Get-Content -LiteralPath $verFile -Raw).Trim() } else { '' }
    $st.check = $null; $st.asked = $false
    $checkNow = {
        param([bool]$asked)
        if ($st.check) { return }
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $wc = New-Object Net.WebClient
            $wc.Headers['User-Agent'] = 'vphone-windows'
            $st.asked = $asked
            $st.check = $wc.DownloadStringTaskAsync('https://api.github.com/repos/atomsprout/vphone-windows/releases/latest')
        } catch { $st.check = $null }
    }.GetNewClosure()
    $checkDone = {
        $task = $st.check; $st.check = $null
        $latest = ''
        if ($task.Status -eq 'RanToCompletion') {
            try { $latest = ([string]($task.Result | ConvertFrom-Json).tag_name).TrimStart('v') } catch {}
        }
        $newer = $false
        try { $newer = $latest -and $version -and ([version]$latest -gt [version]$version) } catch {}
        if ($newer) { $news.Text = "Version $latest is available"; $news.Visible = $true }
        if ($st.asked) {
            $text = if ($newer) { "Version $latest is available. You have $version.`n`nOpen the download page?" }
                    elseif ($latest) { "You have the latest version ($version)." }
                    else { 'Could not reach GitHub to check.' }
            if ($newer) {
                if ([Windows.Forms.MessageBox]::Show($f, $text, 'vphone-windows', 'YesNo', 'Information') -eq 'Yes') {
                    Start-Process 'https://github.com/atomsprout/vphone-windows/releases/latest'
                }
            } else { [void][Windows.Forms.MessageBox]::Show($f, $text, 'vphone-windows', 'OK', 'Information') }
        }
    }.GetNewClosure()
    if ($version) { & $checkNow $false }
    $view = New-Object Windows.Forms.Panel
    $view.Dock = 'Fill'; $view.BackColor = [Drawing.Color]::Black
    $f.Controls.Add($view); $f.Controls.Add($bar); $f.Controls.Add($menu)
    $f.MainMenuStrip = $menu
    $state.Text = if ($Wait) { 'iOS is starting (about a minute)' } else { 'Ready' }

    # Run one action against iOS and say what happened in the status bar.
    $run = {
        param($what, $done)
        if (-not $st.ready) { $state.Text = 'iOS is still starting'; return }
        try { $r = & $what; $state.Text = if ($r -is [string]) { $r } else { $done } } catch { $state.Text = "Did not work: $_" }
    }.GetNewClosure()
    $phoneItems = @()
    $item = {
        param($parent, $text, $keys, $action, $done)
        $i = New-Object Windows.Forms.ToolStripMenuItem
        $i.Text = $text; $i.Tag = @($action, $done)
        if ($keys) { $i.ShortcutKeys = $keys }
        # A closure keeps only the variables of the scope it is made in, so bring $run into this one.
        $go = $run
        $i.Add_Click({ & $go $this.Tag[0] $this.Tag[1] }.GetNewClosure())
        [void]$parent.DropDownItems.Add($i)
        return $i
    }.GetNewClosure()
    $K = [Windows.Forms.Keys]
    $mPhone = New-Object Windows.Forms.ToolStripMenuItem; $mPhone.Text = '&Phone'
    [void](& $item $mPhone '&Home' ($K::Control -bor $K::H) {
        $locked = (Invoke-Vphoned 'notify.state' @{ name = 'com.apple.springboard.lockstate' }).state
        if ($locked) { [void](Invoke-Vphoned 'screen.unlock') } else { [void](Invoke-Vphoned 'input.button' @{ name = 'home' }) }
    } 'Home')
    [void](& $item $mPhone '&Lock / Wake' ($K::Control -bor $K::L) {
        $off = (Invoke-Vphoned 'notify.state' @{ name = 'com.apple.springboard.hasBlankedScreen' }).state
        [void](Invoke-Vphoned 'input.button' @{ name = $(if ($off) { 'wake' } else { 'power' }) })
    } 'Lock / Wake')
    [void]$mPhone.DropDownItems.Add((New-Object Windows.Forms.ToolStripSeparator))
    $vol = { param($name) $r = Invoke-Vphoned 'input.button' @{ name = $name }; 'Volume {0:P0}' -f [double]$r.active_volume }
    [void](& $item $mPhone 'Volume &up' ($K::Control -bor $K::Up) { & $vol 'volume-up' }.GetNewClosure() 'Volume up')
    [void](& $item $mPhone 'Volume &down' ($K::Control -bor $K::Down) { & $vol 'volume-down' }.GetNewClosure() 'Volume down')
    [void](& $item $mPhone '&Mute' ($K::Control -bor $K::M) { [void](Invoke-Vphoned 'input.button' @{ name = 'mute' }) } 'Mute switched')
    [void]$mPhone.DropDownItems.Add((New-Object Windows.Forms.ToolStripSeparator))
    [void](& $item $mPhone '&Screenshot' ($K::Control -bor $K::S) {
        $dir = Join-Path ([Environment]::GetFolderPath('MyPictures')) 'vphone'
        [void](New-Item -ItemType Directory -Force $dir)
        $file = Join-Path $dir ("vphone-{0:yyyyMMdd-HHmmss}.jpg" -f (Get-Date))
        Save-VphoneScreenshot $file
        "Saved $(Split-Path $file -Leaf) (Phone > Open screenshot folder)"
    } 'Saved')
    $shots = New-Object Windows.Forms.ToolStripMenuItem; $shots.Text = 'Open screenshot &folder'
    $shots.Add_Click({
        $dir = Join-Path ([Environment]::GetFolderPath('MyPictures')) 'vphone'
        [void](New-Item -ItemType Directory -Force $dir); Start-Process explorer.exe $dir
    })
    [void]$mPhone.DropDownItems.Add($shots)
    [void]$mPhone.DropDownItems.Add((New-Object Windows.Forms.ToolStripSeparator))
    $quit = New-Object Windows.Forms.ToolStripMenuItem; $quit.Text = 'Shut &down'
    $quit.Add_Click({ $f.Close() }.GetNewClosure())
    [void]$mPhone.DropDownItems.Add($quit)

    # Size: the window's client area is the picture plus the two bars, at the picture's shape.
    $chrome = { $menu.Height + $bar.Height }.GetNewClosure()
    $setScale = {
        param([double]$s)
        $area = [Windows.Forms.Screen]::FromControl($f).WorkingArea
        $frame = $f.Height - $f.ClientSize.Height
        $most = ($area.Height - $frame - (& $chrome)) / [double]$st.native[1]
        if ($s -le 0 -or $s -gt $most) { $s = $most }
        $f.WindowState = 'Normal'
        $f.ClientSize = New-Object Drawing.Size([int][math]::Round($st.native[0] * $s), ([int][math]::Round($st.native[1] * $s) + (& $chrome)))
        if ($f.Bottom -gt $area.Bottom) { $f.Top = [math]::Max($area.Top, $area.Bottom - $f.Height) }
        if ($f.Right -gt $area.Right) { $f.Left = [math]::Max($area.Left, $area.Right - $f.Width) }
    }.GetNewClosure()
    $mView = New-Object Windows.Forms.ToolStripMenuItem; $mView.Text = '&View'
    foreach ($z in @(@('&Actual size', 1.0, ($K::Control -bor $K::D1)), @('&75%', 0.75, ($K::Control -bor $K::D2)),
                     @('&50%', 0.5, ($K::Control -bor $K::D3)), @('&Fit to screen', 0.0, ($K::Control -bor $K::D0)))) {
        $i = New-Object Windows.Forms.ToolStripMenuItem
        $i.Text = $z[0]; $i.Tag = $z[1]; $i.ShortcutKeys = $z[2]
        $i.Add_Click({ & $setScale ([double]$this.Tag) }.GetNewClosure())
        [void]$mView.DropDownItems.Add($i)
    }

    $mHelp = New-Object Windows.Forms.ToolStripMenuItem; $mHelp.Text = '&Help'
    foreach ($h in @(@('&Website', 'https://atomsprout.com/vphone-windows/'), @('&Discord', 'https://discord.gg/eGzEaP6TzR'),
                     @('&Telegram', 'https://t.me/atomsprout'), @('Follow on &X', 'https://x.com/everettjf'), @('&Report a problem', 'https://github.com/atomsprout/vphone-windows/issues'))) {
        $i = New-Object Windows.Forms.ToolStripMenuItem
        $i.Text = $h[0]; $i.Tag = $h[1]
        $i.Add_Click({ Start-Process $this.Tag })
        [void]$mHelp.DropDownItems.Add($i)
    }
    [void]$mHelp.DropDownItems.Add((New-Object Windows.Forms.ToolStripSeparator))
    $upd = New-Object Windows.Forms.ToolStripMenuItem; $upd.Text = 'Check for &updates'
    $upd.Add_Click({ & $checkNow $true }.GetNewClosure())
    [void]$mHelp.DropDownItems.Add($upd)
    $about = New-Object Windows.Forms.ToolStripMenuItem; $about.Text = '&About'
    $about.Add_Click({
        $v = if ($version) { "Version $version" } else { 'Development copy' }
        [void][Windows.Forms.MessageBox]::Show($f, "vphone-windows`n$v`n`nA virtual iPhone in a window on Windows.`nAn AtomSprout project. It contains no Apple software.`n`nhttps://atomsprout.com/vphone-windows/", 'About vphone-windows', 'OK', 'Information')
    }.GetNewClosure())
    [void]$mHelp.DropDownItems.Add($about)
    foreach ($m in $mPhone, $mView, $mHelp) {
        [void]$menu.Items.Add($m); $m.DropDown.Font = $font
        foreach ($i in $m.DropDownItems) { $i.Font = $font }
    }

    # Start at a size that leaves some of the screen free.
    $area = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $f.ClientSize = New-Object Drawing.Size(430, 1000)
    $start = [math]::Min(1.0, ($area.Height * 0.86 - ($f.Height - $f.ClientSize.Height) - (& $chrome)) / 1864.0)
    $f.ClientSize = New-Object Drawing.Size([int](860 * $start), ([int](1864 * $start) + (& $chrome)))
    $f.Location = New-Object Drawing.Point(($area.Left + [int](($area.Width - $f.Width) / 2)), ($area.Top + [int](($area.Height - $f.Height) / 2)))

    # 0x4014: no z-order change, no activation, and do not wait for the other process.
    $place = {
        if ($st.phone -ne [IntPtr]::Zero -and $f.WindowState -ne 'Minimized') {
            $r = $view.RectangleToScreen($view.ClientRectangle)
            [void][VPhone.Win]::SetWindowPos($st.phone, [IntPtr]::Zero, $r.X, $r.Y, $r.Width, $r.Height, 0x4014)
        }
        if ($view.ClientSize.Height -gt 0) { $zoom.Text = '{0:P0}' -f ($view.ClientSize.Height / [double]$st.native[1]) }
    }.GetNewClosure()
    $view.Add_Resize($place)
    $f.Add_Move($place)
    # After a drag, bring the width back to the picture's shape so there are no black bars.
    $f.Add_ResizeEnd({
        if ($f.WindowState -ne 'Normal' -or $view.ClientSize.Height -le 0) { return }
        $w = [int][math]::Round($view.ClientSize.Height * $st.native[0] / [double]$st.native[1])
        if ([math]::Abs($w - $view.ClientSize.Width) -gt 2) { $f.ClientSize = New-Object Drawing.Size($w, $f.ClientSize.Height) }
    }.GetNewClosure())

    # Closing the window turns the phone off properly, then the window goes when QEMU has gone.
    $f.Add_FormClosing({
        param($sender, $e)
        $q = if ($st.pid) { Get-Process -Id $st.pid -ErrorAction SilentlyContinue } else { $null }
        if (-not $q -or $st.closing -eq 'now') { return }
        $e.Cancel = $true
        if ($st.closing) { return }
        if ($st.ready) {
            if ([Windows.Forms.MessageBox]::Show($f, 'Shut iOS down and close?', 'vphone-windows', 'OKCancel', 'Question') -ne 'OK') { return }
            $st.closing = $true; $state.Text = 'iOS is shutting down'
            try { [void](Invoke-Vphoned 'system.shutdown' @{ force = $true }) } catch { $state.Text = "Shut down did not work: $_"; $st.closing = $false }
        } else {
            if ([Windows.Forms.MessageBox]::Show($f, 'iOS has not finished starting. Stop it now?', 'vphone-windows', 'OKCancel', 'Warning') -ne 'OK') { return }
            $st.closing = 'now'; Stop-Process -Id $st.pid -Force -ErrorAction SilentlyContinue; $f.Close()
        }
    }.GetNewClosure())

    # Setting the clock runs in its own process, so a slow answer cannot hold up this window.
    $clockArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Port', "$Port", '-Clock')
    $clock = { Start-Process powershell -WindowStyle Hidden -ArgumentList $clockArgs }.GetNewClosure()
    $t = New-Object Windows.Forms.Timer
    $t.Interval = 3000; $script:ticks = 0
    $t.Add_Tick({
        if ($st.pid -and -not (Get-Process -Id $st.pid -ErrorAction SilentlyContinue)) { $st.closing = 'now'; $f.Close(); return }
        if ($st.check -and $st.check.IsCompleted) { & $checkDone }
        if (-not $st.ready) {
            # A short timeout: this runs on the window's thread.
            try { $up = (Invoke-VphonedHttp 'GET' '/v1/health' $null 1200 | ConvertFrom-Json).status -eq 'ok' } catch { $up = $false }
            if (-not $up) { return }
            & $clock
            $st.ready = $true; $st.unlock = 10; $state.Text = 'Ready'
        }
        if ($st.unlock -gt 0) {
            $st.unlock--
            try { if (-not (Invoke-Vphoned 'screen.unlock' @{} 5000).locked) { $st.unlock = 0 } } catch {}
        }
        $script:ticks++
        if ($script:ticks % 200 -eq 0) { & $clock }
    }.GetNewClosure())
    $t.Start()

    # Take QEMU's window in as soon as it exists.
    $adopt = New-Object Windows.Forms.Timer
    $adopt.Interval = 100
    $adopt.Add_Tick({
        if ($st.phone -ne [IntPtr]::Zero) {
            if (-not [VPhone.Win]::IsWindow($st.phone)) { $st.phone = [IntPtr]::Zero }
            return
        }
        $q = if ($st.pid) { Get-Process -Id $st.pid -ErrorAction SilentlyContinue }
             else { Get-Process qemu-system-aarch64 -ErrorAction SilentlyContinue | Select-Object -First 1 }
        if (-not $q -or $q.MainWindowHandle -eq [IntPtr]::Zero) { return }
        $st.pid = $q.Id
        $h = $q.MainWindowHandle
        $r = New-Object VPhone.Win+RECT
        if ([VPhone.Win]::GetClientRect($h, [ref]$r) -and $r.R -gt 100 -and $r.B -gt 100) { $st.native = @($r.R, $r.B) }
        # Hidden while it changes, so the taskbar drops its button: off come the caption, frame,
        # system menu and minimise / maximise boxes (0x00CF0000) and the taskbar style; on goes
        # WS_POPUP; and this window becomes its owner, which keeps it directly above this one and
        # minimises it with this one.
        [void][VPhone.Win]::ShowWindowAsync($h, 0)
        $style = [VPhone.Win]::GetWindowLongPtr($h, -16).ToInt64()
        [void][VPhone.Win]::SetWindowLongPtr($h, -16, [IntPtr](($style -band (-bnot 0x00CF0000L)) -bor 0x80000000L))
        $ex = [VPhone.Win]::GetWindowLongPtr($h, -20).ToInt64()
        [void][VPhone.Win]::SetWindowLongPtr($h, -20, [IntPtr]($ex -band (-bnot 0x00040000L)))
        [void][VPhone.Win]::SetWindowLongPtr($h, -8, $f.Handle)
        $st.phone = $h
        $r = $view.RectangleToScreen($view.ClientRectangle)
        # 0x4074: as above, plus "the frame changed" and "show".
        [void][VPhone.Win]::SetWindowPos($h, [IntPtr]::Zero, $r.X, $r.Y, $r.Width, $r.Height, 0x4074)
        & $place
    }.GetNewClosure())
    $adopt.Start()
    # A mistake in a menu action shows in the status bar instead of a crash dialog.
    [Windows.Forms.Application]::add_ThreadException({ param($sender, $e) $state.Text = "Error: $($e.Exception.Message)" }.GetNewClosure())
    # This process is started hidden, and Windows applies "hidden" to the first show of a normal
    # window. Let that first show be used up, then show the window for real.
    $f.Show()
    [void][VPhone.Win]::ShowWindowAsync($f.Handle, 5)
    if ($icons.Count) {
        [void][VPhone.Win]::SendMessage($f.Handle, 0x80, [IntPtr]1, $icons[0].Handle)
        [void][VPhone.Win]::SendMessage($f.Handle, 0x80, [IntPtr]0, $icons[1].Handle)
    }
    $f.Activate()
    [Windows.Forms.Application]::Run($f)
}

if ($Attend -or $Bar) {
    # No console here, so anything that goes wrong is written where it can be found.
    $log = Join-Path $env:TEMP 'vphone-shell.log'
    try { Show-VphoneShell -Wait:$Attend }
    catch { "$(Get-Date -Format s) $_`n$($_.ScriptStackTrace)" | Add-Content -LiteralPath $log; exit 1 }
}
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
