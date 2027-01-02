#!/bin/sh
# Run independently timed Host/Viewer pairs. Only signaling goes in sdp/.
set -eu
umask 077
export LC_ALL=C
cd "$(dirname "$0")/../.."
test "$(uname -sm)" = 'Darwin arm64'
case "${1:-all}" in
    all) runs="0 0 0 1" ;;
    single) runs=0 ;;
    control) runs=1 ;;
    *) echo 'usage: bench-macos.sh [all|single|control]' >&2; exit 2 ;;
esac
tmp=$(mktemp -d "${TMPDIR:-/tmp}/rtc-bench.XXXXXX")
host=
viewer=
cleanup() {
    for pid in $host $viewer; do
        pkill -TERM -P "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    done
    rm -rf "$tmp"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
revision=$(git rev-parse HEAD)
if [ -n "$(git status --porcelain)" ]; then revision=$revision+dirty; fi
machine="$(sysctl -n hw.model)-$(uname -m)-$(sw_vers -productVersion)"
(cd tests/e2e/bench && blood build -o "$tmp/report") >&2
blood build streamlyhost.main -o "$tmp/host" >&2
blood build streamlyviewer.main -o "$tmp/viewer" >&2
cc -Wall -Werror tests/e2e/rebind.c -o "$tmp/rebind"
for bin in host viewer report; do
    otool -L "$tmp/$bin" >"$tmp/$bin.libs"
    cat "$tmp/$bin.libs" >&2
    awk 'NR > 1 && $1 !~ /^\/(usr\/lib|System\/Library)\// {exit 1}' "$tmp/$bin.libs"
    if grep -Ei 'python|aiortc' "$tmp/$bin.libs"; then exit 1; fi
done

gpu_sample() {
    ioreg -r -c AGXAccelerator -l | sed -n 's/.*"Device Utilization %"=\([0-9][0-9]*\).*/\1/p' | head -1
}

# macOS time -p reports process lifetime and CPU seconds (user plus kernel).
timing() {
    awk -v role="$1" '/^real / { elapsed=$2 } /^user |^sys / { cpu+=$2 }
        END { printf "\"%s_seconds\":%.2f,\"%s_cpu_seconds\":%.2f,",role,elapsed,role,cpu }' "$tmp/$1.time"
}

status=0
for STREAMLY_BENCH_CONTROL in $runs; do
    STREAMLY_MEASURE_SESSION=$(od -An -tu4 -N4 /dev/urandom | tr -d ' ')
    test "$STREAMLY_MEASURE_SESSION" -gt 0
    export STREAMLY_BENCH_CONTROL STREAMLY_MEASURE_SESSION
    dir="$tmp/sdp-$STREAMLY_MEASURE_SESSION"
    mkdir "$dir"
    for i in 1 2 3 4 5; do gpu_sample; sleep 0.2; done >"$tmp/before"
    /usr/bin/time -p -o "$tmp/host.time" "$tmp/host" --bench "$dir" >"$tmp/producer" &
    host=$!
    /usr/bin/time -p -o "$tmp/viewer.time" "$tmp/viewer" --bench "$dir" >"$tmp/consumer" &
    viewer=$!
    isolated=false
    sleep 1
    if ps -axo pid=,ppid=,comm= | awk -v h="$host" -v v="$viewer" '
        $2 == h || $2 == v {app[$1]=1; count++}
        {parent[$1]=$2}
        END {for (pid in parent) if (parent[pid] in app) exit 1; if (count != 2) exit 1}'; then
        isolated=true
    fi
    : >"$tmp/active"
    while kill -0 "$host" 2>/dev/null && kill -0 "$viewer" 2>/dev/null; do
        gpu_sample >>"$tmp/active"
        sleep 0.5
    done
    hx=0
    vx=0
    wait "$host" || hx=$?
    host=
    wait "$viewer" || vx=$?
    viewer=
    rebound=false
    if test "$(ls -A "$dir")" = "$(printf 'answer\noffer\nrequest\n')" && cmp -s "$dir/offer" "$dir/request"; then
        ports=$(awk '/^a=candidate:1 1 udp [0-9]+ 127\.0\.0\.1 [0-9]+ typ host/ {print $6}' "$dir/offer" "$dir/answer")
        if "$tmp/rebind" $ports >&2; then rebound=true; fi
    fi
    {
        printf '{"isolated":%s,"rebound":%s,' "$isolated" "$rebound"
        timing host
        timing viewer
        printf '"host_exit":%s,"viewer_exit":%s,"baseline":[%s],"active":[%s]}\n' \
            "$hx" "$vx" "$(paste -sd, "$tmp/before")" "$(paste -sd, "$tmp/active")"
    } >"$tmp/cost"
    if "$tmp/report" "$tmp/producer" "$tmp/consumer" "$tmp/cost" "$STREAMLY_BENCH_CONTROL" \
        "$revision" "$machine" "$STREAMLY_MEASURE_SESSION" >"$tmp/summary"; then
        cat "$tmp/summary"
    else
        status=1
        if test -s "$tmp/summary"; then cat "$tmp/summary"
        else
            printf '{"session":%s,"host_exit":%s,"viewer_exit":%s,"failures":["missing or malformed trace"]}\n' \
                "$STREAMLY_MEASURE_SESSION" "$hx" "$vx"
        fi
    fi
done
exit "$status"
