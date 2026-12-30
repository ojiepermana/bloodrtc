#!/bin/sh
# Three local repositories. Only the RTC dependency declaration and locks migrate.
set -eu
umask 077
cd "$(dirname "$0")/../.."
workspace=$(pwd -P)
test "$(uname -sm)" = 'Darwin arm64'
build=$(mktemp -d /private/tmp/bloodrtc-split.XXXXXX)
trap 'rm -rf "$build"' EXIT
trap 'exit 1' HUP INT TERM
mkdir "$build/tools"
for tool in blood cmake; do
    path=$(command -v "$tool") || { echo "Missing $tool in PATH" >&2; exit 1; }
    file -L "$path" | grep 'Mach-O.*arm64'
    ln -s "$path" "$build/tools/$tool"
done

# Export current sources, including new files, without the workspace or local caches.
export_package() (
    cd "$1"
    mkdir "$build/$2"
    cp -R LICENSE README.md *.blood native "$build/$2/"
    cd "$build/$2"
    git init -q
    test -s LICENSE
    git add .
)
export_package packages/rtc rtc
cp -R packages/rtc/.gitignore packages/rtc/scripts "$build/rtc/"
export_package apps/desktop/host host
export_package apps/desktop/viewer viewer
sed -n '/name: "ui"/,/^    }/p' package.lock >"$build/ui.expected"

# Every package starts with its own empty home, package cache and Blood store.
mkdir -p "$build/tests/e2e"
cp tests/e2e/desktop-macos.sh tests/e2e/rebind.c "$build/tests/e2e/"
cd "$build"
env -i workspace="$workspace" PATH="$build/tools:/usr/bin:/bin" BLOOD_NO_VERDICT_CACHE=1 /bin/sh -eu <<'SPLIT'
build=$PWD
rtc=$build/rtc
echo private >"$build/canary"
isolate() {
    export HOME="$build/$1-home" BLOOD_PKG_CACHE="$build/$1-cache" TMPDIR="$build/$1-tmp"
    mkdir "$HOME" "$BLOOD_PKG_CACHE" "$TMPDIR"
    sibling=$build/host
    if [ "$PWD" = "$build/host" ]; then sibling=$build/viewer; fi
    test -s "$build/canary"
    test -s "$sibling/package.blood"
    isolated /bin/sh -eu -c '
        cat package.blood >/dev/null
        if ls .. >/dev/null 2>&1 || cat ../canary >/dev/null 2>&1 || cat "$1/package.blood" >/dev/null 2>&1; then
            echo "Sandbox exposed the fixture parent or another application" >&2
            exit 1
        fi
    ' probe "$sibling"
}
# Git needs to stat the parent. Only the active package and its fresh state are readable.
isolated() {
    /usr/bin/sandbox-exec -D "WORKSPACE=$workspace" -D "BUILD=$build" -D "PACKAGE=$PWD" \
        -D "HOME=$HOME" -D "CACHE=$BLOOD_PKG_CACHE" -D "TEMP=$TMPDIR" -D "GIT=${git_source:-$PWD/.git}" \
        -p '(version 1)(allow default)
            (deny file-read* (subpath (param "WORKSPACE")) (subpath (param "BUILD")))
            (allow file-read-metadata (literal (param "BUILD")))
            (allow file-read* (subpath (param "PACKAGE")) (subpath (param "HOME"))
                (subpath (param "CACHE")) (subpath (param "TEMP")) (subpath (param "GIT"))
                (literal (string-append (param "BUILD") "/tools/blood"))
                (literal (string-append (param "BUILD") "/tools/cmake")))' "$@"
}
cd "$rtc"
isolate rtc
blood --version
cmake --version
JOBS=$(/usr/sbin/sysctl -n hw.ncpu) isolated ./scripts/prepare-rtc.sh >"$TMPDIR/native.log" 2>&1 || {
    tail -50 "$TMPDIR/native.log" >&2
    exit 1
}
grep 'tar.gz: OK' "$TMPDIR/native.log"
for license in OpenSSL.txt libSRTP.txt usrsctp.md; do
    test -s ".rtc-deps/licenses/$license"
done
git add .gitignore scripts
git add -f .rtc-deps/include .rtc-deps/lib .rtc-deps/licenses
isolated blood check
isolated blood test
git diff --exit-code

build_app() (
    app=$1
    cd "$build/$app"
    isolate "$app-$layout"
    source=".Git { url: \"$rtc\", rev: \"$rev\"$path }"
    if [ "$layout" = root ]; then git show :package.blood >"$build/$app.original"; fi
    sed "s|name: \"bloodrtc\",|name: \"bloodrtc\", source: $source, caps: [.Stdio],|" "$build/$app.original" >package.blood
    (git_source=$rtc/.git isolated blood pkg lock)
    sed -n '/name: "bloodrtc"/,/^    }/p' package.lock >"$build/$app.lock"
    grep -Fx "      url: \"$rtc\"" "$build/$app.lock"
    grep -Fx "      commit: \"$rev\"" "$build/$app.lock"
    grep -Fx '      caps: [.Stdio]' "$build/$app.lock"
    grep -Fx '      allow_ffi: true' "$build/$app.lock"
    if [ "$layout" = nested ]; then grep -Fx '      path: "packages/rtc"' "$build/$app.lock"; fi
    if [ "$app" = viewer ]; then
        sed -n '/name: "ui"/,/^    }/p' package.lock >"$build/ui.lock"
        cmp "$build/ui.expected" "$build/ui.lock"
        grep -Fx '      allow_ffi: true' "$build/ui.lock"
        grep -Fx '      allow_callbacks: ["blood_ui_live_relayout_cb"]' "$build/ui.lock"
    fi
    cp package.lock "$build/$app.before"
    isolated blood check
    isolated blood test --frozen
    isolated blood build "rtc$app.main" --frozen -o "$TMPDIR/$app-bin"
    mv "$TMPDIR/$app-bin" "$build/$app-bin"
    cmp package.lock "$build/$app.before"
    git diff --exit-code -- . ':!package.blood' ':!package.lock'
    git add package.blood package.lock
    git -c user.name=Fixture -c user.email=test@localhost commit -qm "$layout"
)

for layout in root nested; do
    path=
    if [ "$layout" = nested ]; then
        mkdir -p packages/rtc
        git mv .gitignore *.blood LICENSE README.md native scripts .rtc-deps packages/rtc/
        path=', path: "packages/rtc"'
    fi
    git -c user.name=Fixture -c user.email=test@localhost commit -qm "$layout"
    rev=$(git rev-parse HEAD)
    if [ "$layout" = root ]; then tree=$(git rev-parse HEAD^{tree})
    else test "$tree" = "$(git rev-parse HEAD:packages/rtc)"; fi
    echo "RTC $layout $rev tree $tree"
    build_app host
    build_app viewer
    cmp "$build/host.lock" "$build/viewer.lock"
    "$build/tests/e2e/desktop-macos.sh" "$build/host-bin" "$build/viewer-bin"
done
SPLIT
echo 'PASS 0039 isolated RTC, Host and Viewer at root and packages/rtc'
