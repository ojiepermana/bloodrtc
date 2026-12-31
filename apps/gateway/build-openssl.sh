#!/bin/sh
# Run from the workspace root. The server and OpenSSL must use the same libc.
set -eu
arch=$1
dest=$2
case "$arch" in
    x86_64) config=linux-x86_64 ;;
    aarch64) config=linux-aarch64 ;;
    *) exit 2 ;;
esac

root=${BLOOD_MUSL_SYSROOT:-}
for dir in "$root/usr/include/$arch-linux-musl" "$root/include/$arch-linux-musl" "$root/usr/include" "$root/include"; do
    if [ -f "$dir/stdio.h" ] && [ -f "$dir/bits/alltypes.h" ]; then
        include=$dir
        break
    fi
done
if [ -z "${include:-}" ]; then
    echo "Header musl $arch tidak ditemukan. Pasang musl-dev atau atur BLOOD_MUSL_SYSROOT." >&2
    exit 1
fi

version=openssl-3.5.10
digest=809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03
cache="$PWD/.blood/gateway-musl"
mkdir -p "$cache"
key=$(sha256sum "$0" "$include/bits/alltypes.h" | sha256sum | cut -d' ' -f1)
prefix="$cache/$arch-$key"
if [ ! -f "$prefix/lib/libssl.a" ] || [ ! -f "$prefix/lib/libcrypto.a" ]; then
    work=$(mktemp -d)
    trap 'rm -rf "$work"' EXIT
    # OpenSSL also needs Linux UAPI headers. Expose only kernel subtrees,
    # never a second libc's stdio.h or sys/* headers.
    mkdir "$work/uapi"
    for tree in linux asm-generic asm; do
        for base in "$root/usr/include/$arch-linux-gnu" "$root/usr/$arch-linux-gnu/include" "$root/usr/include"; do
            if [ -d "$base/$tree" ]; then
                ln -s "$base/$tree" "$work/uapi/$tree"
                break
            fi
        done
        test -d "$work/uapi/$tree" || { echo "Header kernel $tree untuk $arch tidak ditemukan." >&2; exit 1; }
    done
    archive="$PWD/packages/rtc/.rtc-deps/src/$version.tar.gz"
    if [ ! -f "$archive" ]; then archive="$cache/$version.tar.gz"; fi
    if [ ! -f "$archive" ]; then
        curl -fsSL --retry 3 -o "$work/src.tgz" "https://github.com/openssl/openssl/releases/download/$version/$version.tar.gz"
        mv "$work/src.tgz" "$archive"
    fi
    echo "$digest  $archive" | sha256sum -c -
    tar -xzf "$archive" -C "$work"
    (
        cd "$work/$version"
        export CC="clang --target=$arch-unknown-linux-musl -nostdlibinc -isystem $include -isystem $work/uapi"
        ./Configure "$config" --prefix="$work/install" --libdir=lib \
            no-shared no-dso no-module no-tests no-apps no-docs no-async no-legacy
        make -s -j"${JOBS:-4}" build_libs
        make -s install_dev
        cp LICENSE.txt "$work/install/"
    )
    mkdir -p "$prefix"
    cp -R "$work/install/." "$prefix/"
fi
cp -R "$prefix/include/openssl" "$dest/"
cp "$prefix/lib/libssl.a" "$prefix/lib/libcrypto.a" "$dest/"
