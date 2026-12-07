# vphone-ctl: talk to vphoned (the control daemon inside iOS) from Windows.
#
#   vphone-ctl.ps1 -Button home|power|wake|volume-up|volume-down|mute
#   vphone-ctl.ps1 -Unlock
#   vphone-ctl.ps1 -Clock            set the guest clock from this PC
#   vphone-ctl.ps1 -Stop             shut iOS down cleanly; QEMU exits by itself
#   vphone-ctl.ps1 -Install App.ipa [-Launch bundle.id]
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
    [string]$Install, [string]$Launch, [string]$Screenshot, [string]$Rpc, [string]$Params = '{}',
    [switch]$Attend, [switch]$Bar, [int]$QemuPid = 0, [string]$DropFile, [string]$VM
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'vphone-transfer-ui.ps1')

function Format-VphonedError([string]$Message) {
    if ($Message -match 'force_required') {
        return "$Message`nThis action requires confirmation. Confirm the action before repeating the RPC with force: true; it has not been retried automatically."
    }
    return $Message
}

function Get-InstallFailure([string]$Text) {
    $Text = ($Text -replace '(?m)^Uploaded \d+ / \d+ bytes\s*', '').Trim()
    $plain = $Text
    $first = $Text.IndexOf('{'); $last = $Text.LastIndexOf('}')
    if ($first -ge 0 -and $last -gt $first) {
        try {
            $errorObject = $Text.Substring($first, $last - $first + 1) | ConvertFrom-Json
            if ($errorObject.error) { $errorObject = $errorObject.error }
            if ($errorObject.code -or $errorObject.message) {
                $plain = "$($errorObject.code): $($errorObject.message)".Trim(':', ' ')
            }
        } catch {}
    }
    if ($plain -match 'encrypt|FairPlay|DRM') { return 'This app is encrypted and cannot be installed.' }
    if ($plain -match 'not.*\.ipa|expected.*\.ipa|invalid.ipa|invalid.*archive') { return 'Choose a valid .ipa app file.' }
    if ($plain -match 'timed? ?out|timeout') { return 'The phone took too long to respond; try again.' }
    if ($plain -match 'refused|not.ready|not up yet|did not accept|unreachable|not connected|no connection') { return 'The phone is not ready; wait for iOS to start and try again.' }
    if (-not $plain) { return 'The installer exited without a result.' }
    $line = ($plain -split '\r?\n')[0].Trim()
    if ($line.Length -gt 160) { $line = $line.Substring(0, 157) + '...' }
    return $line
}

