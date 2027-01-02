// usrsctp owns association control. The bounded DATA windows below use
// the same tags and initial TSNs, with one recovery clock per association.
// No UDP encapsulation, timer thread, or callback into Blood. AF_CONN
// addresses are non-reused tokens so a late output cannot touch freed state.
#include "platform.h"
#include <errno.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#if defined(_WIN32) && !defined(_MSC_VER)
#define SCTP_STDINT_INCLUDE <stdint.h>
#endif
#include <usrsctp.h>

extern uint64_t streamly_rtc_now(void);

enum { DATA_BYTES = 1024, DATA_SLOTS = 512, GAP_SLOTS = 128, RX_CAPACITY = 262144 };

typedef struct Fragment {
    uint32_t ppid, record_size;
    uint16_t sid, ssn, size;
    uint8_t flags, gap_ack, misses;
    uint8_t data[DATA_BYTES];
} Fragment;

typedef struct Message {
    struct Message *next;
    uint32_t ppid;
    uint16_t sid, ssn;
    uint8_t flags, invalid;
    size_t size, offset;
    uint8_t *data;
} Message;

typedef struct Slot {
    uint32_t tsn;
    int present;
    Message *message; // NULL on a present slot means already delivered.
} Slot;

typedef struct Packet {
    struct Packet *next;
    size_t len;
    uint8_t data[];
} Packet;

typedef struct Association {
    struct Association *next;
    struct socket *listener, *socket;
    Packet *head, *tail;
    size_t queued;
    void *token;
    uint16_t port;
    uint64_t resetting, interactive;
    uint32_t local_tag, peer_tag, local_initial, peer_initial;
    int established, forward, prepared_data;
    unsigned stream_count;

    // Half open TSN intervals [base, sent) and [sent, next_tsn).
    uint32_t base, sent, next_tsn, peer_rwnd, flight_bytes, cwnd, ssthresh;
    uint64_t t3;
    unsigned rto_ms;
    uint16_t outgoing[64];
    Fragment tx[DATA_SLOTS];

    uint32_t cumulative, rx_bytes;
    uint16_t incoming[64];
    Slot gaps[GAP_SLOTS];
    Message *assembly, *ready, *last;
    uint64_t sack_due;
    unsigned pending_ack;
} Association;

static StreamlyRtcMutex lock = STREAMLY_RTC_MUTEX_INIT;
static Association *all;
static uintptr_t token;
static uint64_t last_ms;

static void advance_timers(void) {
    uint64_t now = streamly_rtc_now();
    if (now <= last_ms) return;
    uint64_t elapsed = now - last_ms;
    last_ms = now;
    usrsctp_handle_timers(elapsed > 60000 ? 60000 : (uint32_t)elapsed);
}

static unsigned read16(const uint8_t *p) {
    return ((unsigned)p[0] << 8) | p[1];
}

static uint32_t read32(const uint8_t *p) {
    return ((uint32_t)read16(p) << 16) | read16(p + 2);
}

static void write16(uint8_t *p, unsigned value) {
    p[0] = (uint8_t)(value >> 8);
    p[1] = (uint8_t)value;
}

static void write32(uint8_t *p, uint32_t value) {
    write16(p, value >> 16);
    write16(p + 2, value);
}

static void checksum(uint8_t *data, size_t n) {
    memset(data + 8, 0, 4);
    uint32_t crc = usrsctp_crc32c(data, n);
    memcpy(data + 8, &crc, 4);
}

// usrsctp owns the cookie exchange, heartbeat, shutdown and stream reset.
// Translate the last assigned TSN at the boundary of its idle DATA queues.
// A reset which still has missing DATA must wait for the peer's retry.
static int translate_control(Association *a, uint8_t *d, unsigned len, int inbound) {
    if (d[0] == SCTP_SHUTDOWN && len == 8) {
        write32(d + 4, inbound ? a->local_initial - 1 : a->cumulative);
    }
    if (d[0] != SCTP_STREAM_RESET) return 1;
    for (unsigned pos = 4; pos < len;) {
        if (len - pos < 4) return 0;
        uint8_t *param = d + pos;
        unsigned size = read16(param + 2);
        if (size < 4 || size > len - pos) return 0;
        if (read16(param) == 13) { // Outgoing SSN Reset Request
            if (size < 16 || (size & 1)) return 0;
            if (inbound && (int32_t)(read32(param + 12) - a->cumulative) > 0) return 0;
            write32(param + 12, inbound ? a->peer_initial - 1 : a->next_tsn - 1);
        }
        pos += (size + 3u) & ~3u;
    }
    return 1;
}

static int supports_forward(const uint8_t *init, unsigned len) {
    for (unsigned pos = 20; pos + 4 <= len;) {
        unsigned type = read16(init + pos), size = read16(init + pos + 2);
        if (size < 4 || size > len - pos) break;
        if ((type == 0xc000 && size == 4) || (type == 0x8008 &&
            memchr(init + pos + 4, SCTP_FORWARD_CUM_TSN, size - 4))) return 1;
        pos += (size + 3u) & ~3u;
    }
    return 0;
}

