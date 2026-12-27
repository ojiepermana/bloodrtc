// Scope 0015. A deterministic clock for the statically linked test process.
// Only the cookie tests move wall time. T1 advances on a separate clock.
#include <assert.h>
#include <stdio.h>
#include <sys/time.h>
#include "../native/sctp.c"

static uint64_t mono = 1000, wall = 1800000000000ULL;
uint64_t brtc_now(void) { return mono; }
int gettimeofday(struct timeval *tv, void *zone) {
    (void)zone;
    tv->tv_sec = wall / 1000;
    tv->tv_usec = (wall % 1000) * 1000;
    return 0;
}

static size_t take(Association *from, uint8_t *packet, int type) {
    int n = brtc_sctp_packet(from, packet, 16384);
    assert(n >= 16 && packet[12] == type);
    return (size_t)n;
}

static void seal(uint8_t *packet, size_t n) {
    memset(packet + 8, 0, 4);
    uint32_t crc = usrsctp_crc32c(packet, n);
    memcpy(packet + 8, &crc, 4);
}

static void handshake(void) {
    uint8_t p[16384], copy[16384];
    Association *c = brtc_sctp_new(65000, 1), *s = brtc_sctp_new(65000, 0);
    assert(s && c);
    size_t n = take(c, p, 1);
    for (unsigned delay = 200; delay <= 1600; delay *= 2) {
        mono += (delay > 1000 ? 1000 : delay) - 1;
        assert(!brtc_sctp_packet(c, copy, sizeof copy));
        mono++;
        n = take(c, p, 1);
    }
    brtc_sctp_input(s, p, n);
    n = take(s, p, 2);
    brtc_sctp_input(c, p, n);
    n = take(c, p, 10);
    Association *other = brtc_sctp_new(65000, 0);
    assert(other);
    brtc_sctp_input(other, p, n);
    assert(!usrsctp_accept(other->listener, NULL, NULL));
    brtc_sctp_free(other);
    for (int i = 0; i < 7; i++) {
        memcpy(copy, p, n);
        size_t len = n;
        if (i == 0) copy[8] ^= 1;              // CRC
        if (i == 1) copy[0] ^= 1;              // source port
        if (i == 2) copy[4] ^= 1;              // verification tag
        if (i == 3) copy[n-8] ^= 1;            // invalid cookie
        if (i == 4) copy[len++] = 1;           // incomplete trailing chunk
        if (i == 5) wall--;
        if (i == 6) wall += 60001;
        if (i != 0) seal(copy, len);
        brtc_sctp_input(s, copy, len);
        assert(!usrsctp_accept(s->listener, NULL, NULL));
        while (brtc_sctp_packet(s, copy, sizeof copy) > 0) assert(copy[12] != 11);
        if (i == 5) wall++;
        if (i == 6) wall -= 60001;
    }
    wall += 60000;
    brtc_sctp_input(s, p, n);
    n = take(s, p, 11);
    brtc_sctp_input(c, p, n);
    assert(brtc_sctp_streams(s) == 64 && brtc_sctp_streams(c) == 64);
    // T=1 reflects the tag from the server's own outbound packet.
    p[12] = 6;
    p[13] = 1;
    p[4] ^= 1;
    seal(p, 16);
    brtc_sctp_input(s, p, 16);
    assert(brtc_sctp_streams(s) == 64);
    p[4] ^= 1;
    seal(p, 16);
    brtc_sctp_input(s, p, 16);
    assert(brtc_sctp_streams(s) < 0);
    brtc_sctp_free(c);
    brtc_sctp_free(s);
    puts("PASS 0015 T1 200/400/800/1000, CRC, port, tag, length, cookie binding and age, reflected ABORT");
}

int main(void) {
    handshake();
    return 0;
}
