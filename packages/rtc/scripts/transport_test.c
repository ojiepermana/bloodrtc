// 0005. Build as a separate executable. Never link test faults into streamlyrtc.
#include <assert.h>
#include <stdio.h>
#ifdef _WIN32
#include "../native/platform.h"
static int send_error;
static int test_sendto(SOCKET fd, const char *p, int n, int flags, const struct sockaddr *addr, int len) {
    if (!send_error) return sendto(fd, p, n, flags, addr, len);
    WSASetLastError(send_error);
    return SOCKET_ERROR;
}
#define sendto test_sendto
#endif
#include <srtp2/srtp.h>

static int fail_receiver;
static srtp_err_status_t create_context(srtp_t *dst, const srtp_policy_t *policy) {
    if (fail_receiver && (int)policy->ssrc.type == fail_receiver) {
        fail_receiver = 0;
        return srtp_err_status_alloc_fail;
    }
    return srtp_create(dst, policy);
}

#define srtp_create create_context
#include "../native/transport.c"
#undef srtp_create

// AC-3. Known answers from libSRTP 2.8.3 test/srtp_driver.c, srtp_validate.
// The RTCP fixture checks the provider output only, not the report parser.
static void known_answers(void) {
    uint8_t key[30] = {
        0xe1,0xf9,0x7a,0x0d,0x3e,0x01,0x8b,0xe0,0xd6,0x4f,0xa3,0x2c,0x06,0xde,0x41,0x39,
        0x0e,0xc6,0x75,0xad,0x49,0x8a,0xfe,0xeb,0xb6,0x96,0x0b,0x3a,0xab,0xe6
    };
    const uint8_t rtp[] = {
        0x80,0x0f,0x12,0x34,0xde,0xca,0xfb,0xad,0xca,0xfe,0xba,0xbe,0x4e,0x55,0xdc,0x4c,
        0xe7,0x99,0x78,0xd8,0x8c,0xa4,0xd2,0x15,0x94,0x9d,0x24,0x02,0xb7,0x8d,0x6a,0xcc,
        0x99,0xea,0x17,0x9b,0x8d,0xbb
    };
    const uint8_t rtcp[] = {
        0x81,0xc8,0x00,0x0b,0xca,0xfe,0xba,0xbe,0x71,0x28,0x03,0x5b,0xe4,0x87,0xb9,0xbd,
        0xbe,0xf8,0x90,0x41,0xf9,0x77,0xa5,0xa8,0x80,0x00,0x00,0x01,0x99,0x3e,0x08,0xcd,
        0x54,0xd6,0xc1,0x23,0x07,0x98
    };
    Transport t = {0};
    uint8_t packet[512];
    ensure_srtp();
    assert(initialized && context(&t.tx, 1, key, 0, 0, 0));
    memcpy(packet, rtp, 12);
    memset(packet + 12, 0xab, 16);
    assert(streamly_rtc_protect(&t, packet, sizeof(packet), 28) == 38);
    assert(!memcmp(packet, rtp, sizeof(rtp)));
    memcpy(packet, rtcp, 8);
    memset(packet + 8, 0xab, 16);
    assert(streamly_rtc_protect_control(&t, packet, sizeof(packet), 24) == 38);
    assert(!memcmp(packet, rtcp, sizeof(rtcp)));
    srtp_dealloc(t.tx);
    puts("PASS AC-3 SRTP and SRTCP known answers");
}

// AC-3, AC-4. Cross a sequence rollover on two SSRCs in both directions.
// The opposite context must recover exactly the original packet.
static void media(Transport *from, Transport *to) {
    for (unsigned i = 0; i < 4; i++) {
        for (unsigned source = 1; source <= 2; source++) {
            uint8_t plain[16] = {0x80, 96, 0, (uint8_t)(254 + i), 0, 0, 0, 1,
                                  0, 0, 0, source, 0x65, 1, 2, 3};
            uint8_t packet[512];
            plain[2] = i < 2 ? 255 : 0;
            memcpy(packet, plain, sizeof(plain));
            int len = streamly_rtc_protect(from, packet, sizeof(packet), sizeof(plain));
            assert(len == 26);
            uint8_t replay[26];
            memcpy(replay, packet, sizeof replay);
            assert(streamly_rtc_unprotect(to, packet, len) == 16);
            assert(!streamly_rtc_unprotect(to, replay, sizeof replay));
            assert(!memcmp(packet, plain, sizeof(plain)));
            // The control context has an independent replay history.
            assert(srtp_unprotect(to->rx, replay, &len) == srtp_err_status_ok);
            assert(len == 16 && !memcmp(replay, plain, sizeof(plain)));
        }
    }
    uint8_t foreign[512] = {0x80, 97, 0, 1, 0, 0, 0, 1, 0, 0, 0, 3};
    assert(streamly_rtc_protect(from, foreign, sizeof(foreign), 16) == 26);
    assert(!streamly_rtc_unprotect(to, foreign, 26));
}