static int output(void *addr, void *buf, size_t n, uint8_t tos, uint8_t df) {
    (void)tos;
    (void)df;
    Association *a = all;
    while (a && a->token != addr) a = a->next;
    if (!a || n > 16384 || a->queued + n > 524288) return ENOBUFS;
    Packet *p = malloc(sizeof(*p) + n);
    if (!p) return ENOBUFS;
    p->next = NULL;
    p->len = n;
    memcpy(p->data, buf, n);
    if (a->tail) a->tail->next = p;
    else a->head = p;
    a->tail = p;
    a->queued += n;
    for (size_t pos = 12; pos + 4 <= n;) {
        uint8_t *d = p->data + pos;
        unsigned len = read16(d + 2);
        if (len < 4 || len > n - pos) break;
        if (!a->established && len >= 20 &&
            (d[0] == SCTP_INITIATION || d[0] == SCTP_INITIATION_ACK)) {
            a->local_tag = read32(d + 4);
            a->local_initial = read32(d + 16);
            a->base = a->sent = a->next_tsn = a->local_initial;
            if (read32(d + 8) != RX_CAPACITY) {
                write32(d + 8, RX_CAPACITY);
                checksum(p->data, n);
            }
        }
        if (d[0] == SCTP_STREAM_RESET || d[0] == SCTP_SHUTDOWN) {
            translate_control(a, d, len, 0);
            checksum(p->data, n);
        }
        pos += (len + 3u) & ~3u;
    }
    return 0;
}

static void release_message(Message *m) {
    if (!m) return;
    free(m->data);
    free(m);
}

static void dispose(Association *a) {
    Association **link = &all;
    while (*link != a) link = &(*link)->next;
    *link = a->next;
    if (a->listener) usrsctp_close(a->listener);
    if (a->socket) usrsctp_close(a->socket);
    usrsctp_deregister_address(a->token);
    while (a->head) {
        Packet *p = a->head;
        a->head = p->next;
        free(p);
    }
    release_message(a->assembly);
    for (unsigned i = 0; i < GAP_SLOTS; i++) release_message(a->gaps[i].message);
    while (a->ready) {
        Message *m = a->ready;
        a->ready = m->next;
        release_message(m);
    }
    free(a);
}

void streamly_rtc_sctp_free(Association *a) {
    if (!a) return;
    streamly_rtc_lock(&lock);
    dispose(a);
    streamly_rtc_unlock(&lock);
}

static int configure(struct socket *s) {
    int capacity = RX_CAPACITY;
    struct linger abortive = {1, 0};
    struct sctp_event event = {.se_type = SCTP_STREAM_RESET_EVENT, .se_on = 1};
    return usrsctp_set_non_blocking(s, 1) == 0 &&
        usrsctp_setsockopt(s, SOL_SOCKET, SO_RCVBUF, &capacity, sizeof(capacity)) == 0 &&
        usrsctp_setsockopt(s, SOL_SOCKET, SO_LINGER, &abortive, sizeof(abortive)) == 0 &&
        usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_EVENT, &event, sizeof(event)) == 0;
}

static int set_rto(struct socket *s, uint32_t maximum) {
    struct sctp_rtoinfo rto = {.srto_initial = 200, .srto_min = 200, .srto_max = maximum};
    return usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_RTOINFO, &rto, sizeof(rto));
}

