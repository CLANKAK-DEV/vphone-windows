# Runs the real "copy the phone to Windows" line of vphone-make.ps1 in the Ubuntu WSL distro, on
# throwaway folders under /tmp. Skipped when WSL has no distro named Ubuntu. Never uses vphone-make.
$ErrorActionPreference = 'Stop'
$make = Join-Path (Split-Path $PSScriptRoot -Parent) 'vphone-make.ps1'
"PowerShell $($PSVersionTable.PSVersion)"
$line = Get-Content -LiteralPath $make | Where-Object { $_ -match '^\(cd "\$src" && find \. ' } | Select-Object -First 1
if (-not $line) { 'FAIL the copy line was not found in vphone-make.ps1'; exit 1 }
$names = @(& wsl.exe -l -q 2>$null | ForEach-Object { ($_ -replace "`0", '').Trim() })
if ($names -notcontains 'Ubuntu') { 'skip: no WSL distro named Ubuntu'; exit 0 }

function Invoke-Copy([string]$Setup) {
    $script = "set -e`nbase=`$(mktemp -d /tmp/vphone-copy-test.XXXXXX)`nsrc=`$base/src; dest=`$base/dest`nmkdir -p `"`$src/SEPStorage`" `"`$dest`"`n" +
        "echo nvram > `"`$src/nvram.bin`"; echo rom > `"`$src/AVPBooter.bin`"; echo sep > `"`$src/SEPStorage/a`"; echo disk > `"`$src/Disk.img`"`n" +
        "$Setup`n$line`necho REACHED-AFTER-COPY`nls `"`$dest`"`nrm -rf `"`$base`"`n"
    $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($script))
    $ErrorActionPreference = 'Continue'   # cp writes its error to stderr; Stop would throw on it
    $out = & wsl.exe -d Ubuntu -- bash -c "echo $b64 | base64 -d | bash -e" 2>&1 | Out-String
    [pscustomobject]@{ Code = $LASTEXITCODE; Out = $out }
}
$failures = New-Object Collections.Generic.List[string]
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') { if ($Ok) { "ok   $Name" } else { "FAIL $Name $Detail"; $failures.Add($Name) } }

$good = Invoke-Copy ''
Check 'a normal copy exits 0 and copies every entry' (($good.Code -eq 0) -and ($good.Out -match 'REACHED-AFTER-COPY') -and ($good.Out -match 'SEPStorage') -and ($good.Out -match 'AVPBooter.bin') -and ($good.Out -match 'nvram.bin') -and ($good.Out -notmatch 'Disk.img')) $good.Out
# A file where a folder must go: cp -r of SEPStorage fails, as a locked or refused destination would.
$bad = Invoke-Copy 'echo in-the-way > "$dest/SEPStorage"'
Check 'a failed cp stops the copy step' (($bad.Code -ne 0) -and ($bad.Out -notmatch 'REACHED-AFTER-COPY')) "exit $($bad.Code): $($bad.Out)"
if ($failures.Count) { "FAILED: $($failures -join ', ')"; exit 1 }
'All maker copy checks passed'
