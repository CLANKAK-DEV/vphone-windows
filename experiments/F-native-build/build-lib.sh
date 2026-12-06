#!/bin/bash
# Build the Windows graphics library, refresh the dist prefix, relink QEMU.
export PATH=/d/msys64/clang64/bin:/usr/bin:$PATH:/c/Users/evere/.cargo/bin
export CARGO_TARGET_DIR=D:/github/vphone-windows/_work/vp/target
export CARGO_HOME=D:/github/vphone-windows/_work/vp/target/cargo-home CARGO_NET_OFFLINE=true
export CMAKE_GENERATOR=Ninja CC=D:/msys64/clang64/bin/clang.exe CXX=D:/msys64/clang64/bin/clang++.exe
W=/d/github/vphone-windows/_work
cd $W/vp/reims-vgpu || exit 1
cargo build --release -p reims-vgpu-c --features vulkan --target x86_64-pc-windows-gnullvm > $W/build-lib.log 2>&1
rc=$?; echo "CARGO_EXIT=$rc"
[ $rc = 0 ] || { grep -E "^error" -A12 $W/build-lib.log | head -60; exit 1; }
cp -f $W/vp/target/x86_64-pc-windows-gnullvm/release/libreims_vgpu_c.a $W/vp/dist/lib/libreims_vgpu.a
cp -f crates/reims-vgpu-c/include/reims_vgpu.h $W/vp/dist/include/
cd $W/qemu-vphone/build && ninja qemu-system-aarch64.exe > $W/build-qemu.log 2>&1
echo "NINJA_EXIT=$?"; tail -2 $W/build-qemu.log | cut -c1-200
