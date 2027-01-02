#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
[ "$(uname -s)" = Linux ] || { echo "Build Streamly Gate memerlukan Linux." >&2; exit 1; }
usage() {
    echo "Penggunaan: $0 [--target linux-x86_64|linux-arm64]" >&2
    exit 2
}
destination=.
if [ "$#" -eq 0 ]; then
    arch=$(uname -m)
else
    [ "$#" -eq 2 ] && [ "$1" = --target ] || usage
    arch=$2
fi
case "$arch" in
    x86_64|amd64|linux-x64|linux-x86_64)
        cpu=x86_64
        platform=linux-x86_64
        machine='Advanced Micro Devices X86-64'
        ;;
    aarch64|arm64|linux-arm64)
        cpu=aarch64
        platform=linux-arm64
        machine=AArch64
        ;;
    *) usage ;;
esac
target=$cpu-unknown-linux-musl
if [ "$#" -gt 0 ]; then destination="dist/$platform"; fi
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
export LC_ALL=C
command -v readelf >/dev/null || { echo "Instal binutils untuk memeriksa target ELF." >&2; exit 1; }

# Keep the native provider and the Blood runtime on the same musl target.
pkg="$out/server"
mkdir -p "$pkg/native/web"
apps/gateway/build-openssl.sh "$cpu" "$pkg/native"
blood pkg fetch

# Resolve only the locked package assets. Leave the package cache untouched.
package_dir() {
    blood pkg info "$1" | sed -n 's/^  cached: //p'
}
web=$(package_dir ui.web)/js
ui=$(package_dir ui)
test -f "$web/window.js" || { echo "Jalankan blood pkg fetch terlebih dahulu." >&2; exit 1; }
blood build streamlygateweb --target wasm32-unknown-unknown --emit cdylib -o "$out/surface.wasm"
install -m 644 apps/gateway/dashboard.html apps/gateway/login.html apps/gateway/frontend/bridge.js apps/desktop/host/native/viewer.html "$out/"
notice() {
    echo '/*'
    cat apps/gateway/frontend/BLOOD-LICENSE.txt
    echo '*/'
}
for module in abi editor host render trap; do
    { notice; cat "$web/$module.js"; } > "$out/$module.js"
done
{ notice; cat "$ui/linux/shaders.wgsl.inc"; } > "$out/ui.wgsl"

# ui.web 0.0.23 keeps the Wasm handle private. Attach the bridge at open and step.
{
    notice
    echo "import { bindGateway } from './bridge.js'"
    sed '/if (!handle) throw/a\
  const flushGateway = await bindGateway(e, handle, alloc)
        /if (!ok) throw.*Surface rejected frame/a\
        flushGateway()
    ' "$web/window.js"
} > "$out/window.js"
grep -q 'const flushGateway' "$out/window.js"
grep -q 'flushGateway()' "$out/window.js"
# Stage a standalone Blood package so generated inputs never touch the source
# tree. Only these public assets and the private viewer template are embedded.
cp apps/gateway/*.blood "$pkg/"
cp apps/gateway/native/*.c apps/gateway/native/install.sh "$pkg/native/"
set -- dashboard.html login.html viewer.html surface.wasm ui.wgsl abi.js bridge.js editor.js host.js render.js trap.js window.js
{
    echo '#pragma clang diagnostic ignored "-Wc23-extensions"'
    for file do
        test -s "$out/$file"
        mv "$out/$file" "$pkg/native/web/"
        id=$(echo "$file" | tr . _)
        echo "static const unsigned char $id[] = {"
        printf '#embed "web/%s"\n' "$file"
        echo '};'
    done
    echo 'static const struct asset assets[] = {'
    for file do
        id=$(echo "$file" | tr . _)
        printf '    {"%s", %s, sizeof %s},\n' "$file" "$id" "$id"
    done
    echo '};'
} > "$pkg/native/assets.inc"

# Keep the server portable across CPU generations, independently of the build host.
(cd "$pkg" && BLOOD_CPU=generic blood build streamlygate.main --target "$target" -o "$out/gateway")
# Check before publishing: both a loader and a shared-library dependency
# would break deployment to a filesystem containing only the executable.
readelf -W -h -l -d -V "$out/gateway" > "$out/elf.txt"
grep -F "Machine:" "$out/elf.txt" | grep -Fq "$machine" || {
    echo "Arsitektur ELF tidak sesuai dengan $target." >&2
    exit 1
}
if grep -Eq 'INTERP|NEEDED|GLIBC_' "$out/elf.txt"; then
    echo "Build ditolak karena gateway masih memiliki dependensi dinamis." >&2
    exit 1
fi
mkdir -p "$destination"
install -m 755 "$out/gateway" "$destination/streamly-gate"
echo "Streamly Gate $platform: $destination/streamly-gate"
