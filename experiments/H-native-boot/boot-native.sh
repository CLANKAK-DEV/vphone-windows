#!/bin/bash
export PATH=/d/msys64/clang64/bin:/usr/bin:$PATH
export VPHONE_HOST_TUNING_LOG=1 RUST_BACKTRACE=1
cd /d/github/vphone-windows/_work/vm-ios27
GFX=${GFX:-1} exec bash ../../experiments/H-native-boot/run.sh "$PWD" -qmp tcp:127.0.0.1:4455,server=on,wait=off > run.out 2>&1
