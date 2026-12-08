# The phones this app can make, and what a phone folder holds. Used by the launcher, the maker and
# the window. Id is Apple's model, Name is the folder the maker uses in WSL.
$PhoneDevices = @(
    [pscustomobject]@{ Id = 'iPhone17,3'; Title = 'iPhone 16'; Ios = '27.0.1'; Scale = 2; Name = 'ios27'; Download = '13.5'; Foldable = $false
        Note = 'The phone this project is tested with.' }
    [pscustomobject]@{ Id = 'iPhone19,4'; Title = 'iPhone Duo'; Ios = '27.1'; Scale = 3; Name = 'iphone-duo'; Download = '14'; Foldable = $true
        Note = 'Folds. Draws almost twice as many pixels, so it needs more of the graphics card.' }
)
$PhoneFiles = 'Disk.img', 'nvram.bin', 'ecid', 'config.plist'

# The value of a key of a property list's top dictionary (text values only).
function Get-PlistText([string]$Path, [string]$Key) {
    try {
        [xml]$plist = Get-Content -LiteralPath $Path -Raw
        $nodes = $plist.plist.dict.ChildNodes
        for ($i = 0; $i -lt $nodes.Count - 1; $i++) {
            if ($nodes[$i].Name -eq 'key' -and $nodes[$i].InnerText -eq $Key) { return $nodes[$i + 1].InnerText }
        }
    } catch { }
    return ''
}

# What a phone folder is: its model, title and iOS version. The version is the one it was made
# with, from the name of its firmware folder; it is empty when that folder is not there.
function Get-PhoneInfo([string]$Folder) {
    $id = Get-PlistText (Join-Path $Folder 'config.plist') 'guestProductType'
    if (-not $id) { $id = 'iPhone17,3' }
    $known = $PhoneDevices | Where-Object { $_.Id -eq $id } | Select-Object -First 1
    $ios = ''
    $tree = Get-ChildItem -LiteralPath $Folder -Directory -Filter '*_Restore' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($tree -and $tree.Name -match '_(\d+(\.\d+)+)_') { $ios = $Matches[1] }
    if (-not $ios -and $known) { $ios = $known.Ios }
    [pscustomobject]@{
        Folder = $Folder; Id = $id; Ios = $ios
        Title = $(if ($known) { $known.Title } else { $id })
        Foldable = [bool]($known -and $known.Foldable)
    }
}

function Test-PhoneFolder([string]$Folder) {
    if (-not $Folder) { return $false }
    foreach ($name in $PhoneFiles) {
        # Join-Path and Test-Path stop with an error when the drive is not there.
        if (-not [IO.File]::Exists([IO.Path]::Combine($Folder, $name))) { return $false }
    }
    return $true
}