static void reports(Transport *from, Transport *to) {
    uint8_t packet[512], saved[22];
    for (unsigned i = 1; i <= 17; i++) {
        uint8_t rr[8] = {0x80, 201, 0, 1, 0, 0, 0, i};
        memcpy(packet, rr, 8);
        int len = streamly_rtc_protect_control(from, packet, sizeof(packet), 8);
        if (i == 17) {
            assert(len < 0);
            // Use the provider directly for a valid 17th peer source.
            len = 8;
            assert(srtp_protect_rtcp(from->tx, packet, &len) == srtp_err_status_ok);
            assert(!streamly_rtc_control(to, packet, len));
            break;
        }
        assert(len == 22);
        if (i == 1) memcpy(saved, packet, sizeof(saved));
        assert(streamly_rtc_control(to, packet, len) == 8 && !memcmp(packet, rr, 8));
    }
    assert(!streamly_rtc_control(to, saved, sizeof(saved)));
    memcpy(packet, (uint8_t[]){0x80, 201, 0, 1, 0, 0, 0, 1}, 8);
    assert(streamly_rtc_protect_control(from, packet, sizeof(packet), 8) == 22);
    assert(streamly_rtc_control(to, packet, 22) == 8);
}

enum Scenario { NORMAL, CLIENT_ABSENT, SERVER_ABSENT, NO_PROFILE, INSTALL_ERROR, VIDEO_ERROR, LOST_FINISHED };

static void exchange(enum Scenario scenario) {
    Transport *peers[] = {streamly_rtc_bind(), streamly_rtc_bind()};
    uint8_t local[2][32], peer[32], packet[2048];
    int state[2] = {0}, dropped = 0;
    for (int i = 0; i < 2; i++) {
        assert(peers[i] && streamly_rtc_identity(peers[i], local[i], 32));
        streamly_rtc_role(peers[i], !i);
    }
    if (scenario == CLIENT_ABSENT) SSL_certs_clear(peers[0]->ssl);
    if (scenario == SERVER_ABSENT) SSL_certs_clear(peers[1]->ssl);
    if (scenario == NO_PROFILE)
        assert(!SSL_set_tlsext_use_srtp(peers[1]->ssl, "SRTP_AES128_CM_SHA1_32"));

    uint64_t until = streamly_rtc_now() + 3000;
    while ((!state[0] || !state[1]) && streamly_rtc_now() < until) {
        for (int i = 0; i < 2; i++) {
            Transport *t = peers[i];
            if (!state[i]) {
                state[i] = streamly_rtc_handshake(t);
                if (state[i] == 1 && scenario == LOST_FINISHED) assert(streamly_rtc_install(t, 0, 0, 0));
            } else if (state[i] == 1 && scenario == LOST_FINISHED) {
                assert(!streamly_rtc_read(t, packet, sizeof(packet)));
            }
            int drop = i && scenario == LOST_FINISHED && state[i] == 1 && !dropped;
            int n;
            while ((n = streamly_rtc_drain(t, packet, sizeof(packet))) > 0) {
                if (drop) dropped++;
                else assert(streamly_rtc_feed(peers[!i], packet, n));
            }
            assert(!n);
        }
        if (!state[0] || !state[1]) {
#ifdef _WIN32
            Sleep(5);
#else
            poll(NULL, 0, 5);
#endif
        }
    }
    if (scenario == CLIENT_ABSENT || scenario == SERVER_ABSENT) {
        assert(state[scenario == CLIENT_ABSENT] == -3);
    } else {
        for (int i = 0; i < 2; i++) {
            Transport *t = peers[i];
            assert(state[i] == 1 && streamly_rtc_peer(t, peer, 32) && streamly_rtc_equal(peer, 32, local[!i], 32));
            if (scenario == LOST_FINISHED) {
                assert(dropped && t->tx && t->rx);
            } else if (scenario == NORMAL) {
                assert(!streamly_rtc_install(t, 0, 2, 0) && !streamly_rtc_install(t, 1, 1, 0) && !streamly_rtc_install(t, 1, 2, 2));
                assert(streamly_rtc_install(t, 1, 2, 0));
            } else {
                fail_receiver = scenario == INSTALL_ERROR ? ssrc_any_inbound :
                                scenario == VIDEO_ERROR ? ssrc_specific : 0;
                assert(!streamly_rtc_install(t, 42, 43, 0) && !fail_receiver && !t->tx && !t->rx && !t->video);
                assert(!streamly_rtc_write(t, packet, 12) && streamly_rtc_read(t, packet, sizeof(packet)) < 0);
                assert(streamly_rtc_protect(t, packet, sizeof(packet), 12) < 0);
                assert(streamly_rtc_protect_control(t, packet, sizeof(packet), 8) < 0);
            }
        }
    }
    if (scenario == NORMAL) {
        for (int i = 0; i < 2; i++) {
            media(peers[i], peers[!i]);
            reports(peers[i], peers[!i]);
        }
    }
    streamly_rtc_free(peers[0]);
    streamly_rtc_free(peers[1]);
}

