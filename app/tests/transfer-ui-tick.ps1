# Runs the real timer tick of vphone-transfer-ui.ps1 with fake controls and a fake process. No window,
# no transfer. The case: the transfer writes "DONE" and exits between the tick's read of the log and
# its check that the process has exited.
$ErrorActionPreference = 'Stop'
$ui = Join-Path (Split-Path $PSScriptRoot -Parent) 'vphone-transfer-ui.ps1'
"PowerShell $($PSVersionTable.PSVersion)"
$tokens = $null; $errors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($ui, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw ($errors | Out-String) }
$call = $ast.Find({ param($n) $n -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $n.Member.Value -eq 'Add_Tick' }, $true)
if (-not $call) { 'FAIL no Add_Tick handler in vphone-transfer-ui.ps1'; exit 1 }
$tick = [scriptblock]::Create($call.Arguments[0].ScriptBlock.GetScriptBlock().Ast.Extent.Text.Trim('{', '}'))

$work = Join-Path $env:TEMP ('vphone-tick-test-' + [guid]::NewGuid().ToString('N')); [void][IO.Directory]::CreateDirectory($work)
$failures = New-Object Collections.Generic.List[string]
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') { if ($Ok) { "ok   $Name" } else { "FAIL $Name $Detail"; $failures.Add($Name) } }
function New-Case([string]$Name, [bool]$WriteDoneLate) {
    $log = Join-Path $work "$Name.log"
    Set-Content -LiteralPath $log -Value @('STEP 2/3 Export phone', 'PROGRESS 99%') -Encoding UTF8
    $state = @{ closed = $false; stopped = $false }
    $process = New-Object psobject -Property @{ ExitCode = 0; Log = $log; Late = $WriteDoneLate }
    $process | Add-Member ScriptProperty HasExited { if ($this.Late) { Add-Content -LiteralPath $this.Log -Value 'DONE x.zip' -Encoding UTF8 }; $true }
    if (-not $WriteDoneLate) { Add-Content -LiteralPath $log -Value 'DONE x.zip' -Encoding UTF8 }
    $tail = New-Object psobject -Property @{ Text = ''; SelectionStart = 0; TextLength = 0 }
    $tail | Add-Member ScriptMethod ScrollToCaret { }
    $timer = New-Object psobject; $timer | Add-Member ScriptMethod Stop { }.GetNewClosure()
    $form = New-Object psobject; $form | Add-Member ScriptMethod Close { $state.closed = $true }.GetNewClosure()
    $cancel = New-Object psobject -Property @{ Text = 'Cancel' }
    $status = New-Object psobject -Property @{ Text = '' }
    $job = @{ process = $process; cancel = $false; success = $false }
    [pscustomobject]@{ Log = $log; State = $state; Tail = $tail; Timer = $timer; Form = $form; Cancel = $cancel; Status = $status; Job = $job }
}
function Run-Tick($c) {
    $log = $c.Log; $job = $c.Job; $tail = $c.Tail; $status = $c.Status; $timer = $c.Timer; $f = $c.Form; $cancel = $c.Cancel
    & $tick
    $c
}
try {
    $early = Run-Tick (New-Case 'early' $false)
    Check 'DONE written before the tick: success' ($early.Job.success -eq $true -and $early.State.closed)
    $late = Run-Tick (New-Case 'late' $true)
    Check 'DONE written just before exit: success' ($late.Job.success -eq $true -and $late.State.closed) "success=$($late.Job.success) status='$($late.Status.Text)'"
} finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
if ($failures.Count) { "FAILED: $($failures -join ', ')"; exit 1 }
'All transfer UI tick checks passed'
