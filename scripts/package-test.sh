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
            if port == 0 { return 1 }
            let ip = bloodrtc.ipv4("127.0.0.1")?
            let viewer = bloodrtc.create_receiver(ip)?
            defer bloodrtc.release_receiver(move viewer)
            let tx = bloodrtc.answer_receiver(mut session, bloodrtc.receiver_offer(viewer), ip)?
            let sdp = bloodrtc.receiver_answer(tx)
            let wrong = sdp.replace("a=sendonly", "a=inactive")
            if !((try bloodrtc.apply_receiver_answer(mut viewer, tx, wrong)) is .Err(.IncompatibleOffer)) { return 2 }
            let stale = bloodrtc.import_receiver_exchange("stale", sdp)
            if !((try bloodrtc.apply_receiver_answer(mut viewer, stale, sdp)) is .Err(.IncompatibleOffer)) { return 6 }
            let result = bloodrtc.apply_receiver_answer(mut viewer, tx, sdp)?
            if !result.video.enabled || result.video.pt != 96 || !result.has_application { return 3 }
            if !((try bloodrtc.apply_receiver_answer(mut viewer, tx, sdp)) is .Err(.WrongState)) { return 4 }
            if bloodrtc.receiver_phase(viewer) != .Bound { return 7 }
            bloodrtc.start_receiver(mut viewer)?
            for _ in 0..128 {
                let _ = bloodrtc.poll_receiver(mut viewer, 1)?
                let _ = bloodrtc.poll(mut session, 1)?
                if bloodrtc.receiver_phase(viewer) == .Connected && bloodrtc.phase(session) == .Connected { break }
            }
            if bloodrtc.receiver_phase(viewer) != .Connected || bloodrtc.phase(session) != .Connected { return 8 }
            if bloodrtc.close_receiver(mut viewer) != .Complete { return 9 }
            if bloodrtc.close(mut session) != .Complete { return 5 }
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