Association *streamly_rtc_sctp_new(uint16_t port, int32_t client) {
    if (!port) return NULL;
    Association *a = calloc(1, sizeof(*a));
    if (!a) return NULL;
    streamly_rtc_lock(&lock);
    if (!token) {
        usrsctp_init_nothreads(0, output, NULL);
        usrsctp_sysctl_set_sctp_ecn_enable(0);
        last_ms = streamly_rtc_now();
    }
    // Do not charge idle time before this association to its first T1.
    advance_timers();
    a->next = all;
    all = a;
    a->port = port;
    a->cwnd = 65536;
    a->ssthresh = RX_CAPACITY;
    a->rto_ms = 200;
    a->token = (void *)++token;
    usrsctp_register_address(a->token);
    struct sockaddr_conn addr = {
        .sconn_family = AF_CONN, .sconn_port = htons(port), .sconn_addr = a->token
    };
#ifdef __APPLE__
    addr.sconn_len = sizeof(addr);
#endif
    struct sctp_initmsg init = {.sinit_num_ostreams = 64, .sinit_max_instreams = 64,
                                .sinit_max_init_timeo = 1000};
    struct sctp_assocparams params = {.sasoc_cookie_life = 60000};
    struct sctp_assoc_value reset = {.assoc_value = SCTP_ENABLE_RESET_STREAM_REQ};
    // AF_CONN adds the common SCTP header. This MTU includes the DATA header.
    struct sctp_paddrparams path = {.spp_flags = SPP_PMTUD_DISABLE, .spp_pathmtu = 16 + DATA_BYTES};
    path.spp_address.ss_family = AF_CONN;
    struct socket *s = usrsctp_socket(AF_CONN, SOCK_STREAM, IPPROTO_SCTP, NULL, NULL, 0, NULL);
    a->socket = s;
    if (!s || !configure(s) ||
        usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_INITMSG, &init, sizeof(init)) ||
        set_rto(s, 1000) ||
        usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_ASSOCINFO, &params, sizeof(params)) ||
        usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_ENABLE_STREAM_RESET, &reset, sizeof(reset)) ||
        usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_PEER_ADDR_PARAMS, &path, sizeof(path)) ||
        usrsctp_bind(s, (struct sockaddr *)&addr, sizeof(addr))) goto fail;
    if (client) {
        if (usrsctp_connect(s, (struct sockaddr *)&addr, sizeof(addr)) && errno != EINPROGRESS)
            goto fail;
    } else {
        if (usrsctp_listen(s, 1)) goto fail;
        a->listener = s;
        a->socket = NULL;
    }
    streamly_rtc_unlock(&lock);
    return a;
fail:
    dispose(a);
    streamly_rtc_unlock(&lock);
    return NULL;
}

// Validate the entire record before the provider can act on an early chunk.
// usrsctp checks CRC-32C, the verification tag (including reflected ABORT)
// and the signed cookie with its endpoint secret and issuance time.
static int framed(const uint8_t *data, size_t n, uint16_t port) {
    if (n < 16 || read16(data) != port || read16(data + 2) != port) return 0;
    for (size_t pos = 12; pos < n;) {
        if (n - pos < 4) return 0;
        unsigned len = read16(data + pos + 2);
        unsigned padded = (len + 3u) & ~3u;
        if (len < 4 || padded > n - pos) return 0;
        switch (data[pos]) {
        case SCTP_INITIATION:
        case SCTP_INITIATION_ACK:
            if (len < 20 || pos != 12 || padded != n - pos) return 0;
            break;
        case SCTP_DATA:
            if (len <= 16 || read16(data + pos + 8) >= 64) return 0;
            break;
        case SCTP_COOKIE_ACK:
        case SCTP_SHUTDOWN_ACK:
        case SCTP_SHUTDOWN_COMPLETE:
            if (len != 4) return 0;
            break;
        case SCTP_SHUTDOWN:
            if (len != 8) return 0;
            break;
        case SCTP_SELECTIVE_ACK:
            if (len < 16 || len != 16 + 4 * (read16(data + pos + 12) + read16(data + pos + 14)))
                return 0;
            break;
        case SCTP_FORWARD_CUM_TSN:
            if (len < 8 || len != padded) return 0;
            break;
        }
        pos += padded;
    }
    return 1;
}

static size_t header(Association *a, uint8_t *p, unsigned type, unsigned len) {
    size_t n = 12 + ((len + 3u) & ~3u);
    memset(p, 0, 16);
    memset(p + 12 + len, 0, n - 12 - len);
    write16(p, a->port);
    write16(p + 2, a->port);
    write32(p + 4, a->peer_tag);
    p[12] = (uint8_t)type;
    write16(p + 14, len);
    return n;
}

static int transmit(Association *a, uint32_t tsn, uint8_t *out, size_t cap) {
    Fragment *f = &a->tx[tsn % DATA_SLOTS];
    if (cap < 28u + ((f->size + 3u) & ~3u)) return -1;
    size_t n = header(a, out, SCTP_DATA, 16 + f->size);
    out[13] = f->flags;
    write32(out + 16, tsn);
    write16(out + 20, f->sid);
    write16(out + 22, f->ssn);
    write32(out + 24, f->ppid);
    memcpy(out + 28, f->data, f->size);
    checksum(out, n);
    return (int)n;
}

static void replay(Association *a, uint32_t tsn) {
    uint8_t packet[28 + DATA_BYTES];
    int n = transmit(a, tsn, packet, sizeof packet);
    output(a->token, packet, (size_t)n, 0, 0);
}

// Preparing a DATA chunk is repeatable until DTLS accepts the record.
static int send_next(Association *a, uint8_t *out, size_t cap) {
    if (a->sent == a->next_tsn || !a->established) return 0;
    Fragment *f = &a->tx[a->sent % DATA_SLOTS];
    uint32_t limit = a->peer_rwnd < a->cwnd ? a->peer_rwnd : a->cwnd;
    // A closed or subfragment window permits one probe on an idle path.
    if (a->flight_bytes && a->flight_bytes + f->size > limit) return 0;
    return transmit(a, a->sent, out, cap);
}

