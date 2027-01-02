// Scope 0015. A deterministic clock for the statically linked test process.
// Only the cookie tests move wall time. T1 advances on a separate clock.
#include <assert.h>
#include <stdio.h>
#include <sys/time.h>
#include "../native/sctp.c"

static uint64_t mono = 1000, wall = 1800000000000ULL;
uint64_t streamly_rtc_now(void) { return mono; }
int gettimeofday(struct timeval *tv, void *zone) {
    (void)zone;
    tv->tv_sec = wall / 1000;
    tv->tv_usec = (wall % 1000) * 1000;
    return 0;
}

static size_t take(Association *from, uint8_t *packet, int type) {
    int n = streamly_rtc_sctp_packet(from, packet, 16384);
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
    Association *c = streamly_rtc_sctp_new(65000, 1), *s = streamly_rtc_sctp_new(65000, 0);
    assert(s && c);
    size_t n = take(c, p, 1);
    for (unsigned delay = 200; delay <= 1600; delay *= 2) {
        mono += (delay > 1000 ? 1000 : delay) - 1;
        assert(!streamly_rtc_sctp_packet(c, copy, sizeof copy));
        mono++;
        n = take(c, p, 1);
    }
    streamly_rtc_sctp_input(s, p, n);
    n = take(s, p, 2);
    streamly_rtc_sctp_input(c, p, n);
    n = take(c, p, 10);
    Association *other = streamly_rtc_sctp_new(65000, 0);
    assert(other);
    streamly_rtc_sctp_input(other, p, n);
    assert(!usrsctp_accept(other->listener, NULL, NULL));
    streamly_rtc_sctp_free(other);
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
        streamly_rtc_sctp_input(s, copy, len);
        assert(!usrsctp_accept(s->listener, NULL, NULL));
        while (streamly_rtc_sctp_packet(s, copy, sizeof copy) > 0) assert(copy[12] != 11);
        if (i == 5) wall++;
        if (i == 6) wall -= 60001;
    }
    wall += 60000;
    streamly_rtc_sctp_input(s, p, n);
    n = take(s, p, 11);
    streamly_rtc_sctp_input(c, p, n);
    assert(streamly_rtc_sctp_streams(s) == 64 && streamly_rtc_sctp_streams(c) == 64);
    // T=1 reflects the tag from the server's own outbound packet.
    p[12] = 6;
    p[13] = 1;
    p[4] ^= 1;
    seal(p, 16);
    streamly_rtc_sctp_input(s, p, 16);
    assert(streamly_rtc_sctp_streams(s) == 64);
    p[4] ^= 1;
    seal(p, 16);
    streamly_rtc_sctp_input(s, p, 16);
    assert(streamly_rtc_sctp_streams(s) < 0);
    streamly_rtc_sctp_free(c);
    streamly_rtc_sctp_free(s);
    puts("PASS 0015 T1 200/400/800/1000, CRC, port, tag, length, cookie binding and age, reflected ABORT");
}

