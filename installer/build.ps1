# Build the release files for one version:
#   dist\vphone-windows-<version>\                  the package folder (app\package.ps1)
#   dist\vphone-windows-<version>-setup.exe         the installer (NSIS)
#   dist\<name>-<version>-source.tar.gz            source of QEMU and the two graphics libraries
# Example: powershell -NoProfile -ExecutionPolicy Bypass -File installer\build.ps1 -Version 0.2.0
param(
    [Parameter(Mandatory)][string]$Version,
    [string]$Makensis = 'C:\Program Files (x86)\NSIS\makensis.exe',
    [string]$Fork, [string]$Graphics
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path $here -Parent
if (-not $Fork) { $Fork = Join-Path $repo '_work/qemu-vphone' }
if (-not $Graphics) { $Graphics = Join-Path $repo '_work/vp' }
$dist = Join-Path $repo 'dist'
$pkg = Join-Path $dist "vphone-windows-$Version"
$setup = Join-Path $dist "vphone-windows-$Version-setup.exe"
if (-not (Test-Path -LiteralPath $Makensis)) { throw "NSIS not found: $Makensis" }
if (Test-Path -LiteralPath $pkg) { throw "Already exists: $pkg. Remove it or pick another version." }

& (Join-Path $repo 'app\package.ps1') -Out $pkg
if (-not (Test-Path -LiteralPath (Join-Path $pkg 'bin\qemu-system-aarch64.exe'))) { throw 'Packaging failed.' }

# The source the packaged executable was built from: the QEMU fork's working tree and the two
# graphics libraries linked into it, without build output: tracked files as they are on disk.
$sources = @()
foreach ($name in 'qemu-vphone', 'reims-vgpu', 'metal2vulkan') {
    $dir = if ($name -eq 'qemu-vphone') { $Fork } else { Join-Path $Graphics $name }
    $tar = Join-Path $dist "$name-$Version-source.tar.gz"
    Push-Location $dir
    try {
        # A copy of the index takes the working tree's changes, so the real index is untouched.
        $index = Join-Path $env:TEMP "vphone-src-index-$PID"
        Copy-Item -LiteralPath (& git rev-parse --git-path index) -Destination $index -Force
        $env:GIT_INDEX_FILE = $index
        try {
            & git add -u
            $tree = [string](& git write-tree)
        } finally { Remove-Item Env:GIT_INDEX_FILE; Remove-Item -LiteralPath $index -Force }
        if (-not $tree) { throw "Could not record the working tree of $name." }
        & git archive --format=tar.gz --prefix="$name-$Version/" -o $tar $tree.Trim()
        if ($LASTEXITCODE -ne 0) { throw "git archive failed for $name." }
    } finally { Pop-Location }
    $sources += $tar
}

& $Makensis /V2 "/DVERSION=$Version" "/DSRC=$pkg" "/DOUT=$setup" (Join-Path $here 'vphone-windows.nsi')
if ($LASTEXITCODE -ne 0) { throw 'makensis failed.' }
Get-Item (@($setup) + $sources) | ForEach-Object { '{0}  {1:N0} bytes' -f $_.Name, $_.Length }
