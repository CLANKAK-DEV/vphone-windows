# Runs the real Invoke-Linux (and Wait-QuietNotes, when it exists) of vphone-make.ps1 against a fake
# wsl.exe that goes silent, as the maker's step did in issue #28 (the guest spun, the log stayed as it
# was for hours). The quiet limit is shortened to 3 s. No WSL, no phone. Windows PowerShell 5.1.
$ErrorActionPreference = 'Stop'
$source = Join-Path (Split-Path $PSScriptRoot -Parent) 'vphone-make.ps1'
$tokens = $null; $errors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($source, [ref]$tokens, [ref]$errors)
$text = ''
foreach ($name in 'Quote-Bash', 'Write-ProgressLine', 'Wait-QuietNotes', 'Invoke-Linux') {
    $fn = $ast.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name }, $true)
    if ($fn) { $text += $fn.Extent.Text + "`n" } elseif ($name -ne 'Wait-QuietNotes') { throw "$name not found" }
}
. ([scriptblock]::Create($text))

$tmp = Join-Path ([IO.Path]::GetTempPath()) ("vphone-quiet-test-" + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $tmp)
try {
    # The fake keeps the log open for appending for the whole run, as WSL does for `exec >> log`.
    # Measured on this PC: against WSL's open file Add-Content and File.AppendAllText fail with "used
    # by another process" and a FileStream with FileShare.ReadWrite works. FileShare.Write on the
    # fake's handle gives the same pair of results.
    $fakeWsl = Join-Path $tmp 'wsl.cmd'
    Set-Content -LiteralPath (Join-Path $tmp 'hold.ps1') -Encoding ASCII -Value @'
$s = New-Object IO.FileStream($env:FAKE_LOG, [IO.FileMode]::Append, [IO.FileAccess]::Write, [IO.FileShare]::Write)
for ($i = 0; $i -lt 9; $i++) {
    if ($env:FAKE_MODE -eq 'chatty') { $b = [Text.Encoding]::ASCII.GetBytes("line`r`n"); $s.Write($b, 0, $b.Length); $s.Flush() }
    Start-Sleep -Seconds 1
}
$s.Dispose()
'@
    Set-Content -LiteralPath $fakeWsl -Encoding ASCII -Value '@powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0hold.ps1"'
    function Get-Command { param($Name, $ErrorAction) [pscustomobject]@{ Source = $fakeWsl } }
    $Distro = 'fake'; $model = [pscustomobject]@{ Name = 'x' }
    $script:linuxLog = '/x.log'; $script:linuxCancel = '/x.cancel'
    $QuietSeconds = 3; $QuietPollMs = 500
    $env:FAKE_LOG = Join-Path $tmp 'make.log'
    $Log = $env:FAKE_LOG
    $script:reports = New-Object Collections.Generic.List[string]
    function Save-FailureReport([string]$Reason) { $script:reports.Add($Reason); return (Join-Path $tmp 'make.report.txt') }

    function Run-Case([string]$Mode, [bool]$Live) {
        Set-Content -LiteralPath $Log -Value 'PROGRESS start' -Encoding UTF8
        $script:reports.Clear(); $script:quietReport = $null
        $env:FAKE_MODE = $Mode
        $watch = [Diagnostics.Stopwatch]::StartNew()
        if ($Live) { [void](Invoke-Linux 'true' -Live) } else { [void](Invoke-Linux 'true') }
        [pscustomobject]@{
            Seconds = $watch.Elapsed.TotalSeconds
            Notes = @(Get-Content -LiteralPath $Log | Where-Object { $_ -like 'PROGRESS This step has written nothing*' }).Count
            Reports = $script:reports.Count
        }
    }
    $bad = 0
    $r = Run-Case 'silent' $true
    if ($r.Seconds -lt 8) { "FAIL: the silent step was ended after $([int]$r.Seconds) s; it must be left running"; $bad++ }
    if ($r.Notes -lt 2) { "FAIL: a step silent for $([int]$r.Seconds) s (limit 3 s) left $($r.Notes) notes in the log, expected 2 or more"; $bad++ }
    if ($r.Reports -ne 1) { "FAIL: $($r.Reports) reports were saved, expected exactly 1"; $bad++ }
    $r = Run-Case 'chatty' $true
    if ($r.Notes -or $r.Reports) { "FAIL: a step that keeps writing got $($r.Notes) notes and $($r.Reports) reports"; $bad++ }
    $r = Run-Case 'silent' $false
    if ($r.Notes -or $r.Reports) { "FAIL: a step that does not write to the log got $($r.Notes) notes and $($r.Reports) reports"; $bad++ }
    if ($bad) { exit 1 }
    'OK: a silent step is noted and reported once, left running; a chatty one is not noted'
} finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