static void handle_sack(Association *a, const uint8_t *d) {
    uint32_t cum = read32(d + 4), advanced = cum + 1 - a->base;
    unsigned blocks = read16(d + 12), high = 0;
    // Serial subtraction rejects both stale and unsent TSNs, even at wrap.
    if (advanced > a->sent - a->base) return;
    for (unsigned i = 0; i < blocks; i++) {
        unsigned start = read16(d + 16 + i * 4), end = read16(d + 18 + i * 4);
        if (start <= high || end < start || end > a->sent - (cum + 1)) return;
        high = end;
    }
    a->peer_rwnd = read32(d + 8);
    unsigned progress = 0, block = 0, budget = 8;
    for (uint32_t t = a->base; t != a->sent; t++) {
        Fragment *f = &a->tx[t % DATA_SLOTS];
        if (t - a->base < advanced) {
            if (!f->gap_ack) progress += f->size;
            continue;
        }
        unsigned offset = t - cum;
        while (block < blocks && read16(d + 18 + block * 4) < offset) block++;
        int ack = block < blocks && read16(d + 16 + block * 4) <= offset;
        if (ack && !f->gap_ack) progress += f->size;
        f->gap_ack = ack;
        if (ack) f->misses = 0;
        else if (offset < high && f->misses < 3) f->misses++;
        if (f->misses == 3 && budget) {
            replay(a, t);
            f->misses++;
            budget--;
        }
    }
    a->base += advanced;
    // Recompute from retained slots so repeated gap reports or withdrawals
    // cannot charge a TSN twice. Selectively acknowledged bytes stay owned.
    a->flight_bytes = 0;
    for (uint32_t t = a->base; t != a->sent; t++) {
        Fragment *f = &a->tx[t % DATA_SLOTS];
        if (!f->gap_ack) a->flight_bytes += f->size;
    }
    if (progress) {
        a->cwnd += a->cwnd < a->ssthresh ? progress : DATA_BYTES;
        if (a->cwnd > RX_CAPACITY) a->cwnd = RX_CAPACITY;
    }
    if (advanced || !a->flight_bytes) a->rto_ms = 200;
    if (!a->flight_bytes) a->t3 = 0;
    else if (advanced || !a->t3) a->t3 = streamly_rtc_now() + a->rto_ms;
}

static void timeout(Association *a, uint64_t now) {
    a->ssthresh = a->cwnd / 2;
    if (a->ssthresh < 4096) a->ssthresh = 4096;
    a->cwnd = 4096;
    unsigned budget = 16;
    for (uint32_t t = a->base; t != a->sent && budget; t++) {
        Fragment *f = &a->tx[t % DATA_SLOTS];
        if (!f->gap_ack) {
            replay(a, t);
            f->misses = 0;
            budget--;
        }
    }
    a->rto_ms = a->rto_ms < 500 ? 2 * a->rto_ms : 1000;
    a->t3 = now + a->rto_ms;
}

static Slot *stored(Association *a, uint32_t tsn) {
    Slot *slot = &a->gaps[tsn % GAP_SLOTS];
    return slot->present && slot->tsn == tsn ? slot : NULL;
}

static void send_sack(Association *a) {
    uint8_t packet[28 + 4 * (GAP_SLOTS / 2)];
    unsigned blocks = 0;
    for (unsigned i = 1; i <= GAP_SLOTS;) {
        if (!stored(a, a->cumulative + i)) {
            i++;
            continue;
        }
        unsigned start = i++;
        while (i <= GAP_SLOTS && stored(a, a->cumulative + i)) i++;
        write16(packet + 28 + blocks * 4, start);
        write16(packet + 30 + blocks * 4, i - 1);
        blocks++;
    }
    size_t n = header(a, packet, SCTP_SELECTIVE_ACK, 16 + blocks * 4);
    write32(packet + 16, a->cumulative);
    write32(packet + 20, RX_CAPACITY - a->rx_bytes);
    write16(packet + 24, blocks);
    write16(packet + 26, 0);
    checksum(packet, n);
    if (output(a->token, packet, n, 0, 0)) {
        a->sack_due = streamly_rtc_now() + 1;
        return;
    }
    a->sack_due = a->pending_ack = 0;
}

static void discard(Association *a, Message *m) {
    if (!m) return;
    a->rx_bytes -= (uint32_t)m->size;
    release_message(m);
}

static void deliver(Association *a, Message *m) {
    if (!(m->flags & 4)) a->incoming[m->sid]++;
    if (a->last) a->last->next = m;
    else a->ready = m;
    a->last = m;
}