// 0016 AC-3. Inspect the DATA chunks emitted by the real provider, including
// the marker that must follow the one SSN shared by all eighty fragments.
static void fragments(void) {
    uint8_t p[16384], payload[81920];
    Association *c = streamly_rtc_sctp_new(5000, 1), *s = streamly_rtc_sctp_new(5000, 0);
    assert(c && s);
    streamly_rtc_sctp_input(s, p, take(c, p, 1));
    streamly_rtc_sctp_input(c, p, take(s, p, 2));
    streamly_rtc_sctp_input(s, p, take(c, p, 10));
    streamly_rtc_sctp_input(c, p, take(s, p, 11));
    assert(streamly_rtc_sctp_streams(s) == 64 && streamly_rtc_sctp_streams(c) == 64);
    memset(payload, 0x7e, sizeof payload);
    assert(streamly_rtc_sctp_send(c, 2, 53, payload, sizeof payload));
    memset(payload, 0, sizeof payload);
    assert(streamly_rtc_sctp_send(c, 2, 51, (const uint8_t *)"end", 3));
    unsigned chunks = 0;
    uint32_t previous = 0;
    for (int t = 0; t < 2000 && chunks < 81; ++t) {
        ++mono;
        int n;
        while ((n = streamly_rtc_sctp_packet(c, p, sizeof p)) > 0) {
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
            streamly_rtc_sctp_input(s, p, n);
        }
        assert(n == 0);
        while ((n = streamly_rtc_sctp_packet(s, p, sizeof p)) > 0) streamly_rtc_sctp_input(c, p, n);
        assert(n == 0);
    }
    assert(chunks == 81);
    // Hold SACKs in the reverse direction. With one slot left, the two
    // fragments must be rejected together and a single fragment must fit.
    for (unsigned i = 0; i < 511; ++i) assert(streamly_rtc_sctp_send(s, 4, 53, payload, 1));
    assert(!streamly_rtc_sctp_send(s, 4, 53, payload, 1025));
    assert(streamly_rtc_sctp_send(s, 4, 53, payload, 1024));
    assert(!streamly_rtc_sctp_send(s, 4, 53, payload, 1));
    streamly_rtc_sctp_free(c);
    streamly_rtc_sctp_free(s);
    puts("PASS 0016 80 x 1024 DATA, consecutive TSNs, one SSN, copied bytes, ordered marker");
}

// The socket reports the PPID of the first fragment. A conflicting PPID
// inside the record must not escape as a valid binary message.
static void mixed_ppid(void) {
    uint8_t p[16384], payload[3072] = {0};
    Association *c = streamly_rtc_sctp_new(5000, 1), *s = streamly_rtc_sctp_new(5000, 0);
    assert(c && s);
    streamly_rtc_sctp_input(s, p, take(c, p, 1));
    streamly_rtc_sctp_input(c, p, take(s, p, 2));
    streamly_rtc_sctp_input(s, p, take(c, p, 10));
    streamly_rtc_sctp_input(c, p, take(s, p, 11));
    assert(streamly_rtc_sctp_streams(s) == 64 && streamly_rtc_sctp_streams(c) == 64);
    assert(streamly_rtc_sctp_send(c, 2, 53, payload, sizeof payload));
    for (int i = 0; i < 3; ++i) {
        size_t n = take(c, p, SCTP_DATA);
        if (i == 1) {
            assert(read16(p + 26) == 53);
            p[27] = 51;
            seal(p, n);
        }
        streamly_rtc_sctp_input(s, p, n);
    }
    uint16_t sid;
    uint32_t ppid;
    int32_t eor;
    assert(streamly_rtc_sctp_read(s, p, sizeof p, &sid, &ppid, &eor) == -3 && eor);
    streamly_rtc_sctp_free(c);
    streamly_rtc_sctp_free(s);
    puts("PASS 0016 inconsistent PPID in the middle fragment discarded");
}

// Exercise the actual packet boundary with a deterministic monotonic clock.
// Tags and TSNs come from the negotiated handshake, never from private state.
typedef struct {
    Association *c, *s;
    uint32_t first, tag, peer;
} Pair;

static Pair connect_pair(void) {
    Pair x = { .c = streamly_rtc_sctp_new(5000, 1), .s = streamly_rtc_sctp_new(5000, 0) };
    uint8_t p[16384];
    assert(x.c && x.s);
    size_t n = take(x.c, p, 1);
    x.first = read32(p + 28);
    x.tag = read32(p + 16);
    assert(read32(p + 20) == 262144);
    streamly_rtc_sctp_input(x.s, p, n);
    n = take(x.s, p, 2);
    x.peer = read32(p + 16);
    assert(read32(p + 20) == 262144);
    streamly_rtc_sctp_input(x.c, p, n);
    streamly_rtc_sctp_input(x.s, p, take(x.c, p, 10));
    streamly_rtc_sctp_input(x.c, p, take(x.s, p, 11));
    assert(streamly_rtc_sctp_streams(x.c) == 64 && streamly_rtc_sctp_streams(x.s) == 64);
    return x;
}

