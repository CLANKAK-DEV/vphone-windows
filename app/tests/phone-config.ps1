# Runs the real Get-PhoneConfig of vphone.ps1 on phone folders with good and hostile files; no
# window, no phone, no QEMU. Windows PowerShell 5.1.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$tokens = $null; $errors = $null
$ast = [Management.Automation.Language.Parser]::ParseInput([IO.File]::ReadAllText((Join-Path $root 'vphone.ps1')), [ref]$tokens, [ref]$errors)
$fn = $ast.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-PhoneConfig' }, $true)
if (-not $fn) { throw 'FAIL: vphone.ps1 has no Get-PhoneConfig (the launcher reads the phone folder unchecked)' }
. ([scriptblock]::Create($fn.Extent.Text))

$tmp = Join-Path ([IO.Path]::GetTempPath()) ("vphone-config-test-" + [guid]::NewGuid().ToString('N'))
function New-Phone([string]$Ecid, [string]$Res, [string[]]$Roms) {
    $d = Join-Path $tmp ([guid]::NewGuid().ToString('N')); [void](New-Item -ItemType Directory -Path $d)
    Set-Content -LiteralPath "$d/ecid" -Value $Ecid -Encoding ASCII
    if ($Res) { Set-Content -LiteralPath "$d/gfx-res" -Value $Res -Encoding ASCII }
    $rom = ''
    # one romImages key per entry: the importer reads the first, the launcher the last
    foreach ($r in $Roms) { $rom += "<key>romImages</key><dict><key>avpBooter</key><string>$($r.Split('|')[0])</string><key>avpSEPBooter</key><string>$($r.Split('|')[1])</string></dict>" }
    $body = $rom
    Set-Content -LiteralPath "$d/config.plist" -Encoding UTF8 -Value "<?xml version=`"1.0`"?><plist version=`"1.0`"><dict>$body</dict></plist>"
    $d
}
try {
    [void](New-Item -ItemType Directory -Path $tmp)
    $bad = 0
    $good = Get-PhoneConfig (New-Phone '0x1122334455' '860x1864' @('AVPBooter.vresearch1.bin|AVPSEPBooter.vresearch1.bin'))
    if ($good.Ecid -ne '0x1122334455' -or $good.Res -ne '860x1864' -or $good.Rom -ne 'AVPBooter.vresearch1.bin' -or $good.SepRom -ne 'AVPSEPBooter.vresearch1.bin') { "FAIL: a normal phone was read wrongly"; $bad++ }
    $default = Get-PhoneConfig (New-Phone '68C43DFA9646FA12' '' @())
    if ($default.Res -ne '860x1864' -or $default.Rom -ne 'AVPBooter.vresearch1.bin') { "FAIL: the defaults were not used"; $bad++ }
    # (description, ecid, res, roms) that must be refused
    $hostile = @(
        @('ecid with extra QEMU options', '0x1122334455,dumpdtb=C:/Users/Public/x.dtb', '860x1864', @('a.bin|b.bin')),
        @('ecid that is not hex', 'zzzz', '860x1864', @('a.bin|b.bin')),
        @('empty ecid', '', '860x1864', @('a.bin|b.bin')),
        @('gfx-res with extra options', '0x1', '860x1864@60,graphics=on', @('a.bin|b.bin')),
        @('gfx-res that is not a size', '0x1', 'big', @('a.bin|b.bin')),
        @('ROM outside the folder', '0x1', '860x1864', @('../../outside-rom.bin|b.bin')),
        @('ROM with a drive path', '0x1', '860x1864', @('C:/Windows/x.bin|b.bin')),
        @('SEP ROM with a comma', '0x1', '860x1864', @('a.bin|b.bin,kernel=x')),
        @('second romImages entry outside the folder', '0x1', '860x1864', @('a.bin|b.bin', '../../outside-rom.bin|b.bin'))
    )
    foreach ($h in $hostile) {
        $phone = New-Phone $h[1] $h[2] $h[3]
        $refused = $false
        try { [void](Get-PhoneConfig $phone) } catch { $refused = $true }
        if (-not $refused) { "FAIL: accepted: $($h[0])"; $bad++ }
    }
    if ($bad) { exit 1 }
    "OK: 2 good phones read, $($hostile.Count) hostile ones refused"
} finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
