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

// 0016 AC-3. Inspect the DATA chunks emitted by the real provider, including
// the marker that must follow the one SSN shared by all eighty fragments.
static void fragments(void) {
    uint8_t p[16384], payload[81920];
    Association *c = brtc_sctp_new(5000, 1), *s = brtc_sctp_new(5000, 0);
    assert(c && s);
    brtc_sctp_input(s, p, take(c, p, 1));
    brtc_sctp_input(c, p, take(s, p, 2));
    brtc_sctp_input(s, p, take(c, p, 10));
    brtc_sctp_input(c, p, take(s, p, 11));
    assert(brtc_sctp_streams(s) == 64 && brtc_sctp_streams(c) == 64);
    memset(payload, 0x7e, sizeof payload);
    assert(brtc_sctp_send(c, 2, 53, payload, sizeof payload));
    memset(payload, 0, sizeof payload);
    assert(brtc_sctp_send(c, 2, 51, (const uint8_t *)"end", 3));
    unsigned chunks = 0;
    uint32_t previous = 0;
    for (int t = 0; t < 2000 && chunks < 81; ++t) {
        ++mono;
        int n;
        while ((n = brtc_sctp_packet(c, p, sizeof p)) > 0) {
            for (int i = 12; i < n;) {
                const uint8_t *d = p + i;
                unsigned len = read16(d + 2);
                assert(len >= 4 && len <= (unsigned)(n - i));
                i += (len + 3) & ~3u;
                if (d[0] != SCTP_DATA) continue;
                assert(len >= 16 && read16(d + 8) == 2 && read16(d + 10) == (chunks == 80));
                uint32_t tsn = (read16(d + 4) << 16) | read16(d + 6);
                assert(!chunks || tsn == previous + 1);
                previous = tsn;
                assert(read16(d + 12) == 0);
                if (chunks < 80) {
                    assert(len == 1040 && read16(d + 14) == 53);
                    assert((d[1] & 7) == (chunks == 0 ? 2 : chunks == 79 ? 1 : 0));
                    for (unsigned j = 16; j < len; ++j) assert(d[j] == 0x7e);
                } else {
                    assert(chunks == 80 && len == 19 && read16(d + 14) == 51);
                    assert((d[1] & 7) == 3 && !memcmp(d + 16, "end", 3));
                }
                ++chunks;
            }
            brtc_sctp_input(s, p, n);
        }
        assert(n == 0);
        while ((n = brtc_sctp_packet(s, p, sizeof p)) > 0) brtc_sctp_input(c, p, n);
        assert(n == 0);
    }
    assert(chunks == 81);
    // Hold SACKs in the reverse direction. With one slot left, the two
    // fragments must be rejected together and a single fragment must fit.
    for (unsigned i = 0; i < 511; ++i) assert(brtc_sctp_send(s, 4, 53, payload, 1));
    assert(!brtc_sctp_send(s, 4, 53, payload, 1025));
    assert(brtc_sctp_send(s, 4, 53, payload, 1024));
    assert(!brtc_sctp_send(s, 4, 53, payload, 1));
    brtc_sctp_free(c);
    brtc_sctp_free(s);
    puts("PASS 0016 80 x 1024 DATA, consecutive TSNs, one SSN, copied bytes, ordered marker");
}

// The socket reports the PPID of the first fragment. A conflicting PPID
// inside the record must not escape as a valid binary message.
static void mixed_ppid(void) {
    uint8_t p[16384], payload[3072] = {0};
    Association *c = brtc_sctp_new(5000, 1), *s = brtc_sctp_new(5000, 0);
    assert(c && s);
    brtc_sctp_input(s, p, take(c, p, 1));
    brtc_sctp_input(c, p, take(s, p, 2));
    brtc_sctp_input(s, p, take(c, p, 10));
    brtc_sctp_input(c, p, take(s, p, 11));
    assert(brtc_sctp_streams(s) == 64 && brtc_sctp_streams(c) == 64);
    assert(brtc_sctp_send(c, 2, 53, payload, sizeof payload));
    for (int i = 0; i < 3; ++i) {
        size_t n = take(c, p, SCTP_DATA);
        if (i == 1) {
            assert(read16(p + 26) == 53);
            p[27] = 51;
            seal(p, n);
        }
        brtc_sctp_input(s, p, n);
    }
    uint16_t sid;
    uint32_t ppid;
    int32_t eor;
    assert(brtc_sctp_read(s, p, sizeof p, &sid, &ppid, &eor) == -3 && eor);
    brtc_sctp_free(c);
    brtc_sctp_free(s);
    puts("PASS 0016 inconsistent PPID in the middle fragment discarded");
}

int main(void) {
    handshake();
    fragments();
    mixed_ppid();
    return 0;
}