static void release_pair(Pair x) {
    streamly_rtc_sctp_free(x.c);
    streamly_rtc_sctp_free(x.s);
}

static void wire16(uint8_t *p, uint16_t v) {
    p[0] = v >> 8;
    p[1] = v;
}

static void wire32(uint8_t *p, uint32_t v) {
    wire16(p, v >> 16);
    wire16(p + 2, v);
}

static void inject(Pair x, int type, unsigned offset, unsigned sid, unsigned ssn,
                   unsigned flags, uint8_t byte) {
    uint8_t p[32] = {0};
    int data = type == SCTP_DATA;
    wire16(p, 5000);
    wire16(p + 2, 5000);
    wire32(p + 4, x.peer);
    p[12] = type;
    p[13] = flags;
    wire16(p + 14, data ? 17 : 12);
    wire32(p + 16, x.first + offset);
    wire16(p + 20, sid);
    wire16(p + 22, ssn);
    wire32(p + 24, 53);
    p[28] = byte;
    seal(p, data ? 32 : 24);
    streamly_rtc_sctp_input(x.s, p, data ? 32 : 24);
}

static void expect_record(Association *s, unsigned stream, const char *bytes) {
    uint8_t buf[128];
    uint16_t sid;
    uint32_t ppid;
    int32_t eor;
    int n = streamly_rtc_sctp_read(s, buf, sizeof buf, &sid, &ppid, &eor);
    if (!bytes) assert(n == 0);
    else assert(n == (int)strlen(bytes) && eor && sid == stream && ppid == 53 &&
                !memcmp(buf, bytes, n));
}

static void delivery_order(void) {
    Pair x = connect_pair();
    uint8_t p[16384];
    streamly_rtc_sctp_interactive(x.s, 2);
    streamly_rtc_sctp_interactive(x.s, 4);
    inject(x, SCTP_DATA, 2, 2, 1, 3, 'b');
    take(x.s, p, 3);
    assert(read32(p + 16) == x.first - 1 && read32(p + 20) == 262143);
    expect_record(x.s, 0, NULL);
    inject(x, SCTP_DATA, 1, 2, 0, 3, 'a');
    expect_record(x.s, 2, "a");
    expect_record(x.s, 2, "b");
    take(x.s, p, 3);
    assert(read32(p + 16) == x.first - 1);
    inject(x, SCTP_DATA, 0, 4, 0, 3, 'm');
    take(x.s, p, 3);
    assert(read32(p + 16) == x.first + 2);
    inject(x, SCTP_DATA, 1, 2, 0, 3, 'a');
    take(x.s, p, 3);
    expect_record(x.s, 4, "m");
    expect_record(x.s, 0, NULL);
    inject(x, SCTP_DATA, 3, 2, 2, 3, 'c');
    take(x.s, p, 3);
    expect_record(x.s, 2, "c");
    release_pair(x);

    x = connect_pair();
    inject(x, SCTP_DATA, 0, 6, 0, 3, 'a');
    mono += 19;
    assert(!streamly_rtc_sctp_packet(x.s, p, sizeof p));
    mono++;
    take(x.s, p, 3);
    inject(x, SCTP_DATA, 1, 6, 1, 3, 'b');
    inject(x, SCTP_DATA, 2, 6, 2, 3, 'c');
    take(x.s, p, 3);
    assert(read32(p + 16) == x.first + 2);
    release_pair(x);
    puts("PASS 0017 input before mouse, duplicate suppression, immediate and delayed SACK");
}

