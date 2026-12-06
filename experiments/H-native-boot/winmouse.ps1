# Sends mouse messages straight to the vphone window (works without the desktop being visible).
param([double]$X0,[double]$Y0,[double]$X1,[double]$Y1,[int]$Steps=30,[int]$StepMs=15)
Add-Type @"
using System; using System.Runtime.InteropServices;
public class M { [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
 [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
 public struct RECT { public int L,T,R,B; } }
"@
$p = Get-Process qemu-system-aarch64 | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
$h = $p.MainWindowHandle; $r = New-Object M+RECT; [M]::GetClientRect($h,[ref]$r) | Out-Null
"client $($r.R)x$($r.B)"
function MkLp($fx,$fy){ $x=[int]($fx*$r.R); $y=[int]($fy*$r.B); [IntPtr](($y -shl 16) -bor ($x -band 0xFFFF)) }
[M]::PostMessage($h,0x0200,[IntPtr]0,(MkLp $X0 $Y0)) | Out-Null; Start-Sleep -Milliseconds 60
[M]::PostMessage($h,0x0201,[IntPtr]1,(MkLp $X0 $Y0)) | Out-Null; Start-Sleep -Milliseconds 60
for($i=1;$i -le $Steps;$i++){ $fx=$X0+($X1-$X0)*$i/$Steps; $fy=$Y0+($Y1-$Y0)*$i/$Steps
  [M]::PostMessage($h,0x0200,[IntPtr]1,(MkLp $fx $fy)) | Out-Null; Start-Sleep -Milliseconds $StepMs }
[M]::PostMessage($h,0x0202,[IntPtr]0,(MkLp $X1 $Y1)) | Out-Null
