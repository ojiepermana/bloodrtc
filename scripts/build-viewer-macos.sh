#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
app=".blood/Remote Desktop.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
swiftc -O -target arm64-apple-macos14.0 apps/desktop/viewer/mac/*.swift -o "$contents/MacOS/RemoteDesktop"
cp apps/desktop/host/native/viewer.html "$contents/Resources/"
cat > "$contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>RemoteDesktop</string>
    <key>CFBundleIdentifier</key><string>local.bloodrtc.viewer</string>
    <key>CFBundleName</key><string>Remote Desktop</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSLocalNetworkUsageDescription</key><string>Menghubungkan Viewer ke BloodRTC Host di jaringan lokal.</string>
    <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
</dict>
</plist>
PLIST
codesign --force --sign - "$app"
printf '%s\n' "$app"
