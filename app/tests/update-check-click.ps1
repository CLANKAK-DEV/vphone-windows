# Runs the real "check now" block of vphone-ctl.ps1 while the check made at start-up is still on its
# way, as Help > Check for updates does when clicked in the first seconds. No window, no network.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$tokens = $null; $errors = $null
$ast = [Management.Automation.Language.Parser]::ParseInput([IO.File]::ReadAllText((Join-Path $root 'vphone-ctl.ps1')), [ref]$tokens, [ref]$errors)
$assign = $ast.Find({ param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$checkNow' }, $true)
if (-not $assign) { throw 'The check-now block was not found.' }
$sbe = $assign.Right.Find({ param($n) $n -is [Management.Automation.Language.ScriptBlockExpressionAst] }, $true)
$block = $sbe.ScriptBlock.GetScriptBlock()
$bad = 0
# a check in flight (a started startup check), then the user asks
$st = @{ check = [pscustomobject]@{ Status = 'WaitingForActivation' }; asked = $false }
& $block $true
if (-not $st.asked) { 'FAIL: a click on Check for updates during the start-up check was dropped'; $bad++ }
# the start-up check itself must not turn into an asked one
$st = @{ check = [pscustomobject]@{ Status = 'WaitingForActivation' }; asked = $false }
& $block $false
if ($st.asked) { 'FAIL: the start-up check was marked as asked'; $bad++ }
if ($bad) { exit 1 }
'OK: a click during the start-up check is kept'
