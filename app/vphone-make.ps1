param(
    [string]$Destination = (Join-Path $env:LOCALAPPDATA 'vphone-windows\phone'),
    [string]$Log = (Join-Path $env:LOCALAPPDATA 'vphone-windows\make.log'),
    # The WSL distribution to work in; the default one when empty (names: wsl.exe -l -v).
    [string]$Distro = ''
)
$ErrorActionPreference = 'Stop'
# wsl.exe does not understand a quoted distribution name.
if ($Distro -and $Distro -notmatch '^[A-Za-z0-9._-]+$') { throw "Unexpected WSL distribution name: $Distro" }
$wslDistro = @(); if ($Distro) { $wslDistro = @('-d', $Distro) }
function Write-ProgressLine([string]$Text) {
    Add-Content -LiteralPath $Log -Value ($Text -replace '[\r\n]+', ' ') -Encoding UTF8
}
function Quote-Bash([string]$Text) {
    return "'" + $Text.Replace("'", ("'" + [char]34 + "'" + [char]34 + "'")) + "'"
}
function Invoke-Linux([string]$Command, [switch]$Live) {
    if ($Live) {
        $cleanup = ':'
        if ($Command.Contains('./setup/create-vm.sh --device')) {
            $cleanup = 'for d in "$HOME/vphone-linux-atomsprout" "$HOME/vphone-linux"; do [ -x "$d/tools/dfu-stop.sh" ] && break; done; if [ -x "$d/tools/dfu-stop.sh" ] && [ -f "$HOME/vphone-setup-work/devices/ios27/Disk.img" ]; then "$d/tools/dfu-stop.sh" "$HOME/vphone-setup-work/devices/ios27"; fi'
        }
        $body = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes(("set -e`n$Command").Replace("`r", '')))
        $Command = @'
set -e
exec >> LOGPATH 2>&1
sudo() { command sudo -n "$@"; }
export -f sudo
setsid flock -n -o "$HOME/.vphone-windows-make.lock" bash -c 'echo BODY | base64 -d | bash -e' < /dev/null &
job=$!
(
    while kill -0 "$job" 2>/dev/null; do
        if [ -f CANCELPATH ]; then
            sudo -n kill -TERM -- "-$job" 2>/dev/null || true
            kill -TERM -- "-$job" 2>/dev/null || true
            sleep 3
            sudo -n kill -KILL -- "-$job" 2>/dev/null || true
            kill -KILL -- "-$job" 2>/dev/null || true
            CLEANUP
            exit
        fi
        sleep 1
    done
) &
watcher=$!
set +e
wait "$job"
result=$?
if [ ! -f CANCELPATH ]; then kill "$watcher" 2>/dev/null; fi
wait "$watcher" 2>/dev/null
exit "$result"
'@
        $Command = $Command.Replace('LOGPATH', (Quote-Bash $script:linuxLog)).Replace('CANCELPATH', (Quote-Bash $script:linuxCancel)).Replace('BODY', $body).Replace('CLEANUP', $cleanup)
    }
    $encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($Command.Replace("`r", '')))
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = 'wsl.exe'; $info.Arguments = $(if ($Distro) { '-d ' + $Distro + ' ' } else { '' }) + '-- bash -lc "echo ' + $encoded + ' | base64 -d | bash"'
    $info.UseShellExecute = $false; $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true; $info.RedirectStandardInput = $true
    $child = New-Object Diagnostics.Process; $child.StartInfo = $info
    try {
        [void]$child.Start(); $child.StandardInput.Close()
        $stdout = $child.StandardOutput.ReadToEndAsync(); $stderr = $child.StandardError.ReadToEndAsync()
        $child.WaitForExit()
        $output = $stdout.Result; $errors = $stderr.Result
        if ($output) { Add-Content -LiteralPath $Log -Value $output -Encoding UTF8 }
        if ($errors) { Add-Content -LiteralPath $Log -Value $errors -Encoding UTF8 }
        if ($child.ExitCode -ne 0) {
            if (Test-Path -LiteralPath ($Log + '.cancel')) { throw 'Cancelled. Run again to resume.' }
            $reason = ($errors + $output).Trim()
            if (-not $reason) { $reason = 'See the preceding log output.' }
            throw "WSL step failed (exit $($child.ExitCode)): $reason"
        }
        return $output.Trim()
    } finally { $child.Dispose() }
}
# The restore attaches the phone over USB/IP with two helpers that keep running afterwards. All WSL
# distributions share one kernel, so helpers left in another one take the phone's USB device away
# and the restore fails. Stop this project's helpers (matched by their paths) wherever they run.
function Stop-UsbHelpers {
    $env:WSL_UTF8 = '1'
    foreach ($name in @(& wsl.exe -l -q --running 2>$null)) {
        $name = ($name -replace "`0", '').Trim()
        if ($name -notmatch '^[A-Za-z0-9._-]+$') { continue }
        & wsl.exe -d $name -u root -- sh -c "pkill -f '[u]sbip-autoattach.sh'; pkill -f '[u]sbmuxd-32k/usbmuxd'; true" 2>$null | Out-Null
    }
}
function Invoke-MakeStep([int]$Number, [string]$Name, [string]$Command) {
    Write-ProgressLine "STEP $Number/6 $Name"
    $watch = [Diagnostics.Stopwatch]::StartNew()
    if (Test-Path -LiteralPath ($Log + '.cancel')) { throw 'Cancelled. Run again to resume.' }
    [void](Invoke-Linux $Command -Live)
    Write-ProgressLine ("PROGRESS Step $Number finished in {0:h\:mm\:ss}." -f $watch.Elapsed)
}
try {
    $Log = [IO.Path]::GetFullPath($Log)
    [void](New-Item -ItemType Directory -Force -Path (Split-Path $Log -Parent))
    Set-Content -LiteralPath $Log -Value 'PROGRESS Making a phone takes a few hours. Firmware downloads total about 13.5 GB; tools and sources need additional downloads.' -Encoding UTF8
    $Destination = [IO.Path]::GetFullPath($Destination).TrimEnd('\')
    if ($Destination -notmatch '^[A-Za-z]:\\.+') { throw 'Choose a local Windows folder below a drive root (for example C:\vphone\phone).' }
    if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) { throw 'WSL2 is missing. In administrator PowerShell run: wsl --install -d Ubuntu, then restart and finish Ubuntu first-run setup.' }
    Write-ProgressLine 'STEP 1/6 Check prerequisites'
    try { $probe = Invoke-Linux @'
set -e
grep -qi 'microsoft.*WSL2' /proc/sys/kernel/osrelease || { echo 'The default distro must use WSL2. Check wsl.exe -l -v and convert it with wsl --set-version DISTRO 2.' >&2; exit 1; }
. /etc/os-release
[ "$ID" = ubuntu ] && [ "$(printf '%s\n' 25.04 "$VERSION_ID" | sort -V | head -1)" = 25.04 ] || { echo 'The default WSL distro must be Ubuntu 25.04 or later, as in the guide. Set it with wsl --set-default DISTRO.' >&2; exit 1; }
[ "$(id -u)" != 0 ] || { echo 'Set a non-root default WSL user; setup.sh must run as your Linux user.' >&2; exit 1; }
missing=
for tool in git bash sudo df awk cp base64 setsid flock wslpath; do command -v "$tool" >/dev/null || missing="$missing $tool"; done
[ -z "$missing" ] || { echo "Missing WSL tools:$missing. Install them in Ubuntu first (git, sudo, coreutils, util-linux and gawk). setup.sh installs and builds the remaining tools." >&2; exit 1; }
echo 'Default WSL2 distro is ready.'
'@ } catch { throw "No usable default WSL2 distro. Run wsl.exe -l -v, finish Ubuntu first-run setup and set Ubuntu 25.04+ as default with wsl --set-default DISTRO. $($_.Exception.Message)" }
    Write-ProgressLine "PROGRESS $probe"
    $script:linuxLog = Invoke-Linux ('wslpath -u ' + (Quote-Bash $Log))
    $script:linuxCancel = $script:linuxLog + '.cancel'
    $linuxDestination = Invoke-Linux ('wslpath -u ' + (Quote-Bash $Destination))
    [void](New-Item -ItemType Directory -Force -Path $Destination)
    $drive = New-Object IO.DriveInfo([IO.Path]::GetPathRoot($Destination))
    if ($drive.AvailableFreeSpace -lt 70GB -and -not (Test-Path -LiteralPath (Join-Path $Destination '.vphone-copy-started'))) { throw 'The Windows destination needs at least 70 GiB free for the phone copy. Free space or choose another drive.' }
    # The upstream scripts call sudo many times over hours. WSL already gives root without a password
    # (wsl -u root), so lend the Linux user password-free sudo for the length of this run only.
    $linuxUser = Invoke-Linux 'id -un'
    if ($linuxUser -notmatch '^[a-z_][a-z0-9_-]*$') { throw "Unexpected Linux user name: $linuxUser" }
    & wsl.exe @wslDistro -u root -- sh -c "sudo -n -u $linuxUser sudo -n true 2>/dev/null || { echo '$linuxUser ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/vphone-windows-make && chmod 440 /etc/sudoers.d/vphone-windows-make; }" | Out-Null
    Write-ProgressLine 'PROGRESS sudo will not ask for a password during this run; that is undone at the end.'
    Invoke-MakeStep 2 'Check space and sudo' @'
VPL="$HOME/vphone-linux"
case "$(git -C "$VPL" remote get-url origin 2>/dev/null)" in *atomsprout/vphone-linux*) ;; *) VPL="$HOME/vphone-linux-atomsprout" ;; esac
free=$(df -Pk "$HOME" | awk 'NR==2 {print $4}')
if [ -f "$VPL/.windows-setup-done" ] && grep -qxs cfw "$HOME/vphone-setup-work/devices/ios27/.create-state" 2>/dev/null; then
    echo 'PROGRESS WSL tools and phone are complete; no build space needed.'