function Invoke-VphonedHttp([string]$Method, [string]$Path, [string]$Body, [int]$TimeoutMs = 40000, [string]$Upload) {
    $c = New-Object Net.Sockets.TcpClient
    $file = $null; $ms = $null
    try {
        $c.NoDelay = $true
        $pending = $c.BeginConnect('127.0.0.1', $Port, $null, $null)
        try {
            if (-not $pending.AsyncWaitHandle.WaitOne($TimeoutMs)) { throw 'connection timed out' }
            $c.EndConnect($pending)
        } finally { $pending.AsyncWaitHandle.Close() }
        $s = $c.GetStream(); $s.ReadTimeout = $TimeoutMs; $s.WriteTimeout = $TimeoutMs
        $hello = [Text.Encoding]::ASCII.GetBytes("CONNECT 1339`n")
        $s.Write($hello, 0, $hello.Length)
        $line = New-Object Text.StringBuilder
        while ($true) {
            $b = $s.ReadByte()
            if ($b -lt 0) { throw 'the guest did not accept the connection (vphoned not up yet?)' }
            if ($b -eq 10) { break }
            [void]$line.Append([char]$b)
            if ($line.Length -gt 65536) { throw 'bridge reply too large' }
        }
        if (-not $line.ToString().StartsWith('OK')) { throw "bridge said: $line" }
        $head = "$Method $Path HTTP/1.1`r`nHost: localhost`r`nConnection: close`r`n"
        $data = [byte[]]@()
        if ($Upload) {
            $file = [IO.File]::OpenRead($Upload)
            $head += "Content-Type: application/octet-stream`r`nContent-Length: $($file.Length)`r`n"
        } elseif ($Body) {
            $data = [Text.Encoding]::UTF8.GetBytes($Body)
            $head += "Content-Type: application/json`r`nContent-Length: $($data.Length)`r`n"
        }
        $req = [Text.Encoding]::ASCII.GetBytes($head + "`r`n")
        $s.Write($req, 0, $req.Length)
        # Never half-close: vphoned drops a connection whose write side is shut.
        if ($file) {
            $buf = New-Object byte[] (1024 * 1024)
            $sent = [long]0; $last = [Diagnostics.Stopwatch]::StartNew()
            while ($sent -lt $file.Length) {
                $n = $file.Read($buf, 0, [int][math]::Min($buf.Length, $file.Length - $sent))
                if ($n -le 0) { throw 'upload file changed while reading' }
                $s.Write($buf, 0, $n); $sent += $n
                if ($last.ElapsedMilliseconds -ge 1000) {
                    [Console]::Error.WriteLine("Uploaded $sent / $($file.Length) bytes"); $last.Restart()
                }
            }
            [Console]::Error.WriteLine("Uploaded $sent / $($file.Length) bytes")
        } elseif ($data.Length) { $s.Write($data, 0, $data.Length) }
        $head = New-Object Text.StringBuilder
        while (-not $head.ToString().EndsWith("`r`n`r`n")) {
            $b = $s.ReadByte()
            if ($b -lt 0) { throw 'incomplete HTTP headers' }
            [void]$head.Append([char]$b)
            if ($head.Length -gt 65536) { throw 'HTTP headers too large' }
        }
        $headers = $head.ToString()
        if ($headers -notmatch '^HTTP/1\.[01] (\d{3})') { throw 'invalid HTTP reply' }
        $status = [int]$Matches[1]
        $lengths = [regex]::Matches($headers, '(?im)^Content-Length:\s*(\d+)\s*\r$')
        if ($lengths.Count -ne 1) { throw 'missing or invalid Content-Length' }
        $left = [long]$lengths[0].Groups[1].Value
        $ms = New-Object IO.MemoryStream
        $buf = New-Object byte[] 65536
        while ($left -gt 0) {
            $n = $s.Read($buf, 0, [int][math]::Min($buf.Length, $left))
            if ($n -le 0) { throw 'incomplete HTTP body' }
            $ms.Write($buf, 0, $n); $left -= $n
        }
        $text = [Text.Encoding]::UTF8.GetString($ms.ToArray())
        if ($status -lt 200 -or $status -ge 300) { throw (Format-VphonedError "HTTP ${status}: $text") }
        return $text
    } finally {
        if ($file) { $file.Dispose() }
        if ($ms) { $ms.Dispose() }
        $c.Close()
    }
}
function Invoke-Vphoned([string]$Name, $Arguments = @{}, [int]$TimeoutMs = 40000) {
    $body = @{ method = $Name; params = $Arguments; id = 1 } | ConvertTo-Json -Depth 8 -Compress
    $r = Invoke-VphonedHttp 'POST' '/v1/rpc' $body $TimeoutMs | ConvertFrom-Json
    if ($r.PSObject.Properties['error']) { throw (Format-VphonedError "${Name}: $($r.error | ConvertTo-Json -Depth 20 -Compress)") }
    if ($r.PSObject.Properties['result']) { return $r.result }
    return $r
}

