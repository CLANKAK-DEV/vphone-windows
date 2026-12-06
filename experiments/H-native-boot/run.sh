#!/bin/bash
# Boot a vphone VM folder with the natively built Windows QEMU (MSYS2 CLANG64 shell).
#
#   run.sh <vm-dir> [extra qemu args...]
#
# <vm-dir> is a copy of the folder setup/create-vm.sh made (Disk.img, nvram.bin, SEPStorage,
# the two ROMs, config.plist, ecid). This is run-vphone.sh's command line for a Windows host:
# no vsock (vhost is Linux's) and, until the graphics library is ported, no GPU device.
#
# Env: QEMU, SMP (default 8), MEM (default 8G), TB_SIZE (MiB, default 2048),
#      LOG (serial log file, default <vm-dir>/serial.log), GFX=1 (needs a QEMU built with pvg).
set -euo pipefail

VM=${1:?usage: run.sh <vm-dir> [qemu args...]}
shift
# QEMU is a native program: give it drive-letter paths (D:/...), not /d/... ones.
VM=$(cygpath -m "$VM")
here=$(cd "$(dirname "$0")" && pwd)
QEMU=${QEMU:-$here/../../_work/qemu-vphone/build/qemu-system-aarch64.exe}
SMP=${SMP:-8}
MEM=${MEM:-8G}
LOG=$(cygpath -m "${LOG:-$VM/serial.log}")

ecid=$(tr -d ' \r\n' <"$VM/ecid")
plist() {
    python3 -c "import plistlib,sys;print((plistlib.load(open(sys.argv[1],'rb')).get('romImages') or {}).get(sys.argv[2],''))" \
        "$VM/config.plist" "$1" 2>/dev/null || true
}
rom=$(plist avpBooter); rom=${rom:-AVPBooter.vresearch1.bin}
seprom=$(plist avpSEPBooter); seprom=${seprom:-AVPSEPBooter.vresearch1.bin}

machine="vresearch101,ecid=$ecid,sep-rom=$VM/$seprom"
[ -f "$VM/serial" ] && machine+=",serial=$(tr -d ' \r\n' <"$VM/serial")"

# The translation-engine switches run-vphone.sh sets (see docs/PERFORMANCE.md there).
export VPHONE_TARGET_PAGE_BITS=${VPHONE_TARGET_PAGE_BITS:-14}
export VPHONE_TLB_RANGE_PAGES=${VPHONE_TLB_RANGE_PAGES:-1}
export VPHONE_XPAGE_LINKS=${VPHONE_XPAGE_LINKS:-1}
export VPHONE_RET_PREFETCH=${VPHONE_RET_PREFETCH:-2}
export QEMU_TLB_UNSYNCED=${QEMU_TLB_UNSYNCED:-2}
export VPHONE_XHCI_NONREMOVABLE=${VPHONE_XHCI_NONREMOVABLE:-0x1fe}

args=(
    -accel "tcg,tb-size=${TB_SIZE:-2048}"
    -smp "$SMP,maxcpus=$((SMP + 1))" -m "$MEM"
    -bios "$VM/$rom"
    -drive "file=$VM/nvram.bin,if=pflash,format=raw,offset=16384,file.locking=off"
    -drive "file=$VM/Disk.img,if=pflash,format=raw,file.locking=off"
    -drive "file=$VM/Disk.img,if=none,id=root-pci,format=raw,file.locking=off"
    -drive "file=$VM/nvram.bin,if=none,id=aux-pci,format=raw,offset=16384,file.locking=off"
    -serial "file:$LOG" -monitor none -display none
)
[ -f "$VM/SEPStorage" ] &&
    args+=(-drive "file=$VM/SEPStorage,if=none,id=sep-storage,format=raw,file.locking=off")

if [ "${GFX:-0}" = 1 ]; then
    res=${GFX_RES:-$(cat "$VM/gfx-res" 2>/dev/null || echo 860x1864)}
    machine+=",gfx-device=apple-gfx-mmio,memory-backend=ram0,gfx-modes=${GFX_MODES:-$res@60}"
    # Guest RAM as a pagefile-backed section the graphics library maps again (share=on).
    args+=(-object "memory-backend-ram,id=ram0,size=$MEM,share=on"
           -global "apple-gfx-mmio.resolution=$res"
           -global "apple-gfx-mmio.process-isolation=${GFX_ISOLATION:-on}")
    export REIMS_VGPU_WINDOW=${WINDOW:-1}
    export REIMS_VGPU_WINDOW_TITLE=${REIMS_VGPU_WINDOW_TITLE:-vphone-windows}
fi

echo "qemu: $QEMU"
echo "serial log: $LOG"
exec "$QEMU" -M "$machine" "${args[@]}" "$@"
