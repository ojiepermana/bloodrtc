#!/bin/sh
# Build only from source. Keep native providers, Blood's store and the
# package cache independent of any previous run or regression tools.
set -eu
umask 077
cd "$(dirname "$0")/../.."
test "$(uname -sm)" = 'Darwin arm64'
build=$(mktemp -d "${TMPDIR:-/tmp}/streamlyrtc-clean.XXXXXX")
trap 'rm -rf "$build"' EXIT
trap 'exit 1' INT TERM HUP
mkdir -p "$build"/home "$build"/pkg "$build"/tools "$build"/tmp
for tool in /usr/bin/* /bin/*; do
    case "${tool##*/}" in python*|pip*|idle*|*python*|pydoc*) continue;; esac
    if [ -x "$tool" ] && [ ! -e "$build/tools/${tool##*/}" ]; then ln -s "$tool" "$build/tools/"; fi
done
for tool in blood cmake; do
    source=$(command -v "$tool")
    file -L "$source" | grep 'Mach-O.*arm64'
    ln -s "$source" "$build/tools/$tool"
done
mkdir "$build/src"
cp package.lock workspace.blood "$build/src/"
mkdir -p "$build/src/tools"
cp -R tools/probes "$build/src/tools/"
for package in packages/rtc apps/desktop/host apps/desktop/viewer; do
    mkdir -p "$build/src/$package"
    cp "$package/"*.blood "$build/src/$package/"
    cp -R "$package/native" "$build/src/$package/"
done
mkdir -p "$build/src/packages/rtc/scripts" "$build/src/tests/e2e"
cp packages/rtc/scripts/prepare-rtc.sh "$build/src/packages/rtc/scripts/"
cp apps/desktop/*.h "$build/src/apps/desktop/"
mkdir -p "$build/src/apps/icons"
cp apps/icons/Host.png apps/icons/Viewer.png "$build/src/apps/icons/"
cp tests/e2e/desktop-macos.sh tests/e2e/host-panel.m tests/e2e/single-instance.m tests/e2e/viewer-trust.m tests/e2e/host-standby.m tests/e2e/desktop-access-unit.m tests/e2e/rebind.c "$build/src/tests/e2e/"
cd "$build/src"
env -i HOME="$build/home" BLOOD_PKG_CACHE="$build/pkg" TMPDIR="$build/tmp" PATH="$build/tools" /bin/sh -eu <<'CLEAN'
test ! -e packages/rtc/.rtc-deps
test -z "$(ls -A "$HOME")"
test -z "$(ls -A "$BLOOD_PKG_CACHE")"
for command in python python3 aiortc node uv; do
    if command -v "$command"; then exit 1; fi
done
blood --version
cmake --version
blood pkg fetch
blood check
./packages/rtc/scripts/prepare-rtc.sh >native.log 2>&1 || { tail -50 native.log >&2; exit 1; }
grep 'tar.gz: OK' native.log
BLOOD_NO_VERDICT_CACHE=1 blood test
./tests/e2e/desktop-macos.sh
CLEAN
echo 'PASS 0033 native clean build and desktop'
