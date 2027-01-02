#!/bin/sh
# 0032 AC-1 through AC-4. Real Metal windows. Pass the choice only to Viewer.
set -eu
umask 077
cd "$(dirname "$0")/../.."
fixture=$(mktemp -d "${TMPDIR:-/tmp}/streamlyrtc-viewer.XXXXXX")
pids=
cleanup() {
    for pid in $pids; do
        kill "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    done
    rm -rf "$fixture"
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP
blood build streamlyhost.main -o "$fixture/host"
blood build streamlyviewer.main -o "$fixture/viewer"

start() {
    mkdir "$fixture/$1"
    "$fixture/host" --video "$fixture/$1" "$2" >"$fixture/$1.host" &
    pids="$! $pids"
}

finish() {
    for pid in $pids; do wait "$pid"; done
    pids=
    for name in "$@"; do
        test "$(ls -A "$fixture/$name")" = "$(printf 'answer\noffer\nrequest\n')"
        cat "$fixture/$name.host"
    done
}

# Reopen the window and RTC in the same process. The second session needs
# a fresh blue 00 after the first finished on green 17.
start first late
start second late
"$fixture/viewer" --video "$fixture/first" 17 "$fixture/second" 42 >"$fixture/result" 2>"$fixture/log" ||
    { cat "$fixture/log" >&2; exit 1; }
finish first second
test "$(cat "$fixture/first.host")" = "Host applied 17"
test "$(cat "$fixture/second.host")" = "Host applied 42"
test "$(cat "$fixture/result")" = 'Viewer confirmed and rendered 17
Viewer confirmed and rendered 42'
test "$(cat "$fixture/log")" = 'Metal verified 96 x 64 for 0
Metal verified 120 x 80 for 17
Receipt verified 17
Metal verified 96 x 64 for 0
Metal verified 120 x 80 for 42
Receipt verified 42'
cat "$fixture/log" "$fixture/result"

# 0035 AC-4. Only the Viewer knows the choice, and only protected PLI
# releases the selected IDR. One signaling directory serves both pictures.
start recover recover
STREAMLY_VIEWER_TEST=recover "$fixture/viewer" --video "$fixture/recover" 42 >"$fixture/result" 2>"$fixture/log" ||
    { cat "$fixture/log" >&2; exit 1; }
finish recover
test "$(cat "$fixture/recover.host")" = 'Host PLI 1 RequestKeyframe before IDR 96000
Host applied 42'
test "$(cat "$fixture/result")" = 'Viewer confirmed and rendered 42'
grep -Fx 'Receipt verified 42' "$fixture/log"
grep -Fx 'Recovered IDR 96000 after one invalid picture' "$fixture/log"
test "$(grep '^Metal verified' "$fixture/log")" = 'Metal verified 96 x 64 for 0
Metal verified 120 x 80 for 42'
cat "$fixture/log" "$fixture/result"
echo 'PASS 0035 one connection, negotiated PLI and recovery through Metal'

start delayed late
STREAMLY_VIEWER_TEST=slow "$fixture/viewer" --video "$fixture/delayed" 42 >"$fixture/result" 2>"$fixture/log" ||
    { cat "$fixture/log" >&2; exit 1; }
finish delayed
test "$(cat "$fixture/result")" = 'Viewer confirmed and rendered 42'
grep -Fx 'Receipt while presentation delayed' "$fixture/log"
grep -Fx 'Metal verified 120 x 80 for 42' "$fixture/log"

reject() {
    if [ "$1" = close ]; then start close ""; else start "$1" "$1"; fi
    status=0
    STREAMLY_VIEWER_TEST="$1" "$fixture/viewer" --video "$fixture/$1" 17 >"$fixture/result" 2>"$fixture/log" || status=$?
    finish "$1"
    cat "$fixture/log"
    test "$status" -eq 1
    test ! -s "$fixture/result"
    test "$(cat "$fixture/$1.host")" = 'Host applied 17'
    grep -Fxq 'Metal verified 96 x 64 for 0' "$fixture/log"
    grep -Fxq "$2" "$fixture/log"
    echo "Rejected $1"
}

reject wrong-picture 'Rendered pixels rejected'
reject wrong-ack 'Rejected input receipt'
reject invalid 'Decode failed'
reject invalid-late 'Decode failed'
test "$(cat "$fixture/log")" = 'Metal verified 96 x 64 for 0
Decode failed
Receipt verified 17
Viewer session failed'
reject close 'Closed with decode result unconsumed'
reject missing 'Viewer deadline exceeded'
echo 'PASS 0032 macOS VideoToolbox, Metal, input, reopen and negative cases'
