# Runs the real vphone-transfer.ps1 on small fake phones. No QEMU, no phone, no network.
# Needs Windows PowerShell 5.1. The UNC check is skipped when \\localhost\<drive>$ is closed.
$ErrorActionPreference = 'Stop'
$script = Join-Path (Split-Path $PSScriptRoot -Parent) 'vphone-transfer.ps1'
$work = Join-Path $env:TEMP ('vphone-transfer-test-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($work)
$failures = New-Object Collections.Generic.List[string]
function Check([string]$Name, [bool]$Ok, [string]$Detail = '') {
    if ($Ok) { "ok   $Name" } else { "FAIL $Name $Detail"; $failures.Add($Name) }
}
function New-Phone([string]$Dir) {
    [void][IO.Directory]::CreateDirectory($Dir)
    $bytes = New-Object byte[] 300000; (New-Object Random 7).NextBytes($bytes)
    [IO.File]::WriteAllBytes((Join-Path $Dir 'Disk.img'), $bytes)
    foreach ($n in 'nvram.bin', 'ecid', 'AVPBooter.vresearch1.bin', 'AVPSEPBooter.vresearch1.bin') {
        [IO.File]::WriteAllText((Join-Path $Dir $n), "data of $n")
    }
    [IO.File]::WriteAllText((Join-Path $Dir 'config.plist'), '<?xml version="1.0"?><plist version="1.0"><dict></dict></plist>')
    [void][IO.Directory]::CreateDirectory((Join-Path $Dir 'SEPStorage'))
    [IO.File]::WriteAllText((Join-Path $Dir 'SEPStorage\a'), 'sep')
}
function Run-Transfer([string[]]$ArgList, [string]$Log) {
    $ErrorActionPreference = 'Continue'   # the script writes its failure to stderr
    $out = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script @ArgList -Log $Log 2>&1 | Out-String
    $tail = ''
    if (Test-Path -LiteralPath $Log) { $tail = (Get-Content -LiteralPath $Log | Select-Object -Last 1) }
    [pscustomobject]@{ Code = $LASTEXITCODE; Last = $tail; Out = $out }
}
try {
    "PowerShell $($PSVersionTable.PSVersion)"
    $phone = Join-Path $work 'phone'; New-Phone $phone
    [void][IO.Directory]::CreateDirectory((Join-Path $phone 'controls'))
    [IO.File]::WriteAllText((Join-Path $phone 'controls\My controls.txt'), 'bind key')

    # 1. The per-phone controls folder survives export + import.
    $zip = Join-Path $work 'a.zip'
    $r = Run-Transfer @('-Export', '-VM', $phone, '-File', $zip) (Join-Path $work 'l1.log')
    Check 'export succeeds' ($r.Code -eq 0) $r.Last
    $back = Join-Path $work 'back'
    $r = Run-Transfer @('-Import', '-VM', $back, '-File', $zip) (Join-Path $work 'l2.log')
    Check 'import succeeds' ($r.Code -eq 0) $r.Last
    $got = Join-Path $back 'controls\My controls.txt'
    Check 'controls profile kept' ((Test-Path -LiteralPath $got) -and ([IO.File]::ReadAllText($got) -eq 'bind key'))

    # 2. A leftover .part from a killed export does not block the next export.
    $zip2 = Join-Path $work 'b.zip'
    [IO.File]::WriteAllText("$zip2.part", 'left over')
    $r = Run-Transfer @('-Export', '-VM', $phone, '-File', $zip2) (Join-Path $work 'l3.log')
    Check 'export over stale .part' (($r.Code -eq 0) -and (Test-Path -LiteralPath $zip2) -and -not (Test-Path -LiteralPath "$zip2.part")) $r.Last

    # 3. Import into a UNC folder (\\localhost\C$\...).
    $drive = $work.Substring(0, 1)
    $unc = '\\localhost\' + $drive + '$' + $work.Substring(2) + '\unc-target'
    if (Test-Path -LiteralPath ('\\localhost\' + $drive + '$')) {
        $r = Run-Transfer @('-Import', '-VM', $unc, '-File', $zip) (Join-Path $work 'l4.log')
        Check 'import to a UNC folder' (($r.Code -eq 0) -and (Test-Path -LiteralPath (Join-Path $work 'unc-target\Disk.img'))) $r.Last
    } else { 'skip import to a UNC folder (admin share closed)' }

    # 4. A ZIP from Compress-Archive on 5.1 marks folders with a backslash.
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $foreign = Join-Path $work 'foreign.zip'
    $fs = [IO.File]::Create($foreign); $za = New-Object IO.Compression.ZipArchive($fs, 'Create')
    foreach ($n in 'Disk.img', 'nvram.bin', 'ecid', 'config.plist', 'AVPBooter.vresearch1.bin', 'AVPSEPBooter.vresearch1.bin') {
        $e = $za.CreateEntry($n); $s = $e.Open(); $b = [IO.File]::ReadAllBytes((Join-Path $phone $n)); $s.Write($b, 0, $b.Length); $s.Dispose()
    }
    [void]$za.CreateEntry('SEPStorage2\empty\'); $za.Dispose(); $fs.Dispose()
    $fo = Join-Path $work 'foreign-out'
    $r = Run-Transfer @('-Import', '-VM', $fo, '-File', $foreign) (Join-Path $work 'l5.log')
    Check 'foreign zip imports' ($r.Code -eq 0) $r.Last
    Check 'backslash entry becomes a folder' (Test-Path -LiteralPath (Join-Path $fo 'SEPStorage2\empty') -PathType Container)
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
if ($failures.Count) { "FAILED: $($failures -join ', ')"; exit 1 }
'All transfer checks passed'
