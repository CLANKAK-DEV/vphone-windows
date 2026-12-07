#!/usr/bin/env bash
# Run in MSYS2 CLANG64. All generated files stay below --out.
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
out="$repo/_work/out"
mode=release
pgo=1
usage() {
    echo 'Usage: build/build.sh [--debug | --no-pgo | --pgo-generate] [--out DIR]'
}
while (($#)); do
    case "$1" in
        --debug) mode=debug; shift ;;
        # Instrumented QEMU: running it writes *.profraw files below <out>/pgo-raw when it exits.
        --pgo-generate) mode=pgo-gen; shift ;;
        --no-pgo) pgo=; shift ;;
        --out) [[ $# -ge 2 && -n $2 ]] || { usage >&2; exit 2; }; out=$2; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done
[[ ${MSYSTEM:-} == CLANG64 ]] || { echo 'Run this script in MSYS2 CLANG64.' >&2; exit 1; }
export PATH="/clang64/bin:/usr/bin:$HOME/.cargo/bin:$PATH"
# rustup installs under the Windows profile, which is not MSYS2's home.
[[ -n ${USERPROFILE:-} ]] && PATH="$PATH:$(cygpath -u "$USERPROFILE")/.cargo/bin"
for tool in git cargo cmake ninja meson pkg-config clang clang++ python cygpath xz cmp; do
    command -v "$tool" >/dev/null || { echo "Required tool missing: $tool" >&2; exit 1; }
done
out=$(cygpath -au "$out")
# Resolve existing ancestors too, before creating output (including junctions/symlinks).
out=$(realpath -m "$out")
case "${out,,}/" in
    "${repo,,}/external/"*) echo '--out must be outside external/.' >&2; exit 2 ;;
esac
for name in qemu-vphone reims-vgpu metal2vulkan; do
    [[ -f "$repo/external/$name/.git" || -d "$repo/external/$name/.git" ]] || {
        echo 'Initialize sources: git submodule update --init --depth 1' >&2; exit 1;
    }
done
# QEMU's configure takes the include and library paths unquoted.
[[ $out != *" "* ]] || { echo '--out must not contain spaces.' >&2; exit 2; }
mkdir -p "$out"
prefix="$out/prefix/$mode"
mkdir -p "$prefix/lib/pkgconfig" "$prefix/include"
prefix_win=$(cygpath -am "$prefix")
export CARGO_TARGET_DIR
CARGO_TARGET_DIR=$(cygpath -am "$out/target")
export CMAKE_GENERATOR=Ninja
export CC CXX
CC=$(cygpath -am /clang64/bin/clang.exe)
CXX=$(cygpath -am /clang64/bin/clang++.exe)

# lzfse is not supplied by MSYS2. Use the revision used by the original build.
lzfse_rev=e634ca58b4821d9f3d560cdc6df5dec02ffc93fd
lzfse_src="$out/sources/lzfse-$lzfse_rev"
if [[ ! -d "$lzfse_src/.git" ]]; then
    mkdir -p "$lzfse_src"
    git -C "$lzfse_src" init
    git -C "$lzfse_src" remote add origin https://github.com/lzfse/lzfse.git
fi
if ! git -C "$lzfse_src" cat-file -e "$lzfse_rev^{commit}" 2>/dev/null; then
    git -C "$lzfse_src" fetch --depth 1 origin "$lzfse_rev"
fi
git -C "$lzfse_src" checkout --detach "$lzfse_rev"
cmake -S "$(cygpath -am "$lzfse_src")" -B "$(cygpath -am "$out/lzfse-$mode")" \
    -G Ninja -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_SHARED_LIBS=OFF -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_INSTALL_PREFIX="$prefix_win"
cmake --build "$(cygpath -am "$out/lzfse-$mode")"
cmake --install "$(cygpath -am "$out/lzfse-$mode")"

profile=release
cargo_args=(--release)
cflags='-O3 -DNDEBUG -DG_DISABLE_ASSERT'
qemu_args=(--disable-qom-cast-debug)
if [[ $mode == debug ]]; then
    # Preserve the normal QEMU build's assertions; Cargo dev also enables assertions.
    profile=debug
    cargo_args=()
    cflags='-O2'
    qemu_args=()
fi
# Only QEMU's C code is profiled: the graphics library uses little CPU.
case $mode in
    pgo-gen)
        mkdir -p "$out/pgo-raw"
        cflags+=" -fprofile-generate=$(cygpath -am "$out/pgo-raw")"
        pgo_ld=-fprofile-generate ;;
    release)
        pgo_ld=
        if [[ -n $pgo ]]; then
            xz -dc "$repo/build/qemu.profdata.xz" > "$out/qemu.profdata.new"
            cmp -s "$out/qemu.profdata.new" "$out/qemu.profdata" || cp "$out/qemu.profdata.new" "$out/qemu.profdata"
            rm "$out/qemu.profdata.new"
            # Functions changed since the profile was taken are built without it.
            cflags+=" -fprofile-use=$(cygpath -am "$out/qemu.profdata") -Wno-profile-instr-unprofiled -Wno-profile-instr-out-of-date"
        fi ;;
    *) pgo_ld= ;;
