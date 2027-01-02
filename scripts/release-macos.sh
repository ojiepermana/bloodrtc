#!/bin/bash
# Build both apps in clean directories. Only the signed, notarized DMGs are
# distribution artifacts. The copies in Development/apps are local builds.
set -euo pipefail
cd "$(dirname "$0")/.."

usage() {
    cat <<'HELP'
Usage: ./scripts/release-macos.sh VERSION [BUILD]
Example: ./scripts/release-macos.sh 0.1.0 1

One-time setup with a Developer ID Application certificate and full Xcode:
  security find-identity -v -p codesigning
  xcrun notarytool store-credentials BloodRTC
  export SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)"

NOTARY_PROFILE defaults to BloodRTC. BUILD defaults to 1.
Uploads both signed DMGs to Apple. Share only after success.
Output: dist/macos/VERSION/ (two DMGs and SHA256SUMS).
HELP
}

fail() {
    echo "release-macos: $*" >&2
    exit 1
}

case ${1:-} in
    -h|--help) usage; exit 0 ;;
esac
[[ $# -ge 1 && $# -le 2 ]] || { usage >&2; exit 2; }
version=$1
build=${2-1}
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "Expected VERSION like 0.1.0"
[[ $build =~ ^[1-9][0-9]*$ ]] || fail "BUILD must be a positive integer"
output="dist/macos/$version"
[[ ! -e $output && ! -L $output ]] || fail "$output already exists. Move it aside or choose another version."
[[ $(uname -s) == Darwin && $(uname -m) == arm64 ]] || fail "Run on Apple silicon macOS"
identity=${SIGN_IDENTITY:-}
profile=${NOTARY_PROFILE:-BloodRTC}
[[ $identity == "Developer ID Application: "* ]] || fail "Set SIGN_IDENTITY to the full Developer ID Application name. See --help."
identities=$(security find-identity -v -p codesigning)
grep -Fq "\"$identity\"" <<<"$identities" || fail "No valid signing identity matching SIGN_IDENTITY in Keychain"
for tool in blood swiftc hdiutil codesign spctl; do
    command -v "$tool" >/dev/null || fail "Missing tool: $tool"
done
for tool in notarytool stapler; do
    xcrun --find "$tool" >/dev/null || fail "Select full Xcode for $tool"
done
xcrun notarytool history --keychain-profile "$profile" >/dev/null ||
    fail "Check Apple connectivity and Keychain profile $profile"

apps="$HOME/Development/apps"
mkdir -p "$apps" dist/macos
work=$(mktemp -d "$PWD/dist/macos/.release.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/output"

package_app() {
    local role=$1 name=$2 nested=$3 builder=$4
    local folder="$work/$role" app="$work/$role/$name.app"
    local plist="$app/Contents/Info.plist" dmg="$work/output/BloodRTC-$role-$version.dmg"
    mkdir "$folder"
    RTC_BUILD_DIR="$folder" "./scripts/build-$builder-macos.sh"
    plutil -replace CFBundleShortVersionString -string "$version" "$plist"
    plutil -replace CFBundleVersion -string "$build" "$plist"

    # Sign nested code first. Signing the outer app signs its main executable.
    if [[ $role == Host ]]; then
        codesign --force --options runtime --timestamp --sign "$identity" "$app/Contents/MacOS/rtcstandby"
    fi
    codesign --force --options runtime --timestamp --sign "$identity" "$app/Contents/$nested"
    codesign --force --options runtime --timestamp --sign "$identity" "$app"
    codesign --verify --deep --strict --verbose=2 "$app"
    ditto "$app" "$work/$name.app"
    rm -rf "$apps/$name.app"
    mv "$work/$name.app" "$apps/$name.app"

    mkdir "$folder/Licenses"
    cp LICENSE packages/rtc/.rtc-deps/licenses/{OpenSSL.txt,libSRTP.txt,usrsctp.md} "$folder/Licenses/"
    ln -s /Applications "$folder/Applications"
    hdiutil create -volname "BloodRTC $role" -srcfolder "$folder" -format UDZO "$dmg"
    codesign --timestamp --sign "$identity" "$dmg"
    codesign --verify --strict "$dmg"
}

package_app Host "BloodRTC Host" MacOS/rtcviewer host
package_app Viewer "Remote Desktop" Frameworks/ViewerKit.dylib viewer

# Apple checks the nested apps when the outer disk images are submitted.
for dmg in "$work/output/"*.dmg; do
    echo "Notarizing $(basename "$dmg")"
    result="$work/result.plist"
    if ! xcrun notarytool submit "$dmg" --keychain-profile "$profile" --wait --no-progress --output-format plist >"$result" ||
       [[ $(plutil -extract status raw -o - "$result") != Accepted ]]; then
        cat "$result" >&2
        fail "Notarization failed. Inspect with xcrun notarytool log SUBMISSION_ID --keychain-profile \"$profile\""
    fi
    xcrun stapler staple "$dmg"
    xcrun stapler validate "$dmg"
    codesign --verify --strict "$dmg"
    spctl --assess --type open --context context:primary-signature --verbose=2 "$dmg"
done

(
    cd "$work/output"
    shasum -a 256 ./*.dmg > SHA256SUMS
    shasum -a 256 -c SHA256SUMS
)
mv "$work/output" "$output"
echo "Ready: $output"
