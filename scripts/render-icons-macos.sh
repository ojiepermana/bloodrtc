#!/bin/sh
# Run after editing apps/icons/*.icon in Apple Icon Composer.
set -eu
cd "$(dirname "$0")/.."
tool="/Applications/Icon Composer.app/Contents/Executables/ictool"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

render() {
    "$tool" "apps/icons/$1.icon" --export-image --output-file "$2" \
        --platform macOS --rendition Default --width "$3" --height "$3" --scale "$4" >/dev/null
}

for role in Host Viewer; do
    dir="$tmp/$role.iconset"
    mkdir "$dir"
    for size in 16 32 128 256 512; do
        render "$role" "$dir/icon_${size}x${size}.png" "$size" 1
        render "$role" "$dir/icon_${size}x${size}@2x.png" "$size" 2
    done
    iconutil -c icns "$dir" -o "apps/icons/$role.icns"
    cp "$dir/icon_256x256.png" "apps/icons/$role.png"
done

# Inline so the login page needs no authenticated request and works with img-src data:.
favicon() {
    render "$1" "$tmp/favicon.png" 32 1
    data=$(base64 < "$tmp/favicon.png" | tr -d '\n')
    shift
    for page do
        sed -i '' "s|^<link rel=\"icon\" .*|<link rel=\"icon\" href=\"data:image/png;base64,$data\">|" "$page"
    done
}
favicon Gateway apps/gateway/login.html apps/gateway/dashboard.html
favicon Viewer apps/desktop/host/native/viewer.html