else
    [ "$free" -ge 104857600 ] || { echo 'WSL needs at least 100 GiB free under your Linux home for sources, firmware and restore files.'; exit 1; }
fi
sudo -n true || { echo 'sudo still asks for a password in WSL. Run the three commands of the guide by hand instead.'; exit 1; }
'@
    $prefix = @'
VPL="$HOME/vphone-linux"
case "$(git -C "$VPL" remote get-url origin 2>/dev/null)" in *atomsprout/vphone-linux*) ;; *) VPL="$HOME/vphone-linux-atomsprout" ;; esac
export VSETUP_SRC="$VPL" VSETUP_DEVICES="$HOME/vphone-setup-work/devices" VSETUP_CACHE="$HOME/.cache/vphone"
export VSETUP_ASSUME_YES=1 SUDO_ASKPASS=/bin/false
sudo() { command sudo -n "$@"; }
export -f sudo
'@
    Invoke-MakeStep 3 'Get vphone-linux' ($prefix + @'

# A checkout of the original vphone-linux in ~/vphone-linux is left alone: this project's fork
# (it has fixes the phone build needs on WSL) is used from ~/vphone-linux-atomsprout instead.
if [ -f "$VPL/setup/setup.sh" ] && [ -f "$VPL/setup/create-vm.sh" ]; then
    before=$(git -C "$VPL" rev-parse HEAD 2>/dev/null || true)
    if git -C "$VPL" pull --ff-only -q 2>/dev/null; then
        after=$(git -C "$VPL" rev-parse HEAD)
        if [ "$before" != "$after" ]; then echo "PROGRESS Updated $VPL to $(git -C "$VPL" rev-parse --short HEAD); tools will be checked again."; rm -f "$VPL/.windows-setup-done"; fi
    else
        echo "PROGRESS Could not update $VPL (offline or local changes); using it as it is."
    fi
    echo "PROGRESS Using $VPL at $(git -C "$VPL" rev-parse --short HEAD 2>/dev/null || echo 'unknown revision')."
elif [ -e "$VPL" ]; then
    echo "Incomplete checkout at $VPL. Move it away and try again."; exit 1
else
    echo "PROGRESS Getting atomsprout/vphone-linux (branch vphone-windows) into $VPL."
    git clone -b vphone-windows https://github.com/atomsprout/vphone-linux.git "$VPL"
fi
'@)
    Invoke-MakeStep 4 'Install packages and build tools' ($prefix + @'

cd "$VPL"
if [ -f .windows-setup-done ]; then echo 'PROGRESS Tools already built; skipping setup.'
else ./setup/setup.sh -y && touch .windows-setup-done; fi
'@)
    try { Stop-UsbHelpers } catch {}
    Invoke-MakeStep 5 'Download firmware and make phone (a few hours)' ($prefix + @'

cd "$VPL"
if grep -qxs cfw "$VSETUP_DEVICES/ios27/.create-state" 2>/dev/null; then
    echo 'PROGRESS Phone already made; skipping creation.'
else
    # The phone's first start is left to Windows: WSL has only a software Vulkan driver, which
    # stopped it every time, and the Windows graphics driver is faster anyway.
    ./setup/create-vm.sh --device iPhone17,3 --ios 27.0.1 --scale 2 --name ios27 --no-first-boot -y
fi
./setup/start-vm.sh --stop ios27
'@)
    try { Stop-UsbHelpers } catch {}
    # A copy that was interrupted starts over; a finished or foreign one is left to the step below.
    $disk = Join-Path $Destination 'Disk.img'
    if (-not (Test-Path -LiteralPath (Join-Path $Destination '.vphone-copy-done')) -and
        ((Test-Path -LiteralPath (Join-Path $Destination '.vphone-copy-started')) -or -not (Get-ChildItem -LiteralPath $Destination -Force | Select-Object -First 1))) {
        [IO.File]::Create((Join-Path $Destination '.vphone-copy-started')).Close()
        [IO.File]::Create($disk).Close()
        & fsutil.exe sparse setflag $disk | Out-Null
        if ($LASTEXITCODE -ne 0) { Write-ProgressLine 'PROGRESS This drive has no sparse files: the phone will take its full 64 GB.' }
    }
    Invoke-MakeStep 6 'Copy phone to Windows and verify' ($prefix + "`n" + 'dest=' + (Quote-Bash $linuxDestination) + @'

src="$VSETUP_DEVICES/ios27"
for f in Disk.img nvram.bin ecid config.plist; do [ -s "$src/$f" ] || { echo "Missing source file: $f"; exit 1; }; done
if [ -f "$dest/.vphone-copy-done" ] && cmp -s "$src/.create-state" "$dest/.create-state"; then
    valid=1
    for f in Disk.img nvram.bin ecid config.plist; do [ -s "$dest/$f" ] && [ "$(stat -c %s "$src/$f")" = "$(stat -c %s "$dest/$f")" ] || valid=0; done
    [ "$valid" = 0 ] || { echo 'PROGRESS Windows copy already complete; skipping copy.'; exit 0; }
fi
if [ -n "$(ls -A "$dest")" ] && [ ! -f "$dest/.vphone-copy-started" ]; then
    echo 'Destination is not empty. Choose an empty folder; existing phone data will not be overwritten.'; exit 1
fi
touch "$dest/.vphone-copy-started"
free=$(df -Pk "$dest" | awk 'NR==2 {print $4}')
used=$(du -sk "$dest" | awk '{print $1}')
needed=$(du -sk "$src" | awk '{print $1}')
[ "$((free + used))" -ge "$needed" ] || { echo 'Not enough free space at the Windows destination to finish the phone copy.'; exit 1; }
echo "PROGRESS Copying $((needed / 1048576)) GB to Windows."
# Disk.img was created by Windows as an empty sparse file; writing only its used blocks keeps it
# as small as it is in WSL. Everything else is copied normally.
size=$(stat -c %s "$src/Disk.img")
[ "$(stat -c %s "$dest/Disk.img" 2>/dev/null || echo 0)" = 0 ] || { echo 'The Windows disk file is not new.'; exit 1; }
truncate -s "$size" "$dest/Disk.img"
dd if="$src/Disk.img" of="$dest/Disk.img" bs=4M conv=sparse,notrunc status=none
(cd "$src" && find . -mindepth 1 -maxdepth 1 ! -name Disk.img -exec cp -r {} "$dest/" ';')
# A full comparison reads 64 GB back through WSL and takes over an hour. Compare every size, the
# contents of the small files, and 256 places spread over the disk.
echo 'PROGRESS Checking the copy.'
[ "$(stat -c %s "$dest/Disk.img")" = "$size" ] || { echo 'Copy verification failed: Disk.img size'; exit 1; }
for f in nvram.bin ecid config.plist; do cmp -s "$src/$f" "$dest/$f" || { echo "Copy verification failed: $f"; exit 1; }; done
i=0
while [ "$i" -lt 256 ]; do
    at=$((i * (size / 256)))
    cmp -s -n 1048576 -i "$at" "$src/Disk.img" "$dest/Disk.img" || { echo "Copy verification failed: Disk.img at $at"; exit 1; }
    i=$((i + 1))
done
touch "$dest/.vphone-copy-done"
'@)
    foreach ($name in 'Disk.img', 'nvram.bin', 'ecid', 'config.plist') {
        if (-not (Test-Path -LiteralPath (Join-Path $Destination $name) -PathType Leaf)) { throw "Windows copy has no $name." }
    }
    Write-ProgressLine "DONE $Destination"
} catch {
    $reason = $_.Exception.Message
    try { Write-ProgressLine "FAILED $reason" } catch {}
    exit 1
} finally {
    try { & wsl.exe @wslDistro -u root -- rm -f /etc/sudoers.d/vphone-windows-make 2>$null | Out-Null } catch {}
}