static void abandon(void) {
    Pair x = connect_pair();
    inject(x, SCTP_DATA, 1, 2, 0, 2, 'a');
    inject(x, SCTP_DATA, 2, 2, 0, 1, 'b');
    inject(x, SCTP_FORWARD_CUM_TSN, 2, 64, 0, 0, 0);
    expect_record(x.s, 0, NULL);
    inject(x, SCTP_FORWARD_CUM_TSN, 2, 4, 0, 0, 0);
    expect_record(x.s, 2, "ab");
    inject(x, SCTP_FORWARD_CUM_TSN, 2, 4, 0, 0, 0);
    inject(x, SCTP_DATA, 3, 4, 1, 2, 'x');
    inject(x, SCTP_DATA, 5, 4, 2, 3, 'y');
    expect_record(x.s, 0, NULL);
    inject(x, SCTP_FORWARD_CUM_TSN, 4, 4, 1, 0, 0);
    expect_record(x.s, 4, "y");
    inject(x, SCTP_FORWARD_CUM_TSN, 4, 4, 1, 0, 0);
    expect_record(x.s, 0, NULL);
    release_pair(x);
    // The new cumulative TSN covers SSN 1 too, but only SSN 0 was
    // abandoned. Preserve SSN 1 whether it occupies one slot or two.
    for (unsigned end = 1; end <= 2; ++end) {
        x = connect_pair();
        inject(x, SCTP_DATA, 1, 2, 1, end == 1 ? 3 : 2, 'b');
        if (end == 2) inject(x, SCTP_DATA, 2, 2, 1, 1, 'c');
        expect_record(x.s, 0, NULL);
        inject(x, SCTP_FORWARD_CUM_TSN, end, 2, 0, 0, 0);
        expect_record(x.s, 2, end == 1 ? "b" : "bc");
        inject(x, SCTP_FORWARD_CUM_TSN, end, 2, 0, 0, 0);
        inject(x, SCTP_DATA, end + 1, 2, 2, 3, 'd');
        expect_record(x.s, 2, "d");
        expect_record(x.s, 0, NULL);
        release_pair(x);
    }
    // Jump beyond the last saved slot. The missing suffix invalidates
    // the start fragment even when the skipped stream is different.
    x = connect_pair();
    inject(x, SCTP_DATA, 127, 2, 0, 2, 'a');
    inject(x, SCTP_FORWARD_CUM_TSN, 128, 4, 0, 0, 0);
    inject(x, SCTP_DATA, 129, 2, 0, 1, 'c');
    expect_record(x.s, 0, NULL);
    release_pair(x);
    puts("PASS 0017 FORWARD-TSN keeps complete records, discards broken assembly, ignores replay");
}

static void acknowledge(Pair x, uint32_t cum, unsigned window, unsigned lo, unsigned hi) {
    uint8_t p[32] = {0};
    wire16(p, 5000);
    wire16(p + 2, 5000);
    wire32(p + 4, x.tag);
    p[12] = 3;
    wire16(p + 14, lo ? 20 : 16);
    wire32(p + 16, cum);
    wire32(p + 20, window);
    wire16(p + 24, !!lo);
    wire16(p + 28, lo);
    wire16(p + 30, hi);
    seal(p, lo ? 32 : 28);
    streamly_rtc_sctp_input(x.c, p, lo ? 32 : 28);
}

static void probe_window(void) {
    Pair x = connect_pair();
    uint8_t p[16384];
    assert(streamly_rtc_sctp_send(x.c, 2, 53, (const uint8_t *)"a", 1));
    streamly_rtc_sctp_input(x.s, p, take(x.c, p, 0));
    expect_record(x.s, 2, "a");
    acknowledge(x, x.first, 0, 0, 0);
    assert(streamly_rtc_sctp_send(x.c, 2, 53, (const uint8_t *)"b", 1));
    assert(streamly_rtc_sctp_send(x.c, 2, 53, (const uint8_t *)"c", 1));
    for (unsigned i = 0; i < 5; ++i) {
        size_t n = take(x.c, p, 0);
        assert(read32(p + 16) == x.first + 1 && read16(p + 22) == 1);
        streamly_rtc_sctp_input(x.s, p, n);
        if (i < 4) mono += (i == 3 ? 1000 : 200u << i) - 1;
        assert(!streamly_rtc_sctp_packet(x.c, p, sizeof p));
        mono++;
    }
    acknowledge(x, x.first + 1, 262144, 0, 0);
    streamly_rtc_sctp_input(x.s, p, take(x.c, p, 0));
    expect_record(x.s, 2, "b");
    expect_record(x.s, 2, "c");
    expect_record(x.s, 0, NULL);
    release_pair(x);
    puts("PASS 0017 one zero-window probe across T3 200/400/800/1000 ms and ordered restart");
}

