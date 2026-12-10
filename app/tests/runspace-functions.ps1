# Checks that what the window runs in its background pool can find the functions it calls, and
# runs Phone > Mute's action through that pool against a fake vphoned. No phone, no QEMU.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$source = [IO.File]::ReadAllText((Join-Path $root 'vphone-ctl.ps1'))
$tokens = $null; $errors = $null
$ast = [Management.Automation.Language.Parser]::ParseInput($source, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw "vphone-ctl.ps1 does not parse: $($errors[0].Message)" }
$failures = New-Object Collections.Generic.List[string]

# The functions the background pool is given: the string list of the foreach that fills its session state.
$loop = $ast.Find({ param($n) $n -is [Management.Automation.Language.ForEachStatementAst] -and $n.Variable.VariablePath.UserPath -eq 'name' -and $n.Body.Extent.Text -match 'SessionStateFunctionEntry' }, $true)
if (-not $loop) { throw 'The foreach that builds the background pool was not found.' }
$pool = @($loop.Condition.FindAll({ param($n) $n -is [Management.Automation.Language.StringConstantExpressionAst] }, $true) | ForEach-Object Value)
$defs = @($ast.FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] }, $true))
$names = @($defs | ForEach-Object Name)
function Commands($node) { @($node.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } | Where-Object { $_ -and ($names -contains $_) } | Sort-Object -Unique) }

# 1. Everything a pool function calls is in the pool.
foreach ($d in $defs | Where-Object { $pool -contains $_.Name }) {
    foreach ($c in Commands $d.Body) { if ($c -ne $d.Name -and $pool -notcontains $c) { $failures.Add("pool function $($d.Name) calls $c, which the pool does not have") } }
}
# 2. Every script block handed to $item, $run or $later runs in the pool, so it may call only pool functions.
$calls = $ast.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.InvocationOperator -eq 'Ampersand' -and $n.CommandElements[0].Extent.Text -in '$item', '$run', '$later' }, $true)
foreach ($call in $calls) {
    foreach ($el in $call.CommandElements | Select-Object -Skip 1) {
        if ($el -isnot [Management.Automation.Language.ScriptBlockExpressionAst]) { continue }
        foreach ($c in Commands $el.ScriptBlock) {
            if ($pool -notcontains $c) { $failures.Add("line $($call.Extent.StartLineNumber): a block run in the background calls $c, which the pool does not have") }
        }
    }
}

# 3. Phone > Mute through a real pool made from that list, against a fake vphoned.
$listener = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 0); $listener.Start()
$port = $listener.LocalEndpoint.Port
$server = [PowerShell]::Create()
[void]$server.AddScript({
    param($l, $count)
    $seen = New-Object Collections.Generic.List[string]
    for ($i = 0; $i -lt $count; $i++) {
        $c = $l.AcceptTcpClient(); $s = $c.GetStream(); $buf = New-Object byte[] 65536
        $hello = $s.Read($buf, 0, $buf.Length)
        $b = [Text.Encoding]::ASCII.GetBytes("OK 1`n"); $s.Write($b, 0, $b.Length)
        $got = ''
        while ($got -notmatch '"id"') { $n = $s.Read($buf, 0, $buf.Length); if ($n -le 0) { break }; $got += [Text.Encoding]::UTF8.GetString($buf, 0, $n) }
        $seen.Add($got.Substring($got.IndexOf('{')))
        $r = [Text.Encoding]::UTF8.GetBytes("HTTP/1.1 200 OK`r`nContent-Length: 13`r`n`r`n{""result"":{}}"); $s.Write($r, 0, $r.Length)
        $c.Close()
    }
    $seen
}).AddArgument($listener).AddArgument(2)
$done = $server.BeginInvoke()
# Define the functions here as the window has them, then give the pool the same definitions it is given there.
foreach ($d in $defs | Where-Object { $pool -contains $_.Name }) { . ([scriptblock]::Create($d.Extent.Text)) }
$iss = [Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
foreach ($name in $pool) { $iss.Commands.Add((New-Object Management.Automation.Runspaces.SessionStateFunctionEntry($name, (Get-Item "function:$name").Definition))) }
foreach ($v in @(@('Port', $port), @('ErrorActionPreference', 'Stop'))) { $iss.Variables.Add((New-Object Management.Automation.Runspaces.SessionStateVariableEntry($v[0], $v[1], ''))) }
$rp = [Management.Automation.Runspaces.RunspaceFactory]::CreateRunspacePool($iss); $rp.Open()
try {
    $ps = [PowerShell]::Create(); $ps.RunspacePool = $rp
    [void]$ps.AddScript(' Switch-SilentMode ')
    $failed = $null
    try { [void]$ps.EndInvoke($ps.BeginInvoke()) } catch { $x = $_.Exception; while ($x.InnerException) { $x = $x.InnerException }; $failed = $x.Message }
    if ($failed) { $failures.Add("Mute through the pool failed: $failed") }
    else {
        if (-not $done.AsyncWaitHandle.WaitOne(5000)) { $failures.Add('the fake vphoned did not see both button presses') }
        else {
            $seen = @($server.EndInvoke($done))
            if ($seen.Count -ne 2 -or $seen[0] -notmatch '"input\.hid"' -or $seen[0] -notmatch '"down":true' -or $seen[1] -notmatch '"down":false') { $failures.Add("unexpected requests: $($seen -join ' | ')") }
        }
    }
    $ps.Dispose()
} finally { $rp.Close(); $rp.Dispose(); $listener.Stop(); $server.Dispose() }

if ($failures.Count) { $failures | ForEach-Object { "FAIL: $_" }; exit 1 }
"OK: the pool has $($pool.Count) functions; $($calls.Count) calls checked; Mute ran through it"
