#!/bin/sh
# No parent workspace or shared library search paths in the fixture.
set -eu
cd "$(dirname "$0")/.."
fixture=$(mktemp -d "${TMPDIR:-/tmp}/streamlyrtc-consumer.XXXXXX")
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
    deps: [Dep { name: "streamlyrtc", allow_ffi: true }]
}
BLOOD
cat > client/main.blood <<'BLOOD'
namespace client
pub fn main() -> u8 {
    provide { std.sys.Host, streamlyrtc.Rtc } {
        try {
            let session = streamlyrtc.create(streamlyrtc.Config {}, .None)?
            defer streamlyrtc.release(move session)
            let port = streamlyrtc.local_port(session)?
            if port == 0 { return 1 }
            let ip = streamlyrtc.ipv4("127.0.0.1")?
            let viewer = streamlyrtc.create_receiver(ip)?
            defer streamlyrtc.release_receiver(move viewer)
            let tx = streamlyrtc.answer_receiver(mut session, streamlyrtc.receiver_offer(viewer), ip)?
            let sdp = streamlyrtc.receiver_answer(tx)
            let wrong = sdp.replace("a=sendonly", "a=inactive")
            if !((try streamlyrtc.apply_receiver_answer(mut viewer, tx, wrong)) is .Err(.IncompatibleOffer)) { return 2 }
            let stale = streamlyrtc.import_receiver_exchange("stale", sdp)
            if !((try streamlyrtc.apply_receiver_answer(mut viewer, stale, sdp)) is .Err(.IncompatibleOffer)) { return 6 }
            let result = streamlyrtc.apply_receiver_answer(mut viewer, tx, sdp)?
            if !result.video.enabled || result.video.pt != 96 || !result.has_application { return 3 }
            if !((try streamlyrtc.apply_receiver_answer(mut viewer, tx, sdp)) is .Err(.WrongState)) { return 4 }
            if streamlyrtc.receiver_phase(viewer) != .Bound { return 7 }
            streamlyrtc.start_receiver(mut viewer)?
            for _ in 0..128 {
                let _ = streamlyrtc.poll_receiver(mut viewer, 1)?
                let _ = streamlyrtc.poll(mut session, 1)?
                if streamlyrtc.receiver_phase(viewer) == .Connected && streamlyrtc.phase(session) == .Connected { break }
            }
            if streamlyrtc.receiver_phase(viewer) != .Connected || streamlyrtc.phase(session) != .Connected { return 8 }
            if streamlyrtc.close_receiver(mut viewer) != .Complete { return 9 }
            if streamlyrtc.close(mut session) != .Complete { return 5 }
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
