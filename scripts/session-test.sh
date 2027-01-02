#!/bin/sh
# Exercise the public lifecycle with a test provider in an isolated package.
# No fault switches or test symbols are linked into the application.
set -eu
cd "$(dirname "$0")/.."
fixture=$(mktemp -d "${TMPDIR:-/tmp}/streamlyrtc.XXXXXX")
trap 'rm -rf "$fixture"' EXIT
if [ -f packages/rtc/package.blood ]; then cd packages/rtc; fi
cp ./*.blood "$fixture/"
cp -R native "$fixture/"
mkdir "$fixture/.rtc-deps"
cp -R .rtc-deps/include .rtc-deps/lib "$fixture/.rtc-deps/"
cd "$fixture"
mv native/transport.c native/provider.h
cat > native/transport.c <<'C'
#include <pthread.h>
#include <stdatomic.h>
// Count actual sleepers, including wakeups, without relying on fixed delays.
static atomic_int waiting;
static int tracked_wait(pthread_cond_t *cond, pthread_mutex_t *mutex) {
    atomic_fetch_add(&waiting, 1);
    int result = pthread_cond_wait(cond, mutex);
    atomic_fetch_sub(&waiting, 1);
    return result;
}
#include <poll.h>
#include <errno.h>
#include <stdint.h>
static _Thread_local int fault, retry_ms, woke;
static _Thread_local uint64_t wake_token;
void streamly_rtc_wake(uint64_t);
void streamly_rtc_interrupt_wait(uint64_t token) { wake_token = token; retry_ms = woke = 0; }
int32_t streamly_rtc_wait_result(void) { return woke ? retry_ms : -1; }
static int fixture_poll(struct pollfd *fds, nfds_t count, int timeout) {
    if (wake_token && timeout > 0) {
        if (!retry_ms) {
            poll(NULL, 0, 5);
            retry_ms = -1;
            errno = EINTR;
            return -1;
        }
        retry_ms = timeout;
        streamly_rtc_wake(wake_token);
        wake_token = 0;
        int result = poll(fds, count, timeout);
        woke = result == 1 && count == 2 && (fds[1].revents & POLLIN);
        return result;
    }
    if (fault == 5 || fault == 6) {
        errno = EIO;
        return -1;
    }
    return poll(fds, count, timeout);
}
#include <arpa/inet.h>
#include <string.h>
static _Thread_local uint16_t unreachable;
static _Thread_local int rejected;
void streamly_rtc_unreachable(uint16_t port) { unreachable = port; }
int32_t streamly_rtc_rejected(void) { return rejected; }
// Present A as 100.64.0.1 only on the restricted socket. Keep both
// peers on loopback and count every attempted datagram to another path.
static _Thread_local int routed_fd = -1, forbidden;
static _Thread_local uint16_t peer_a;
static void *fixture_ipv4(struct sockaddr *addr) {
    if (addr->sa_family == AF_INET) return &((struct sockaddr_in *)addr)->sin_addr;
    struct in6_addr *ip = &((struct sockaddr_in6 *)addr)->sin6_addr;
    return IN6_IS_ADDR_V4MAPPED(ip) ? &ip->s6_addr[12] : NULL;
}
static ssize_t fixture_recvfrom(int fd, void *data, size_t size, int flags,
                                struct sockaddr *from, socklen_t *len) {
    ssize_t n = recvfrom(fd, data, size, flags, from, len);
    if (fd == routed_fd && n > 0 && ((struct sockaddr_in *)from)->sin_port == peer_a) {
        void *ip = fixture_ipv4(from);
        uint32_t loopback = htonl(0x7f000001), allowed = htonl(0x64400001);
        if (ip && !memcmp(ip, &loopback, sizeof loopback)) memcpy(ip, &allowed, sizeof allowed);
    }
    return n;
}
static ssize_t fixture_sendto(int fd, const void *data, size_t size, int flags,
                              const struct sockaddr *to, socklen_t len) {
    // Fail only the next receiver report, leaving ICE and DTLS untouched.
    if ((fault == 10 || fault == 11) && size >= 8 && ((const uint8_t *)data)[1] == 201) {
        errno = fault == 10 ? EAGAIN : EIO;
        fault = 0;
        return -1;
    }
    if (fd == routed_fd) {
        struct sockaddr_storage copy;
        memcpy(&copy, to, len);
        void *ip = fixture_ipv4((struct sockaddr *)&copy);
        uint32_t loopback = htonl(0x7f000001), allowed = htonl(0x64400001);
        if (!ip || memcmp(ip, &allowed, sizeof allowed) || ((const struct sockaddr_in *)to)->sin_port != peer_a) {
            ++forbidden;
            errno = ENETUNREACH;
            return -1;
        }
        memcpy(ip, &loopback, sizeof loopback);
        return sendto(fd, data, size, flags, (struct sockaddr *)&copy, len);
    }
    if (unreachable && ntohs(((const struct sockaddr_in *)to)->sin_port) == unreachable) {
        ++rejected;
        errno = ENETUNREACH;
        return -1;
    }
    return sendto(fd, data, size, flags, to, len);
}
// 0018 AC-3. Fail only the chosen bind in this isolated build.
static _Thread_local int families;
static int fixture_bind(int fd, const struct sockaddr *addr, socklen_t len) {
    if (fault == 8 || fault == 9) {
        families = families * 10 + (addr->sa_family == AF_INET6 ? 6 : 4);
        if (addr->sa_family == AF_INET6 || fault == 9) {
            errno = EADDRNOTAVAIL;
            return -1;
        }
    }
    return bind(fd, addr, len);
}
int32_t streamly_rtc_families(void) { return families; }
#define bind fixture_bind
#define sendto fixture_sendto
#define recvfrom fixture_recvfrom
#define poll fixture_poll
#define pthread_cond_wait tracked_wait
#define streamly_rtc_leave_callback real_leave
#define streamly_rtc_recv real_recv
#define streamly_rtc_identity real_identity
#define streamly_rtc_start real_start
#define streamly_rtc_role real_role
#define streamly_rtc_protect_control real_protect_control
#include "provider.h"
#undef streamly_rtc_protect_control
#undef bind
#undef sendto
#undef recvfrom
void streamly_rtc_route(Transport *t, uint16_t port) { routed_fd = t->fd; peer_a = htons(port); forbidden = 0; }
void streamly_rtc_unroute(void) { routed_fd = -1; }
int32_t streamly_rtc_forbidden(void) { return forbidden; }
#undef poll
#undef pthread_cond_wait
#undef streamly_rtc_leave_callback
#undef streamly_rtc_recv
#undef streamly_rtc_role
#undef streamly_rtc_start
#undef streamly_rtc_identity

void streamly_rtc_fault(int32_t value) { fault = value; families = 0; }
int32_t streamly_rtc_protect_control(Transport *t, uint8_t *packet, size_t cap, int32_t n) {
    if (fault == 12 && n >= 8 && packet[1] == 201) {
        fault = 0;
        return 0;
    }
    return real_protect_control(t, packet, cap, n);
}
int32_t streamly_rtc_role(Transport *t, int32_t client) {
    return fault == 2 ? 0 : real_role(t, client);
}
uint64_t streamly_rtc_start(Transport *t) {
    return fault == 3 ? 0 : real_start(t);
}

int32_t streamly_rtc_hold(Transport *t);
int32_t streamly_rtc_recv(Transport *t, uint8_t *data, size_t cap, Endpoint *source, uint32_t ms) {
    if (fault == 4) return -1;
    // Reverse the order of two close requests and the permanent poll error.
    if (fault == 6 && !streamly_rtc_hold(t)) abort();
    int32_t result = real_recv(t, data, cap, source, ms);
    if (fault == 5 && !streamly_rtc_hold(t)) abort();
    return result;
}

static pthread_t callers[2];
static uint64_t target;
static void *request_close(void *unused) {
    (void)unused;
    return streamly_rtc_close_wait(target) == 1 ? NULL : &target;
}
int32_t streamly_rtc_hold(Transport *t) {
    target = t->token;
    if (!target) return 0;
    for (int i = 0; i < 2; ++i)
        if (pthread_create(&callers[i], NULL, request_close, NULL)) abort();
    uint64_t until = streamly_rtc_now() + 2000;
    while (atomic_load(&waiting) != 2 && streamly_rtc_now() < until) poll(NULL, 0, 1);
    return atomic_load(&waiting) == 2;
}
int32_t streamly_rtc_join_callers(void) {
    for (int i = 0; i < 2; ++i) {
        void *result;
        if (pthread_join(callers[i], &result) || result) return 0;
    }
    return streamly_rtc_close_wait(target) == 1;
}

// Stored Blood functions cannot capture a handle. Request close on the
// observer thread just before it exits the provider's callback region.
static _Thread_local int callbacks;
void streamly_rtc_leave_callback(Transport *t) {
    if (fault == 7 && ++callbacks == 1 && streamly_rtc_close_wait(t->token) != 0) abort();
    real_leave(t);
}
int32_t streamly_rtc_callbacks(void) { return callbacks; }

static _Thread_local uint16_t failed_port;
int32_t streamly_rtc_identity(Transport *t, uint8_t *digest, size_t cap) {
    if (fault != 1) return real_identity(t, digest, cap);
    fault = 0;
    failed_port = streamly_rtc_port(t);
    return 0;
}
uint16_t streamly_rtc_failed_port(void) { return failed_port; }

int32_t streamly_rtc_rebind(uint16_t port) {
    if (!port) return 0;
    struct sockaddr_in local = {.sin_family = AF_INET, .sin_port = htons(port)};
    int fd = socket(AF_INET, SOCK_DGRAM, 0);
    if (fd < 0) return 0;
    int ok = bind(fd, (struct sockaddr *)&local, sizeof(local)) == 0;
    close(fd);
    return ok;
}
// This isolated OpenSSL server requires the client to echo its fresh cookie.
static _Thread_local unsigned char challenge[16];
static _Thread_local int cookie_verified;
static int fixture_generate_cookie(SSL *ssl, unsigned char *cookie, unsigned int *len) {
    (void)ssl;
    if (RAND_bytes(challenge, sizeof(challenge)) != 1) return 0;
    memcpy(cookie, challenge, sizeof(challenge));
    *len = sizeof(challenge);
    return 1;
}
static int fixture_verify_cookie(SSL *ssl, const unsigned char *cookie, unsigned int len) {
    (void)ssl;
    cookie_verified = len == sizeof(challenge) && CRYPTO_memcmp(cookie, challenge, len) == 0;
    return cookie_verified;
}
void streamly_rtc_require_cookie(Transport *t) {
    SSL_CTX *ctx = SSL_get_SSL_CTX(t->ssl);
    cookie_verified = 0;
    SSL_CTX_set_cookie_generate_cb(ctx, fixture_generate_cookie);
    SSL_CTX_set_cookie_verify_cb(ctx, fixture_verify_cookie);
    SSL_CTX_set_options(ctx, SSL_OP_COOKIE_EXCHANGE);
}
int32_t streamly_rtc_cookie_verified(void) { return cookie_verified; }
int32_t streamly_rtc_close_notify(Transport *t) { return SSL_shutdown(t->ssl); }
C
cat >> transport.blood <<'BLOOD'

priv extern service Fixture {
    fn route(n: Native, port: u16) = "streamly_rtc_route"
    fn unroute() = "streamly_rtc_unroute"
    fn forbidden() -> i32 = "streamly_rtc_forbidden"
    fn require_cookie(n: Native) = "streamly_rtc_require_cookie"
    fn cookie_verified() -> i32 = "streamly_rtc_cookie_verified"
    fn unreachable(port: u16) = "streamly_rtc_unreachable"
    fn rejected() -> i32 = "streamly_rtc_rejected"
    fn callbacks() -> i32 = "streamly_rtc_callbacks"
    fn hold(n: Native) -> i32 = "streamly_rtc_hold"
    fn join_callers() -> i32 = "streamly_rtc_join_callers"
    fn families() -> i32 = "streamly_rtc_families"
    fn interrupt_wait(token: u64) = "streamly_rtc_interrupt_wait"
    fn wait_result() -> i32 = "streamly_rtc_wait_result"
    fn fault(value: i32) = "streamly_rtc_fault"
    fn failed_port() -> u16 = "streamly_rtc_failed_port"
    fn rebind(port: u16) -> i32 = "streamly_rtc_rebind"
    fn close_notify(n: Native) -> i32 = "streamly_rtc_close_notify"
}
BLOOD
cat >> session_tests.blood <<'BLOOD'

priv fn unexpected_event(_event: Event) { assert false }

test "0036 fixture AC-4 a blocked NACK retries once on idle poll and keeps the original expiry" {
    provide { Rtc, Fixture } {
        let r = create_receiver(ipv4("127.0.0.1")?)?
        defer release_receiver(move r)
        let s = create(Config {}, .None)?
        defer release(move s)
        connect_loopback(mut r, mut s)?
        assert deliver_sample(mut r, s, protected_fragment(s, 1, 0x85, 10)?)? == 1
        assert poll(mut s, 25)?.is_none()
        let .Some(part) = r.session.frames.pending else { assert false; return }
        let started = part.started
        Fixture.fault(10)
        assert deliver_sample(mut r, s, protected_fragment(s, 3, 0x45, 30)?)? == 2
        assert !r.session.frames.gaps[0].requested
        let peer = Endpoint {}
        assert Rtc.recv(s.transport, mut s.incoming, mut peer, 0) == 0
        assert poll_receiver(mut r, 0)?.is_none()
        assert r.session.frames.gaps[0].requested
        assert poll(mut s, 25)? is .Some(.RequestKeyframe)
        assert stats(s)?.nack_count == 1 && s.rtx.requested == [2u16]
        assert poll_receiver(mut r, 0)?.is_none()
        assert Rtc.recv(s.transport, mut s.incoming, mut peer, 0) == 0
        expire_frames(mut r.session.frames, started + 500)
        assert r.session.frames.gaps.is_empty() && receiver_video_stats(mut r).residual_loss == 1
    }
}

test "0035 fixture AC-1 AC-3 a blocked RR and PLI retry once on idle poll with the same interval" {
    provide { Rtc, Fixture } {
        let r = create_receiver(ipv4("127.0.0.1")?)?
        defer release_receiver(move r)
        let s = create(Config {}, .None)?
        defer release(move s)
        connect_loopback(mut r, mut s)?
        let source = s.ssrc
        record_reception(mut r.session.reception, 1, 90000, 0)
        send_receiver_feedback(mut r.session, source, 0)?
        check_block(read_feedback(s, r.session, 1, false)?, 0, 1, 0, 0, 0)
        // Make both deadlines due and lose one of two packets in the new interval.
        let due = Rtc.now_us()
        r.session.reception.rr_due_us = due
        r.session.reception.pli_due_us = due
        Fixture.fault(10)
        assert deliver_sample(mut r, s, protected_sample(s, 3, source, 224, .Some(3))?)? == 1
        let before = r.session.reception
        assert before.expected == 3 && before.received == 2 && r.session.frames.needs_idr
        assert before.prior_expected == 1 && before.prior_received == 1
        assert before.rr_due_us == due && before.pli_due_us == due
        let peer = Endpoint {}
        assert Rtc.recv(s.transport, mut s.incoming, mut peer, 0) == 0

        assert poll_receiver(mut r, 0)?.is_none()
        let rr = read_feedback(s, r.session, 1, true)?
        assert std.bytes.load_u32_be(rr, 12) == 0x80000001
        assert std.bytes.load_u32_be(rr, 16) == 3
        let after = r.session.reception
        assert after.prior_expected == 3 && after.prior_received == 2
        assert after.rr_due_us >= due + 500000 && after.pli_due_us == after.rr_due_us
        assert poll_receiver(mut r, 0)?.is_none()
        assert Rtc.recv(s.transport, mut s.incoming, mut peer, 0) == 0
    }
}

test "0035 fixture AC-1 AC-3 terminal RR send and protection failures disconnect once" {
    provide { Rtc, Fixture } {
        for stage in [11i32, 12] {
            let r = create_receiver(ipv4("127.0.0.1")?)?
            defer release_receiver(move r)
            let s = create(Config {}, .None)?
            defer release(move s)
            connect_loopback(mut r, mut s)?
            let packet = protected_sample(s, 1, s.ssrc, 224, .Some(3))?
            assert Rtc.send(s.transport, loopback_peer(r.session), packet) == 1
            Fixture.fault(stage)
            let event = poll_receiver(mut r, 25)?
            Fixture.fault(0)
            if stage == 11 { assert event is .Some(.Disconnected(.Io)) }
            else { assert event is .Some(.Disconnected(.Protection)) }
            assert (try poll_receiver(mut r, 0)) is .Err(.Closed)
            assert Fixture.rebind(r.session.port) == 1
        }
    }
}

test "0006 fixture AC-1 AC-4 closing before answer stays silent and releases once" {
    provide { Rtc, Fixture } {
        let s = create(Config {}, .Some(unexpected_event))?
        defer release(move s)
        let port = local_port(s)?
        assert Fixture.rebind(port) == 0
        assert close(mut s) == .Complete && close(mut s) == .Complete
        assert Fixture.rebind(port) == 1
    }
}

test "0029 fixture AC-4 both owners can close and rebind before start, during ICE, DTLS and after connection" {
    provide { Rtc, Fixture } {
        for step in 0..4 {
            let r = create_receiver(ipv4("127.0.0.1")?)?
            defer release_receiver(move r)
            let s = create(Config {}, .None)?
            defer release(move s)
            let local = r.session.port
            let remote = local_port(s)?
            if step == 0 {
                assert receiver_phase(r) == .Bound && phase(s) == .Bound
            } else if step == 3 {
                connect_loopback(mut r, mut s)?
            } else {
                start_loopback(mut r, mut s)?
                if step == 2 {
                    for _ in 0..32 {
                        assert poll_receiver(mut r, 1)? is .None
                        assert poll(mut s, 1)? is .None
                        if receiver_phase(r) == .Securing && phase(s) == .Securing { break }
                    }
                    assert receiver_phase(r) == .Securing && phase(s) == .Securing
                } else {
                    assert receiver_phase(r) == .Checking && phase(s) == .Checking
                }
            }
            assert Fixture.rebind(local) == 0 && Fixture.rebind(remote) == 0
            assert close_receiver(mut r) == .Complete && close_receiver(mut r) == .Complete
            assert close(mut s) == .Complete && close(mut s) == .Complete
            assert (try poll_receiver(mut r, 0)) is .Err(.Closed)
            assert (try poll(mut s, 0)) is .Err(.Closed)
            assert Fixture.rebind(local) == 1 && Fixture.rebind(remote) == 1
        }
    }
}

test "0030 fixture AC-3 close while requesting, awaiting ACK or queued, then reuse both ports" {
    provide { Rtc, Fixture } {
        for step in 0..3 {
            let r = create_receiver(ipv4("127.0.0.1")?)?
            defer release_receiver(move r)
            let s = create(Config {}, .None)?
            defer release(move s)
            let local = r.session.port
            let remote = local_port(s)?
            connect_loopback(mut r, mut s)?
            open_receiver_input(mut r)?
            if step > 0 {
                assert poll_receiver(mut r, 0)? is .None && r.session.input is .AwaitAck(0)
            }
            if step == 2 {
                for _ in 0..64 {
                    let _ = poll(mut s, 1)?
                    if poll_receiver(mut r, 1)? is .Some(.ChannelOpened(_)) { break }
                }
                send_receiver_binary(mut r, [1u8, 1, 42])?
                assert r.session.messages.len() == 1
            }
            assert Fixture.rebind(local) == 0 && Fixture.rebind(remote) == 0
            assert close_receiver(mut r) == .Complete && close_receiver(mut r) == .Complete
            assert r.session.input is .Ended && r.session.messages.is_empty() && r.session.channel.is_none()
            assert (try open_receiver_input(mut r)) is .Err(.Closed)
            assert (try send_receiver_binary(mut r, [17u8])) is .Err(.Closed)
            assert close(mut s) == .Complete
            assert Fixture.rebind(local) == 1 && Fixture.rebind(remote) == 1
        }
    }
}

test "0029 fixture AC-1 AC-4 a 403 during nomination revokes consent once and frees the port" {
    provide { Rtc, Fixture } {
        let r = create_receiver(ipv4("127.0.0.1")?)?
        defer release_receiver(move r)
        let s = create(Config {}, .None)?
        defer release(move s)
        start_loopback(mut r, mut s)?
        assert poll_receiver(mut r, 0)? is .None
        let local = loopback_peer(r.session)
        let request = receive_binding(s, local)?
        let username = "${s.local.ufrag}:${r.session.local.ufrag}"
        assert authenticated(request, s.local.password, username, false) is .Some(binding) && binding.nominated
        assert receiver_phase(r) == .Checking && !stats(r.session)?.ice_connected
        assert Fixture.rebind(local.port) == 0
        let denied = peer_error(request.view_of()[8..20], s.local.password, 0x0403)?
        assert Rtc.send(s.transport, local, denied) == 1
        assert poll_receiver(mut r, 25)? is .Some(.Disconnected(.ConsentRevoked))
        assert receiver_phase(r) == .Closed && Fixture.rebind(local.port) == 1
        assert (try poll_receiver(mut r, 0)) is .Err(.Closed)
    }
}

test "0029 fixture AC-2 AC-4 receiver rejects a mismatched peer fingerprint once and frees the port" {
    provide { Rtc, Fixture } {
        let ip = ipv4("127.0.0.1")?
        let r = create_receiver(ip)?
        defer release_receiver(move r)
        let s = create(Config {}, .None)?
        defer release(move s)
        let local = r.session.port
        let offer = receiver_offer(r)
        let tx = answer_receiver(mut s, offer, ip)?
        let answer = receiver_answer(tx).replace(fingerprint(s.local.digest), fingerprint(r.session.local.digest))
        let pair = import_receiver_exchange(offer, answer)
        let _ = apply_receiver_answer(mut r, pair, answer)?
        start_receiver(mut r)?
        let ended = false
        for _ in 0..128 {
            if poll_receiver(mut r, 1)? is .Some(event) {
                assert event is .Disconnected(.IdentityMismatch)
                ended = true
                break
            }
            // The server can complete its own verification first.
            let _ = poll(mut s, 1)?
        }
        assert ended && receiver_phase(r) == .Closed && Fixture.rebind(local) == 1
        assert !r.session.protected && (try poll_receiver(mut r, 0)) is .Err(.Closed)
        assert close_receiver(mut r) == .Complete
    }
}

test "0006 fixture AC-1 AC-4 failed identity frees the actual bound port" {
    provide { Rtc, Fixture } {
        Fixture.fault(1)
        let rejected = try {
            let s = create(Config {}, .Some(unexpected_event))?
            release(move s)
            false
        } catch {
            RtcError.Protection => true,
            err => { fail err }
        }
        assert rejected && Fixture.rebind(Fixture.failed_port()) == 1
    }
}

test "0006 fixture AC-1 AC-4 role and IO startup failures never publish an answer" {
    provide { Rtc, Fixture } {
        for stage in [2i32, 3] {
            let s = create(Config {}, .Some(unexpected_event))?
            defer release(move s)
            let port = local_port(s)?
            Fixture.fault(stage)
            let result = try answer(mut s, video_offer(), [ipv4("127.0.0.1")?])
            Fixture.fault(0)
            if stage == 2 { assert result is .Err(.Protection) }
            else { assert result is .Err(.Io) }
            assert phase(s) == .Closed && Fixture.rebind(port) == 1
            assert (try poll(mut s, 0)) is .Err(.Closed)
            assert close(mut s) == .Complete
        }
    }
}

test "0006 fixture AC-1 AC-2 AC-4 retry on the same port then authenticated peer shutdown" {
    provide { Rtc, Fixture } {
        let server = create(Config {}, .None)?
        defer release(move server)
        let client = create(Config {}, .None)?
        defer release(move client)
        let port = local_port(server)?
        let ip = [ipv4("127.0.0.1")?]
        let offer = bundled_offer().replace("a=fmtp:111 stereo=1", padded_line("a=fmtp:111 minptime=", 1023))
        assert (try answer(mut server, offer, ip)) is .Err(.AnswerFailed)
        assert phase(server) == .Bound && local_port(server)? == port && Fixture.rebind(port) == 0
        let consent = secure_pair(mut server, mut client)?
        assert Rtc.send(client.transport, loopback_peer(server), consent) == 1
        assert poll(mut server, 25)? is .Some(.Connected)
        assert poll(mut server, 0)? is .None
        assert Fixture.close_notify(client.transport) == 0
        flush_dtls(mut client)?
        let count = 0u32
        poll_with(mut server, 25) { mut owner, event =>
            if event is .Disconnected(.PeerClosed) && close(mut owner) == .Deferred { count += 1 }
        }?
        assert count == 1 && phase(server) == .Closed
        assert (try poll(mut server, 0)) is .Err(.Closed)
        assert close(mut server) == .Complete && Fixture.rebind(port) == 1
    }
}

priv fn check_observer(event: Event) {
    assert event is .TargetBitrate(_) | .Disconnected(.LocalClose)
}

test "0006 fixture BUG-003 observer cancels target delivery to handler before terminal callbacks" {
    provide { Rtc, Fixture } {
        let server = create(Config {}, .Some(check_observer))?
        defer release(move server)
        let client = create(Config {}, .None)?
        defer release(move client)
        let consent = secure_pair(mut server, mut client)?
        Fixture.fault(7)
        assert Rtc.send(client.transport, loopback_peer(server), consent) == 1
        let count = 0u32
        poll_with(mut server, 25) { mut owner, event =>
            assert event is .Disconnected(.LocalClose)
            assert Fixture.callbacks() == 2 && close(mut owner) == .Deferred
            count += 1
        }?
        Fixture.fault(0)
        assert Fixture.callbacks() == 3 && count == 1 && phase(server) == .Closed
    }
}

priv fn order_failure(stage: i32, expected: DisconnectReason) needs { Rtc, Fixture } fails { RtcError } {
    let s = create(Config {}, .None)?
    defer release(move s)
    let _ = answer(mut s, video_offer(), [ipv4("127.0.0.1")?])?
    Fixture.fault(stage)
    let result = poll(mut s, 25)?
    Fixture.fault(0)
    assert Fixture.join_callers() == 1
    let .Some(.Disconnected(reason)) = result else { fail .WrongState }
    assert reason == expected
    assert (try poll(mut s, 0)) is .Err(.Closed)
}

test "0006 fixture BUG-002 the first IO or local failure wins before the owner resumes" {
    provide { Rtc, Fixture } {
        order_failure(6, .LocalClose)?
        order_failure(5, .Io)?
    }
}

test "0006 fixture BUG-004 only a failed active send terminates the session" {
    provide { Rtc, Fixture } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let active = create(Config {}, .None)?
        defer release(move active)
        let other = create(Config {}, .None)?
        defer release(move other)
        let consent = secure_pair(mut s, mut active)?
        assert Rtc.send(active.transport, loopback_peer(s), consent) == 1
        assert poll(mut s, 25)? is .Some(.Connected)
        Fixture.unreachable(local_port(other)?)
        check(mut s, loopback_peer(other), Rtc.now(), .Candidate)?
        assert Fixture.rejected() == 1 && phase(s) == .Connected
        let request = peer_check("${s.local.ufrag}:peer", s.local.password, true)?
        binding_packet(mut s, loopback_peer(other), request, Rtc.now())?
        assert Fixture.rejected() == 2 && phase(s) == .Connected
        check(mut s, loopback_peer(active), Rtc.now(), .Active)?
        let packet = receive_binding(active, loopback_peer(s))?
        assert std.bytes.load_u16_be(packet, 0) == 1
        Fixture.unreachable(local_port(active)?)
        s.ice.next_check = Rtc.now()
        assert poll(mut s, 0)? is .Some(.Disconnected(.Io))
        assert Fixture.rejected() == 3 && (try poll(mut s, 0)) is .Err(.Closed)
    }
}

priv fn stop_busy(expired: bool, external: bool = false) needs { Rtc, Fixture } fails { RtcError, DisconnectReason } {
    let s = create(Config {}, .None)?
    defer release(move s)
    let peer = create(Config {}, .None)?
    defer release(move peer)
    mixed_pair(mut s, mut peer)?
    let port = local_port(s)?
    fill_lanes(mut s)?
    for _ in 0..80 { assert Rtc.send(peer.transport, loopback_peer(s), [99u8]) == 1 }
    let ended = 0u32
    if external { assert Fixture.hold(s.transport) == 1 }
    else if expired { s.ice.deadline = Rtc.now() }
    else { set_bitrate_limits(mut s, 200000, 200000)? }
    poll_with(mut s, 25) { mut owner, event =>
        if event is .TargetBitrate(_) {
            assert !expired && (try stats(owner)) is .Ok(view) && view.connected
            assert close(mut owner) == .Deferred
        }
        if event is .Disconnected(reason) {
            assert reason == (if expired { DisconnectReason.ConsentExpired } else { DisconnectReason.LocalClose })
            assert (try stats(owner)) is .Ok(last) && last.ice_connected && !last.connected &&
                !last.dtls_connected && !last.sctp_connected && !last.datachannel_open &&
                last.video_packets_sent == 0 && last.audio_packets_sent == 0
            ended += 1
        }
    }?
    if external { assert Fixture.join_callers() == 1 }
    assert ended == 1 && Fixture.rebind(port) == 1
    assert (try stats(s)) is .Err(.Closed)
    assert s.messages.is_empty() && s.audio_queue.is_empty() && s.video_queue.is_empty()
    assert (try poll(mut s, 0)) is .Err(.Closed)
}

test "0022 fixture AC-4 close or expire with queued input and three full lanes" {
    provide { Rtc, Fixture } {
        stop_busy(true)?
        stop_busy(false)?
    }
}

test "0021 fixture AC-5 external close wins between serialization and publication" {
    provide { Rtc, Fixture } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let peer = create(Config {}, .None)?
        defer release(move peer)
        let initial = revision_channel(mut s, mut peer)?
        let revision = prepare_revision(s, with_audio(initial), [ipv4("127.0.0.1")?])?
        assert Fixture.hold(s.transport) == 1
        assert (try apply_revision(mut s, move revision)) is .Err(.Closed)
        assert s.version == 2 && !s.negotiated.audio_enabled
        assert close(mut s) == .Complete && Fixture.join_callers() == 1
    }
}

priv fn race_terminal(io_error: bool) needs { Rtc, Fixture } fails { RtcError, DisconnectReason } {
    let s = create(Config {}, .None)?
    defer release(move s)
    let peer = create(Config {}, .None)?
    defer release(move peer)
    let port = local_port(s)?
    let _ = answer(mut s, video_offer(), [ipv4("127.0.0.1")?])?
    let endpoint = loopback_peer(peer)
    s.phase = .Securing
    s.ice.active = endpoint
    let now = Rtc.now()
    s.ice.deadline = now + 30000
    s.ice.handshake_until = now + 10000
    let id = Vec.filled<u8>(12, 7)
    s.ice.pending.push(Check { id: id.clone(), sent: now, endpoint })
    let denied = peer_error(id, s.remote.password, 0x0403)?
    assert Rtc.send(peer.transport, loopback_peer(s), denied) == 1
    s.video_queue.push([128u8, 96])
    if io_error { Fixture.fault(4) }
    let expected = if io_error { DisconnectReason.Io } else { DisconnectReason.ConsentRevoked }
    let held = false
    let count = 0u32
    poll_with(mut s, 25) { mut owner, event =>
        count += 1
        if event is .Disconnected(reason) {
            held = reason == expected && Fixture.hold(owner.transport) == 1 &&
                close(mut owner) == .Deferred && Fixture.rebind(port) == 0
        }
    }?
    Fixture.fault(0)
    assert held && count == 1 && Fixture.join_callers() == 1
    assert phase(s) == .Closed && s.video_queue.is_empty() && Fixture.rebind(port) == 1
    assert (try poll(mut s, 0)) is .Err(.Closed)
    let source = Endpoint {}
    assert Rtc.recv(peer.transport, mut peer.incoming, mut source, 10) == 0
}

test "0006 fixture AC-2 AC-3 AC-4 two close requests wait for the first terminal cause" {
    provide { Rtc, Fixture } {
        race_terminal(false)?
        race_terminal(true)?
    }
}

test "0024 fixture AC-3 interrupted receive uses remaining time and consumes producer wake" {
    provide { Rtc, Fixture } {
        let s = create(Config {}, .None)?
        defer release(move s)
        let _ = answer(mut s, video_offer(), [ipv4("127.0.0.1")?])?
        Fixture.interrupt_wait(s.close_token)
        let bytes = Vec.filled<u8>(1500, 0)
        let from = Endpoint {}
        assert Rtc.recv(s.transport, mut bytes, mut from, 1000) == 0
        assert Fixture.wait_result() > 0 && Fixture.wait_result() < 1000
    }
}

test "0018 fixture AC-3 AC-4 failed dual bind filters both lists and allows an answer retry" {
    provide { Rtc, Fixture } {
        Fixture.fault(8)
        let s = create(Config {}, .None)?
        defer release(move s)
        assert Fixture.families() == 64 && !s.dual
        Fixture.fault(0)
        let port = local_port(s)?
        let v6 = ipv6("::1")?
        let v4 = ipv4("127.0.0.1")?
        let offer = video_offer()
        offer.push("a=candidate:1 1 udp 123 ::1 5000 typ host\r\n")
        offer.push("a=candidate:2 1 udp 123 ::ffff:127.0.0.1 5001 typ host\r\n")
        assert (try answer(mut s, offer, [v6])) is .Err(.NoAddress)
        assert phase(s) == .Bound && local_port(s)? == port && s.ice.candidates.is_empty()
        let a = answer(mut s, offer, [v6, v4, v4])?
        assert !a.sdp.contains("IP6") && a.sdp.split("a=candidate:").len() == 2
        assert a.sdp.contains("a=candidate:1 1 udp 2122260223 127.0.0.1 $port typ host")
        assert s.ice.candidates.len() == 1
        assert s.ice.candidates[0].ip == v4 && s.ice.candidates[0].port == 5001
    }
}

test "0018 fixture AC-3 failure of both binds reports Io" {
    provide { Rtc, Fixture } {
        Fixture.fault(9)
        let rejected = try {
            let s = create(Config {}, .None)?
            release(move s)
            false
        } catch {
            RtcError.Io => true,
            err => { fail err }
        }
        assert rejected && Fixture.families() == 64
        Fixture.fault(0)
    }
}

test "0019 fixture BUG-002 AC-1 DTLS client follows a verified alternate through the cookie exchange" {
    provide { Rtc, Fixture } {
        let client = create(Config {}, .None)?
        defer release(move client)
        let a = create(Config {}, .None)?
        defer release(move a)
        let b = create(Config {}, .None)?
        defer release(move b)
        let offer = video_offer().replace("actpass", "passive")
        let original = offer.split("sha-256 ")[1].split("\r\n")[0]
        let _ = answer(mut client, offer.replace(original, fingerprint(b.local.digest)), [ipv4("127.0.0.1")?])?
        for first in [true, false] {
            let path = if first { loopback_peer(a) } else { loopback_peer(b) }
            let request = if first {
                nominate_path(mut client, a, Rtc.now())?
            } else {
                nominate_path(mut client, b, Rtc.now())?
            }
            let ok = peer_success(request.view_of()[8..20], client.remote.password, loopback_peer(client))?
            binding_packet(mut client, path, ok, Rtc.now())?
        }
        let consent = select_peer(mut b, client, "active", video_offer())?
        binding_packet(mut b, loopback_peer(client), consent, Rtc.now())?
        Fixture.require_cookie(b.transport)
        assert client.ice.active == loopback_peer(a) && !client.ice.dtls_rx_seen
        assert poll(mut client, 0)? is .None
        let initial = receive_binding(a, loopback_peer(client))?
        assert initial[0] == 22 && initial[13] == 1
        assert poll(mut b, 25)? is .None
        assert Fixture.cookie_verified() == 0
        assert poll(mut client, 25)? is .None
        assert client.ice.dtls_rx_seen && client.ice.active == loopback_peer(b)
        let connections = 0u64
        for _ in 0..32 {
            let _ = poll(mut b, 1)?
            if poll(mut client, 1)? is .Some(.Connected) { connections += 1 }
            if stats(b)?.connected && connections == 1 { break }
        }
        assert connections == 1 && stats(b)?.connected && Fixture.cookie_verified() == 1
        let data: Vec<u8> = [0, 0, 1, 0x65, 1]
        assert send_video(mut client, VideoFrame { data, timestamp_90khz: 0 })? == 1
        flush_video(mut client)?
        assert received_video(b) && !received_video(a)
    }
}
test "0020 fixture AC-1 AC-2 AC-3 AC-4 restricted UDP keeps consent and media on A and checks identity" {
    provide { Rtc, Fixture } {
        for mismatch in [false, true] {
            let s = create(Config { tailscale_only: true }, .None)?
            defer release(move s)
            let a = create(Config {}, .None)?
            defer release(move a)
            let b = create(Config {}, .None)?
            defer release(move b)
            Fixture.route(s.transport, a.port)
            defer Fixture.unroute()
            let offer = video_offer()
            if !mismatch {
                let original = offer.split("sha-256 ")[1].split("\r\n")[0]
                offer = offer.replace(original, fingerprint(a.local.digest))
            }
            offer.push("a=candidate:1 1 udp 99 127.0.0.1 ${b.port} typ host\r\n")
            offer.push("a=candidate:2 1 udp 99 100.64.0.1 ${a.port} typ host\r\n")
            let _ = answer(mut s, offer, [ipv4("127.0.0.1")?])?
            let local = loopback_peer(s)
            let request = peer_check("${s.local.ufrag}:peer", s.local.password, true)?
            assert poll(mut s, 0)? is .None
            let check = receive_binding(a, local)?
            let reply = peer_success(check.view_of()[8..20], s.remote.password, local)?
            let client_offer = video_offer().replace("actpass", "passive")
            let digest = client_offer.split("sha-256 ")[1].split("\r\n")[0]
            let _ = answer(mut a, client_offer.replace(digest, fingerprint(s.local.digest)), [local.ip])?
            let allowed = Endpoint { ip: ipv4("100.64.0.1")?, port: a.port }
            select_initial(mut a, local, Rtc.now())
            reverse_check(mut a, Rtc.now())?
            let reverse = receive_binding(s, allowed)?
            let consent = peer_success(reverse.view_of()[8..20], a.remote.password, local)?
            binding_packet(mut a, local, consent, Rtc.now())?
            assert Rtc.send(a.transport, local, reply) == 1
            let event: Option<Event> = .None
            for _ in 0..32 {
                let _ = poll(mut a, 1)?
                event = poll(mut s, 1)?
                if event.is_some() { break }
            }
            assert Fixture.forbidden() == 0
            if mismatch {
                assert event is .Some(.Disconnected(.IdentityMismatch))
                assert (try stats(s)) is .Err(.Closed) && !received_video(a)
            } else {
                assert event is .Some(.Connected)
                if !stats(a)?.connected { assert poll(mut a, 25)? is .Some(.Connected) }
                assert (try set_tailscale_only(mut s, false)) is .Err(.WrongState)
                let deadline = s.ice.deadline
                let report = receiver_report(a, 45, false)?
                for packet in [request.clone(), reply, report.clone()] {
                    assert Rtc.send(b.transport, local, packet) == 1
                    assert poll(mut s, 25)? is .None
                }
                assert stats(s)?.rr_received == 0 && s.ice.deadline == deadline
                assert s.ice.nominations.is_empty() && s.ice.active.ip == ipv4("100.64.0.1")?
                assert deliver_report(mut s, a, report)? == 1
                let data: Vec<u8> = [0, 0, 1, 0x65, 1]
                assert send_video(mut s, VideoFrame { data, timestamp_90khz: 0 })? == 1
                flush_video(mut s)?
                assert received_video(a)
                s.ice.deadline = Rtc.now()
                assert Rtc.send(b.transport, local, request) == 1
                assert poll(mut s, 25)? is .Some(.Disconnected(.ConsentExpired))
                assert (try poll(mut s, 0)) is .Err(.Closed)
                let buffer = Vec.filled<u8>(2048, 0)
                let source = Endpoint {}
                assert Rtc.recv(b.transport, mut buffer, mut source, 25) == 0
                assert Fixture.forbidden() == 0
            }
        }
    }
}
BLOOD
BLOOD_NO_VERDICT_CACHE=1 blood test -k 'fixture' "$@"
