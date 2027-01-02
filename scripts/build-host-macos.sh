#!/bin/sh
# Local Finder build. The Viewer is an optional companion at runtime.
set -eu
cd "$(dirname "$0")/.."
output=${STREAMLY_BUILD_DIR:-.blood}
# Keep one local Host even when a build requests a .blood subdirectory.
# Release packaging uses a separate output directory outside .blood.
case "$output" in
    .blood/*|./.blood/*|"$PWD"/.blood/*) output=.blood ;;
esac
mkdir -p "$output"
if [ -d .blood ]; then
    case "$(cd "$output" && pwd -P)" in
        "$(cd .blood && pwd -P)"/*) output=.blood ;;
    esac
fi
target="$output/Streamly Host.app"
stage=$(mktemp -d "$output/.host.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
app="$stage/Streamly Host.app"
bin="$app/Contents/MacOS"
mkdir -p "$bin"
blood build streamlyhost.main -o "$bin/StreamlyHost"
blood build streamlyviewer.main -o "$bin/streamlyviewer"
# Packaged but never installed by the build. Only an explicit Host setting
# requests registration and macOS still requires administrator approval.
native=apps/desktop/host/native
daemons="$app/Contents/Library/LaunchDaemons"
mkdir -p "$daemons"
cp "$native/local.streamly.standby.plist" "$daemons/"
cc -Wall -Werror -O2 -fobjc-arc "$native/standby.m" -framework Foundation \
    -framework SystemConfiguration -o "$bin/StreamlyStandby"
codesign --force --sign - "$bin/StreamlyStandby"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>StreamlyHost</string>
    <key>CFBundleIdentifier</key><string>local.streamly.host</string>
    <key>CFBundleName</key><string>Streamly Host</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>NSLocalNetworkUsageDescription</key><string>Mengumumkan Host untuk koneksi ulang Viewer di jaringan lokal.</string>
    <key>NSBonjourServices</key><array><string>_streamly._tcp</string></array>
    <key>LSMultipleInstancesProhibited</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
./scripts/install-macos-icon.sh Host "$app"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
swift scripts/publish-macos.swift "$app" "$target"
printf '%s\n' "$target"
