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
if [ "${1:-}" = --main10 ]; then
    shift
    decoder="$PWD/scripts/main10.py"
    python=${PYTHON:-"$PWD/.blood/hevc/bin/python"}
fi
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

priv fn payload(peer: Session, sender: Session, seq: u16, marker: bool, pt: u8 = 108) -> Vec<u8>
    needs { Rtc, Receiver } fails { RtcError } {
    let packet = Vec.filled<u8>(1500, 0)
    let source = 0u64
    let n = Rtc.recv(peer.transport, mut packet, mut source, 100)
    if n <= 0 || source != loopback_peer(sender) { fail .Io }
    let len = Receiver.open_video(peer.transport, mut packet, n)
    if len < 13 || len > 1192 || len + 10 != n { fail .Protection }
    assert packet[0] == 128 && (packet[1] & 127) == pt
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

test "0010 receiver AC-2 recover three distinct NALs across wrap from one authenticated NACK" {
    provide { Rtc, Receiver } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        repair_pair(mut s, mut peer)?
        s.sequence = 65535
        s.twcc_sequence = 100
        let data: Vec<u8> = [0, 0, 1, 0x61, 11, 0, 0, 1, 0x61, 12, 0, 0, 1, 0x61, 13]
        assert send_video(mut s, VideoFrame { data, timestamp_90khz: 12345 })? == 3
        flush_video(mut s)?
        let first = 0u16
        for repair in [false, true] {
            if repair {
                // Drain the first SR so that poll can wait for the NACK.
                send_reports(mut s, Rtc.now())?
                let sr = read_datagram(peer, s)?
                assert Rtc.control(peer.transport, mut sr) == 48
                let nack = seal_feedback(peer, loss_report(s.ssrc, 65535, 3))?
                assert Rtc.send(peer.transport, loopback_peer(s), nack) == 1
                assert poll(mut s, 25)?.is_none()
                assert stats(s).nack_count == 1 && stats(s).rtx_packets_sent == 3
            }
            for i in 0..3 {
                let packet = read_datagram(peer, s)?
                let size = packet.len().to_i32()
                let len = Receiver.open_video(peer.transport, mut packet, size)
                let osn = (65535 + i).to_u16()
                let seq = std.bytes.load_u16_be(packet, 2)
                assert packet[0] == 0x90 && packet[16] == 0x31
                assert (packet[1] >= 128) == (i == 2)
                assert std.bytes.load_u32_be(packet, 4) == 12345
                if repair {
                    if i == 0 { first = seq }
                    assert len == 24 && (packet[1] & 127) == 109
                    assert seq == (first.to_u64() + i).to_u16()
                    assert std.bytes.load_u32_be(packet, 8) == s.rtx_ssrc && s.rtx_ssrc != s.ssrc
                    assert std.bytes.load_u16_be(packet, 17) == (103 + i).to_u16()
                    assert std.bytes.load_u16_be(packet, 20) == osn
                    assert packet[22] == 0x61 && packet[23] == (11 + i).to_u8()
                } else {
                    assert len == 22 && (packet[1] & 127) == 108 && seq == osn
                    assert std.bytes.load_u32_be(packet, 8) == s.ssrc
                    assert std.bytes.load_u16_be(packet, 17) == (100 + i).to_u16()
                    assert packet[20] == 0x61 && packet[21] == (11 + i).to_u8()
                }
            }
        }
    }
}

