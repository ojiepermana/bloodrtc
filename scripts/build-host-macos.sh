#!/bin/sh
# Local Finder build. The Viewer is an optional companion at runtime.
set -eu
cd "$(dirname "$0")/.."
app=".blood/BloodRTC Host.app"
bin="$app/Contents/MacOS"
mkdir -p "$bin"
blood build rtchost.main -o "$bin/rtchost"
blood build rtcviewer.main -o "$bin/rtcviewer"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>rtchost</string>
    <key>CFBundleIdentifier</key><string>local.bloodrtc.host</string>
    <key>CFBundleName</key><string>BloodRTC Host</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
./scripts/install-macos-icon.sh Host "$app"
codesign --force --sign - "$app"
printf '%s\n' "$app"
