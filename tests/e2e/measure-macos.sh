#!/bin/sh
# One 0033 sample, including the Host tail after Viewer shutdown.
set -eu
umask 077
cd "$(dirname "$0")/../.."
test "$(uname -sm)" = 'Darwin arm64'
fixture=$(mktemp -d "${TMPDIR:-/tmp}/rtc-measure.XXXXXX")
host=
viewer=
cleanup() {
    for pid in $host $viewer; do
        kill "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    done
    for file in "$fixture"/sdp/* "$fixture"/*; do
        if [ -f "$file" ]; then unlink "$file"; fi
    done
    rmdir "$fixture/sdp" "$fixture"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
mkdir "$fixture/sdp"
(cd tests/e2e/measure && blood build -o "$fixture/report") >&2
if [ "${1:-}" = compare ]; then
    "$fixture/report" "$@"
    exit
fi
fault=${1:-normal}
case "$fault" in
    normal) desktop=; decoder= ;;
    hold) desktop=; decoder=hold ;;
    disconnect) desktop=disconnect; decoder=disconnect ;;
    late-picture|wrong-ack|wrong-picture|stop-error|close|deny) desktop=$fault; decoder= ;;
    *) echo 'Invalid measurement case' >&2; exit 1 ;;
esac
revision=$(git rev-parse HEAD)
if [ -n "$(git status --porcelain)" ]; then revision=$revision+dirty; fi
machine="$(sysctl -n hw.model)-$(uname -m)-$(sw_vers -productVersion)"
STREAMLY_MEASURE_SESSION=$(od -An -tu4 -N4 /dev/urandom | tr -d ' ')
test "$STREAMLY_MEASURE_SESSION" -gt 0
export STREAMLY_MEASURE_SESSION
blood build streamlyhost.main -o "$fixture/host" >&2
blood build streamlyviewer.main -o "$fixture/viewer" >&2
STREAMLY_DESKTOP_TEST="$desktop" "$fixture/host" --desktop "$fixture/sdp" >"$fixture/producer" 2>/dev/null &
host=$!
STREAMLY_VIEWER_TEST="$decoder" "$fixture/viewer" --desktop "$fixture/sdp" 17 >"$fixture/consumer" 2>/dev/null &
viewer=$!
status=0
wait "$viewer" || status=1
viewer=
wait "$host" || status=1
host=
"$fixture/report" merge "$fixture/producer" "$fixture/consumer" "$revision" "$machine" \
    sck-metal-window-v1 "desktop-120x80-loopback-$fault" 1 || status=1
exit "$status"