// The lowest TSN always enters assembly directly. Only holes use the ring.
// A whole record can move to the application queue without copying its data.
static void assemble(Association *a, Message *m) {
    if (m->flags & 2) {
        discard(a, a->assembly);
        a->assembly = NULL;
        if (!(m->flags & 4) && m->ssn != a->incoming[m->sid]) {
            discard(a, m);
            return;
        }
        a->assembly = m;
    } else {
        Message *part = a->assembly;
        if (!part) {
            discard(a, m);
            return;
        }
        if (m->sid != part->sid || m->ppid != part->ppid || m->ssn != part->ssn ||
            ((m->flags ^ part->flags) & 4)) part->invalid = 1;
        if (!part->invalid) {
            uint8_t *p = realloc(part->data, part->size + m->size);
            if (!p) part->invalid = 1;
            else {
                memcpy(p + part->size, m->data, m->size);
                part->data = p;
                part->size += m->size;
            }
        }
        if (part->invalid) {
            // Keep a rejected record charged until its EOR notice is read,
            // even if its oversized prefix was already released.
            if (m->flags & 1) {
                a->rx_bytes -= (uint32_t)part->size;
                free(part->data);
                part->data = m->data;
                part->size = m->size;
                m->data = NULL;
            } else a->rx_bytes -= (uint32_t)m->size;
        }
        part->flags |= m->flags & 1;
        release_message(m);
    }
    Message *part = a->assembly;
    if (part->flags & 1) {
        a->assembly = NULL;
        deliver(a, part);
    } else if (part->invalid || part->size == RX_CAPACITY) {
        // A nonfinal fragment already fills the entire message limit.
        // Drain its suffix without waiting on a window only EOR could open.
        part->invalid = 1;
        a->rx_bytes -= (uint32_t)part->size;
        part->size = 0;
        free(part->data);
        part->data = NULL;
    }
}

static void release_eligible(Association *a) {
    // A single pass suffices since ordered SSNs on each stream also have
    // increasing TSNs. Keep the TSN marker until the cumulative ACK passes.
    for (unsigned i = 1; i <= GAP_SLOTS; i++) {
        Slot *slot = stored(a, a->cumulative + i);
        if (!slot || !slot->message) continue;
        Message *m = slot->message;
        if ((m->flags & 3) != 3) continue;
        if (!(m->flags & 4) && (a->assembly || m->ssn != a->incoming[m->sid])) continue;
        deliver(a, m);
        slot->message = NULL;
    }
}

static int drain(Association *a) {
    uint32_t before = a->cumulative;
    Slot *slot;
    while ((slot = stored(a, a->cumulative + 1))) {
        a->cumulative++;
        if (slot->message) assemble(a, slot->message);
        *slot = (Slot){0};
    }
    release_eligible(a);
    return a->cumulative != before;
}

static void receive_data(Association *a, const uint8_t *d, unsigned len) {
    uint32_t tsn = read32(d + 4), distance = tsn - a->cumulative;
    unsigned sid = read16(d + 8), bytes = len - 16;
    if (!distance || distance > GAP_SLOTS || stored(a, tsn) || sid >= a->stream_count) {
        send_sack(a);
        return;
    }
    unsigned available = RX_CAPACITY - a->rx_bytes;
    // Keep room for the missing fragment. A continuation exceeding the
    // message limit is discarded, even if the peer probed a closed window.
    if (distance == 1 && !(d[1] & 2) && a->assembly &&
        a->assembly->size + bytes > RX_CAPACITY) {
        a->assembly->invalid = 1;
        a->rx_bytes -= (uint32_t)a->assembly->size;
        a->assembly->size = 0;
        available = RX_CAPACITY - a->rx_bytes;
    }
    if (bytes + (distance == 1 ? 0 : DATA_BYTES) > available) {
        send_sack(a);
        return;
    }
    Message *m = calloc(1, sizeof(*m));
    if (!m || !(m->data = malloc(bytes))) {
        free(m);
        send_sack(a);
        return;
    }
    m->size = bytes;
    m->sid = (uint16_t)sid;
    m->ssn = read16(d + 10);
    m->flags = d[1];
    m->ppid = read32(d + 12);
    memcpy(m->data, d + 16, bytes);
    a->rx_bytes += bytes;
    int gap = distance != 1;
    if (distance == 1) {
        a->cumulative++;
        assemble(a, m);
        gap = drain(a);
    } else {
        a->gaps[tsn % GAP_SLOTS] = (Slot){tsn, 1, m};
        release_eligible(a);
    }
    if (gap || (d[1] & 8) || (a->interactive & (UINT64_C(1) << sid)) ||
        !a->rx_bytes || a->rx_bytes == RX_CAPACITY || ++a->pending_ack >= 2)
        send_sack(a);
    else a->sack_due = streamly_rtc_now() + 20;
}