// A gap ACK removes one KiB. Retract it twice with the third TSN still
// acknowledged. A 3 KiB window must now admit exactly one more fragment.
static void reneging(void) {
    Pair x = connect_pair();
    uint8_t p[16384], data[6144] = {0};
    assert(streamly_rtc_sctp_send(x.c, 2, 53, data, 3072));
    for (unsigned i = 0; i < 3; ++i) take(x.c, p, 0);
    acknowledge(x, x.first - 1, 3072, 2, 3);
    acknowledge(x, x.first - 1, 3072, 3, 3);
    acknowledge(x, x.first - 1, 3072, 3, 3);
    assert(streamly_rtc_sctp_send(x.c, 2, 53, data, sizeof data));
    unsigned fresh = 0;
    while (streamly_rtc_sctp_packet(x.c, p, sizeof p) > 0) {
        assert(p[12] == 0);
        if (read32(p + 16) - x.first >= 3) ++fresh;
    }
    assert(fresh == 1);
    acknowledge(x, x.first + 9, 262144, 0, 0);
    acknowledge(x, x.first - 1, 262144, 1, 9);
    assert(!streamly_rtc_sctp_packet(x.c, p, sizeof p));
    release_pair(x);
    puts("PASS 0017 gap withdrawal restores exactly 1024 bytes, future ACK ignored");
}

static void transfer(unsigned count) {
    Pair x = connect_pair();
    static uint8_t data[262144], result[262144];
    uint8_t p[16384], held[16384];
    size_t bytes = count * 1024, saved = 0;
    unsigned next = 0, retries = 0;
    for (size_t i = 0; i < bytes; ++i) data[i] = (uint8_t)(i ^ (i >> 10));
    assert(streamly_rtc_sctp_send(x.c, 2, 53, data, bytes));
    assert(streamly_rtc_sctp_send(x.c, 2, 51, (const uint8_t *)"end", 3));
    uint64_t start = mono;
    // Pump one DATA per step so a new selective ACK reaches the sender
    // before the next fragment. No T3 can expire during fast recovery.
    for (unsigned i = 0; i < 1000 && next < count; ++i) {
        int n = streamly_rtc_sctp_packet(x.c, p, sizeof p);
        if (n == 0) { mono++; continue; }
        assert(n == 1052 && p[12] == 0);
        unsigned index = read32(p + 16) - x.first;
        if (index == next) {
            next++;
            if (count == 80 && index == 1) continue;
            if (count == 256 && index % 16 == 3) {
                memcpy(held, p, n);
                saved = n;
                continue;
            }
        } else {
            assert(count == 80 && index == 1 && mono - start < 200);
            retries++;
        }
        streamly_rtc_sctp_input(x.s, p, n);
        if (saved) {
            streamly_rtc_sctp_input(x.s, held, saved);
            saved = 0;
        }
        while ((n = streamly_rtc_sctp_packet(x.s, p, sizeof p)) > 0) {
            assert(p[12] == 3);
            streamly_rtc_sctp_input(x.c, p, n);
        }
    }
    assert(next == count && !saved && retries == (count == 80));
    mono += 20;
    int n;
    while ((n = streamly_rtc_sctp_packet(x.s, p, sizeof p)) > 0) streamly_rtc_sctp_input(x.c, p, n);
    if (count == 256) {
        assert(read32(p + 20) == 0);
    }
    uint16_t sid;
    uint32_t ppid;
    int32_t eor = 0;
    size_t used = 0;
    while (!eor) {
        n = streamly_rtc_sctp_read(x.s, result + used, sizeof result - used, &sid, &ppid, &eor);
        assert(n > 0 && sid == 2 && ppid == 53);
        used += n;
    }
    assert(used == bytes && !memcmp(data, result, bytes));
    if (count == 256) {
        take(x.s, p, 3);
        assert(read32(p + 20) == 262144);
        streamly_rtc_sctp_input(x.c, p, read16(p + 14) + 12);
    }
    size_t len = take(x.c, p, 0);
    assert(read32(p + 16) == x.first + count && read16(p + 22) == 1);
    streamly_rtc_sctp_input(x.s, p, len);
    streamly_rtc_sctp_input(x.s, p, len);
    assert(streamly_rtc_sctp_read(x.s, result, sizeof result, &sid, &ppid, &eor) == 3 &&
           ppid == 51 && eor && !memcmp(result, "end", 3));
    expect_record(x.s, 0, NULL);
    release_pair(x);
    printf("PASS 0017 %u KiB, %u fast retransmission, exact payload and one marker\n", count, retries);
}