esac
(
    cd "$repo/external/reims-vgpu"
    cargo build --locked "${cargo_args[@]}" -p reims-vgpu-c --features vulkan \
        --target x86_64-pc-windows-gnullvm
)
cp "$out/target/x86_64-pc-windows-gnullvm/$profile/libreims_vgpu_c.a" "$prefix/lib/libreims_vgpu.a"
cp "$repo/external/reims-vgpu/crates/reims-vgpu-c/include/reims_vgpu.h" "$prefix/include/"
cat > "$prefix/lib/pkgconfig/reims-vgpu.pc" <<'EOF'
prefix=${pcfiledir}/../..
libdir=${prefix}/lib
includedir=${prefix}/include

Name: reims-vgpu
Description: The host side of the paravirtualized GPU (Windows host build)
Version: 0.1.0
Libs: -L${libdir} -lreims_vgpu
Libs.private: -lm -lkernel32 -luser32 -lgdi32 -lwinmm -limm32 -lole32 -loleaut32 -lversion -luuid -ladvapi32 -lsetupapi -lshell32 -lntdll -luserenv -lws2_32 -ldbghelp -lsynchronization -lc++
Cflags: -I${includedir}
EOF
export PKG_CONFIG_PATH="$prefix/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"

# QEMU downloads Meson subprojects into its source tree. Use a local checkout of
# the pinned commit below out, so those downloads never touch external/.
qemu_rev=$(git -C "$repo/external/qemu-vphone" rev-parse HEAD)
qemu_src="$out/sources/qemu-vphone"
if [[ ! -d "$qemu_src/.git" ]]; then
    git clone --no-hardlinks --no-checkout "$repo/external/qemu-vphone" "$qemu_src"
fi
if ! git -C "$qemu_src" cat-file -e "$qemu_rev^{commit}" 2>/dev/null; then
    git -C "$qemu_src" fetch --depth 1 origin "$qemu_rev"
fi
git -C "$qemu_src" checkout --detach "$qemu_rev"
git -C "$qemu_src" submodule update --init --depth 1 -- util/mlib
qemu_build="$out/qemu-$mode"
mkdir -p "$qemu_build"
cd "$qemu_build"
"$qemu_src/configure" --target-list=aarch64-softmmu \
    "--extra-cflags=-I$prefix_win/include $cflags" \
    "--extra-ldflags=-L$prefix_win/lib $pgo_ld" \
    --enable-lzfse --enable-slirp --enable-zstd --enable-nettle --enable-gnutls --enable-sdl \
    --disable-gtk --disable-werror "${qemu_args[@]}" -Dpvg=enabled
ninja qemu-system-aarch64.exe
printf '\n%s\n' "$(cygpath -aw "$qemu_build/qemu-system-aarch64.exe")"
