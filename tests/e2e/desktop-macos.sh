#!/bin/sh
# Only SDP enters the private session directory. Pass choices solely to Viewer.
set -eu
umask 077
cd "$(dirname "$0")/../.."
test "$(uname -sm)" = 'Darwin arm64'
fixture=$(mktemp -d "${TMPDIR:-/tmp}/streamlyrtc-desktop.XXXXXX")
host=
viewer=
cleanup() {
    for pid in $host $viewer; do
        kill "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    done
    rm -rf "$fixture"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
if [ "$#" = 2 ]; then
    cp "$1" "$fixture/host"
    cp "$2" "$fixture/viewer"
else
    test "$#" = 0
    cc -Wall -Werror -fobjc-arc tests/e2e/host-panel.m apps/desktop/host/native/tailnet.m -framework Security -framework ServiceManagement -framework SystemConfiguration -framework AppKit -o "$fixture/host-panel"
    "$fixture/host-panel"
    cc -Wall -Werror -fobjc-arc tests/e2e/single-instance.m -framework AppKit -o "$fixture/single-instance"
    "$fixture/single-instance"
    cc -Wall -Werror -fobjc-arc tests/e2e/viewer-trust.m -framework Security -framework Foundation -framework SystemConfiguration -o "$fixture/viewer-trust"
    "$fixture/viewer-trust"
    cc -Wall -Werror -fobjc-arc tests/e2e/host-standby.m -framework Foundation -framework SystemConfiguration -framework ServiceManagement -o "$fixture/host-standby"
    "$fixture/host-standby"
    cc -Wall -Werror -fobjc-arc tests/e2e/desktop-access-unit.m -o "$fixture/access-unit" \
        -framework AppKit -framework ScreenCaptureKit -framework CoreMedia -framework CoreVideo -framework VideoToolbox
    "$fixture/access-unit"
    blood build streamlyhost.main -o "$fixture/host"
    blood build streamlyviewer.main -o "$fixture/viewer"
fi

for name in host viewer; do
    bin="$fixture/$name"
    file "$bin" | grep 'Mach-O 64-bit executable arm64'
    nm "$bin" | grep ' T _main$'
    otool -L "$bin" | tee "$bin.libs"
    awk 'NR > 1 && $1 !~ /^\/(usr\/lib|System\/Library)\// {exit 1}' "$bin.libs"
    if grep -Ei 'python|aiortc' "$bin.libs"; then exit 1; fi
done
nm "$fixture/host" | grep ' T _desktop_open$'
nm "$fixture/host" | grep ' U _VTCompressionSessionCreate$'
grep -F 'ScreenCaptureKit.framework' "$fixture/host.libs"
nm "$fixture/viewer" | grep ' U _VTDecompressionSessionCreate$'
grep -F 'Metal.framework' "$fixture/viewer.libs"

# These sockets are opened only after both application processes have exited.
cc -Wall -Werror tests/e2e/rebind.c -o "$fixture/rebind"

session() {
    fault=$1
    number=$2
    decoder=${3:-}
    dir=$(mktemp -d "$fixture/sdp.XXXXXX")
    host_fault=$fault
    if [ "$fault" = incompatible ]; then host_fault=; fi
    STREAMLY_DESKTOP_TEST="$host_fault" "$fixture/host" --desktop "$dir" >"$fixture/applied" 2>&1 &
    host=$!
    STREAMLY_VIEWER_TEST="$decoder" "$fixture/viewer" --desktop "$dir" "$number" >"$fixture/result" 2>"$fixture/log" &
    viewer=$!
    if [ -z "$fault" ] || [ "$fault" = late-picture ]; then
        # Sample both live apps and reject any child process.
        for i in $(seq 1 200); do
            if grep -q 'Metal verified 00' "$fixture/log"; then break; fi
            sleep .025
        done
        ps -axo pid=,ppid=,comm= | awk -v h="$host" -v v="$viewer" '
            $1 == h || $1 == v {print; seen++}
            $2 == h || $2 == v {print; exit 1}
            END {if (seen != 2) exit 1}'
        test "$(ls -A "$dir")" = "$(printf 'answer\noffer\nrequest\n')"
    fi
    viewer_status=0
    host_status=0
    wait "$viewer" || viewer_status=$?
    viewer=
    wait "$host" || host_status=$?
    host=
    cat "$fixture/applied" "$fixture/log" "$fixture/result"
    if [ "$fault" = incompatible ]; then
        test "$host_status" = 1 && test "$viewer_status" = 1 || exit 1
        test ! -s "$fixture/result"
        if grep -Eq '^(Host applied |Receipt verified )' "$fixture/applied" "$fixture/log"; then exit 1; fi
        case "$decoder" in
            signal)
                grep -Fxq 'Incompatible signaling: expected desktop SDP v1' "$fixture/applied"
                test ! -e "$dir/answer"
                return ;;
            choice)
                grep -Fxq 'Incompatible input: expected choice v1' "$fixture/applied"
                grep -Fxq 'Metal verified 00 marker 2' "$fixture/log" ;;
        esac
    fi
    if [ "$fault" = stop-error ]; then
        test "$host_status" = 1
        grep -Fxq 'Capture release failed' "$fixture/applied"
        grep -Fxq 'Host session failed' "$fixture/applied"
        if grep -Eq '^(Capture released|Host applied )' "$fixture/applied"; then exit 1; fi
    else
        grep -Fxq 'Capture released' "$fixture/applied"
    fi
    test "$(ls -A "$dir")" = "$(printf 'answer\noffer\nrequest\n')"
    cmp "$dir/offer" "$dir/request"
    ports=$(awk '/^a=candidate:1 1 udp [0-9]+ 127\.0\.0\.1 [0-9]+ typ host/ {print $6}' "$dir/offer" "$dir/answer")
    "$fixture/rebind" $ports
    if [ "$fault" != deny ]; then
        grep -Fxq 'Metal verified 00 marker 1' "$fixture/log"
        grep -Fxq 'Metal verified 00 marker 2' "$fixture/log"
    fi
    if [ "$fault" = incompatible ]; then return; fi
    if [ "$fault" = close ] || [ "$fault" = deny ]; then
        test "$host_status" = 1
        if [ "$fault" = close ]; then grep -Eq '^Capture stopped after ([2-9]|[1-9][0-9]+) frames$' "$fixture/applied"
        else grep -Fxq 'Capture stopped after 0 frames' "$fixture/applied"; fi
        grep -Fxq 'Host session failed' "$fixture/applied"
    elif [ "$fault" != stop-error ]; then
        test "$host_status" = 0
        grep -Fxq "Host applied $number" "$fixture/applied"
    fi
    if [ -z "$fault" ] || [ "$fault" = late-picture ] || [ "$fault" = stop-error ]; then
        test "$viewer_status" = 0
        test "$(cat "$fixture/result")" = "Viewer confirmed and rendered $number"
        grep -Fxq "Metal verified 120 x 80 for $number" "$fixture/log"
        grep -Fxq "Receipt verified $number" "$fixture/log"
        if [ "$decoder" = hold ]; then
            awk -v number="$number" '
                /^Decoder held / {if (stage != 0) exit 1; stage=1}
                /^Receipt verified / {if (stage != 1 || $3 != number) exit 1; stage=2}
                /^Held RTP / {if (stage < 1 || stage > 2) exit 1; stale=$3; seen=1}
                /^Decoder resumed / {
                    if (stage != 2 || !seen || $3 < 700 || $8 < 1 || stale == $6) exit 1
                    stamp=$6
                    stage=3
                }
                /^First resumed RTP / {if (stage != 3 || $4 != stamp) exit 1; stage=4}
                /^Accepted in-flight/ {if (stage >= 3) exit 1}
                /^Metal verified 120 / {if (stage != 4 || $7 != number) exit 1; stage=5}
                END {if (stage != 5) exit 1}' "$fixture/log"
        fi
        if [ "$fault" = late-picture ]; then grep -Fxq 'Accepted in-flight 00' "$fixture/log"; fi
    else
        test "$viewer_status" = 1
        test ! -s "$fixture/result"
        case "$fault" in
            wrong-picture) grep -Fxq 'Rendered pixels rejected' "$fixture/log" ;;
            wrong-ack) grep -Fxq 'Rejected input receipt' "$fixture/log" ;;
        esac
        echo "Rejected $fault"
    fi
}
# Simulate a signaling peer that echoes the offer but answers in an unknown format.
reject_answer() {
    dir=$(mktemp -d "$fixture/sdp.XXXXXX")
    "$fixture/viewer" "$dir" 17 >"$fixture/result" 2>"$fixture/log" &
    viewer=$!
    for i in $(seq 1 200); do
        if [ -f "$dir/offer" ]; then break; fi
        sleep .025
    done
    cp "$dir/offer" "$dir/request"
    echo 'SIGNAL/2' >"$dir/answer.tmp"
    mv "$dir/answer.tmp" "$dir/answer"
    status=0
    wait "$viewer" || status=$?
    viewer=
    test "$status" = 1
    test ! -s "$fixture/result"
    grep -Fx 'Incompatible signaling: rejected SDP exchange' "$fixture/log"
}
session "" 17
reject_answer
session incompatible 17 signal
session incompatible 17 choice
if [ "$#" = 2 ]; then
    session "" 42
    echo 'PASS 0039 standalone desktop, incompatible signaling and choice, reconnect'
    exit 0
fi
session "" 17 hold
session late-picture 42
session wrong-picture 17
session wrong-ack 17
session stop-error 42
session close 17
session deny 17
echo 'PASS 0034 live macOS desktop, decoder hold, receipt, fresh pixels, faults and port reuse'
