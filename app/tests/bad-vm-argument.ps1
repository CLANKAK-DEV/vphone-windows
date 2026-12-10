# Runs the real vphone.ps1 of an installed copy (a fake one: a text file stands in for qemu) with
# -VM naming a folder that is not a phone, with APPDATA redirected. The folder must not be saved as
# the last or a known phone, or a typo breaks the next start. Windows PowerShell 5.1; no phone, no QEMU.
$ErrorActionPreference = 'Stop'
$appDir = Split-Path $PSScriptRoot -Parent
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("vphone-badvm-test-" + [guid]::NewGuid().ToString('N'))
$oldAppData = $env:APPDATA
try {
    $install = Join-Path $tmp 'install'
    [void](New-Item -ItemType Directory -Path "$install\bin")
    foreach ($f in Get-ChildItem -LiteralPath $appDir -File | Where-Object { $_.Extension -in '.ps1', '.cs', '.cmd', '.ico', '.png', '.txt' -or $_.Name -eq 'VERSION' }) { Copy-Item -LiteralPath $f.FullName -Destination $install }
    Set-Content -LiteralPath "$install\bin\qemu-system-aarch64.exe" -Value 'not a program'
    $phones = foreach ($n in 'phone1', 'phone2') {
        $d = Join-Path $tmp $n; [void](New-Item -ItemType Directory -Path $d)
        foreach ($file in 'Disk.img', 'nvram.bin', 'ecid', 'config.plist') { Set-Content -LiteralPath "$d\$file" -Value 'x' }
        $d
    }
    $env:APPDATA = Join-Path $tmp 'appdata'
    $cfg = Join-Path $env:APPDATA 'vphone-windows'; [void](New-Item -ItemType Directory -Path $cfg)
    Set-Content -LiteralPath "$cfg\phones.txt" -Value $phones -Encoding UTF8
    Set-Content -LiteralPath "$cfg\vm-folder.txt" -Value $phones[0] -Encoding UTF8
    $typo = Join-Path $tmp 'notaphone'; [void](New-Item -ItemType Directory -Path $typo)
    $ErrorActionPreference = 'Continue'   # the launcher writes its error to stderr
    $out = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$install\vphone.ps1" -VM $typo 2>&1 | Out-String) -replace '\s+', ' '
    $ErrorActionPreference = 'Stop'
    $bad = 0
    if ($out -notmatch 'has no Disk.img') { "FAIL: the launcher did not stop for a folder with no phone in it: $out"; $bad++ }
    $last = ([string](Get-Content -LiteralPath "$cfg\vm-folder.txt" -Raw)).Trim()
    if ($last -ne $phones[0]) { "FAIL: the last phone became '$last'"; $bad++ }
    $known = @(Get-Content -LiteralPath "$cfg\phones.txt" | Where-Object { $_.Trim() })
    if ($known.Count -ne 2) { "FAIL: phones.txt has $($known.Count) lines, expected 2: $($known -join ' | ')"; $bad++ }
    if ($bad) { exit 1 }
    'OK: a folder that is not a phone was not remembered'
} finally {
    $env:APPDATA = $oldAppData
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
