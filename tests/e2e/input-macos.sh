#!/bin/sh
# 0030 AC-3 AC-4 and 0031 AC-4. Only SDP crosses the private directory. Never pass the
# selection to Host. Both programs enforce a ten second session deadline.
set -eu
umask 077
cd "$(dirname "$0")/../.."
fixture=$(mktemp -d "${TMPDIR:-/tmp}/streamlyrtc-input.XXXXXX")
host=
cleanup() {
    if [ -n "$host" ]; then
        kill "$host" 2>/dev/null || true
        wait "$host" 2>/dev/null || true
    fi
    rm -rf "$fixture"
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP
blood build streamlyhost.main -o "$fixture/host"
blood build streamlyviewer.main -o "$fixture/viewer"
if "$fixture/viewer" "$fixture" 256 2>/dev/null || [ -e "$fixture/offer" ]; then
    echo 'Viewer accepted an invalid choice' >&2
    exit 1
fi
for number in 17 42; do
    dir=$(mktemp -d "$fixture/session.XXXXXX")
    "$fixture/host" --input "$dir" > "$fixture/applied" &
    host=$!
    "$fixture/viewer" "$dir" "$number" > "$fixture/confirmed"
    wait "$host"
    host=
    test "$(cat "$fixture/applied")" = "Host applied $number"
    test "$(cat "$fixture/confirmed")" = "Viewer confirmed $number
Viewer matched IDR and P $number"
    test "$(ls -A "$dir")" = "$(printf 'answer\noffer\nrequest\n')"
    cat "$fixture/applied" "$fixture/confirmed"
done
echo 'PASS 0030 input over IPv4 loopback'
echo 'PASS 0031 H.264 over the same two input sessions'
