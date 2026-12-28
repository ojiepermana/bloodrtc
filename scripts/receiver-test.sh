#!/bin/sh
# macOS loopback, two Blood owners. Only signaling crosses the private
# directory. Compile the packet assertions beside the private session.
set -eu
umask 077
cd "$(dirname "$0")/.."
fixture=$(mktemp -d "${TMPDIR:-/tmp}/bloodrtc-receiver.XXXXXX")
sender=
viewer=
cleanup() {
    if [ -n "$sender" ]; then kill "$sender" 2>/dev/null || true; fi
    if [ -n "$viewer" ]; then kill "$viewer" 2>/dev/null || true; fi
    rm -rf "$fixture"
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP
cp packages/rtc/*.blood "$fixture/"
cp -R packages/rtc/native "$fixture/"
mkdir "$fixture/.rtc-deps"
cp -R packages/rtc/.rtc-deps/include packages/rtc/.rtc-deps/lib "$fixture/.rtc-deps/"
cd "$fixture"
cat > main.blood <<'BLOOD'
namespace bloodrtc

priv fn publish(name: str, value: str) needs { std.sys.Fs } fails { std.sys.IoError } {
    std.sys.write_text(name, value)?
    std.sys.write_text("$name.ready", "")?
}

priv fn await_text(name: str) -> str needs { std.sys.Fs, Rtc } fails { std.sys.IoError, std.Malformed, RtcError } {
    let until = Rtc.now() + 10000
    while Rtc.now() < until {
        if std.sys.Fs.exists("$name.ready")? { return std.sys.Fs.read_text(name)? }
    }
    fail .NotReady
}

priv fn sender_process() needs { std.sys.Fs, Rtc, std.sys.Stdio } fails { std.sys.IoError, std.Malformed, RtcError } {
    let s = create(Config {}, .None)?
    defer release(move s)
    let offer = await_text("offer")?
    let tx = answer_receiver(mut s, offer, ipv4("127.0.0.1")?)?
    publish("request", offer)?
    publish("response", receiver_answer(tx))?
    let until = Rtc.now() + 10000
    let connected = false
    let sent = false
    while Rtc.now() < until {
        if poll(mut s, 10)? is .Some(event) {
            if connected || !(event is .Connected) { fail .WrongState }
            connected = true
        }
        // Let the SCTP opener finish using the shared packet scratch space
        // before the test inspects the accepted video payload.
        if connected && !sent && stats(s)?.sctp_connected {
            sent = true
            let data: Vec<u8> = [0, 0, 0, 1, 0x65, 1, 2, 3]
            if send_video(mut s, VideoFrame { data, timestamp_90khz: 90000, keyframe: true })? != 1 { fail .InvalidFrame }
        }
        if stats(s)?.rr_received == 1 {
            if !connected || stats(s)?.video_packets_sent != 1 { fail .WrongState }
            std.sys.Stdio.write_out("Sender Connected once, SRTP sent 1, SRTCP RR received 1\n")?
            return
        }
    }
    fail .NotReady
}

priv fn viewer_process() needs { std.sys.Fs, Rtc, std.sys.Stdio } fails { std.sys.IoError, std.Malformed, RtcError } {
    let r = create_receiver(ipv4("127.0.0.1")?)?
    defer release_receiver(move r)
    publish("offer", receiver_offer(r))?
    let tx = import_receiver_exchange(await_text("request")?, await_text("response")?)
    let _ = apply_receiver_answer(mut r, tx, receiver_answer(tx))?
    start_receiver(mut r)?
    let until = Rtc.now() + 10000
    let connected = false
    while Rtc.now() < until {
        if poll_receiver(mut r, 10)? is .Some(event) {
            if connected || !(event is .Connected) { fail .WrongState }
            connected = true
        }
        if r.session.video_received == 1 {
            let s = r.session
            if !connected || !s.ice.confirmed || s.incoming[12] != 0x65 || s.incoming[15] != 3 { fail .WrongState }
            let rr = Vec.filled<u8>(512, 0)
            rr.put_u32_be(0, 0x81c90007)
            rr.put_u32_be(4, s.ssrc)
            rr.put_u32_be(8, s.receiver_ssrc ?? 0)
            rr.put_u32_be(16, std.bytes.load_u16_be(s.incoming, 2).to_u32())
            let n = Rtc.protect_control(s.transport, mut rr, 32)
            if n != 46 { fail .Protection }
            ready(mut r.session)?
            if Rtc.send(r.session.transport, r.session.ice.active, rr.view_of()[..46]) != 1 { fail .Io }
            std.sys.Stdio.write_out("Receiver Connected once, SRTP PT 96 accepted 1, SRTCP RR sent 1\n")?
            return
        }
    }
    fail .NotReady
}

pub fn main() -> u8 {
    provide { std.sys.Host, Rtc } {
        try {
            if std.sys.Env.var("RTC_SIDE") == .Some("sender") { sender_process()? }
            else { viewer_process()? }
            0
        } catch {
            _ => { std.sys.Stdio.eprintln("Receiver loopback failed"); 1 }
        }
    }
}
BLOOD
blood build bloodrtc.main -o "$fixture/peer"
RTC_SIDE=sender ./peer &
sender=$!
RTC_SIDE=viewer ./peer &
viewer=$!
wait "$sender"
sender=
wait "$viewer"
viewer=
echo 'PASS 0029 two Blood processes on IPv4 loopback'
