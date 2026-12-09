#!/bin/bash
# Copy a VM that vphone-cli created on the Mac into vms/NAME and prepare it for Linux.
#
#   tools/import-vm.sh SOURCE NAME
#
# SOURCE is the VM's folder, local or over ssh, e.g.
#   me@my-mac.local:.vphone/machines/myphone     (vphone-cli's default library)
#   /run/media/me/usb/myphone
# The 64 GB disk is copied sparse. A second copy, vms/NAME.pristine, is kept so you
# can start over; on btrfs/XFS it costs no space.
set -euo pipefail
cd "$(dirname "$0")/.."
SRC=${1:?usage: tools/import-vm.sh SOURCE NAME}; NAME=${2:?usage: tools/import-vm.sh SOURCE NAME}
DST=vms/$NAME
[ -e "$DST" ] && { echo "$DST already exists" >&2; exit 1; }
# Copy into $DST.partial and move it to $DST at the end: a copy that fails or is interrupted
# leaves nothing that makes the next try say "already exists".
TMP=$DST.partial
rm -rf "$TMP"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT
rsync -aS "${SRC%/}/config.plist" "$TMP/"
# The boot ROMs config.plist names: OpenAVB.bin/OpenSEP.bin on vphone-cli 2.10+, else Apple's.
roms=$(python3 -I - "$TMP/config.plist" <<'PY'
import plistlib, sys
r = plistlib.load(open(sys.argv[1], "rb")).get("romImages") or {}
print(r.get("avpBooter") or "AVPBooter.vresearch1.bin", r.get("avpSEPBooter") or "AVPSEPBooter.vresearch1.bin")
PY
)
for f in Disk.img nvram.bin $roms; do
  rsync -aS --info=progress2 "${SRC%/}/$f" "$TMP/"
done
# SEPStorage is optional (run-vphone.sh attaches it only when it exists): rsync exits 23 when the
# source has none; any other failure stops the import.
rc=0; rsync -aS --info=progress2 "${SRC%/}/SEPStorage" "$TMP/" || rc=$?
if [ "$rc" != 0 ]; then
  if [ "$rc" = 23 ] && [ ! -e "$TMP/SEPStorage" ]; then echo "(no SEPStorage in the source: the VM does not need one)" >&2; else exit "$rc"; fi
fi
# The launcher needs the machine's ECID, which config.plist stores in machineIdentifier.
python3 -I - "$TMP/config.plist" > "$TMP/ecid" <<'PY'
import plistlib, sys
d = plistlib.load(open(sys.argv[1], "rb"))
print(hex(plistlib.loads(d["machineIdentifier"])["ECID"]))
PY
mv "$TMP" "$DST"
cp -a --reflink=auto "$DST" "$DST.pristine"
echo "Imported $DST (ECID $(cat "$DST/ecid")). Start it with: GFX=1 WINDOW=1 ./run-vphone.sh $DST"