function Install-VphoneApp([string]$Path, [string]$Launch) {
    $full = (Get-Item -LiteralPath $Path).FullName
    if ([IO.Path]::GetExtension($full) -ine '.ipa') { throw 'expected an .ipa file' }
    $guest = '/var/root/Library/Caches/' + [IO.Path]::GetFileName($full)
    $url = '/v1/files/content?path=' + [Uri]::EscapeDataString($guest)
    [void](Invoke-VphonedHttp 'PUT' $url $null 120000 $full)
    Invoke-Vphoned 'apps.install' @{ path = $guest } 600000
    if ($Launch) {
        # iOS refuses to open an app while the phone is locked, and it locks itself when idle.
        try { [void](Invoke-Vphoned 'screen.unlock' @{} 8000); Start-Sleep -Seconds 2 } catch {}
        try { Invoke-Vphoned 'apps.launch' @{ bundle_id = $Launch } }
        catch { "Installed, but could not open it: $($_.Exception.Message)" }
    }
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

function Show-VphoneApps($Owner) {
    $rows = New-Object Collections.ArrayList
    $arguments = @{}; $seen = @{}; $pagingNote = ''
    for ($page = 0; $page -lt 10; $page++) {
        $r = Invoke-Vphoned 'apps.list' $arguments 5000
        $batch = $r
        if ($null -ne $r) {
            foreach ($key in @('apps', 'applications', 'items')) {
                if ($r.PSObject.Properties[$key]) { $batch = $r.$key; break }
            }
        }
        foreach ($app in @($batch)) {
            if ($null -eq $app -or -not $app.bundle_id -or $seen.ContainsKey($app.bundle_id)) { continue }
            $seen[$app.bundle_id] = $true
            $path = [string]$app.bundle_path
            if (-not $path) { $path = [string]$app.path }
            $system = $path -cnotmatch '^/(private/)?var/containers/Bundle/Application/'
            $app | Add-Member -NotePropertyName vphone_system -NotePropertyValue $system -Force
            [void]$rows.Add($app)
        }
        $cursor = $r.next_cursor
        if (-not $cursor) {
            if ($r.truncated) { $pagingNote = 'The app list is incomplete: the daemon returned no next_cursor.' }
            break
        }
        $arguments = @{ cursor = $cursor }
        if ($page -eq 9) { $pagingNote = 'The app list is incomplete: stopped after 10 pages.' }
    }
    $sorted = @($rows | Sort-Object vphone_system, name, bundle_id)
    $rows.Clear(); $rows.AddRange($sorted)
    $d = New-Object Windows.Forms.Form
    $d.Text = 'Apps'; $d.Size = New-Object Drawing.Size(520, 440); $d.StartPosition = 'CenterParent'
    $list = New-Object Windows.Forms.ListBox
    $list.Dock = 'Fill'; $list.DisplayMember = 'bundle_id'
    $detail = New-Object Windows.Forms.TextBox
    $detail.Dock = 'Bottom'; $detail.Height = 140; $detail.Multiline = $true; $detail.ReadOnly = $true; $detail.ScrollBars = 'Both'
    $buttons = New-Object Windows.Forms.FlowLayoutPanel
    $buttons.Dock = 'Bottom'; $buttons.Height = 40
    $open = New-Object Windows.Forms.Button; $open.Text = 'Open'
    $remove = New-Object Windows.Forms.Button; $remove.Text = 'Remove'
    $showSystem = New-Object Windows.Forms.CheckBox
    $showSystem.Text = 'Show system apps'; $showSystem.AutoSize = $true
    $refresh = {
        $list.Items.Clear()
        foreach ($app in $rows) {
            if ($showSystem.Checked -or -not $app.vphone_system) { [void]$list.Items.Add($app) }
        }
    }.GetNewClosure()
    $showSystem.Add_CheckedChanged($refresh)
    & $refresh
    $detail.Text = if ($pagingNote) { $pagingNote } else { 'User-installed apps. Select an app for details.' }
    if ($pagingNote) { $d.Text += ' (incomplete list)' }
    $list.Add_SelectedIndexChanged({
        $detail.Text = $list.SelectedItem | ConvertTo-Json -Depth 20
    }.GetNewClosure())
    $open.Add_Click({
        if (-not $list.SelectedItem) { return }
        try { [void](Invoke-Vphoned 'screen.unlock' @{} 5000) } catch {}
        try { $detail.Text = Invoke-Vphoned 'apps.launch' @{ bundle_id = $list.SelectedItem.bundle_id } 5000 | ConvertTo-Json -Depth 20 }
        catch { $detail.Text = $_.Exception.Message }
    }.GetNewClosure())
    $remove.Add_Click({
        $app = $list.SelectedItem
        if (-not $app) { return }
        if ([Windows.Forms.MessageBox]::Show($d, "Remove $($app.bundle_id)?", 'Remove app', 'YesNo', 'Question') -ne 'Yes') { return }
        try {
            $result = Invoke-Vphoned 'apps.uninstall' @{ bundle_id = $app.bundle_id; force = $true } 5000
            $rows.Remove($app)
            $list.Items.Remove($app)
            $detail.Text = $result | ConvertTo-Json -Depth 20
        } catch { $detail.Text = $_.Exception.Message }
    }.GetNewClosure())
    [void]$buttons.Controls.Add($open); [void]$buttons.Controls.Add($remove)
    [void]$buttons.Controls.Add($showSystem)
    $d.Controls.Add($list); $d.Controls.Add($detail); $d.Controls.Add($buttons)
    try { [void]$d.ShowDialog($Owner) } finally { $d.Dispose() }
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
        try {
            $r = & $what
            if ($r -is [string]) { $state.Text = $r } elseif ($done) { $state.Text = $done }
        } catch { $state.Text = "Did not work: $_" }
    }.GetNewClosure()
    $st.install = $null
    $installScript = $PSCommandPath; $installPort = $Port
    $startInstall = {
        param([string]$path)
        if ($st.install) { $state.Text = 'Only one install at a time'; return }
        if (-not $st.ready) { $state.Text = 'iOS is still starting'; return }
        $out = $null; $err = $null
        try {
            $full = (Get-Item -LiteralPath $path).FullName
            if ([IO.Path]::GetExtension($full) -ine '.ipa') { throw 'expected an .ipa file' }
            $out = [IO.Path]::GetTempFileName(); $err = [IO.Path]::GetTempFileName()
            $installArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$installScript`"", '-Port', "$installPort", '-Install', "`"$full`"")
            $process = Start-Process powershell -WindowStyle Hidden -ArgumentList $installArgs -RedirectStandardOutput $out -RedirectStandardError $err -PassThru
            # Windows PowerShell only reports ExitCode later if the handle was taken while the process was alive.
            [void]$process.Handle
            $st.install = @{ process = $process; output = $out; error = $err; name = [IO.Path]::GetFileNameWithoutExtension($full) }
            $state.Text = "Installing $([IO.Path]::GetFileName($full))..."
        } catch {
            $state.Text = 'Install failed: ' + (Get-InstallFailure $_.Exception.Message)
            foreach ($temp in @($out, $err)) { if ($temp) { Remove-Item -LiteralPath $temp -ErrorAction SilentlyContinue } }
        }
    }.GetNewClosure()
    $chooseInstall = {
        if ($st.install) { $state.Text = 'Only one install at a time'; return }
        $dialog = New-Object Windows.Forms.OpenFileDialog
        $dialog.Filter = 'iOS apps (*.ipa)|*.ipa'; $dialog.Title = 'Install app'
        $go = $startInstall
        try { if ($dialog.ShowDialog($f) -eq 'OK') { & $go $dialog.FileName } }
        finally { $dialog.Dispose() }
    }.GetNewClosure()
    $f.AllowDrop = $true; $view.AllowDrop = $true
    $dragEnter = {
        param($sender, $e)
        $e.Effect = 'None'
        if ($e.Data.GetDataPresent([Windows.Forms.DataFormats]::FileDrop)) {
            $paths = @($e.Data.GetData([Windows.Forms.DataFormats]::FileDrop))
            if ($paths.Count -eq 1 -and [IO.Path]::GetExtension($paths[0]) -ieq '.ipa') { $e.Effect = 'Copy' }
        }
    }
    $dragDrop = {
        param($sender, $e)
        if ($e.Data.GetDataPresent([Windows.Forms.DataFormats]::FileDrop)) {
            $paths = @($e.Data.GetData([Windows.Forms.DataFormats]::FileDrop))
            if ($paths.Count -eq 1 -and [IO.Path]::GetExtension($paths[0]) -ieq '.ipa') { & $startInstall $paths[0] }
        }
    }.GetNewClosure()
    $f.Add_DragEnter($dragEnter); $f.Add_DragDrop($dragDrop)
    $view.Add_DragEnter($dragEnter); $view.Add_DragDrop($dragDrop)
    $dropTimer = New-Object Windows.Forms.Timer
    $dropTimer.Interval = 500
    $dropTimer.Add_Tick({
        if (-not $DropFile -or -not [IO.File]::Exists($DropFile)) { return }
        try {
            $path = [IO.File]::ReadAllText($DropFile, [Text.Encoding]::UTF8)
            [IO.File]::Delete($DropFile)
        } catch { return }
        if ($path) { & $startInstall $path }
    }.GetNewClosure())
    if ($DropFile) { $dropTimer.Start() }
    $f.Add_FormClosed({ $dropTimer.Stop(); $dropTimer.Dispose() }.GetNewClosure())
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
    [void](& $item $mPhone '&Install app...' ($K::Control -bor $K::I) { & $chooseInstall }.GetNewClosure() $null)
    [void](& $item $mPhone '&Apps...' $null { Show-VphoneApps $f }.GetNewClosure() 'Ready')
    [void]$mPhone.DropDownItems.Add((New-Object Windows.Forms.ToolStripSeparator))
    [void](& $item $mPhone '&Home' ($K::Control -bor $K::H) {
        $locked = (Invoke-Vphoned 'notify.state' @{ name = 'com.apple.springboard.lockstate' }).state
        if ($locked) { [void](Invoke-Vphoned 'screen.unlock') } else { [void](Invoke-Vphoned 'input.button' @{ name = 'home' }) }
    } 'Home')
    [void](& $item $mPhone '&Lock / Wake' ($K::Control -bor $K::L) {
        $off = (Invoke-Vphoned 'notify.state' @{ name = 'com.apple.springboard.hasBlankedScreen' }).state
        [void](Invoke-Vphoned 'input.button' @{ name = $(if ($off) { 'wake' } else { 'power' }) })
    } 'Lock / Wake')
    # The daemon's own auto-lock call does not take here. Writing the setting and restarting profiled does.
    $autoLock = {
        param([int]$seconds)
        [void](Invoke-Vphoned 'files.plist_set' @{ path = '/var/mobile/Library/UserConfigurationProfiles/UserSettings.plist'; key = 'restrictedValue'
            value = @{ maxInactivity = @{ rangeMinimum = $seconds; value = $seconds } } })
        # iOS keeps the old value until profiled starts again, so restart it. Only on a phone that has
        # settled: done right after the setup assistant was skipped, the phone stopped answering.
        try { [void](Invoke-Vphoned 'services.kickstart' @{ label = 'com.apple.managedconfiguration.profiled'; kill = $true; force = $true } 20000) }
        catch { throw 'Auto-lock was saved and takes effect from the next start' }
    }
    $mAutoLock = New-Object Windows.Forms.ToolStripMenuItem('&Auto-lock')
    [void](& $item $mAutoLock '&Never' $null { & $autoLock 2147483647 }.GetNewClosure() 'Auto-lock: never')
    [void](& $item $mAutoLock 'After &2 minutes' $null { & $autoLock 120 }.GetNewClosure() 'Auto-lock: 2 minutes')
    [void](& $item $mAutoLock 'After &5 minutes' $null { & $autoLock 300 }.GetNewClosure() 'Auto-lock: 5 minutes')
    [void]$mPhone.DropDownItems.Add($mAutoLock)
    # vphoned's service profile: "trimmed" turns off about 137 background daemons a virtual phone
    # has no use for. Weather stays, and so does the one daemon whose absence makes iOS 27 spin.
    $services = {
        param([string]$profile)
        $r = Invoke-Vphoned 'services.profile.apply' @{ profile = $profile; allow = @('com.apple.generativeexperiencesd', 'com.apple.weatherd'); force = $true } 180000
        if (@($r.failed | Where-Object { $_ }).Count) { throw "$(@($r.failed).Count) services could not be changed" }
    }
    $mServices = New-Object Windows.Forms.ToolStripMenuItem('&Background services')
    [void](& $item $mServices '&Fewer (no Siri, Wallet, Find My, App Store...)' $null { & $services 'trimmed' }.GetNewClosure() 'Background services: fewer, from the next start')
    [void](& $item $mServices '&All' $null { & $services 'none' }.GetNewClosure() 'Background services: all, from the next start')
    [void]$mPhone.DropDownItems.Add($mServices)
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
    $exportPhone = New-Object Windows.Forms.ToolStripMenuItem; $exportPhone.Text = 'Export phone...'
    $exportPhone.Enabled = [bool]$VM
    $exportPhone.Add_Click({
        if ($st.closing) { return }
        if (-not $st.ready) { $state.Text = 'Wait until iOS has started before exporting.'; return }
        if ([Windows.Forms.MessageBox]::Show($f, 'The phone will be shut down first, then exported to a ZIP file.', 'Export phone', 'OKCancel', 'Information') -ne 'OK') { return }
        $save = New-Object Windows.Forms.SaveFileDialog; $save.Filter = 'Exported phone (*.zip)|*.zip'; $save.OverwritePrompt = $false
        try {
            if ($save.ShowDialog($f) -ne 'OK') { return }
            if (Test-Path -LiteralPath $save.FileName) { throw 'Choose a new ZIP file; an existing archive will not be overwritten.' }
            $st.export = $save.FileName; $st.closing = $true; $state.Text = 'Shutting down before export...'
            try { [void](Invoke-Vphoned 'system.shutdown' @{ force = $true }) }
            catch { $st.export = $null; $st.closing = $false; throw }
        } catch { $state.Text = $_.Exception.Message } finally { $save.Dispose() }
    }.GetNewClosure())
    [void]$mPhone.DropDownItems.Add($exportPhone)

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
        if ($st.pid -and -not (Get-Process -Id $st.pid -ErrorAction SilentlyContinue)) {
            $st.closing = 'now'
            if ($st.export) {
                $file = $st.export; $st.export = $null
                $t.Stop()
                [void](Show-PhoneTransfer $f 'Export' $VM $file)
            }
            $f.Close(); return
        }
        if ($st.install -and -not $st.install.process.HasExited) {
            try {
                $tail = Get-Content -LiteralPath $st.install.error -Tail 20
                $uploads = [regex]::Matches(($tail -join "`n"), 'Uploaded (\d+) / (\d+) bytes')
                if ($uploads.Count) {
                    $last = $uploads[$uploads.Count - 1]
                    $sent = [double]$last.Groups[1].Value; $total = [double]$last.Groups[2].Value
                    if ($sent -ge $total) { $state.Text = "Installing $($st.install.name): signing and installing..." }
                    elseif ($total -gt 0) { $state.Text = "Installing $($st.install.name): uploading $([int][math]::Floor(100 * $sent / $total))%" }
                }
            } catch {}
        }
        if ($st.install -and $st.install.process.HasExited) {
            $job = $st.install; $st.install = $null
            try {
                if ($job.process.ExitCode -eq 0) { $state.Text = "Installed $($job.name)" }
                else {
                    $reason = ([string](Get-Content -LiteralPath $job.output -Raw)).Trim()
                    if (-not $reason) { $reason = ([string](Get-Content -LiteralPath $job.error -Raw)).Trim() }
                    $state.Text = 'Install failed: ' + (Get-InstallFailure $reason)
                }
            } catch { $state.Text = "Install failed: $($_.Exception.Message)" }
            finally {
                $job.process.Dispose()
                Remove-Item -LiteralPath $job.output, $job.error -ErrorAction SilentlyContinue
            }
        }
        if ($st.check -and $st.check.IsCompleted) { & $checkDone }
        if (-not $st.ready) {
            # A short timeout: this runs on the window's thread.
            try { $up = (Invoke-VphonedHttp 'GET' '/v1/health' $null 1200 | ConvertFrom-Json).status -eq 'ok' } catch { $up = $false }
            if (-not $up) { return }
            & $clock
            $st.ready = $true; $st.unlock = 10; $state.Text = 'Ready'
            # iOS kills an app that takes too long to draw its first screen. Emulated, heavy apps do, so
            # give them ten times as long. SpringBoard reads this when it next starts.
            try {
                $scale = Invoke-Vphoned 'settings.get' @{ domain = 'com.apple.springboard'; key = 'FBLaunchWatchdogScale' }
                if (-not $scale.exists) { [void](Invoke-Vphoned 'settings.set' @{ domain = 'com.apple.springboard'; key = 'FBLaunchWatchdogScale'; value = 10; type = 'float' }) }
            } catch {}
            $st.setup = 1; $st.setupTick = 0
        }
        # A new phone folder has never been started (that is left to Windows), so it shows iOS's setup
        # assistant: wait for iOS to finish preparing its data, then skip the assistant once.
        if ($st.ready -and $st.setup -eq 1) {
            $st.setupTick++
            if ($st.setupTick % 10 -eq 1) {
                try {
                    $su = Invoke-Vphoned 'setup.status' @{} 5000
                    if ($su.setup_done -or -not $su.pending) { $st.setup = 0; $st.lockCheck = 20; $st.lockTries = 3 }
                    elseif ($su.data_migration_done) {
                        [void](Invoke-Vphoned 'setup.skip' @{ force = $true } 60000)
                        $st.setup = 0; $st.unlock = 20
                        # A new phone locks after a minute and then ignores touches. iOS throws away an
                        # Auto-lock setting written now, so the next start does that (below); until
                        # then the window unlocks the phone again.
                        $st.keepAwake = $true; $state.Text = 'First start finished'
                    } else { $state.Text = 'First start: iOS is preparing its data (20 minutes or more)' }
                } catch {}
            }
        }
        if ($st.unlock -gt 0) {
            $st.unlock--
            try { if (-not (Invoke-Vphoned 'screen.unlock' @{} 5000).locked) { $st.unlock = 0 } } catch {}
        }
        # A phone on which Auto-lock was never chosen: set it to Never once iOS has settled, and look
        # again a minute later whether it stayed. A value the user chose is left alone.
        if ($st.lockCheck -gt 0) {
            $st.lockCheck--
            if ($st.lockCheck -eq 0) {
                try {
                    $us = (Invoke-Vphoned 'files.plist' @{ path = '/var/mobile/Library/UserConfigurationProfiles/UserSettings.plist' } 5000).plist
                    if ($us.restrictedValue.maxInactivity) { $st.keepAwake = $false }
                    elseif ($st.lockTries -gt 0) { $st.lockTries--; $st.lockCheck = 20; $st.keepAwake = $true; & $autoLock 2147483647 }
                } catch {}
            }
        }
        $script:ticks++
        if ($st.keepAwake -and $st.unlock -le 0 -and $script:ticks % 5 -eq 0) { $st.unlock = 1 }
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

if ($Install) {
    try { Install-VphoneApp -Path $Install -Launch $Launch | ConvertTo-Json -Depth 20; exit 0 }
    catch { $_.Exception.Message; exit 1 }
}
elseif ($Attend -or $Bar) {
    # No console here, so anything that goes wrong is written where it can be found.
    $log = Join-Path $env:TEMP 'vphone-shell.log'
    try { Show-VphoneShell -Wait:$Attend }
    catch { "$(Get-Date -Format s) $_`n$($_.ScriptStackTrace)" | Add-Content -LiteralPath $log; exit 1 }
    finally { if ($DropFile) { Remove-Item -LiteralPath $DropFile -ErrorAction SilentlyContinue } }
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
else { Get-Content $PSCommandPath -TotalCount 12 | ForEach-Object { $_ -replace '^# ?', '' } }