// Advance by less than a serial half range per control packet. The third
// packet positions both counters immediately before wrap.
static void serial_wrap(void) {
    Pair x = connect_pair();
    uint32_t step = (uint32_t)(UINT32_MAX - 1 - (x.first - 1)) / 3;
    if (!step) step = 0x60000000; // Take a full turn when already near the target.
    uint32_t cum = x.first - 1;
    for (int i = 0; i < 3; i++) {
        cum = i == 2 ? UINT32_MAX - 1 : cum + step;
        inject(x, SCTP_FORWARD_CUM_TSN, cum - x.first, 2,
               i == 0 ? 22000 : i == 1 ? 44000 : 65534, 0, 0);
    }
    inject(x, SCTP_DATA, 0 - x.first, 2, 0, 3, 'b');
    expect_record(x.s, 0, NULL);
    inject(x, SCTP_DATA, UINT32_MAX - x.first, 2, 65535, 3, 'a');
    expect_record(x.s, 2, "a");
    expect_record(x.s, 2, "b");
    inject(x, SCTP_DATA, UINT32_MAX - x.first, 2, 65535, 3, 'a');
    expect_record(x.s, 0, NULL);
    release_pair(x);
    puts("PASS 0017 TSN and SSN wrap, ordered delivery once");
}

// Fill the initial 64 KiB window, then signal 63 holes. Only the first
// eight may be replayed on the third indication. T3 has a separate budget.
static void recovery_limits(void) {
    Pair x = connect_pair();
    static uint8_t data[65536];
    uint8_t p[16384];
    assert(streamly_rtc_sctp_send(x.c, 2, 53, data, sizeof data));
    assert(streamly_rtc_sctp_send(x.c, 2, 51, (const uint8_t *)"x", 1));
    uint8_t before[16384];
    int size = streamly_rtc_sctp_prepare(x.c, before, sizeof before);
    assert(size == 1052);
    mono += 201;
    assert(streamly_rtc_sctp_prepare(x.c, p, sizeof p) == size && !memcmp(before, p, size));
    for (unsigned i = 0; i < 64; i++) {
        take(x.c, p, 0);
        assert(read32(p + 16) == x.first + i);
    }
    assert(!streamly_rtc_sctp_packet(x.c, p, sizeof p));
    for (unsigned i = 1; i <= 3; i++) {
        acknowledge(x, x.first - 1, 0, 64, 64);
        if (i < 3) assert(!streamly_rtc_sctp_packet(x.c, p, sizeof p));
    }
    for (unsigned i = 0; i < 8; i++) {
        take(x.c, p, 0);
        assert(read32(p + 16) == x.first + i);
    }
    assert(!streamly_rtc_sctp_packet(x.c, p, sizeof p));
    mono += 200;
    for (unsigned i = 0; i < 16; i++) {
        take(x.c, p, 0);
        assert(read32(p + 16) == x.first + i);
    }
    assert(!streamly_rtc_sctp_packet(x.c, p, sizeof p));
    release_pair(x);
    puts("PASS 0017 initial 64 KiB window, fast retransmit limit 8, T3 limit 16");
}

int main(void) {
    handshake();
    fragments();
    mixed_ppid();
    delivery_order();
    abandon();
    serial_wrap();
    probe_window();
    reneging();
    recovery_limits();
    transfer(80);
    transfer(256);
    return 0;
}
