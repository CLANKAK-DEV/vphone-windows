# Draws app\vphone.ico: a white phone on a blue rounded tile. Run again to change the design.
#   powershell -NoProfile -ExecutionPolicy Bypass -File installer\make-icon.ps1 [-Preview out.png]
param([string]$Out, [string]$Preview)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $Out) { $Out = Join-Path (Split-Path $here -Parent) 'app\vphone.ico' }

function New-RoundRect([single]$x, [single]$y, [single]$w, [single]$h, [single]$r) {
    $p = New-Object Drawing.Drawing2D.GraphicsPath
    $d = [single]($r * 2)
    $p.AddArc($x, $y, $d, $d, 180, 90)
    $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $p.CloseFigure()
    return , $p
}

# Draw at 4x and scale down, which gives cleaner edges than drawing small directly.
function New-IconBitmap([int]$size) {
    $s = $size * 4
    $big = New-Object Drawing.Bitmap $s, $s, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($big)
    $g.SmoothingMode = 'AntiAlias'; $g.PixelOffsetMode = 'HighQuality'
    $g.Clear([Drawing.Color]::Transparent)

    # Tile
    $m = $s * 0.04
    $tile = New-RoundRect $m $m ($s - 2 * $m) ($s - 2 * $m) ($s * 0.22)
    $rect = New-Object Drawing.RectangleF 0, 0, $s, $s
    $grad = New-Object Drawing.Drawing2D.LinearGradientBrush $rect, ([Drawing.Color]::FromArgb(255, 76, 194, 255)), ([Drawing.Color]::FromArgb(255, 0, 84, 166)), 55
    $g.FillPath($grad, $tile)

    # Phone body
    $pw = $s * 0.40; $ph = $s * 0.70; $px = ($s - $pw) / 2; $py = ($s - $ph) / 2
    $body = New-RoundRect $px $py $pw $ph ($s * 0.085)
    $white = New-Object Drawing.SolidBrush ([Drawing.Color]::White)
    $g.FillPath($white, $body)

    # Screen
    $b = if ($size -le 24) { $s * 0.05 } else { $s * 0.035 }
    $screen = New-RoundRect ($px + $b) ($py + $b) ($pw - 2 * $b) ($ph - 2 * $b) ($s * 0.055)
    $srect = New-Object Drawing.RectangleF $px, $py, $pw, $ph
    $sgrad = New-Object Drawing.Drawing2D.LinearGradientBrush $srect, ([Drawing.Color]::FromArgb(255, 20, 110, 200)), ([Drawing.Color]::FromArgb(255, 8, 52, 120)), 70
    $g.FillPath($sgrad, $screen)

    if ($size -ge 32) {
        # The pill at the top and the bar at the bottom of the screen
        $iw = $pw * 0.34; $ih = $s * 0.032
        $g.FillPath($white, (New-RoundRect (($s - $iw) / 2) ($py + $b + $s * 0.03) $iw $ih ($ih / 2)))
        $hw = $pw * 0.40; $hh = $s * 0.018
        $soft = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(210, 255, 255, 255))
        $g.FillPath($soft, (New-RoundRect (($s - $hw) / 2) ($py + $ph - $b - $s * 0.045) $hw $hh ($hh / 2)))
    }
    if ($size -ge 48) {
        # Two columns of app tiles
        $cell = $pw * 0.27; $gap = $pw * 0.11
        $x0 = ($s - (2 * $cell + $gap)) / 2; $y0 = $py + $ph * 0.26
        $dots = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(235, 255, 255, 255))
        for ($row = 0; $row -lt 3; $row++) {
            for ($col = 0; $col -lt 2; $col++) {
                $g.FillPath($dots, (New-RoundRect ($x0 + $col * ($cell + $gap)) ($y0 + $row * ($cell + $gap)) $cell $cell ($cell * 0.28)))
            }
        }
    }
    $g.Dispose()

    $bmp = New-Object Drawing.Bitmap $size, $size, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g2 = [Drawing.Graphics]::FromImage($bmp)
    $g2.InterpolationMode = 'HighQualityBicubic'; $g2.PixelOffsetMode = 'HighQuality'; $g2.CompositingQuality = 'HighQuality'
    $g2.DrawImage($big, (New-Object Drawing.Rectangle 0, 0, $size, $size))
    $g2.Dispose(); $big.Dispose()
    return , $bmp
}

# One .ico entry: PNG for 256 (the usual form), an uncompressed 32-bit bitmap for the rest.
function Get-IconEntry([Drawing.Bitmap]$bmp) {
    $n = $bmp.Width
    $ms = New-Object IO.MemoryStream
    if ($n -ge 256) {
        $bmp.Save($ms, [Drawing.Imaging.ImageFormat]::Png)
        return , $ms.ToArray()
    }
    $w = New-Object IO.BinaryWriter $ms
    $w.Write([int]40); $w.Write([int]$n); $w.Write([int]($n * 2)); $w.Write([int16]1); $w.Write([int16]32)
    $w.Write([int]0); $w.Write([int]0); $w.Write([int]0); $w.Write([int]0); $w.Write([int]0); $w.Write([int]0)
    $lock = $bmp.LockBits((New-Object Drawing.Rectangle 0, 0, $n, $n), 'ReadOnly', ([Drawing.Imaging.PixelFormat]::Format32bppArgb))
    $row = New-Object byte[] ($n * 4)
    for ($y = $n - 1; $y -ge 0; $y--) {
        [Runtime.InteropServices.Marshal]::Copy([IntPtr]($lock.Scan0.ToInt64() + $y * $lock.Stride), $row, 0, $row.Length)
        $w.Write($row)
    }
    $bmp.UnlockBits($lock)
    # The 1-bit mask, all zero: transparency comes from the alpha channel.
    $w.Write((New-Object byte[] ([int]([math]::Ceiling($n / 32.0) * 4) * $n)))
    $w.Flush()
    return , $ms.ToArray()
}

$sizes = 16, 20, 24, 32, 40, 48, 64, 256
$entries = foreach ($n in $sizes) { $b = New-IconBitmap $n; , (Get-IconEntry $b); $b.Dispose() }
$fs = [IO.File]::Create($Out)
$w = New-Object IO.BinaryWriter $fs
$w.Write([int16]0); $w.Write([int16]1); $w.Write([int16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $dim = if ($sizes[$i] -ge 256) { 0 } else { $sizes[$i] }
    $w.Write([byte]$dim); $w.Write([byte]$dim); $w.Write([byte]0); $w.Write([byte]0)
    $w.Write([int16]1); $w.Write([int16]32); $w.Write([int]$entries[$i].Length); $w.Write([int]$offset)
    $offset += $entries[$i].Length
}
foreach ($e in $entries) { $w.Write($e) }
$w.Close()
"$Out  $((Get-Item $Out).Length) bytes"

if ($Preview) {
    # The sizes side by side on a light and a dark strip, to judge the design.
    $sheet = New-Object Drawing.Bitmap 760, 560
    $g = [Drawing.Graphics]::FromImage($sheet)
    $g.Clear([Drawing.Color]::FromArgb(243, 243, 243))
    $g.FillRectangle((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(32, 32, 32))), 0, 280, 760, 280)
    foreach ($top in 12, 292) {
        $x = 12
        foreach ($n in 256, 64, 48, 32, 24, 16) {
            $b = New-IconBitmap $n; $g.DrawImageUnscaled($b, $x, $top); $b.Dispose(); $x += $n + 18
        }
    }
    $g.Dispose(); $sheet.Save($Preview); $sheet.Dispose()
}
