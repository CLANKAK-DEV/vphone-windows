# Runs the real FormClosing handler of the phone window for the "already shutting down" states; no window, no phone.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$tokens = $null; $errors = $null
$ast = [Management.Automation.Language.Parser]::ParseInput([IO.File]::ReadAllText((Join-Path $root 'vphone-ctl.ps1')), [ref]$tokens, [ref]$errors)
$call = $ast.Find({ param($n) $n -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $n.Expression.Extent.Text -eq '$f' -and $n.Member.Value -eq 'Add_FormClosing' }, $true)
if (-not $call) { throw 'The FormClosing handler was not found.' }
# The question a second X asks is answered with Cancel by a stand-in, so no dialog opens.
$text = $call.Arguments[0].Expression.ScriptBlock.Extent.Text.Trim('{', '}').Replace('[Windows.Forms.MessageBox]::Show(', 'Show-Question(')
function Show-Question { 'Cancel' }
$handler = [scriptblock]::Create($text)
$bad = 0
# The phone's process is this one, so the handler sees a phone that is still running.
foreach ($case in @(@('closing = true (iOS is shutting down), Stop it now? answered Cancel: the window stays', $true, $true),
                    @('closing = false is not covered here (it asks a question)', $null, $null),
                    @("closing = 'now' (the phone is gone or being stopped): the window may close", 'now', $false))) {
    if ($null -eq $case[1]) { continue }
    $st = @{ pid = $PID; closing = $case[1]; ready = $true }
    $e = New-Object PSObject -Property @{ Cancel = $false }
    & $handler $null $e
    if ($e.Cancel -ne $case[2]) { "FAIL: $($case[0]): Cancel=$($e.Cancel)"; $bad++ }
}
if ($bad) { exit 1 }
"OK: the close guard"
