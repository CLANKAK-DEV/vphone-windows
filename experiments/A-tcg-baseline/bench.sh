#!/bin/sh
# Runs as PID 1 inside the Debian installer initrd (rdinit=/bench.sh).
# Prints one "RESULT name seconds" line per workload, then powers off.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
mount -t proc proc /proc
mount -t sysfs sys /sys 2>/dev/null
mount -t devtmpfs dev /dev 2>/dev/null

now() { read up _ </proc/uptime; echo "$up"; }
# elapsed A B -> B-A with two decimals, using integer shell arithmetic
elapsed() {
    a=$(echo "$1" | tr -d .); b=$(echo "$2" | tr -d .)
    a=${a#0}; b=${b#0}
    d=$((b - a))
    echo "$((d / 100)).$(printf %02d $((d % 100)))"
}
run() {
    name=$1; shift
    t0=$(now); "$@" >/dev/null 2>&1; t1=$(now)
    echo "RESULT $name $(elapsed "$t0" "$t1")"
}

w_loop()    { i=0; while [ $i -lt 200000 ]; do i=$((i + 1)); done; }
w_syscall() { dd if=/dev/zero of=/dev/null bs=1 count=300000; }
w_hash()    { dd if=/dev/zero bs=1M count=64 | sha256sum; }
w_md5()     { dd if=/dev/zero bs=1M count=64 | md5sum; }
w_awk()     { awk 'BEGIN { s = 0; for (i = 0; i < 2000000; i++) s += i % 7; print s }'; }
w_sort()    { seq 1 300000 | sort -r | wc -l; }
w_fork()    { i=0; while [ $i -lt 1000 ]; do /bin/true; i=$((i + 1)); done; }
w_memcpy()  { dd if=/dev/zero of=/dev/null bs=1M count=2048; }

echo "BENCH-START boot_uptime=$(now)"
echo "FEATURES $(grep -m1 Features /proc/cpuinfo)"
echo "KERNEL $(uname -r)"
echo "TOOLS $(for t in dd sha256sum md5sum gzip wc true cat grep sed awk tar sort find head seq; do command -v $t >/dev/null 2>&1 && printf '%s ' $t; done)"
for round in 1; do
    run loop$round w_loop
    run syscall$round w_syscall
    run hash$round w_hash
    run md5$round w_md5
    run awk$round w_awk
    run sort$round w_sort
    run fork$round w_fork
    run memcpy$round w_memcpy
done
echo "BENCH-END"
echo o >/proc/sysrq-trigger
sleep 30
