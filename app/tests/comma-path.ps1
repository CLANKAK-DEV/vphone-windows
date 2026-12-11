# Exercise the launcher's actual QEMU argument construction without starting QEMU.
$ErrorActionPreference = 'Stop'
$source = [IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot -Parent) 'vphone.ps1'))
$start = $source.IndexOf('$vmQemu = ')
$end = $source.IndexOf('if (Test-Path -LiteralPath $BiosDir)', $start)
if ($start -lt 0 -or $end -lt 0) { throw 'Cannot locate QEMU argument construction' }
$build = [scriptblock]::Create($source.Substring($start, $end - $start))
function Test-Path { param($Path) return $true }
$ecid = '0x1'; $seprom = 'sep.bin'; $rom = 'boot.bin'; $res = '860x1864'
$Smp = 4; $Mem = '4G'; $Qmp = 12345; $diskCache = ',cache=unsafe'
foreach ($name in 'Phone', 'My Phone', 'My,Phone', 'My,,Phone', 'Phone,cache=unsafe') {
    $VM = "C:/phones/$name"
    $escaped = 'C:/phones/' + $name.Replace(',', ',,')
    . $build
    if ($a[1] -cne "vresearch101,ecid=$ecid,sep-rom=$escaped/$seprom,gfx-device=apple-gfx-mmio,memory-backend=ram0,gfx-modes=$res@60") { throw "Bad machine argument: $name" }
    $drives = @($a | Where-Object { $_ -like 'file=*' })
    if ($drives.Count -ne 5) { throw 'Expected five drives' }
    foreach ($drive in $drives) {
        if (-not $drive.StartsWith("file=$escaped/")) { throw "Bad drive argument: $drive" }
    }
    if ($a -cnotcontains "$VM/$rom" -or $a -cnotcontains "file:$VM/serial.log") { throw 'Raw path was changed' }
}
'OK: QEMU comma paths'
