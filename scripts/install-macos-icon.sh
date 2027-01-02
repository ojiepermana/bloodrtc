#!/bin/sh
# Called from the workspace root, before signing the bundle.
set -eu
role=$1
contents="$2/Contents"
resources="$contents/Resources"
mkdir -p "$resources"

# A Command Line Tools installation can coexist with a full Xcode.
if ! xcrun --find actool >/dev/null 2>&1 && [ -z "${DEVELOPER_DIR:-}" ]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
if ! xcrun --find actool >/dev/null 2>&1; then
    rm -f "$resources/Assets.car"
    cp "apps/icons/$role.icns" "$resources/"
    plutil -insert CFBundleIconFile -string "$role.icns" "$contents/Info.plist"
    echo "Xcode actool unavailable. Using the static $role.icns icon." >&2
    exit 0
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
xcrun actool --output-format human-readable-text --compile "$tmp" --platform macosx --target-device mac \
    --minimum-deployment-target 15.0 --app-icon "$role" \
    --output-partial-info-plist "$tmp/partial.plist" "$PWD/apps/icons/$role.icon"
test -s "$tmp/Assets.car"
test -s "$tmp/$role.icns"
cp "$tmp/Assets.car" "$tmp/$role.icns" "$resources/"
/usr/libexec/PlistBuddy -c "Merge '$tmp/partial.plist'" "$contents/Info.plist"
