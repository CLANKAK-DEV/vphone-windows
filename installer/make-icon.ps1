# Builds app\vphone.ico from app\icon.png (a square picture with a transparent background).
#   powershell -NoProfile -ExecutionPolicy Bypass -File installer\make-icon.ps1
# To make app\icon.png from artwork that has a plain background around a rounded tile, give the
# artwork and the tile's square in it; everything outside the rounded square becomes transparent:
#   installer\make-icon.ps1 -Artwork art.png -Left 185 -Top 183 -Size 876 -Radius 0.2
param([string]$Artwork, [int]$Left, [int]$Top, [int]$Size, [double]$Radius = 0.2, [string]$Preview)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$app = Join-Path (Split-Path $here -Parent) 'app'
$png = Join-Path $app 'icon.png'
$ico = Join-Path $app 'vphone.ico'

if ($Artwork) {
    $art = New-Object Drawing.Bitmap $Artwork
    $n = 1024
    $out = New-Object Drawing.Bitmap $n, $n, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($out)
    $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
    $g.Clear([Drawing.Color]::Transparent)
    # A rounded square a little inside the tile's edge, so none of the background shows.
    $m = [single]($n * 0.012); $w = [single]($n - 2 * $m); $d = [single]($w * $Radius * 2)
    $path = New-Object Drawing.Drawing2D.GraphicsPath
    $path.AddArc($m, $m, $d, $d, 180, 90); $path.AddArc($m + $w - $d, $m, $d, $d, 270, 90)
    $path.AddArc($m + $w - $d, $m + $w - $d, $d, $d, 0, 90); $path.AddArc($m, $m + $w - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    $brush = New-Object Drawing.TextureBrush $art, (New-Object Drawing.Rectangle $Left, $Top, $Size, $Size)
    $brush.ScaleTransform(($n / [single]$Size), ($n / [single]$Size))
    $g.FillPath($brush, $path)
    $g.Dispose(); $art.Dispose()
    $out.Save($png, [Drawing.Imaging.ImageFormat]::Png); $out.Dispose()
    "$png written"
}

$master = New-Object Drawing.Bitmap $png
function New-Sized([int]$size) {
    $bmp = New-Object Drawing.Bitmap $size, $size, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'; $g.CompositingQuality = 'HighQuality'
    $g.DrawImage($master, (New-Object Drawing.Rectangle 0, 0, $size, $size))
    $g.Dispose()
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

$sizes = 16, 20, 24, 32, 40, 48, 64, 72, 96, 128, 256
$entries = foreach ($n in $sizes) { $b = New-Sized $n; , (Get-IconEntry $b); $b.Dispose() }
$fs = [IO.File]::Create($ico)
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
"$ico  $((Get-Item $ico).Length) bytes"

if ($Preview) {
    # The sizes side by side on a light and a dark strip.
    $sheet = New-Object Drawing.Bitmap 760, 560
    $g = [Drawing.Graphics]::FromImage($sheet)
    $g.Clear([Drawing.Color]::FromArgb(243, 243, 243))
    $g.FillRectangle((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(32, 32, 32))), 0, 280, 760, 280)
    foreach ($top in 12, 292) {
        $x = 12
        foreach ($n in 256, 64, 48, 32, 24, 16) { $b = New-Sized $n; $g.DrawImageUnscaled($b, $x, $top); $b.Dispose(); $x += $n + 18 }
    }
    $g.Dispose(); $sheet.Save($Preview); $sheet.Dispose()
}
$master.Dispose()