#ifdef _WIN32
static void windows_cycle(void) {
    Transport *t = streamly_rtc_bind();
    assert(t);
    uint64_t id = streamly_rtc_start(t);
    assert(id && streamly_rtc_port(t) && streamly_rtc_now() && streamly_rtc_elapsed_ms() && streamly_rtc_ntp());
    Endpoint local = {.ip.bits = 0x7f000001, .port = streamly_rtc_port(t)}, source = {0};
    uint8_t buf[32] = {42};
    send_error = WSAEWOULDBLOCK;
    assert(streamly_rtc_send_video(t, &local, buf, 1) == 0);
    send_error = WSAENOBUFS;
    assert(streamly_rtc_send_dtls(t, &local, buf, 1) == 2);
    send_error = WSAEINTR;
    assert(streamly_rtc_send_video(t, &local, buf, 1) == 3);
    send_error = 0;
    assert(!streamly_rtc_stopping(t));
    streamly_rtc_wake(id);
    uint64_t start = streamly_rtc_now();
    assert(streamly_rtc_recv(t, buf, sizeof(buf), &source, 2000) == 0 && streamly_rtc_now() - start < 1000);
    assert(streamly_rtc_send(t, &local, buf, 1) == 1);
    buf[0] = 0;
    assert(streamly_rtc_recv(t, buf, sizeof(buf), &source, 2000) == 1 && buf[0] == 42);
    assert(source.port == local.port && !source.ip.v6 && source.ip.bits == local.ip.bits);
    assert(streamly_rtc_enter_callback(t, 0) && !streamly_rtc_close_wait(id));
    streamly_rtc_leave_callback(t);
    streamly_rtc_free(t);
    assert(streamly_rtc_close_wait(id));
}
#endif

int main(void) {
#ifdef _WIN32
    windows_cycle();
    DWORD before, after;
    assert(GetProcessHandleCount(GetCurrentProcess(), &before));
    for (int i = 0; i < 8; ++i) windows_cycle();
    assert(GetProcessHandleCount(GetCurrentProcess(), &after) && before == after);
    puts("PASS 0024 Winsock retry, wake, callback close and handle balance");
#endif
    known_answers();
    exchange(NORMAL);
    puts("PASS AC-3 AC-4 duplex rollover and 16 sources without eviction");
    exchange(CLIENT_ABSENT);
    exchange(SERVER_ABSENT);
    puts("PASS AC-2 missing client and server certificates");
    exchange(NO_PROFILE);
    exchange(INSTALL_ERROR);
    exchange(VIDEO_ERROR);
    puts("PASS AC-2 incompatible profile and second and third context failures in both roles");
    exchange(LOST_FINISHED);
    puts("PASS AC-1 recovery after loss of the final server flight");
}