static void forward_tsn(Association *a, const uint8_t *d, unsigned len) {
    if (!a->forward) return;
    uint32_t end = read32(d + 4);
    for (unsigned pos = 8; pos < len; pos += 4) {
        if (read16(d + pos) >= a->stream_count) return;
    }
    if ((int32_t)(end - a->cumulative) > 0) {
        // The new cumulative TSN can cover saved records after a skipped
        // SSN on the same stream. Make them eligible before assembly.
        for (unsigned pos = 8; pos < len; pos += 4) {
            unsigned sid = read16(d + pos);
            uint16_t ssn = read16(d + pos + 2);
            if ((int16_t)(ssn - a->incoming[sid]) >= 0) {
                a->incoming[sid] = (uint16_t)(ssn + 1);
                Message *m = a->assembly;
                if (m && m->sid == sid && !(m->flags & 4) && (int16_t)(ssn - m->ssn) >= 0) {
                    discard(a, m);
                    a->assembly = NULL;
                }
            }
        }
        // Walk only the bounded region which can contain saved fragments.
        // A contiguous run over the new boundary can still finish later.
        unsigned steps = end - a->cumulative;
        if (steps > GAP_SLOTS) steps = GAP_SLOTS;
        for (unsigned i = 0; i < steps; i++) {
            Slot *slot = stored(a, ++a->cumulative);
            if (!slot) {
                discard(a, a->assembly);
                a->assembly = NULL;
                continue;
            }
            if (slot->message) assemble(a, slot->message);
            *slot = (Slot){0};
        }
        if (a->cumulative != end) {
            discard(a, a->assembly);
            a->assembly = NULL;
            a->cumulative = end;
        }
        drain(a);
    }
    send_sack(a);
}

void streamly_rtc_sctp_interactive(Association *a, uint16_t sid) {
    if (sid >= 64) return;
    streamly_rtc_lock(&lock);
    a->interactive |= UINT64_C(1) << sid;
    streamly_rtc_unlock(&lock);
}

// Positive means established, with that many usable bidirectional streams.
// Leave a graceful shutdown alive only for the SCTP shutdown exchange.
static int streams(Association *a) {
    if (a->listener) {
        a->socket = usrsctp_accept(a->listener, NULL, NULL);
        if (!a->socket) return errno == EWOULDBLOCK ? 0 : -1;
        usrsctp_close(a->listener);
        a->listener = NULL;
        if (!configure(a->socket)) return -1;
    }
    struct sctp_status status = {0};
    socklen_t len = sizeof(status);
    if (usrsctp_getsockopt(a->socket, IPPROTO_SCTP, SCTP_STATUS, &status, &len)) return -1;
    switch (status.sstat_state) {
    case SCTP_COOKIE_WAIT:
    case SCTP_COOKIE_ECHOED:
        return 0;
    case SCTP_ESTABLISHED:
        a->established = 1;
        a->stream_count = status.sstat_instrms < status.sstat_outstrms ? status.sstat_instrms : status.sstat_outstrms;
        return (int)a->stream_count;
    case SCTP_SHUTDOWN_RECEIVED:
    case SCTP_SHUTDOWN_ACK_SENT:
        return -2;
    default:
        return -1;
    }
}

int32_t streamly_rtc_sctp_streams(Association *a) {
    streamly_rtc_lock(&lock);
    int count = streams(a);
    streamly_rtc_unlock(&lock);
    return count;
}

// An incoming reset closes the DataChannel. Reset our outgoing SSNs too.
// usrsctp drains the old generation through the last assigned TSN before
// reporting completion. Until then no ACK or reply may enter this stream.
static int reset_event(Association *a, uint8_t *out, size_t n, size_t cap) {
    struct sctp_stream_reset_event event;
    if (n < sizeof(event) || cap < 64) return -1;
    memcpy(&event, out, sizeof(event));
    if (event.strreset_type != SCTP_STREAM_RESET_EVENT || event.strreset_length != n)
        return 0;
    unsigned flags = event.strreset_flags;
    if (flags & (SCTP_STREAM_RESET_DENIED | SCTP_STREAM_RESET_FAILED)) return 0;
    size_t count = (n - sizeof(event)) / sizeof(uint16_t);
    uint64_t mask = count ? 0 : UINT64_MAX;
    for (size_t i = 0; i < count; i++) {
        uint16_t id;
        memcpy(&id, out + sizeof(event) + i * sizeof(id), sizeof(id));
        if (id < 64) mask |= UINT64_C(1) << id;
    }
    for (unsigned i = 0; i < 64; i++) {
        if (!(mask & (UINT64_C(1) << i))) continue;
        if (flags & SCTP_STREAM_RESET_OUTGOING_SSN) a->outgoing[i] = 0;
        if (flags & SCTP_STREAM_RESET_INCOMING_SSN) a->incoming[i] = 0;
    }
    if (flags & SCTP_STREAM_RESET_OUTGOING_SSN) a->resetting &= ~mask;
    if (!(flags & SCTP_STREAM_RESET_INCOMING_SSN)) return 0;
    a->interactive &= ~mask;
    if (!(flags & SCTP_STREAM_RESET_OUTGOING_SSN)) {
        size_t len = sizeof(struct sctp_reset_streams) + count * sizeof(uint16_t);
        struct sctp_reset_streams *reply = calloc(1, len);
        if (!reply) return -1;
        reply->srs_flags = SCTP_STREAM_RESET_OUTGOING;
        reply->srs_number_streams = (uint16_t)count;
        memcpy(reply->srs_stream_list, out + sizeof(event), count * sizeof(uint16_t));
        int rc = usrsctp_setsockopt(a->socket, IPPROTO_SCTP, SCTP_RESET_STREAMS, reply, (socklen_t)len);
        free(reply);
        if (rc) return -1;
        a->resetting |= mask;
    }
    for (unsigned i = 0; i < 64; i++) out[i] = (mask >> i) & 1;
    return -2;
}

