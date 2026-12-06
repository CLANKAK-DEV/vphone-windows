#!/bin/bash
# bench.sh <seconds>: scroll Settings and print the average presented frames per second.
cd /d/github/vphone-windows/_work
L=$(grep -c stats vm-ios27/qemu.err.log)
python3 scroll.py ${1:-30}
sleep 1
grep stats vm-ios27/qemu.err.log | tail -n +$((L+2)) | head -n ${1:-30} | awk '{v=$6+0; s+=v; n++; if(v<m||n==1)m=v; if(v>M)M=v; a[n]=v} END{asort(a); printf "avg %.1f  median %.1f  min %.0f  max %.0f  (n=%d)\n", s/n, a[int((n+1)/2)], m, M, n}'
