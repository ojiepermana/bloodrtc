#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
app=".blood/Remote Desktop.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources" "$contents/Frameworks"
rm -f "$contents/Resources/viewer.html"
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
printf '%s\n' "$app"