// Validate the borrowed record before routing any chunks. Only usrsctp can
// move us into ESTABLISHED, including when DATA follows a bundled COOKIE.
void streamly_rtc_sctp_input(Association *a, const uint8_t *data, size_t n) {
    uint8_t control[16384];
    if (n > sizeof control || !framed(data, n, a->port)) return;
    memcpy(control, data, n);
    checksum(control, n);
    if (memcmp(control + 8, data + 8, 4)) return;

    streamly_rtc_lock(&lock);
    advance_timers();
    if (data[12] == SCTP_INITIATION || data[12] == SCTP_INITIATION_ACK) {
        int ack = data[12] == SCTP_INITIATION_ACK;
        int seed = ack && a->socket && !a->established;
        if (seed) set_rto(a->socket, 200);
        Packet *previous = a->tail;
        usrsctp_conninput(a->token, data, n, 0);
        if (seed) set_rto(a->socket, 1000);
        Packet *response = previous ? previous->next : a->head;
        if (!a->established && response &&
            response->data[12] == (ack ? SCTP_COOKIE_ECHO : SCTP_INITIATION_ACK)) {
            a->peer_tag = read32(data + 16);
            a->peer_rwnd = read32(data + 20);
            a->peer_initial = read32(data + 28);
            a->cumulative = a->peer_initial - 1;
            a->forward = supports_forward(data + 12, read16(data + 14));
        }
        goto done;
    }
    int valid_tag = read32(data + 4) == a->local_tag;
    for (size_t pos = 12; pos < n;) {
        const uint8_t *d = data + pos;
        unsigned len = read16(d + 2), padded = (len + 3u) & ~3u;
        pos += padded;
        switch (d[0]) {
        case SCTP_DATA:
            if (a->established && valid_tag) receive_data(a, d, len);
            break;
        case SCTP_SELECTIVE_ACK:
            if (a->established && valid_tag) handle_sack(a, d);
            break;
        case SCTP_FORWARD_CUM_TSN:
            if (a->established && valid_tag) forward_tsn(a, d, len);
            break;
        default:
            memcpy(control + 12, d, padded);
            if (!translate_control(a, control + 12, len, 1)) break;
            checksum(control, 12 + padded);
            usrsctp_conninput(a->token, control, 12 + padded, 0);
            if (d[0] == SCTP_COOKIE_ECHO || d[0] == SCTP_COOKIE_ACK ||
                d[0] == SCTP_ABORT_ASSOCIATION || d[0] == SCTP_SHUTDOWN)
                a->established = streams(a) > 0;
            break;
        }
    }
done:
    streamly_rtc_unlock(&lock);
}

// Even when the send window is full, sleep only until the next ACK or
// retransmission. A peer response will wake the ordinary socket poll.
uint32_t streamly_rtc_sctp_wait(Association *a, uint64_t now, uint32_t limit) {
    streamly_rtc_lock(&lock);
    uint64_t due = a->sack_due;
    if (!due || (a->t3 && a->t3 < due)) due = a->t3;
    if (a->head || a->ready) limit = 0;
    else if (a->established && due) {
        if (due <= now) limit = 0;
        else if (due - now < limit) limit = (uint32_t)(due - now);
    }
    streamly_rtc_unlock(&lock);
    return limit;
}

int32_t streamly_rtc_sctp_prepare(Association *a, uint8_t *out, size_t cap) {
    streamly_rtc_lock(&lock);
    advance_timers();
    if (a->established) {
        if (a->sack_due && last_ms >= a->sack_due) send_sack(a);
        if (a->t3 && last_ms >= a->t3) timeout(a, last_ms);
    }
    Packet *p = a->head;
    int n = p ? (p->len <= cap ? (int)p->len : -1) : send_next(a, out, cap);
    if (p && n > 0) memcpy(out, p->data, n);
    // Timers advanced on another session may append control before DTLS
    // accepts this DATA. Commit exactly the kind of record we prepared.
    a->prepared_data = !p && n > 0;
    streamly_rtc_unlock(&lock);
    return n;
}

