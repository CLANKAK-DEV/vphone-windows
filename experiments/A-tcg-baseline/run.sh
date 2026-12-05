#!/bin/bash
# Usage: run.sh <work-dir-with-linux-and-initrd.gz> <label> <cpu-spec> [smp]
# Env: QEMU (binary, default qemu-system-aarch64 from PATH), ACCEL_OPTS (default thread=multi).
# Works in MSYS2 CLANG64 on Windows and in any Linux shell (same script for both hosts).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=$1; label=$2; cpu=$3; smp=${4:-4}

# Append bench.sh to the installer initrd as a second cpio archive.
ov=$work/overlay; rm -rf "$ov"; mkdir -p "$ov"
tr -d '\r' <"$here/bench.sh" >"$ov/bench.sh"; chmod 755 "$ov/bench.sh"
(cd "$ov" && echo bench.sh | cpio -o -H newc --quiet | gzip -c) >"$work/overlay.cpio.gz"
cat "$work/initrd.gz" "$work/overlay.cpio.gz" >"$work/initrd-bench.gz"

log=$work/$label.log
start=$(date +%s.%N)
(cd "$work" && "${QEMU:-qemu-system-aarch64}" -M virt -cpu "$cpu" -smp "$smp" -m 2048 \
    -accel "tcg,${ACCEL_OPTS:-thread=multi}" -display none -monitor none -no-reboot \
    -kernel linux -initrd initrd-bench.gz \
    -append "console=ttyAMA0 rdinit=/bench.sh quiet panic=-1" \
    -serial "file:$label.log")
end=$(date +%s.%N)
echo "== $label (cpu=$cpu smp=$smp) wall=$(echo "$end - $start" | bc)s"
grep -aE "^(BENCH|KERNEL|TOOLS|RESULT)" "$log" | tr -d '\r'
