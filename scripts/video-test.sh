#!/bin/sh
# Only the isolated receiver links the test adapter to libsrtp.
set -eu
cd "$(dirname "$0")/.."
fixture=$(mktemp -d "${TMPDIR:-/tmp}/bloodrtc-video.XXXXXX")
trap 'rm -rf "$fixture"' EXIT
cp ./*.blood "$fixture/"
cp -R native "$fixture/"
mkdir "$fixture/.rtc-deps"
cp -R .rtc-deps/include .rtc-deps/lib "$fixture/.rtc-deps/"
cd "$fixture"
cat >> native/transport.c <<'C'

int32_t brtc_open_video(Transport *t, uint8_t *data, size_t cap, int32_t n) {
    if (n < 12 || (size_t)n > cap || !t->rx) return -1;
    int len = n;
    return srtp_unprotect(t->rx, data, &len) == srtp_err_status_ok ? len : -1;
}
C
cat >> video_tests.blood <<'BLOOD'

priv extern service Receiver {
    fn open_video(n: Native, mut data: [u8], count: i32) -> i32 = "brtc_open_video"
}

priv fn payload(peer: Session, sender: Session, seq: u16, marker: bool) -> Vec<u8>
    needs { Rtc, Receiver } fails { RtcError } {
    let packet = Vec.filled<u8>(1500, 0)
    let source = 0u64
    let n = Rtc.recv(peer.transport, mut packet, mut source, 100)
    if n <= 0 || source != loopback_peer(sender) { fail .Io }
    let len = Receiver.open_video(peer.transport, mut packet, n)
    if len < 13 || len > 1192 || len + 10 != n { fail .Protection }
    assert packet[0] == 128 && (packet[1] & 127) == 108
    assert (packet[1] >= 128) == marker
    assert std.bytes.load_u16_be(packet, 2) == seq
    assert std.bytes.load_u32_be(packet, 4) == 90000
    assert std.bytes.load_u32_be(packet, 8) == sender.ssrc
    packet.slice(12, len.to_u64())
}

priv fn reassemble(peer: Session, sender: Session, seq: u16, count: u16, last: bool, expected: [u8])
    needs { Rtc, Receiver } fails { RtcError } {
    let at = 1u64
    for i in 0..count {
        let end = i + 1 == count
        let unit = payload(peer, sender, seq + i, last && end)?
        assert unit.len() > 2 && (unit[0] & 31) == 28
        assert ((unit[0] & 224) | (unit[1] & 31)) == expected[0]
        assert ((unit[1] & 128) != 0) == (i == 0)
        assert ((unit[1] & 64) != 0) == end && (unit[1] & 32) == 0
        let next = at + unit.len() - 2
        assert std.bytes.eq(unit.view_of()[2..], expected[at..next])
        at = next
    }
    assert at == expected.len()
}

test "0007 receiver AC-1 AC-2 AC-4 formats, invalid tail, MTU and sequence rollover" {
    provide { Rtc, Receiver } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        let consent = secure_offer(mut s, mut peer, h264_offer())?
        assert Rtc.send(peer.transport, loopback_peer(s), consent) == 1
        assert poll(mut s, 25)? is .Some(.Connected)
        s.sequence = 65535
        let data = Vec.filled<u8>(2369, 0x55)
        data.put_u32_be(0, 1180)
        data[4] = 0x61
        data.put_u32_be(1184, 1181)
        data[1188] = 0x65
        let bad = VideoFrame { data: data.view_of()[..2368], format: .Avcc, timestamp_90khz: 90000 }
        assert (try send_video(mut s, bad)) is .Err(.InvalidFrame)
        assert s.video_queue.is_empty() && s.sequence == 65535
        let avcc = VideoFrame { data, format: .Avcc, timestamp_90khz: 90000 }
        assert send_video(mut s, avcc)? == 3
        data.put_u32_be(0, 1)
        data.put_u32_be(1184, 1)
        assert send_video(mut s, VideoFrame { data, timestamp_90khz: 90000 })? == 3
        flush_video(mut s)?
        let first = payload(peer, s, 65535, false)?
        assert std.bytes.eq(first, data.view_of()[4..1184])
        reassemble(peer, s, 0, 2, true, data.view_of()[1188..])?
        assert std.bytes.eq(first, payload(peer, s, 2, false)?)
        reassemble(peer, s, 3, 2, true, data.view_of()[1188..])?
    }
}
test "0007 receiver AC-3 AC-4 aggregate, separate and fragmented parameters precede the image" {
    provide { Rtc, Receiver } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        let consent = secure_offer(mut s, mut peer, h264_offer())?
        assert Rtc.send(peer.transport, loopback_peer(s), consent) == 1
        assert poll(mut s, 25)? is .Some(.Connected)
        s.sequence = 10
        let data = Vec.filled<u8>(3004, 0x42)
        data.put_u32_be(0, 1)
        data[4] = 0x65
        let sps = Vec.filled<u8>(1181, 0x11)
        sps[0] = 0x67
        let pps: Vec<u8> = [0x48, 0x22]
        let small = VideoFrame { data, keyframe: true, sps: sps.view_of()[..2], pps, timestamp_90khz: 90000 }
        assert send_video(mut s, small)? == 4
        let separate = VideoFrame { data, keyframe: true, sps: sps.view_of()[..1174], pps, timestamp_90khz: 90000 }
        assert send_video(mut s, separate)? == 5
        let picture = data.view_of()[..7]
        let large = VideoFrame { data: picture, keyframe: true, sps, pps, timestamp_90khz: 90000 }
        assert send_video(mut s, large)? == 4
        assert send_video(mut s, VideoFrame { data: picture, sps, pps, timestamp_90khz: 90000 })? == 1
        assert send_video(mut s, VideoFrame { data: picture, keyframe: true, sps, timestamp_90khz: 90000 })? == 1
        flush_video(mut s)?
        let stap = payload(peer, s, 10, false)?
        assert std.bytes.eq(stap, [0x78u8, 0, 2, 0x67, 0x11, 0, 2, 0x48, 0x22])
        reassemble(peer, s, 11, 3, true, data.view_of()[4..])?
        assert std.bytes.eq(payload(peer, s, 14, false)?, sps.view_of()[..1174])
        assert std.bytes.eq(payload(peer, s, 15, false)?, pps)
        reassemble(peer, s, 16, 3, true, data.view_of()[4..])?
        reassemble(peer, s, 19, 2, false, sps)?
        assert std.bytes.eq(payload(peer, s, 21, false)?, pps)
        for seq in 22u16..25u16 {
            assert std.bytes.eq(payload(peer, s, seq, true)?, picture[4..])
        }
    }
}
BLOOD
BLOOD_NO_VERDICT_CACHE=1 blood test -k '0007 receiver' "$@"
