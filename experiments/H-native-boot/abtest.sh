#!/bin/bash
# abtest.sh <label> [affinity-hex]: boot with the current environment, warm up, run two scroll benchmarks,
# optionally pin QEMU to an affinity mask and run two more, then shut down cleanly.
cd /d/github/vphone-windows
export REIMS_VGPU_STATS=1
[ -f _work/vm-ios27/serial.log ] && mv _work/vm-ios27/serial.log _work/vm-ios27/serial-ab-$(date +%H%M%S).log
powershell -NoProfile -ExecutionPolicy Bypass -File app/vphone.ps1 -NoBar > /dev/null
n=0; until python3 app/vphoned.py health 2>/dev/null | grep -q '"status": "ok"' || [ $n -ge 60 ]; do sleep 5; n=$((n+1)); done
n=0; until python3 app/vphoned.py unlock 2>/dev/null | grep -q '"locked": false' || [ $n -ge 20 ]; do sleep 3; n=$((n+1)); done
# Post-boot services keep several guest cores busy for a while; wait until they settle.
n=0; until [ "$(python3 app/vphoned.py top 6 2>/dev/null | awk '/total/{print int($1)}')" -lt 60 ] 2>/dev/null || [ $n -ge 40 ]; do sleep 4; n=$((n+1)); done
echo "guest idle after $((n*10))s"
python3 app/vphoned.py rpc apps.launch '{"bundle_id":"com.apple.Preferences"}' > /dev/null; sleep 6
(cd _work && python3 scroll.py 25)
echo "$1: $(bash _work/bench.sh 30)"; echo "$1: $(bash _work/bench.sh 30)"
if [ -n "$2" ]; then
  powershell -NoProfile -Command "(Get-Process qemu-system-aarch64).ProcessorAffinity = [IntPtr]$2"
  sleep 2
  echo "$1 +affinity $2: $(bash _work/bench.sh 30)"; echo "$1 +affinity $2: $(bash _work/bench.sh 30)"
fi
grep barrierstat _work/vm-ios27/qemu.err.log | tail -4
powershell -NoProfile -ExecutionPolicy Bypass -File app/vphone.ps1 -Stop | tail -1
