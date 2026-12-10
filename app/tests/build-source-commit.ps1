# Runs the real Get-SourceCommit from installer\build.ps1 on throwaway git repositories.
# Needs git. Does not run NSIS, QEMU or the packaging.
$ErrorActionPreference = 'Stop'
$build = Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'installer\build.ps1'
"PowerShell $($PSVersionTable.PSVersion)"
$tokens = $null; $errors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($build, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw ($errors | Out-String) }
$fn = $ast.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-SourceCommit' }, $true)
if (-not $fn) { 'FAIL installer\build.ps1 has no Get-SourceCommit'; exit 1 }
. ([scriptblock]::Create($fn.Extent.Text))

$work = Join-Path $env:TEMP ('vphone-build-test-' + [guid]::NewGuid().ToString('N'))
$failures = New-Object Collections.Generic.List[string]
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "ok   $Name" } else { "FAIL $Name $Detail"; $failures.Add($Name) }
}
function Invoke-Git([string]$Dir, [string[]]$GitArgs) {
    # Git's hints on stderr must not become errors under Windows PowerShell 5.1.
    $ErrorActionPreference = 'Continue'
    & git -C $Dir -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false @GitArgs 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "git $GitArgs failed in $Dir" }
}
try {
    $outer = Join-Path $work 'outer'; $inner = Join-Path $outer 'external\real'; $empty = Join-Path $outer 'external\notinit'
    foreach ($d in $outer, $inner, $empty) { [void][IO.Directory]::CreateDirectory($d) }
    Invoke-Git $outer @('init', '-q'); Set-Content -LiteralPath (Join-Path $outer 'a.txt') 'outer'; Invoke-Git $outer @('add', '.'); Invoke-Git $outer @('commit', '-q', '-m', 'outer')
    Invoke-Git $inner @('init', '-q'); Set-Content -LiteralPath (Join-Path $inner 'b.txt') 'inner'; Invoke-Git $inner @('add', '.'); Invoke-Git $inner @('commit', '-q', '-m', 'inner')
    $innerCommit = (& git -C $inner rev-parse HEAD).Trim()

    $got = Get-SourceCommit $inner 'real'
    Check 'a real repository gives its own commit' ($got -eq $innerCommit) "got $got"

    $threw = $null
    try { [void](Get-SourceCommit $empty 'notinit') } catch { $threw = $_.Exception.Message }
    Check 'an uninitialised submodule folder is refused' ($null -ne $threw) 'it returned the commit of the outer repository'
    Check 'the message says how to fix it' ("$threw" -match 'submodule update --init') $threw

    $threw = $null
    try { [void](Get-SourceCommit (Join-Path $work 'missing') 'missing') } catch { $threw = $_.Exception.Message }
    Check 'a missing folder is refused' ($null -ne $threw)
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
if ($failures.Count) { "FAILED: $($failures -join ', ')"; exit 1 }
'All build-source checks passed'
