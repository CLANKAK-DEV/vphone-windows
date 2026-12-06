param([int]$Seconds = 10)
$p = Get-Process qemu-system-aarch64
$a = @{}; foreach ($t in $p.Threads) { $a[$t.Id] = $t.TotalProcessorTime.TotalMilliseconds }
Start-Sleep -Seconds $Seconds
$p = Get-Process qemu-system-aarch64
$rows = foreach ($t in $p.Threads) { if ($a.ContainsKey($t.Id)) { [pscustomobject]@{ Tid = $t.Id; Pct = [math]::Round(($t.TotalProcessorTime.TotalMilliseconds - $a[$t.Id]) / ($Seconds * 10), 1) } } }
$rows | Sort-Object Pct -Descending | Select-Object -First 16 | Format-Table -AutoSize
"total: {0} % of one core, {1} threads" -f [math]::Round(($rows | Measure-Object Pct -Sum).Sum, 0), $p.Threads.Count
