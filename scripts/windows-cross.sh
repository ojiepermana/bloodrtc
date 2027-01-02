#!/bin/sh
# Build and inspect Windows x64 binaries locally. Never execute or publish them.
# Supply an unpacked LLVM-MinGW UCRT toolchain and the four source archives.
set -eu
: "${LLVM_MINGW:?set LLVM_MINGW to the unpacked LLVM-MinGW directory}"
: "${STREAMLY_ARCHIVES:?set STREAMLY_ARCHIVES to the directory containing the source archives}"
root=$(cd "$(dirname "$0")/.." && pwd)
archives=$(cd "$STREAMLY_ARCHIVES" && pwd)
toolchain=$(cd "$LLVM_MINGW" && pwd)
export PATH="$toolchain/bin:$PATH"
jobs=${JOBS:-4}
cc=x86_64-w64-mingw32-clang
for tool in blood cmake make perl shasum "$cc" llvm-readobj; do command -v "$tool" >/dev/null; done
work=$(mktemp -d "${TMPDIR:-/tmp}/streamlyrtc-win.XXXXXXXX")
echo "Local cross-build directory: $work"
cd "$work"
work=$PWD
prefix=$work/package/.rtc-deps
mkdir -p "$prefix" obj
rtc=$root
if [ -f "$root/packages/rtc/package.blood" ]; then rtc=$root/packages/rtc; fi
cp "$rtc"/*.blood package/
if [ -f "$root/tools/probes/probe.blood" ]; then cp "$root/tools/probes/probe.blood" package/; fi
cp -R "$rtc/native" package/
cp -R "$rtc/scripts" package/

unpack() {
    file="$1.tar.gz"
    (cd "$archives" && echo "$2  $file" | shasum -a 256 -c -)
    tar xf "$archives/$file"
}

unpack openssl-3.5.10 809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03
unpack libsrtp-2.8.3 dd658603493bfca0c66acee174c9655083a267f56f69d92a9d931300eb21b059
unpack usrsctp-0.9.5.0 260107caf318650a57a8caa593550e39bca6943e93f970c80d6c17e59d62cd92
unpack zlib-1.4 02dd159783677a749c04adbdd02b55b8a2bcc7e054f51b76b549199a916ad584

(
    cd openssl-3.5.10
    unset CC
    ./Configure mingw64 --cross-compile-prefix=x86_64-w64-mingw32- \
        --prefix="$prefix" --libdir=lib no-shared no-tests no-apps no-docs no-asm
    make -j"$jobs" build_libs
    make install_dev
)
provider() {
    src=$1
    shift
    cmake -S "$src" -B "build-$src" -DCMAKE_SYSTEM_NAME=Windows \
        -DCMAKE_SYSTEM_PROCESSOR=x86_64 -DCMAKE_C_COMPILER="$cc" \
        -DCMAKE_CXX_COMPILER=x86_64-w64-mingw32-clang++ \
        -DCMAKE_RC_COMPILER=x86_64-w64-mingw32-windres \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$prefix" \
        -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DBUILD_SHARED_LIBS=OFF "$@"
    cmake --build "build-$src" -j "$jobs"
    cmake --install "build-$src"
}
provider zlib-1.4 -DZLIB_BUILD_TESTING=OFF -DZLIB_BUILD_SHARED=OFF
provider usrsctp-0.9.5.0 -Dsctp_build_programs=OFF -Dsctp_werror=OFF -Dsctp_debug=OFF
provider libsrtp-2.8.3 -DENABLE_OPENSSL=ON -DOPENSSL_ROOT_DIR="$prefix" \
    -DOPENSSL_INCLUDE_DIR="$prefix/include" -DOPENSSL_CRYPTO_LIBRARY="$prefix/lib/libcrypto.a" \
    -DOPENSSL_SSL_LIBRARY="$prefix/lib/libssl.a" -DLIBSRTP_TEST_APPS=OFF -DENABLE_WARNINGS_AS_ERRORS=OFF

# Blood emits Windows MSVC IR. Regenerate the x64 objects for the GNU UCRT
# driver so stack probes and CRT startup use the same ABI as the linker.
(cd package && blood build --release --target x86_64-pc-windows-msvc \
    --emit ir streamlyrtc.probe.main -o "$work/ir")
grep -q '^target: x86_64-pc-windows-msvc$' ir/MANIFEST.txt
grep -q -- '-D_WIN32_WINNT=0x0A00' ir/MANIFEST.txt
for shard in ir/*.ll; do
    "$cc" -O3 -march=x86-64-v3 -ffp-contract=off -Wno-override-module \
        -ffunction-sections -fdata-sections -c "$shard" -o "obj/$(basename "$shard").o"
done
compile() {
    "$cc" -std=c11 -O2 -D_WIN32_WINNT=0x0A00 -I"$prefix/include" -Wall -Wextra -Werror "$@"
}
for src in transport sctp; do
    compile -c "package/native/$src.c" -o "obj/$src.o"
done
set -- -L"$prefix/lib" -lusrsctp -lsrtp2 -lssl -lcrypto -lzs -lws2_32 -liphlpapi \
    -lcrypt32 -ladvapi32 -luser32 -lgdi32 -lbcrypt -lsynchronization -lonecore
"$cc" -o probe.exe obj/*.o ir/blood0.res "$@" -Wl,--gc-sections
compile package/scripts/transport_test.c "$@" -o transport_test.exe
for exe in probe.exe transport_test.exe; do
    llvm-readobj --file-headers --coff-imports "$exe" >"$exe.txt"
    grep 'Machine: IMAGE_FILE_MACHINE_AMD64' "$exe.txt"
    grep -i 'Name: WS2_32.dll' "$exe.txt"
    grep 'Symbol: WSAEventSelect' "$exe.txt"
    shasum -a 256 "$exe"
done
echo "Cross-linked only, Windows execution pending: $work"