test "0010 receiver AC-2 recover without TWCC on bare RTP and playout delay alone" {
    provide { Rtc, Receiver } {
        for delay in [false, true] {
            let s = create(Config {}, .None)?
            defer release(move s)
            let peer = create(Config {}, .None)?
            defer release(move peer)
            let offer = repair_offer().split("a=rtcp-fb:108 transport-cc")[0]
            if delay { offer.push("a=extmap:7 http://www.webrtc.org/experiments/rtp-hdrext/playout-delay\r\n") }
            let held = secure_offer(mut s, mut peer, offer)?
            assert Rtc.send(peer.transport, loopback_peer(s), held) == 1
            assert poll(mut s, 25)? is .Some(.Connected)
            assert s.negotiated.video.twcc_ext_id.is_none()
            let transport = s.twcc_sequence
            s.rtx_sequence = 177
            send_original(mut s, 513)?
            let original = read_datagram(peer, s)?
            send_reports(mut s, Rtc.now())?
            let sr = read_datagram(peer, s)?
            assert Rtc.control(peer.transport, mut sr) == 48
            let nack = seal_feedback(peer, loss_report(s.ssrc, 513, 0))?
            assert Rtc.send(peer.transport, loopback_peer(s), nack) == 1
            assert poll(mut s, 25)?.is_none()
            let packet = read_datagram(peer, s)?
            let size = packet.len().to_i32()
            let len = Receiver.open_video(peer.transport, mut packet, size)
            let header = if delay { 20u64 } else { 12u64 }
            assert len == (header + 4).to_i32()
            assert packet[0] == (if delay { 0x90u8 } else { 0x80u8 })
            assert packet[1] == (128 | 109)
            assert std.bytes.load_u16_be(packet, 2) == 177
            assert std.bytes.load_u32_be(packet, 4) == 9
            assert std.bytes.load_u32_be(packet, 8) == s.rtx_ssrc
            if delay {
                assert packet[16] == 0x72
                assert std.bytes.eq(packet.view_of()[12..20], original.view_of()[12..20])
            }
            assert std.bytes.load_u16_be(packet, header) == 513
            assert packet[header + 2] == 0x61 && packet[header + 3] == 2
            assert s.twcc_sequence == transport && s.twcc_history.is_empty()
        }
    }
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

priv fn hevc_peer(mut s: Session, mut peer: Session)
    needs { Rtc } fails { RtcError, DisconnectReason } {
    set_preferred_codec(mut s, .H265)?
    set_prefer_h265_main10(mut s, true)?
    let consent = secure_offer(mut s, mut peer, hevc_offer())?
    assert Rtc.send(peer.transport, loopback_peer(s), consent) == 1
    assert poll(mut s, 25)? is .Some(.Connected)
    assert s.negotiated.video.pt == 110 && s.negotiated.video.h265_profile_id is .Some(2)
    s.sequence = 1
}

priv fn hevc_fragments(peer: Session, sender: Session, seq: u16, expected: [u8])
    needs { Rtc, Receiver } fails { RtcError } {
    let first = payload(peer, sender, seq, false, 110)?
    let last = payload(peer, sender, seq + 1, false, 110)?
    assert first.len() == 1168 && last.len() == 6
    assert first[0] == (98 | (expected[0] & 1)) && first[1] == expected[1]
    assert first[2] == (128 | (expected[0] >> 1))
    assert last[0] == first[0] && last[1] == first[1] && last[2] == (64 | (expected[0] >> 1))
    assert std.bytes.eq(first.view_of()[3..], expected[2..1167])
    assert std.bytes.eq(last.view_of()[3..], expected[1167..])
}

test "0008 receiver AC-3 AC-4 AP, FU, marker and atomic admission in both formats" {
    provide { Rtc, Receiver } {
        let s = create(Config { mtu: 1188 }, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        hevc_peer(mut s, mut peer)?
        let data = Vec.filled<u8>(1181, 0x55)
        data.put_u32_be(0, 1170)
        data[4] = 0x27
        data[5] = 0x13
        data.put_u32_be(1174, 3)
        data[1178] = 2
        data[1179] = 1
        let vps = Vec.filled<u8>(1170, 1)
        // (LayerId, TID) = (4,3), (2,5), (3,2). AP must use (2,2).
        vps[0] = 64
        vps[1] = 35
        let sps: Vec<u8> = [66, 21]
        let pps: Vec<u8> = [68, 26]
        for format in [FrameFormat.Hvcc, FrameFormat.AnnexB] {
            if format == .AnnexB {
                data.put_u32_be(0, 1)
                data.put_u32_be(1174, 1)
            }
            let frame = VideoFrame { codec: .H265, format, data, keyframe: true,
                vps: vps.view_of()[..2], sps, pps, timestamp_90khz: 90000 }
            assert send_video(mut s, frame)? == 4
        }
        let tail = data.view_of()[1174..]
        for size in [1168u64, 1170u64] {
            let frame = VideoFrame { codec: .H265, data: tail, keyframe: true,
                vps: vps.view_of()[..size], sps, pps, timestamp_90khz: 90000 }
            let count = send_video(mut s, frame)?
            assert count == (if size == 1168 { 4u32 } else { 5u32 })
        }
        let incomplete = VideoFrame { codec: .H265, data: tail, keyframe: true, sps, pps, timestamp_90khz: 90000 }
        assert send_video(mut s, incomplete)? == 1
        flush_video(mut s)?
        for seq in [1u16, 5u16] {
            let ap = payload(peer, s, seq, false, 110)?
            assert std.bytes.eq(ap, [96u8, 18, 0, 2, 64, 35, 0, 2, 66, 21, 0, 2, 68, 26])
            hevc_fragments(peer, s, seq + 1, data.view_of()[4..1174])?
            assert std.bytes.eq(payload(peer, s, seq + 3, true, 110)?, tail[4..])
        }
        assert std.bytes.eq(payload(peer, s, 9, false, 110)?, vps.view_of()[..1168])
        for seq in [10u16, 15u16] {
            if seq == 15 { hevc_fragments(peer, s, 13, vps)? }
            assert std.bytes.eq(payload(peer, s, seq, false, 110)?, sps)
            assert std.bytes.eq(payload(peer, s, seq + 1, false, 110)?, pps)
            assert std.bytes.eq(payload(peer, s, seq + 2, true, 110)?, tail[4..])
        }
        assert std.bytes.eq(payload(peer, s, 18, true, 110)?, tail[4..])
    }
}
BLOOD
if [ -n "${decoder:-}" ]; then
    "$python" "$decoder" encode
    cat >> video_tests.blood <<'BLOOD'

test "0008 receiver Main10 AC-1 AC-4 deliver encoder output to decoder" {
    provide { Rtc, Receiver, std.sys.Host } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        hevc_peer(mut s, mut peer)?
        let data = std.sys.Fs.read("source.hevc")?
        let units = split_frame(VideoFrame { codec: .H265, data, timestamp_90khz: 90000 })?
        assert units.len() == 4
        let frame = VideoFrame { codec: .H265, keyframe: true, timestamp_90khz: 90000,
            vps: data.view_of()[units[0].start..units[0].end],
            sps: data.view_of()[units[1].start..units[1].end],
            pps: data.view_of()[units[2].start..units[2].end],
            data: data.view_of()[units[2].end..] }
        assert send_video(mut s, frame)? == 2
        flush_video(mut s)?
        std.sys.Fs.write("params.rtp", payload(peer, s, 1, false, 110)?)?
        std.sys.Fs.write("image.rtp", payload(peer, s, 2, true, 110)?)?
    }
}
BLOOD
fi
BLOOD_NO_VERDICT_CACHE=1 blood test -k 'receiver' "$@"
if [ -n "${decoder:-}" ]; then
    "$python" "$decoder" decode
fi
