# Runs the real input check of Phone > Set location... on typed text; no window, no phone.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$tokens = $null; $errors = $null
$ast = [Management.Automation.Language.Parser]::ParseInput([IO.File]::ReadAllText((Join-Path $root 'vphone-ctl.ps1')), [ref]$tokens, [ref]$errors)
$check = $ast.Find({ param($n) $n -is [Management.Automation.Language.IfStatementAst] -and $n.Clauses[0].Item1.Extent.Text -match 'TryParse' -and $n.Clauses[0].Item1.Extent.Text -match 'Abs\(\$lat\)' }, $true)
if (-not $check) { throw 'The location input check was not found.' }
$condition = [scriptblock]::Create($check.Clauses[0].Item1.Extent.Text)
# true when the text is refused
function Refused([string]$text) {
    $parts = @($text -split '[,;\s]+' | Where-Object { $_ })
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $lat = 0.0; $lon = 0.0
    [bool](& $condition)
}
$cases = @(
    @('37.3349, -122.0090', $false), @('0 0', $false), @('90, 180', $false), @('-90; -180', $false),
    @('91, 0', $true), @('0, 181', $true), @('abc, 1', $true), @('1', $true), @('1, 2, 3', $true),
    @('NaN, NaN', $true), @('NaN, 10', $true), @('10, NaN', $true), @('Infinity, 0', $true), @('0, -Infinity', $true)
)
$bad = 0
foreach ($c in $cases) {
    $got = Refused $c[0]
    if ($got -ne $c[1]) { "FAIL: '$($c[0])' refused=$got, expected $($c[1])"; $bad++ }
}
if ($bad) { exit 1 }
"OK: $($cases.Count) location inputs"
