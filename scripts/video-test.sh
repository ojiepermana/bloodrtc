#!/bin/sh
# Only the isolated receiver links the test adapter to libsrtp.
set -eu
cd "$(dirname "$0")/.."
fixture=$(mktemp -d "${TMPDIR:-/tmp}/streamlyrtc-video.XXXXXX")
trap 'rm -rf "$fixture"' EXIT
root=$PWD
if [ -f packages/rtc/package.blood ]; then cd packages/rtc; fi
cp ./*.blood "$fixture/"
cp -R native "$fixture/"
mkdir "$fixture/.rtc-deps"
cp -R .rtc-deps/include .rtc-deps/lib "$fixture/.rtc-deps/"
if [ "${1:-}" = --main10 ]; then
    shift
    decoder="$root/scripts/main10.py"
    python=${PYTHON:-"$root/.blood/hevc/bin/python"}
fi
cd "$fixture"
# Only intercept the next media send in this isolated build. The retry still
# crosses the real UDP socket and must authenticate at the peer.
mv native/transport.c native/transport.inc
cat >native/transport.c <<'C'
#include <sys/socket.h>
#include <errno.h>
#include <stdint.h>
#include <string.h>
#include <time.h>
static _Thread_local uint64_t suspend_ms;
static _Thread_local struct timespec frozen;
void streamly_rtc_advance(int32_t ms) {
    if (ms < 0) { frozen.tv_sec = 0; suspend_ms = 0; return; }
    if (!frozen.tv_sec) clock_gettime(CLOCK_MONOTONIC, &frozen);
    frozen.tv_nsec += ms * 1000000L;
    frozen.tv_sec += frozen.tv_nsec / 1000000000L;
    frozen.tv_nsec %= 1000000000L;
}
static _Thread_local int32_t calendar;
void streamly_rtc_calendar(int32_t seconds) { calendar = seconds; }
static int test_clock(clockid_t clock, struct timespec *ts) {
    if (clock == CLOCK_REALTIME && calendar) {
        *ts = (struct timespec){calendar, 500000000};
        return 0;
    }
    if (clock != CLOCK_MONOTONIC || !frozen.tv_sec) return clock_gettime(clock, ts);
    *ts = frozen;
    return 0;
}
#define clock_gettime test_clock
static _Thread_local int fault, attempts, identical;
static _Thread_local size_t saved_size;
static _Thread_local uint8_t saved[1500];
void streamly_rtc_stall(int32_t kind) {
    fault = kind;
    attempts = 0;
    identical = 0;
}
int32_t streamly_rtc_retry_status(void) { return identical ? attempts : -attempts; }
static _Thread_local int busy_fd = -1, audio_drops, video_blocks, held_state;
static _Thread_local uint8_t held[2048];
static _Thread_local size_t held_size;
void streamly_rtc_unblock(void) { busy_fd = -1; }
int32_t streamly_rtc_blocked(void) { return held_state; }
int32_t streamly_rtc_blocked_video(void) { return video_blocks; }
int32_t streamly_rtc_dropped_audio(void) { return audio_drops; }
static ssize_t test_sendto(int fd, const void *data, size_t n, int flags,
                           const struct sockaddr *addr, socklen_t len) {
    const uint8_t *p = data;
    if (fd == busy_fd && n >= 12) {
        if (p[0] == 23) {
            if (!held_state && n <= sizeof held) {
                memcpy(held, p, n);
                held_size = n;
                held_state = 1;
            }
            if (n != held_size || memcmp(held, p, n)) held_state = -1;
        } else if ((p[1] & 127) == 111) ++audio_drops;
        else if ((p[1] & 127) == 104) ++video_blocks;
        errno = ENOBUFS;
        return -1;
    }
    if (held_state == 1 && n && p[0] == 23)
        held_state = n == held_size && !memcmp(held, p, n) ? 2 : -1;
    if (fault == 5 && n >= 12 && (((const uint8_t *)data)[1] & 127) == 111) {
        fault = 0;
        errno = EAGAIN;
        return -1;
    }
    if (fault && n >= 12 && (((const uint8_t *)data)[1] & 127) == 108) {
        ++attempts;
        if (fault == 4) { errno = ENOBUFS; return -1; }
        if (attempts == 1) {
            if (n > sizeof saved) return -1;
            memcpy(saved, data, n);
            saved_size = n;
            errno = fault == 1 ? EAGAIN : fault == 2 ? ENOBUFS : EINTR;
            return -1;
        }
        identical = n == saved_size && !memcmp(data, saved, n);
        fault = 0;
    }
    return sendto(fd, data, n, flags, addr, len);
}
#define sendto test_sendto
#define streamly_rtc_elapsed_ms real_elapsed_ms
#define streamly_rtc_recv real_recv
#define streamly_rtc_write real_write
#include "transport.inc"
#undef streamly_rtc_elapsed_ms
uint64_t streamly_rtc_elapsed_ms(void) { return real_elapsed_ms() + suspend_ms; }
void streamly_rtc_suspend(void) {
    if (getenv("STREAMLY_REAL_SUSPEND") && *getenv("STREAMLY_REAL_SUSPEND")) {
        struct timespec remaining = {31, 0};
        while (nanosleep(&remaining, &remaining) && errno == EINTR) {}
    } else suspend_ms = 31000;
}
#undef streamly_rtc_write
#undef streamly_rtc_recv
static _Thread_local Transport *observed;
static _Thread_local int media_count[2], bad_media;
void streamly_rtc_observe_media(Transport *t) {
    observed = t;
    media_count[0] = media_count[1] = bad_media = 0;
}
int32_t streamly_rtc_media_ok(void) {
    observed = NULL;
    return !bad_media && media_count[0] == 8 && media_count[1] == 8;
}
int32_t streamly_rtc_recv(Transport *t, uint8_t *data, size_t cap, Endpoint *src, uint32_t ms) {
    int n = real_recv(t, data, cap, src, ms);
    if (t != observed || n < 12 || data[0] != 128) return n;
    int pt = data[1] & 127;
    if (pt != 111 && pt != 104) return n;
    int audio = pt == 111;
    if (srtp_unprotect(t->rx, data, &n) != srtp_err_status_ok || n != 14 ||
        data[12] != (audio ? 0xf8 : 0x65) || data[13] != 10 + media_count[audio]) bad_media = 1;
    ++media_count[audio];
    return 0;
}
void streamly_rtc_block_lanes(Transport *t) {
    busy_fd = t->fd;
    held_state = video_blocks = audio_drops = 0;
    held_size = 0;
}
#include <usrsctp.h>

// Exercise loss and closure inside DTLS, without adding production switches.
static _Thread_local Transport *sender;
static _Thread_local uint8_t header[12], ack_tsn[4];
static _Thread_local int dropped;
void streamly_rtc_track(Transport *peer) {
    sender = peer;
    dropped = 0;
    memset(header, 0, sizeof header);
    memset(ack_tsn, 0, sizeof ack_tsn);
}
void streamly_rtc_untrack(void) { sender = NULL; }
int32_t streamly_rtc_losses(void) { return dropped; }
int32_t streamly_rtc_write(Transport *t, const uint8_t *data, size_t n) {
    if (n == 1 && data[0] == 0xaa) {
        if (fault == 22) { fault = 0; return 0; }
        return 1;
    }
    // Emulate a lost middle fragment after the SCTP sender hands it off.
    if (fault == 17 && n >= 28 && data[12] == 0 && !(data[13] & 7)) {
        fault = 0;
        ++attempts;
        return 1;
    }
    if (sender && n >= 16) {
        if (t == sender && data[12] == 10) memcpy(header, data, sizeof header);
        if (t != sender) {
            if (!dropped && data[12] == 2) { ++dropped; return 1; }
            if (dropped == 1 && data[12] == 11) { ++dropped; return 1; }
            for (size_t i = 12; i + 4 <= n;) {
                size_t size = ((size_t)data[i+2] << 8) + data[i+3];
                if (size < 4 || size > n-i) break;
                if (!data[i] && size >= 16) memcpy(ack_tsn, data+i+4, 4);
                i += (size + 3) & ~(size_t)3;
            }
        }
    }
    return real_write(t, data, n);
}
int32_t streamly_rtc_end_data(int32_t type, int32_t wrong) {
    uint8_t packet[20] = {0};
    size_t n = type == 7 ? 20 : 16;
    memcpy(packet, header, 8);
    if (wrong) packet[4] ^= 1;
    packet[12] = (uint8_t)type;
    packet[15] = (uint8_t)(n - 12);
    if (type == 7) memcpy(packet + 16, ack_tsn, 4);
    uint32_t crc = usrsctp_crc32c(packet, n);
    memcpy(packet + 8, &crc, 4);
    return real_write(sender, packet, n);
}
C
cat >> native/transport.c <<'C'

int32_t streamly_rtc_open_video(Transport *t, uint8_t *data, size_t cap, int32_t n) {
    if (n < 12 || (size_t)n > cap || !t->rx) return -1;
    int len = n;
    return srtp_unprotect(t->rx, data, &len) == srtp_err_status_ok ? len : -1;
}
C
mv native/sctp.c native/sctp.inc
cat >native/sctp.c <<'C'
#define streamly_rtc_sctp_prepare real_prepare
#define streamly_rtc_sctp_accepted real_accepted
#define streamly_rtc_sctp_send real_enqueue
#include "sctp.inc"
#undef streamly_rtc_sctp_send
#undef streamly_rtc_sctp_prepare
#undef streamly_rtc_sctp_accepted
// Keep a synthetic control backlog ready independently of the DATA window.
// Count commits, including the case where DTLS accepts zero bytes.
static _Thread_local int remaining;
void streamly_rtc_backlog(int32_t count) { remaining = count; }
int32_t streamly_rtc_remaining(void) { return remaining; }
int32_t streamly_rtc_sctp_prepare(Association *a, uint8_t *out, size_t cap) {
    if (!remaining) return real_prepare(a, out, cap);
    out[0] = 0xaa;
    return 1;
}
void streamly_rtc_sctp_accepted(Association *a) {
    if (remaining) --remaining;
    else real_accepted(a);
}
static _Thread_local int pressure;
void streamly_rtc_pressure(int32_t enabled) { pressure = enabled; }
int32_t streamly_rtc_sctp_send(Association *a, uint16_t id, uint32_t ppid, const uint8_t *data, size_t n) {
    if (pressure == 2 && ppid == 53 && n > 1024) return 0;
    if (pressure == 1 && ppid == 50 && n == 1 && data[0] == 2) return 0;
    return real_enqueue(a, id, ppid, data, n);
}
C
cat >> video_tests.blood <<'BLOOD'

priv extern service VideoTestReceiver {
    fn observe_media(n: Native) = "streamly_rtc_observe_media"
    fn media_ok() -> i32 = "streamly_rtc_media_ok"
    fn backlog(count: i32) = "streamly_rtc_backlog"
    fn remaining() -> i32 = "streamly_rtc_remaining"
    fn block_lanes(n: Native) = "streamly_rtc_block_lanes"
    fn unblock() = "streamly_rtc_unblock"
    fn blocked() -> i32 = "streamly_rtc_blocked"
    fn blocked_video() -> i32 = "streamly_rtc_blocked_video"
    fn dropped_audio() -> i32 = "streamly_rtc_dropped_audio"
    fn pressure(enabled: i32) = "streamly_rtc_pressure"
    fn track(peer: Native) = "streamly_rtc_track"
    fn untrack() = "streamly_rtc_untrack"
    fn losses() -> i32 = "streamly_rtc_losses"
    fn end_data(kind: i32, wrong: i32) -> i32 = "streamly_rtc_end_data"
    fn suspend() = "streamly_rtc_suspend"
    fn advance(ms: i32) = "streamly_rtc_advance"
    fn calendar(seconds: i32) = "streamly_rtc_calendar"
    fn stall(kind: i32) = "streamly_rtc_stall"
    fn retry_status() -> i32 = "streamly_rtc_retry_status"
    fn open_video(n: Native, mut data: [u8], count: i32) -> i32 = "streamly_rtc_open_video"
}

test "0017 receiver AC-1 recover lost DATA before the ordered marker" {
    provide { Rtc, VideoTestReceiver } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        channel_pair(mut s, mut peer)?
        dcep_event(mut s, mut peer, 0, dcep_open("input"), "input")?
        peer.channels.insert(0, Channel { label: "input", kind: 0, reliability: 0 })
        s.negotiated.peer_max_message_size = .Some(81920)
        let body = Vec.filled<u8>(81920, 37)
        VideoTestReceiver.stall(17)
        defer VideoTestReceiver.stall(0)
        send_binary(mut s, body)?
        send_text(mut s, "end")?
        let count = 0u32
        let until = Rtc.now() + 4000
        let quiet = 0u32
        while quiet < 10 && Rtc.now() < until {
            let _ = poll(mut s, 1)?
            poll_with(mut peer, 1) { mut owner, event =>
                if event is .Message(bytes) {
                    assert (try stats(owner)) is .Ok(view) && view.sctp_connected
                    if count == 0 { assert std.bytes.eq(bytes, body) }
                    else { assert count == 1 && std.bytes.eq(bytes, "end") }
                    count += 1
                }
            }?
            if count == 2 { quiet += 1 }
        }
        assert VideoTestReceiver.retry_status() == -1 && count == 2 && quiet == 10
    }
}

test "0016 receiver AC-3 keep the queue head until both fragment slots are available" {
    provide { Rtc, VideoTestReceiver } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        channel_pair(mut s, mut peer)?
        dcep_event(mut s, mut peer, 0, dcep_open("input"), "input")?
        // The fixture sent OPEN directly. Record its local end too, and
        // allow a two-fragment message on the sender's 1024-byte test SDP.
        peer.channels.insert(0, Channel { label: "input", kind: 0, reliability: 0 })
        s.negotiated.peer_max_message_size = .Some(1025)
        let body = Vec.filled<u8>(1025, 37)
        VideoTestReceiver.pressure(2)
        defer VideoTestReceiver.pressure(0)
        send_binary(mut s, body)?
        send_text(mut s, "end")?
        for _ in 0..3 {
            assert poll(mut s, 0)?.is_none()
            assert s.messages.len() == 2
            assert std.bytes.eq(s.messages[0].data, body) && std.bytes.eq(s.messages[1].data, "end")
            assert poll(mut peer, 5)?.is_none()
        }
        VideoTestReceiver.pressure(0)
        let count = 0u32
        for _ in 0..16 {
            assert poll(mut s, 1)?.is_none()
            if poll(mut peer, 5)? is .Some(event) {
                let .Message(bytes) = event else { fail RtcError.WrongState }
                if count == 0 { assert std.bytes.eq(bytes, body) }
                else { assert count == 1 && std.bytes.eq(bytes, "end") }
                count += 1
            }
        }
        assert count == 2 && s.messages.is_empty()
    }
}

test "0015 receiver AC-2 retry one pending OPEN after ACK pressure clears" {
    provide { Rtc, VideoTestReceiver } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        channel_pair(mut s, mut peer)?
        VideoTestReceiver.pressure(1)
        defer VideoTestReceiver.pressure(0)
        dcep_event(mut s, mut peer, 0, dcep_open("control"), "")?
        dcep_event(mut s, mut peer, 0, dcep_open("input"), "")?
        assert !stats(s)?.datachannel_open && (try send_text(mut s, "no")) is .Err(.NotReady)
        VideoTestReceiver.pressure(0)
        let .Some(.ChannelOpened(label)) = poll(mut s, 0)? else { fail RtcError.WrongState }
        assert label == "control" && stats(s)?.datachannel_open
        assert poll(mut s, 0)?.is_none()
    }
}

test "0015 receiver AC-1 AC-4 recover two handshake losses and keep authenticated video after data ends" {
    provide { Rtc, VideoTestReceiver } {
        for kind in [6i32, 7] {
            let s = create(Config {}, .None)?
            defer release(move s)
            let peer = create(Config {}, .None)?
            defer release(move peer)
            VideoTestReceiver.track(peer.transport)
            defer VideoTestReceiver.untrack()
            channel_pair(mut s, mut peer)?
            assert VideoTestReceiver.losses() == 2
            dcep_event(mut s, mut peer, 0, dcep_open("input"), "input")?
            for wrong in [1i32, 0] {
                assert VideoTestReceiver.end_data(kind, wrong) == 1
                flush_dtls(mut peer)?
                for _ in 0..4 { assert poll(mut s, 5)?.is_none() }
                let snapshot = stats(s)?
                assert snapshot.connected && snapshot.dtls_connected
                assert snapshot.sctp_connected == (wrong == 1) && snapshot.datachannel_open == (wrong == 1)
                if wrong == 0 { assert (try send_text(mut s, "closed")) is .Err(.NotReady) }
                let data = tiny_units(1)
                assert send_video(mut s, VideoFrame { data, timestamp_90khz: if wrong == 1 { 90 } else { 120 } })? == 1
                flush_video(mut s)?
                let received = false
                for _ in 0..8 {
                    let packet = read_datagram(peer, s)?
                    if packet[0] < 128 || (packet[1] & 127) != 96 { continue }
                    let size = packet.len().to_i32()
                    assert VideoTestReceiver.open_video(peer.transport, mut packet, size) == 14
                    assert packet[12] == 0x61 && packet[13] == 2
                    received = true
                    break
                }
                assert received
            }
        }
    }
}

priv fn payload(peer: Session, sender: Session, seq: u16, marker: bool, pt: u8 = 108) -> Vec<u8>
    needs { Rtc, VideoTestReceiver } fails { RtcError } {
    let packet = Vec.filled<u8>(1500, 0)
    let source = Endpoint {}
    let n = Rtc.recv(peer.transport, mut packet, mut source, 100)
    if n <= 0 || source != loopback_peer(sender) { fail .Io }
    let len = VideoTestReceiver.open_video(peer.transport, mut packet, n)
    if len < 13 || len > 1192 || len + 10 != n { fail .Protection }
    assert packet[0] == 128 && (packet[1] & 127) == pt
    assert (packet[1] >= 128) == marker
    assert std.bytes.load_u16_be(packet, 2) == seq
    assert std.bytes.load_u32_be(packet, 4) == 90000
    assert std.bytes.load_u32_be(packet, 8) == sender.ssrc
    packet.slice(12, len.to_u64())
}

priv fn platform_video(active: bool, profile: u8) needs { Rtc, VideoTestReceiver } fails { RtcError, DisconnectReason } {
    let s = create(Config {}, .None)?
    defer release(move s)
    let peer = create(Config {}, .None)?
    defer release(move peer)
    let codec: VideoCodec = if profile == 0 { .H264 } else { .H265 }
    set_preferred_codec(mut s, codec)?
    set_prefer_h265_main10(mut s, profile == 2)?
    let offer = if profile == 0 { h264_offer() } else { hevc_offer() }
    let a = select_peer(mut s, peer, if active { "passive" } else { "active" }, offer)?
    let b = select_peer(mut peer, s, if active { "active" } else { "passive" }, offer)?
    binding_packet(mut s, loopback_peer(peer), a, Rtc.now())?
    binding_packet(mut peer, loopback_peer(s), b, Rtc.now())?
    for _ in 0..128 {
        let _ = poll(mut s, 1)?
        let _ = poll(mut peer, 1)?
        if stats(s)?.connected && stats(peer)?.connected { break }
    }
    assert stats(s)?.connected && stats(peer)?.connected
    assert (s.client != 0) == active && (peer.client != 0) != active
    let pt = if profile == 2 { 110u8 } else { 108u8 }
    assert s.negotiated.video.pt == pt && s.negotiated.video.codec == codec
    if profile != 0 { assert s.negotiated.video.h265_profile_id == .Some(profile) }
    let nal = if profile == 0 { [0u8, 0, 1, 0x65, 1, 7] } else { [0u8, 0, 1, 0x26, 1, 7] }
    s.sequence = 42
    assert send_video(mut s, VideoFrame { codec, data: nal, timestamp_90khz: 90000, keyframe: true })? == 1
    flush_video(mut s)?
    assert std.bytes.eq(payload(peer, s, 42, true, pt)?, nal[3..])
}

test "0024 receiver AC-2 both DTLS roles authenticate H264, HEVC Main and Main10" {
    provide { Rtc, VideoTestReceiver } {
        for active in [false, true] {
            for profile in [0u8, 1, 2] { platform_video(active, profile)? }
        }
    }
}

test "0024 receiver AC-3 suspend with frozen media time expires queued video and input" {
    provide { Rtc, VideoTestReceiver } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        mixed_pair(mut s, mut peer)?
        VideoTestReceiver.advance(0)
        defer VideoTestReceiver.advance(-1)
        let frozen = Rtc.media_now_ns()
        let start = Rtc.elapsed_ms()
        fill_lanes(mut s)?
        VideoTestReceiver.block_lanes(s.transport)
        defer VideoTestReceiver.unblock()
        let _ = poll(mut s, 0)?
        assert VideoTestReceiver.blocked() == 1 && queued_video(s) != 0
        let packet = Vec.filled<u8>(1500, 0)
        let source = Endpoint {}
        assert Rtc.recv(peer.transport, mut packet, mut source, 0) == 0
        VideoTestReceiver.suspend()
        assert Rtc.media_now_ns() == frozen && Rtc.elapsed_ms() >= start + 31000
        VideoTestReceiver.unblock()
        assert poll(mut s, 0)? is .Some(.Disconnected(.ConsentExpired))
        assert Rtc.recv(peer.transport, mut packet, mut source, 20) == 0
    }
}

test "0022 receiver AC-1 authenticate both producer sequences while SCTP delivers input" {
    provide { Rtc, VideoTestReceiver, std.tasks.PoolTasks } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        mixed_pair(mut s, mut peer)?
        let p = producer(s)?
        defer Producer.release(move p)
        VideoTestReceiver.observe_media(peer.transport)
        assert drive_lanes(mut s, mut peer, p) == 16
        for _ in 0..20 {
            assert poll(mut s, 0)?.is_none()
            assert poll(mut peer, 1)?.is_none()
        }
        assert VideoTestReceiver.media_ok() == 1
    }
}

test "0022 receiver AC-2 AC-4 yield to video, ICE and close before SCTP drains" {
    provide { Rtc, VideoTestReceiver } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        mixed_pair(mut s, mut peer)?
        VideoTestReceiver.advance(0)
        defer VideoTestReceiver.advance(-1)
        VideoTestReceiver.backlog(200)
        defer VideoTestReceiver.backlog(0)
        VideoTestReceiver.stall(22)
        assert poll(mut s, 0)?.is_none()
        assert VideoTestReceiver.remaining() == 200
        VideoTestReceiver.advance(2)
        let frame = VideoFrame { data: tiny_units(70), timestamp_90khz: 90000 }
        assert send_video(mut s, frame)? == 70
        s.ice.next_check = Rtc.now()
        assert poll(mut s, 0)?.is_none()
        assert VideoTestReceiver.remaining() == 136 && s.ice.next_check > Rtc.now()
        assert stats(s)?.video_packets_sent == 64
        assert poll(mut s, 0)?.is_none()
        assert VideoTestReceiver.remaining() == 72 && stats(s)?.video_packets_sent == 70
        assert close(mut s) == .Complete && VideoTestReceiver.remaining() == 72
    }
}

test "0022 receiver AC-2 AC-3 hold DTLS through a full backlog and resume in order" {
    provide { Rtc, VideoTestReceiver } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        mixed_pair(mut s, mut peer)?
        VideoTestReceiver.advance(0)
        defer VideoTestReceiver.advance(-1)
        fill_lanes(mut s)?
        s.pacer.tokens = -500.0
        s.pacer.refilled_at = .Some(Rtc.now())
        VideoTestReceiver.block_lanes(s.transport)
        defer VideoTestReceiver.unblock()
        let _ = poll(mut s, 0)?
        assert VideoTestReceiver.blocked() == 1 && VideoTestReceiver.dropped_audio() == 64
        assert stats(s)?.video_packets_sent == 0 && stats(s)?.audio_packets_sent == 0
        VideoTestReceiver.advance(5)
        let _ = poll(mut s, 0)?
        assert VideoTestReceiver.blocked_video() == 1
        VideoTestReceiver.advance(151)
        let _ = poll(mut s, 0)?
        assert queued_video(s) == 0 && stats(s)?.slab_drops >= 2048
        VideoTestReceiver.unblock()
        VideoTestReceiver.advance(5)
        send_audio(mut s, [0xf8u8, 17], 72000)?
        let frame = VideoFrame { data: [0u8, 0, 1, 0x65, 19], timestamp_90khz: 90000, keyframe: true }
        assert send_video(mut s, frame)? == 1
        send_text(mut s, "last")?
        let _ = poll(mut s, 0)?
        let audio = read_datagram(peer, s)?
        assert audio.len() == 24 && VideoTestReceiver.open_video(peer.transport, mut audio, 24) == 14
        assert (audio[1] & 127) == 111 && audio[13] == 17
        assert VideoTestReceiver.blocked() == 2 && stats(s)?.video_packets_sent == 1
        VideoTestReceiver.advance(-1)
        let received = 0u64
        for _ in 0..128 {
            let _ = poll(mut s, 1)?
            if poll(mut peer, 2)? is .Some(event) {
                let .Message(body) = event else { fail RtcError.WrongState }
                if received < 32 { assert std.bytes.eq(body, [received.to_u8(), 42]) }
                else { assert received == 32 && std.bytes.eq(body, "last") }
                received += 1
            }
        }
        assert received == 33
    }
}

test "0021 receiver AC-1 AC-2 AC-3 AC-5 revise a live stream and preserve both directions of input" {
    provide { Rtc, VideoTestReceiver } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        let initial = revision_channel(mut s, mut peer)?
        let stereo = with_audio(initial)
        let mono = stereo.replace("111", "109").replace("stereo=1", "stereo=0")
        let off = mono.replace("a=mid:a", "a=mid:a\r\na=inactive")
        let ips = [ipv4("127.0.0.1")?]
        let port = local_port(s)?
        let source = s.ssrc
        let video_seq = s.sequence.to_u64()
        let audio_seq = s.audio_sequence.to_u64()
        let sent = 0u64
        let frame = VideoFrame { data: [0u8, 0, 1, 0x65, 7], timestamp_90khz: 90000 }
        let offers = [stereo.clone(), mono, off, stereo.clone(), stereo.replace("recvonly", "inactive"), stereo.clone()]
        for i in 0..offers.len() {
            let paused = i == 4
            if paused { assert send_video(mut s, frame)? == 1 }
            if i == 1 || i == 2 { send_audio(mut s, [99u8], 0)? }
            if i == 1 {
                let bad = stereo.replace("a=fmtp:111 stereo=1", padded_line("a=fmtp:111 minptime=", 1023))
                assert (try renegotiate(mut s, bad, ips)) is .Err(.AnswerFailed)
                for changed in [initial.replace("5000", "5001"), initial.replace("mid:d", "mid:b").replace("v d", "v b"),
                    initial.split("m=application")[0].replace("a=group:BUNDLE v d\r\n", "")] {
                    assert (try renegotiate(mut s, changed, ips)) is .Err(.IncompatibleOffer)
                }
                assert s.audio_queue.len() == 1 && s.version == 3
                let .Some(before) = stats(s)?.negotiated else { fail RtcError.WrongState }
                assert before.audio_pt is .Some(111) && before.audio_stereo
            }
            let a = renegotiate(mut s, offers[i], ips)?
            assert a.sdp.contains("o=- ${s.origin} ${i + 3} IN ")
            assert local_port(s)? == port && s.ssrc == source && stats(s)?.connected && stats(s)?.datachannel_open
            assert a.negotiated.video.pt == 104 && a.negotiated.video.enabled == !paused
            assert s.audio_queue.is_empty() && s.video_queue.is_empty()
            if i == 5 { assert poll(mut s, 0)? is .Some(.RequestKeyframe) }
            // Drain SCTP acknowledgements and control reports before reading raw SRTP.
            for _ in 0..4 { assert poll(mut peer, 1)?.is_none() }
            if i == 2 {
                assert !a.negotiated.audio_enabled && a.negotiated.audio_pt.is_none() && !a.negotiated.audio_stereo
                assert (try send_audio(mut s, [7u8], 0)) is .Err(.Disabled)
            } else {
                let pt = if i == 1 { 109u8 } else { 111u8 }
                assert a.negotiated.audio_enabled && a.negotiated.audio_stereo == (i != 1)
                assert a.negotiated.audio_pt == .Some(pt)
                let opus = [0xf8u8, 0xff, i.to_u8()]
                send_audio(mut s, opus, i.to_u32() * 960)?
                flush_audio(mut s)?
                let packet = read_datagram(peer, s)?
                assert packet.len() == 25 && VideoTestReceiver.open_video(peer.transport, mut packet, 25) == 15
                assert (packet[1] & 127) == pt && std.bytes.eq(packet.view_of()[12..15], opus)
                assert std.bytes.load_u16_be(packet, 2) == (audio_seq + sent).to_u16()
                sent += 1
            }
            if paused {
                assert (try send_video(mut s, frame)) is .Err(.Disabled)
                assert stats(s)?.video_packets_sent == 4
            } else {
                assert send_video(mut s, frame)? == 1
                flush_video(mut s)?
                let bytes = payload(peer, s, (video_seq + i).to_u16(), true, 104)?
                assert std.bytes.eq(bytes, [0x65u8, 7])
            }
            send_text(mut s, "down$i")?
            expect_record(mut s, mut peer, "down$i")?
            send_text(mut peer, "up$i")?
            expect_record(mut peer, mut s, "up$i")?
        }
    }
}

priv fn reassemble(peer: Session, sender: Session, seq: u16, count: u16, last: bool, expected: [u8])
    needs { Rtc, VideoTestReceiver } fails { RtcError } {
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

test "0014 receiver AC-1 AC-2 shared nanosecond origin or last send despite calendar jump" {
    provide { Rtc, VideoTestReceiver } {
        for anchor in [0u64, 999999, 1000000000, std.u64.MAX] {
            let peer = create(Config {}, .None)?
            defer release(move peer)
            let s = create(Config {}, .None)?
            defer release(move s)
            assert (try set_media_clock(mut s, 0)) is .Err(.WrongState)
            let _ = secure_pair(mut peer, mut s)?
            VideoTestReceiver.advance(0)
            defer VideoTestReceiver.advance(-1)
            VideoTestReceiver.calendar(1)
            defer VideoTestReceiver.calendar(0)
            if anchor != std.u64.MAX {
                set_media_clock(mut s, std.u64.MAX)?
                set_media_clock(mut s, anchor)?
            }
            send_audio(mut s, [0xf8u8, 0xff, 0xfe], 48000)?
            assert send_video(mut s, VideoFrame { data: [0u8, 0, 1, 0x65, 7], timestamp_90khz: 90000 })? == 1
            flush_audio(mut s)?
            flush_video(mut s)?
            assert (try set_media_clock(mut s, 1)) is .Err(.WrongState)
            let _ = read_datagram(peer, s)?
            let _ = read_datagram(peer, s)?
            let fallback = anchor == std.u64.MAX
            let ns = if fallback { s.video_sender.sent_ns + 100000000 }
                else if anchor == 1000000000 { 1017000000u64 } else { 1000000u64 }
            for seconds in [1u64, 11] {
                VideoTestReceiver.calendar(seconds.to_i32())
                s.video_sender.report_due_ns = 0
                s.audio_sender.report_due_ns = 0
                send_reports(mut s, ns)?
                for video in [true, false] {
                    let packet = read_datagram(peer, s)?
                    assert Rtc.control(peer.transport, mut packet) == 48
                    let source = if video { s.ssrc } else { s.audio_ssrc }
                    let ms = if fallback { 1100u64 } else { ns / 1000000 }
                    let rate = if video { 90u64 } else { 48u64 }
                    assert std.bytes.load_u32_be(packet, 4) == source
                    assert std.bytes.load_u32_be(packet, 8) == (seconds + 2208988800).to_u32()
                    assert std.bytes.load_u32_be(packet, 12) == 0x80000000
                    assert std.bytes.load_u32_be(packet, 16) == (ms * rate).to_u32()
                }
            }
        }
    }
}

priv fn check_delay(mut s: Session, peer: Session, enabled: bool, expected: u8)
    needs { Rtc, VideoTestReceiver } fails { RtcError, DisconnectReason } {
    assert send_video(mut s, VideoFrame { data: [0u8, 0, 1, 0x65, 7], timestamp_90khz: 90000 })? == 1
    flush_video(mut s)?
    let packet = read_datagram(peer, s)?
    let n = packet.len().to_i32()
    let len = VideoTestReceiver.open_video(peer.transport, mut packet, n)
    if enabled {
        assert len == 22 && packet[0] == 0x90
        assert std.bytes.load_u32_be(packet, 12) == 0xbede0001
        assert std.bytes.eq(packet.view_of()[16..20], [0x52u8, 0, 0, expected])
    } else {
        assert len == 14 && packet[0] == 0x80 && packet[12] == 0x65
    }
}

test "0014 receiver AC-3 AC-4 negotiated delay follows audio expiry, path pressure and recovery" {
    provide { Rtc, VideoTestReceiver } {
        for enabled in [true, false] {
            let peer = create(Config {}, .None)?
            defer release(move peer)
            let s = create(Config {}, .None)?
            defer release(move s)
            let av = bundled_offer().split("m=application")[0].replace("BUNDLE v d a", "BUNDLE v a")
            let offer = if enabled { av.replace("a=mid:v", "a=mid:v\r\na=extmap:5 http://www.webrtc.org/experiments/rtp-hdrext/playout-delay") } else { av }
            let held = secure_offer(mut s, mut peer, offer)?
            assert Rtc.send(peer.transport, loopback_peer(s), held) == 1
            assert poll(mut s, 25)? is .Some(.Connected)
            VideoTestReceiver.advance(0)
            defer VideoTestReceiver.advance(-1)
            s.rr_rtt_ms = .Some(16.0)
            send_audio(mut s, [0xf8u8, 0xff, 0xfe], 48000)?
            flush_audio(mut s)?
            let _ = read_datagram(peer, s)?
            VideoTestReceiver.advance(2000)
            check_delay(mut s, peer, enabled, 35)?
            VideoTestReceiver.advance(1)
            check_delay(mut s, peer, enabled, 0)?
            s.rr_rtt_ms = .Some(10.0)
            s.pacer.queue_delay_ms = 40.0
            s.bwe.loss_rate = 0.02
            check_delay(mut s, peer, enabled, 13)?
            s.pacer.queue_delay_ms = 0.0
            s.bwe.loss_rate = 0.0
            VideoTestReceiver.advance(2999)
            check_delay(mut s, peer, enabled, 10)?
            VideoTestReceiver.advance(2)
            check_delay(mut s, peer, enabled, 2)?
        }
    }
}

test "0013 receiver AC-1 video arrives without audio, with another codec or with no receive permission" {
    provide { Rtc, VideoTestReceiver } {
        let av = bundled_offer().split("m=application")[0].replace("BUNDLE v d a", "BUNDLE v a")
        for offer in [video_offer(), av.replace("opus/48000/2", "PCMU/8000"),
            av.replace("a=mid:a", "a=mid:a\r\na=sendonly"), av.replace("a=mid:a", "a=mid:a\r\na=inactive")] {
            let s = create(Config {}, .None)?
            defer release(move s)
            let peer = create(Config {}, .None)?
            defer release(move peer)
            let held = secure_offer(mut s, mut peer, offer)?
            assert Rtc.send(peer.transport, loopback_peer(s), held) == 1
            assert poll(mut s, 25)? is .Some(.Connected)
            assert !s.negotiated.audio_enabled && !s.negotiated.audio_stereo && s.negotiated.audio_pt.is_none()
            assert (try send_audio(mut s, [0xf8u8, 0xff, 0xfe], 48000)) is .Err(.Disabled)
            let seq = s.sequence
            assert send_video(mut s, VideoFrame { data: [0u8, 0, 1, 0x65, 7], timestamp_90khz: 90000 })? == 1
            assert poll(mut s, 0)?.is_none()
            let bytes = payload(peer, s, seq, true, 96)?
            assert std.bytes.eq(bytes, [0x65u8, 7])
        }
    }
}

test "0013 receiver AC-3 AC-4 open Opus across rollover and drop a blocked packet without retry" {
    provide { Rtc, VideoTestReceiver } {
        for blocked in [false, true] {
            let peer = create(Config {}, .None)?
            defer release(move peer)
            let s = create(Config {}, .None)?
            defer release(move s)
            let _ = secure_pair(mut peer, mut s)?
            VideoTestReceiver.advance(0)
            defer VideoTestReceiver.advance(-1)
            s.pacer.refilled_at = .Some(Rtc.now())
            s.pacer.tokens = -500.0
            let video_seq = s.sequence
            assert send_video(mut s, VideoFrame { data: [0u8, 0, 1, 0x65, 7], timestamp_90khz: 90000 })? == 1
            // Exercise rollover with a synchronized receiver. For initial loss,
            // keep the real seed and check the receiver can join at ROC zero.
            assert s.audio_sequence < 32768
            if !blocked { s.audio_sequence = 65535 }
            let initial = s.audio_sequence.to_u64()
            let opus = Vec.filled<u8>(3, 0xff)
            opus[0] = 0xf8
            opus[2] = 0xfe
            send_audio(mut s, opus, 48000)?
            send_audio(mut s, opus, 48960)?
            opus[0] = 0
            if blocked { VideoTestReceiver.stall(5) }
            assert poll(mut s, 0)?.is_none()
            assert queued_video(s) == 1 && s.pacer.tokens == -500.0 && s.rtx.history.len() == 0
            assert s.audio_queue.len() == 0 && s.audio_sender.sent_ns == Rtc.media_now_ns()
            let first = if blocked { 1u64 } else { 0u64 }
            assert stats(s)?.audio_packets_sent == 2 - first && stats(s)?.audio_bytes_sent == 25 * (2 - first)
            for i in first..2 {
                let packet = read_datagram(peer, s)?
                assert packet.len() == 25 && VideoTestReceiver.open_video(peer.transport, mut packet, 25) == 15
                assert packet[0] == 128 && (packet[1] & 127) == 111 && (packet[1] >= 128) == (i == first)
                assert std.bytes.load_u16_be(packet, 2) == (initial + i).to_u16()
                assert std.bytes.load_u32_be(packet, 4) == 48000 + i.to_u32() * 960
                assert std.bytes.load_u32_be(packet, 8) == s.audio_ssrc && s.audio_ssrc != s.ssrc
                assert std.bytes.eq(packet.view_of()[12..15], [0xf8u8, 0xff, 0xfe])
            }
            let sr = read_datagram(peer, s)?
            assert Rtc.control(peer.transport, mut sr) == 48
            assert std.bytes.load_u32_be(sr, 4) == s.audio_ssrc && std.bytes.load_u32_be(sr, 16) == 48960
            assert std.bytes.load_u32_be(sr, 20) == 2 - first.to_u32()
            assert std.bytes.load_u32_be(sr, 24) == 3 * (2 - first.to_u32())
            VideoTestReceiver.advance(5)
            assert poll(mut s, 0)?.is_none()
            let bytes = payload(peer, s, video_seq, true, 96)?
            assert std.bytes.eq(bytes, [0x65u8, 7])
            for i in 0..64 { send_audio(mut s, [0xf8u8, 0xff, 0xfe], i.to_u32() * 960)? }
        }
    }
}

priv fn verify_initial_rate(delay: i32) needs { Rtc, VideoTestReceiver } fails { RtcError, DisconnectReason } {
    let limit = if delay == 9 { 30000000u32 } else { 25000000u32 }
    let expected = match delay {
        8 => 12000000u32,
        9 => 18000000u32,
        15 => 10000000u32,
        _ => 4000000u32
    }
    let s = create(Config { max_bps: limit }, .None)?
    defer release(move s)
    let peer = create(Config {}, .None)?
    defer release(move peer)
    VideoTestReceiver.advance(0)
    defer VideoTestReceiver.advance(-1)
    let held = secure_offer(mut s, mut peer, h264_offer())?
    assert stats(s)?.target_bitrate_bps == 4000000
    VideoTestReceiver.advance(delay)
    assert Rtc.send(peer.transport, loopback_peer(s), held) == 1
    let connected = false
    let announced = 0u32
    poll_with(mut s, 25) { mut owner, event =>
        if event is .TargetBitrate(value) {
            assert !connected && (try stats(owner)) is .Ok(view) && view.target_bitrate_bps == value
            announced = value
        }
        if event is .Connected { connected = true }
    }?
    assert connected && stats(s)?.target_bitrate_bps == expected
    if expected > 4000000 { assert announced == expected }
    if delay == 8 {
        set_bitrate_limits(mut s, 0, 6000000)?
        assert stats(s)?.target_bitrate_bps == expected
        poll_with(mut s, 0) { mut owner, event =>
            if event is .TargetBitrate(value) {
                assert (try stats(owner)) is .Ok(view) && view.available_outgoing_bitrate_bps == value
                announced = value
            }
        }?
        assert announced == 6000000 && video_rate(s).bytes_ms == 1875.0
        let huge = tiny_units(2049)
        assert (try send_video(mut s, VideoFrame { data: huge, timestamp_90khz: 90 })) is .Err(.FrameTooLarge)
        poll_with(mut s, 0) { mut owner, event =>
            if event is .TargetBitrate(value) { announced = value }
        }?
        assert announced == 4500000 && stats(s)?.target_bitrate_bps == announced
        s.sequence = 72
        let data = tiny_units(1)
        assert send_video(mut s, VideoFrame { data, timestamp_90khz: 90000 })? == 1
        flush_video(mut s)?
        assert std.bytes.eq(payload(peer, s, 72, true)?, [0x61u8, 2])
        assert s.twcc_history.is_empty() && stats(s)?.target_bitrate_bps == announced
    }
}

test "0012 receiver AC-1 AC-2 apply verified RTT before Connected and pace without TWCC" {
    provide { Rtc, VideoTestReceiver } {
        for delay in [0i32, 8, 15, 20, 9] {
            verify_initial_rate(delay)?
        }
    }
}

test "0012 receiver AC-3 AC-4 authenticated loss changes the encoder and pacer once" {
    provide { Rtc, VideoTestReceiver } {
        let s = create(Config { max_bps: 4000000 }, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        repair_pair(mut s, mut peer)?
        s.twcc_sequence = 65530
        let data = tiny_units(40)
        assert send_video(mut s, VideoFrame { data, timestamp_90khz: 90 })? == 40
        flush_video(mut s)?
        for i in 0..40 {
            let packet = read_datagram(peer, s)?
            let n = packet.len().to_i32()
            assert VideoTestReceiver.open_video(peer.transport, mut packet, n) == 22
            assert std.bytes.load_u16_be(packet, 17) == (65530 + i).to_u16()
        }
        send_reports(mut s, Rtc.media_now_ns())?
        let before = video_rate(s).bytes_ms
        let seen = 0u32
        let calls = 0u32
        for i in 0..3 {
            let base = if i == 0 { 65530u16 } else { 14u16 }
            let report = seal_feedback(peer, arrival_report(base, 20, 1, 20, []))?
            assert Rtc.send(peer.transport, loopback_peer(s), report) == 1
            poll_with(mut s, 25) { mut owner, event =>
                if event is .TargetBitrate(value) {
                    assert (try stats(owner)) is .Ok(view) && view.target_bitrate_bps == value
                    seen = value
                    calls += 1
                }
            }?
        }
        assert calls == 1 && seen < 4000000 && seen >= 300000
        assert stats(s)?.available_outgoing_bitrate_bps == seen && video_rate(s).bytes_ms < before
    }
}

test "0011 receiver AC-1 AC-2 count FU packets and include extensions in the MTU" {
    provide { Rtc, VideoTestReceiver } {
        for need in [20u64, 26, 30] {
            let s = create(Config { mtu: 60 }, .None)?
            defer release(move s)
            let peer = create(Config {}, .None)?
            defer release(move peer)
            let offer = if need == 20 { h264_offer() } else { repair_offer() }
            if need == 30 {
                offer.push("a=extmap:7 http://www.webrtc.org/experiments/rtp-hdrext/playout-delay\r\n")
            }
            let held = secure_offer(mut s, mut peer, offer)?
            assert Rtc.send(peer.transport, loopback_peer(s), held) == 1
            assert poll(mut s, 25)? is .Some(.Connected)
            let data = Vec.filled<u8>(765, 0x55)
            data.put_u32_be(0, 1)
            data[4] = 0x65
            s.sequence = 50
            assert send_video(mut s, VideoFrame { data, timestamp_90khz: 90 })? == need.to_u32()
            flush_video(mut s)?
            let header = if need == 20 { 12u64 } else if need == 26 { 20u64 } else { 24u64 }
            let total = 0u64
            for i in 0..need {
                let packet = read_datagram(peer, s)?
                let size = packet.len()
                assert size <= 62 && (size == 62 || i + 1 == need)
                let len = VideoTestReceiver.open_video(peer.transport, mut packet, size.to_i32())
                assert len == (size - 10).to_i32()
                assert std.bytes.load_u16_be(packet, 2) == (50 + i).to_u16()
                assert (packet[1] >= 128) == (i + 1 == need)
                assert packet[header] == 0x7c && (packet[header + 1] & 31) == 5
                total += size - 10 - header - 2
            }
            assert total == 760 && stats(s)?.video_packets_sent == need
        }
    }
}

test "0011 receiver AC-3 retry the same SRTP bytes and debit once per accepted datagram" {
    provide { Rtc, VideoTestReceiver } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        repair_pair(mut s, mut peer)?
        s.rr_rtt_ms = .Some(20.0)
        s.sequence = 71
        s.twcc_sequence = 201
        for i in 0..3 {
            let frame = VideoFrame { data: [0u8, 0, 1, 0x61, 7], timestamp_90khz: 45 }
            assert send_video(mut s, frame)? == 1
            VideoTestReceiver.stall((i + 1).to_i32())
            for _ in 0..4 {
                assert poll(mut s, 25)?.is_none()
                if stats(s)?.video_packets_sent == i + 1 { break }
                assert stats(s)?.video_bytes_sent == i * 32
                assert s.twcc_sequence == (202 + i).to_u16()
            }
            assert VideoTestReceiver.retry_status() == 2
            assert stats(s)?.video_packets_sent == i + 1
            assert stats(s)?.video_bytes_sent == (i + 1) * 32
            assert s.twcc_sequence == (202 + i).to_u16()
            assert s.twcc_history[201 + i].bytes == 32
            let packet = read_datagram(peer, s)?
            assert packet.len() == 32
            assert VideoTestReceiver.open_video(peer.transport, mut packet, 32) == 22
            assert std.bytes.load_u16_be(packet, 2) == (71 + i).to_u16()
            assert std.bytes.load_u16_be(packet, 17) == (201 + i).to_u16()
            assert packet[20] == 0x61 && packet[21] == 7
            if i == 0 {
                let sr = read_datagram(peer, s)?
                assert Rtc.control(peer.transport, mut sr) == 48
            }
        }
    }
}

test "0011 receiver AC-3 AC-4 release stalled slots at 151 ms and resume on fresh video" {
    provide { Rtc, VideoTestReceiver } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        repair_pair(mut s, mut peer)?
        VideoTestReceiver.advance(0)
        defer VideoTestReceiver.advance(-1)
        s.sequence = 71
        let frame = VideoFrame { data: [0u8, 0, 1, 0x61, 7], timestamp_90khz: 45 }
        assert send_video(mut s, frame)? == 1
        assert send_video(mut s, frame)? == 1
        VideoTestReceiver.stall(4)
        assert poll(mut s, 0)?.is_none()
        assert VideoTestReceiver.retry_status() == -1
        VideoTestReceiver.advance(1)
        assert poll(mut s, 0)?.is_none()
        assert VideoTestReceiver.retry_status() == -1
        VideoTestReceiver.advance(1)
        assert poll(mut s, 0)?.is_none()
        assert VideoTestReceiver.retry_status() == -2
        VideoTestReceiver.advance(148)
        assert poll(mut s, 0)?.is_none()
        assert stats(s)?.slab_drops == 0 && stats(s)?.video_packets_sent == 0
        assert send_video(mut s, frame)? == 1
        VideoTestReceiver.advance(1)
        VideoTestReceiver.stall(0)
        assert poll(mut s, 0)? is .Some(.RequestKeyframe)
        assert stats(s)?.slab_drops == 2
        assert poll(mut s, 0)?.is_none()
        assert stats(s)?.video_packets_sent == 1
        let packet = read_datagram(peer, s)?
        assert VideoTestReceiver.open_video(peer.transport, mut packet, 32) == 22
        assert std.bytes.load_u16_be(packet, 2) == 73
    }
}

test "0011 receiver AC-3 AC-4 discard stale backlog only past the limit and retain throttled recovery" {
    provide { Rtc, VideoTestReceiver } {
        for overloaded in [true, false] {
            let s = create(Config { max_bps: 4000000 }, .None)?
            defer release(move s)
            let peer = create(Config {}, .None)?
            defer release(move peer)
            repair_pair(mut s, mut peer)?
            VideoTestReceiver.advance(0)
            defer VideoTestReceiver.advance(-1)
            let now = Rtc.now()
            s.rr_rtt_ms = .Some(20.0)
            s.pacer.overuse = overloaded
            s.pacer.tokens = -100000.0
            s.pacer.refilled_at = .Some(now)
            s.last_keyframe_request = .Some(now)
            let data = tiny_units(3)
            assert send_video(mut s, VideoFrame { data, timestamp_90khz: 10 })? == 3
            let limit = if overloaded { 180i32 } else { 250i32 }
            VideoTestReceiver.advance(limit)
            assert poll(mut s, 0)?.is_none()
            assert stats(s)?.slab_drops == 0 && stats(s)?.video_packets_sent == 0
            VideoTestReceiver.advance(1)
            assert poll(mut s, 0)?.is_none()
            assert stats(s)?.slab_drops == 3 && stats(s)?.video_packets_sent == 0
            VideoTestReceiver.advance(298 - limit)
            assert poll(mut s, 0)?.is_none()
            VideoTestReceiver.advance(1)
            assert poll(mut s, 0)? is .Some(.RequestKeyframe)
            assert poll(mut s, 0)?.is_none()
        }
    }
}

test "0010 receiver AC-2 recover three distinct NALs across wrap from one authenticated NACK" {
    provide { Rtc, VideoTestReceiver } {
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
                send_reports(mut s, Rtc.media_now_ns())?
                let sr = read_datagram(peer, s)?
                assert Rtc.control(peer.transport, mut sr) == 48
                let nack = seal_feedback(peer, loss_report(s.ssrc, 65535, 3))?
                assert Rtc.send(peer.transport, loopback_peer(s), nack) == 1
                assert poll(mut s, 25)?.is_none()
                assert stats(s)?.nack_count == 1 && stats(s)?.rtx_packets_sent == 3
            }
            for i in 0..3 {
                let packet = read_datagram(peer, s)?
                let size = packet.len().to_i32()
                let len = VideoTestReceiver.open_video(peer.transport, mut packet, size)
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
        // The first report covers all originals and repairs. Fresh SRTCP
        // protection on the duplicate exercises estimator deduplication.
        for _ in 0..2 {
            let feedback = seal_feedback(peer, arrival_report(100, 6, 1, 0x2006, [1u8, 2, 3, 4, 5, 6]))?
            assert Rtc.send(peer.transport, loopback_peer(s), feedback) == 1
            let _ = poll(mut s, 25)?
            assert s.bwe.received == 6 && s.bwe.acked_bytes == 198
        }
    }
}

test "0010 receiver AC-2 recover without TWCC on bare RTP and playout delay alone" {
    provide { Rtc, VideoTestReceiver } {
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
            send_reports(mut s, Rtc.media_now_ns())?
            let sr = read_datagram(peer, s)?
            assert Rtc.control(peer.transport, mut sr) == 48
            let nack = seal_feedback(peer, loss_report(s.ssrc, 513, 0))?
            assert Rtc.send(peer.transport, loopback_peer(s), nack) == 1
            assert poll(mut s, 25)?.is_none()
            let packet = read_datagram(peer, s)?
            let size = packet.len().to_i32()
            let len = VideoTestReceiver.open_video(peer.transport, mut packet, size)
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
    provide { Rtc, VideoTestReceiver } {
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
    provide { Rtc, VideoTestReceiver } {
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
    needs { Rtc, VideoTestReceiver } fails { RtcError } {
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
    provide { Rtc, VideoTestReceiver } {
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
    provide { Rtc, VideoTestReceiver, std.sys.Host } {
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
if [ -n "${STREAMLY_REAL_SUSPEND:-}" ]; then
    set -- "$@" --timeout='streamlyrtc.0024 receiver AC-3 suspend with frozen media time expires queued video and input=60'
fi
BLOOD_NO_VERDICT_CACHE=1 blood test -k 'receiver' "$@"
if [ -n "${decoder:-}" ]; then
    "$python" "$decoder" decode
fi
