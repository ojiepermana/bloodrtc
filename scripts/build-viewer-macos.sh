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
    <key>NSBonjourServices</key><array><string>_bloodrtc._tcp</string></array>
    <key>LSMultipleInstancesProhibited</key><true/>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>NSLocalNetworkUsageDescription</key><string>Menghubungkan Viewer ke BloodRTC Host di jaringan lokal.</string>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsLocalNetworking</key><true/>
        <!-- HostLink accepts the Tailscale IPv4 range for BloodRTC HTTP signaling. -->
        <key>NSExceptionDomains</key>
        <dict>
            <key>100.64.0.0/10</key>
            <dict><key>NSExceptionAllowsInsecureHTTPLoads</key><true/></dict>
        </dict>
    </dict>
</dict>
</plist>
PLIST
./scripts/install-macos-icon.sh Viewer "$app"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
swift scripts/publish-macos.swift "$app" "$target"
printf '%s\n' "$target"