// The session owner calls this before its next input or timer turn.
void streamly_rtc_sctp_accepted(Association *a) {
    streamly_rtc_lock(&lock);
    Packet *p = a->head;
    if (a->prepared_data) {
        a->prepared_data = 0;
        if (!a->flight_bytes) a->t3 = streamly_rtc_now() + a->rto_ms;
        a->flight_bytes += a->tx[a->sent % DATA_SLOTS].size;
        a->sent++;
    } else if (p) {
        a->head = p->next;
        if (!a->head) a->tail = NULL;
        a->queued -= p->len;
        free(p);
    }
    streamly_rtc_unlock(&lock);
}

// A pull consumer which accepts each record synchronously.
int32_t streamly_rtc_sctp_packet(Association *a, uint8_t *out, size_t cap) {
    int n = streamly_rtc_sctp_prepare(a, out, cap);
    if (n > 0) streamly_rtc_sctp_accepted(a);
    return n;
}

int32_t streamly_rtc_sctp_read(Association *a, uint8_t *out, size_t cap,
                       uint16_t *sid, uint32_t *ppid, int32_t *eor) {
    streamly_rtc_lock(&lock);
    int n = 0;
    if (a->listener && (n = streams(a)) <= 0) goto done;
    Message *m = a->ready;
    if (m) {
        *sid = m->sid;
        *ppid = m->ppid;
        size_t count = m->size - m->offset;
        if (count > cap) count = cap;
        if (m->invalid) n = -3;
        else {
            memcpy(out, m->data + m->offset, count);
            m->offset += count;
            n = (int)count;
        }
        *eor = m->invalid || m->offset == m->size;
        if (*eor) {
            a->ready = m->next;
            if (!a->ready) a->last = NULL;
            int closed = a->rx_bytes == RX_CAPACITY;
            discard(a, m);
            if (closed && a->rx_bytes < RX_CAPACITY) send_sack(a);
        }
    } else {
        int flags = 0;
        n = (int)usrsctp_recvv(a->socket, out, cap, NULL, NULL, NULL, NULL, NULL, &flags);
        if (n < 0 && (errno == EWOULDBLOCK || errno == ENOTCONN)) n = 0;
        else if (n > 0 && (flags & MSG_NOTIFICATION)) n = reset_event(a, out, (size_t)n, cap);
        else n = -1;
    }
done:
    streamly_rtc_unlock(&lock);
    return n;
}

// A record received before the local OPEN can still be waiting for an
// earlier TSN. Do not mistake a buffered confirmation for a fresh one.
int32_t streamly_rtc_sctp_buffered(Association *a) {
    streamly_rtc_lock(&lock);
    int pending = a->rx_bytes || a->ready || a->assembly;
    streamly_rtc_unlock(&lock);
    return pending;
}

int32_t streamly_rtc_sctp_send(Association *a, uint16_t sid, uint32_t ppid,
                       const uint8_t *data, size_t n) {
    if (!n || n > DATA_SLOTS * DATA_BYTES || sid >= 64) return 0;
    unsigned slots = (unsigned)((n + DATA_BYTES - 1) / DATA_BYTES);
    streamly_rtc_lock(&lock);
    int accepted = a->established && sid < a->stream_count &&
        !(a->resetting & (UINT64_C(1) << sid)) && a->next_tsn - a->base + slots <= DATA_SLOTS;
    if (accepted) {
        uint16_t ssn = a->outgoing[sid]++;
        uint32_t record_size = (uint32_t)n;
        for (unsigned i = 0; i < slots; i++) {
            Fragment *f = &a->tx[a->next_tsn++ % DATA_SLOTS];
            size_t bytes = n < DATA_BYTES ? n : DATA_BYTES;
            f->sid = sid;
            f->ssn = ssn;
            f->ppid = ppid;
            f->record_size = record_size;
            f->size = (uint16_t)bytes;
            f->flags = (i == 0 ? 2 : 0) | (i + 1 == slots ? 1 : 0);
            f->gap_ack = f->misses = 0;
            memcpy(f->data, data, bytes);
            data += bytes;
            n -= bytes;
        }
    }
    streamly_rtc_unlock(&lock);
    return accepted;
}

// Keep the original size on every fragment, even after a cumulative ACK
// retires the start of a record. Gap ACKs can still be revoked.
int32_t streamly_rtc_sctp_exceeds(Association *a, uint32_t limit) {
    int exceeds = 0;
    streamly_rtc_lock(&lock);
    for (uint32_t tsn = a->base; tsn != a->next_tsn; ++tsn) {
        const Fragment *f = &a->tx[tsn % DATA_SLOTS];
        if ((f->ppid == 51 || f->ppid == 53) && f->record_size > limit) {
            exceeds = 1;
            break;
        }
    }
    streamly_rtc_unlock(&lock);
    return exceeds;
}
