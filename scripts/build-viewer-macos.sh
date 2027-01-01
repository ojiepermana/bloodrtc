#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
output=${RTC_BUILD_DIR:-.blood}
# Keep one local Viewer even when a build requests a .blood subdirectory.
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
target="$output/Remote Desktop.app"
stage=$(mktemp -d "$output/.viewer.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
app="$stage/Remote Desktop.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources" "$contents/Frameworks"
kit="$contents/Frameworks/ViewerKit.dylib"
swiftc -O -target arm64-apple-macos15.0 -emit-library -module-name ViewerKit \
    -Xlinker -install_name -Xlinker @rpath/ViewerKit.dylib apps/desktop/viewer/mac/*.swift -o "$kit"
codesign --force --sign - "$kit"
blood build rtcviewer.main -o "$contents/MacOS/RemoteDesktop"
cat > "$contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>RemoteDesktop</string>
    <key>CFBundleIdentifier</key><string>local.bloodrtc.viewer</string>
    <key>CFBundleName</key><string>Remote Desktop</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>NSLocalNetworkUsageDescription</key><string>Menghubungkan Viewer ke BloodRTC Host di jaringan lokal.</string>
    <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
</dict>
</plist>
PLIST
./scripts/install-macos-icon.sh Viewer "$app"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
# Swap on the same volume. The exit trap then removes the previous bundle.
swift - "$app" "$target" <<'SWIFT'
import Darwin
let source = CommandLine.arguments[1]
let target = CommandLine.arguments[2]
if renamex_np(source, target, UInt32(RENAME_EXCL)) != 0 {
    guard errno == EEXIST, renamex_np(source, target, UInt32(RENAME_SWAP)) == 0 else {
        perror("Cannot publish Remote Desktop.app")
        exit(1)
    }
}
SWIFT
printf '%s\n' "$target"
