#!/bin/sh
# Build the native providers inside this checkout. No system installs.
set -eu
cd "$(dirname "$0")/.."
prefix="$PWD/.rtc-deps"
jobs=${JOBS:-4}
# Blood reserves .blood/ for its store and rejects native linker inputs there.
mkdir -p "$prefix/src"
if [ "$(uname -s)" = Darwin ]; then
  export MACOSX_DEPLOYMENT_TARGET=${MACOSX_DEPLOYMENT_TARGET:-15.0}
fi
command -v cmake >/dev/null || { echo "Install CMake and put cmake on PATH" >&2; exit 1; }

cd "$prefix/src"
build=$(mktemp -d "$PWD/build.XXXXXXXX")
trap 'rm -rf "$build"' EXIT
fetch() {
  archive="$1.tar.gz"
  if [ ! -f "$archive" ]; then
    curl -fLsS --retry 3 -o "$build/$archive" "$2"
    mv "$build/$archive" "$archive"
  fi
  echo "$3  $archive" | shasum -a 256 -c -
  tar -xzf "$archive" -C "$build"
}

fetch openssl-3.5.10 \
  https://github.com/openssl/openssl/releases/download/openssl-3.5.10/openssl-3.5.10.tar.gz \
  809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03
fetch libsrtp-2.8.3 \
  https://codeload.github.com/cisco/libsrtp/tar.gz/refs/tags/v2.8.3 \
  dd658603493bfca0c66acee174c9655083a267f56f69d92a9d931300eb21b059
fetch usrsctp-0.9.5.0 \
  https://codeload.github.com/sctplab/usrsctp/tar.gz/refs/tags/0.9.5.0 \
  260107caf318650a57a8caa593550e39bca6943e93f970c80d6c17e59d62cd92

cd "$build"
(
  cd openssl-3.5.10
  ./Configure --prefix="$prefix" --libdir=lib no-shared no-tests no-apps no-docs
  make -j"$jobs" build_libs
  make install_dev
)
(
  cd libsrtp-2.8.3
  ./configure --prefix="$prefix" --enable-openssl --with-openssl-dir="$prefix"
  make -j"$jobs" libsrtp2.a
  make install
)
cmake -S usrsctp-0.9.5.0 -B build-sctp -DCMAKE_INSTALL_PREFIX="$prefix" \
  -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DCMAKE_BUILD_TYPE=Release \
  -Dsctp_build_programs=OFF -Dsctp_werror=OFF -Dsctp_debug=OFF
cmake --build build-sctp -j "$jobs"
cmake --install build-sctp

mkdir -p "$prefix/licenses"
cp openssl-3.5.10/LICENSE.txt "$prefix/licenses/OpenSSL.txt"
cp libsrtp-2.8.3/LICENSE "$prefix/licenses/libSRTP.txt"
cp usrsctp-0.9.5.0/LICENSE.md "$prefix/licenses/usrsctp.md"
