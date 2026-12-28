#!/bin/sh
# No parent workspace or shared library search paths in the fixture.
set -eu
cd "$(dirname "$0")/.."
fixture=$(mktemp -d "${TMPDIR:-/tmp}/bloodrtc-consumer.XXXXXX")
trap 'rm -rf "$fixture"' EXIT
mkdir -p "$fixture/rtc/.rtc-deps" "$fixture/client"
cp packages/rtc/*.blood "$fixture/rtc/"
cp -R packages/rtc/native "$fixture/rtc/"
cp -R packages/rtc/.rtc-deps/include packages/rtc/.rtc-deps/lib "$fixture/rtc/.rtc-deps/"
cd "$fixture"
(cd rtc && blood check && BLOOD_NO_VERDICT_CACHE=1 blood test)
echo 'Workspace { members: ["rtc", "client"] }' > workspace.blood
cat > client/package.blood <<'BLOOD'
Package {
    name: "client"
    entry: "client.main"
    deps: [Dep { name: "bloodrtc", allow_ffi: true }]
}
BLOOD
cat > client/main.blood <<'BLOOD'
namespace client
pub fn main() -> u8 {
    provide { std.sys.Host, bloodrtc.Rtc } {
        try {
            let session = bloodrtc.create(bloodrtc.Config {}, .None)?
            defer bloodrtc.release(move session)
            let port = bloodrtc.local_port(session)?
            if port == 0 || bloodrtc.close(mut session) != .Complete { return 1 }
            0
        } catch {
            _ => { 1 }
        }
    }
}
BLOOD
blood build client.main -o "$fixture/client-test"
./client-test
echo 'PASS external client'
