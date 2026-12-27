// Adapt usrsctp's process-wide callback API to pull-based packet I/O.
// No UDP encapsulation, timer thread, or callback into Blood. AF_CONN
// addresses are non-reused tokens so a late output cannot touch freed state.
#include <arpa/inet.h>
#include <errno.h>
#include <pthread.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <usrsctp.h>

extern uint64_t brtc_now(void);

enum { DATA_BYTES = 1024, DATA_SLOTS = 512 };

// recvv reports only the first PPID. Keep the headers of consecutive DATA
// fragments together so the rest can be checked before delivering a record.
typedef struct DataRun {
    uint32_t first, last, ppid;
    uint16_t sid, ssn;
    uint8_t flags;
    size_t bytes;
} DataRun;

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
    unsigned unsent;
    uint32_t last_tsn;
    int sent_data;
    uint32_t local_tag;
    DataRun runs[DATA_SLOTS];
    unsigned newest;
    size_t partial;
    uint32_t first_tsn;
    int immediate;
} Association;

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static Association *all;
static uintptr_t token;
static uint64_t last_ms;

static void advance_timers(void) {
    uint64_t now = brtc_now();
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

// SCTP_STATUS counts transmitted chunks only once. Track the rest of the
// reservation until the provider emits each new TSN under the same lock.
static void emitted(Association *a, const uint8_t *packet, size_t n) {
    for (size_t pos = 12; pos + 4 <= n; ) {
        const uint8_t *chunk = packet + pos;
        unsigned len = read16(chunk + 2);
        if (len < 4 || len > n - pos) break;
        if ((chunk[0] == SCTP_INITIATION || chunk[0] == SCTP_INITIATION_ACK) && len >= 20 &&
            (a->listener || !a->local_tag))
            a->local_tag = read32(chunk + 4);
        if (chunk[0] == SCTP_DATA && len > 16) {
            uint32_t tsn = read32(chunk + 4);
            if (!a->sent_data || (int32_t)(tsn - a->last_tsn) > 0) {
                a->last_tsn = tsn;
                a->sent_data = 1;
                if (a->unsent) a->unsent--;
            }
        }
        pos += (len + 3u) & ~3u;
    }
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
    emitted(a, p->data, n);
    return 0;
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
    free(a);
}

void brtc_sctp_free(Association *a) {
    if (!a) return;
    pthread_mutex_lock(&lock);
    dispose(a);
    pthread_mutex_unlock(&lock);
}

static int configure(struct socket *s) {
    int one = 1;
    int capacity = DATA_SLOTS * DATA_BYTES;
    int interleave = 0; // Deliver one record through MSG_EOR before starting another.
    struct linger abortive = {1, 0};
    struct sctp_event event = {.se_type = SCTP_STREAM_RESET_EVENT, .se_on = 1};
    return usrsctp_set_non_blocking(s, 1) == 0 &&
        usrsctp_setsockopt(s, SOL_SOCKET, SO_SNDBUF, &capacity, sizeof(capacity)) == 0 &&
        usrsctp_setsockopt(s, SOL_SOCKET, SO_LINGER, &abortive, sizeof(abortive)) == 0 &&
        usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_NODELAY, &one, sizeof(one)) == 0 &&
        usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_EVENT, &event, sizeof(event)) == 0 &&
        usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_FRAGMENT_INTERLEAVE, &interleave, sizeof(interleave)) == 0 &&
        usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_RECVRCVINFO, &one, sizeof(one)) == 0;
}

static int set_rto(struct socket *s, uint32_t maximum) {
    struct sctp_rtoinfo rto = {.srto_initial = 200, .srto_min = 200, .srto_max = maximum};
    return usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_RTOINFO, &rto, sizeof(rto));
}

Association *brtc_sctp_new(uint16_t port, int32_t client) {
    if (!port) return NULL;
    Association *a = calloc(1, sizeof(*a));
    if (!a) return NULL;
    pthread_mutex_lock(&lock);
    if (!token) {
        usrsctp_init_nothreads(0, output, NULL);
        usrsctp_sysctl_set_sctp_ecn_enable(0);
        last_ms = brtc_now();
    }
    // Do not charge idle time before this association to its first T1.
    advance_timers();
    a->next = all;
    all = a;
    a->port = port;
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
    pthread_mutex_unlock(&lock);
    return a;
fail:
    dispose(a);
    pthread_mutex_unlock(&lock);
    return NULL;
}

// Validate the entire record before the provider can act on an early chunk.
// usrsctp checks CRC-32C, the verification tag (including reflected ABORT)
// and the signed cookie with its endpoint secret and issuance time.
static int framed(const uint8_t *data, size_t n, uint16_t port, uint64_t *streams) {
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
        case SCTP_DATA: {
            if (len <= 16) return 0;
            unsigned sid = read16(data + pos + 8);
            if (sid < 64) *streams |= UINT64_C(1) << sid;
            break;
        }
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

static const DataRun *find_run(const Association *a, uint32_t tsn) {
    unsigned i = a->newest;
    do {
        const DataRun *r = &a->runs[i];
        if (!r->bytes) break;
        if (tsn - r->first <= r->last - r->first) return r;
        i = (i + DATA_SLOTS - 1) % DATA_SLOTS;
    } while (i != a->newest);
    return NULL;
}

// This is metadata only. usrsctp handles duplicate suppression, ordering,
// reassembly and acknowledgements. Don't let a bad CRC or tag alter the
// metadata of another record. The input is a borrowed DTLS record.
static void remember_data(Association *a, const uint8_t *data, size_t n) {
    uint8_t copy[16384];
    if (read32(data + 4) != a->local_tag || n > sizeof(copy)) return;
    memcpy(copy, data, n);
    memset(copy + 8, 0, 4);
    uint32_t crc = usrsctp_crc32c(copy, n);
    if (memcmp(&crc, data + 8, 4)) return;
    for (size_t pos = 12; pos < n;) {
        const uint8_t *d = data + pos;
        unsigned len = read16(d + 2);
        pos += (len + 3u) & ~3u;
        if (d[0] != SCTP_DATA) continue;
        uint32_t tsn = read32(d + 4), ppid = read32(d + 12);
        uint16_t sid = read16(d + 8), ssn = read16(d + 10);
        DataRun *r = &a->runs[a->newest];
        // A retransmission of the first fragment must not hide a longer run.
        if (find_run(a, tsn)) continue;
        if (r->bytes && r->last + 1 == tsn && !(r->flags & 1) && !(d[1] & 2) &&
            r->sid == sid && r->ssn == ssn && r->ppid == ppid) {
            r->last = tsn;
            r->flags |= d[1] & 1;
            r->bytes += len - 16;
        } else {
            a->newest = (a->newest + 1) % DATA_SLOTS;
            a->runs[a->newest] = (DataRun){tsn, tsn, ppid, sid, ssn, d[1], len - 16};
        }
    }
}

static int valid_record(const Association *a, const struct sctp_rcvinfo *info, size_t bytes) {
    uint32_t tsn = info->rcv_tsn;
    while (bytes) {
        const DataRun *r = find_run(a, tsn);
        if (!r || r->first != tsn) return 0;
        if (r->sid != info->rcv_sid || r->ssn != info->rcv_ssn || r->ppid != ntohl(info->rcv_ppid) ||
            r->bytes > bytes || !!(r->flags & 2) != (tsn == info->rcv_tsn) ||
            !!(r->flags & 1) != (r->bytes == bytes)) return 0;
        bytes -= r->bytes;
        tsn = r->last + 1;
    }
    return 1;
}

void brtc_sctp_interactive(Association *a, uint16_t sid) {
    if (sid >= 64) return;
    pthread_mutex_lock(&lock);
    a->interactive |= UINT64_C(1) << sid;
    pthread_mutex_unlock(&lock);
}

void brtc_sctp_input(Association *a, const uint8_t *data, size_t n) {
    uint64_t streams = 0;
    if (!framed(data, n, a->port, &streams)) return;
    pthread_mutex_lock(&lock);
    advance_timers();
    if (streams) remember_data(a, data, n);
    int immediate = (a->interactive & streams) != 0;
    if (streams && a->socket && immediate != a->immediate) {
        struct sctp_sack_info sack = {.sack_freq = immediate ? 1 : 2};
        if (!usrsctp_setsockopt(a->socket, IPPROTO_SCTP, SCTP_DELAYED_SACK, &sack, sizeof(sack)))
            a->immediate = immediate;
    }
    // usrsctp normally seeds T1-cookie from the measured INIT round trip.
    // Clamp only that measurement so both stages start at 200 ms, then let
    // the provider back off independently to 1000 ms.
    int seed_cookie = a->socket && data[12] == SCTP_INITIATION_ACK;
    if (seed_cookie) set_rto(a->socket, 200);
    usrsctp_conninput(a->token, data, n, 0);
    if (seed_cookie) set_rto(a->socket, 1000);
    pthread_mutex_unlock(&lock);
}

int32_t brtc_sctp_packet(Association *a, uint8_t *out, size_t cap) {
    pthread_mutex_lock(&lock);
    advance_timers();
    int n = 0;
    Packet *p = a->head;
    if (p) {
        n = p->len <= cap ? (int)p->len : -1;
        if (n > 0) memcpy(out, p->data, n);
        a->head = p->next;
        if (!a->head) a->tail = NULL;
        a->queued -= p->len;
        free(p);
    }
    pthread_mutex_unlock(&lock);
    return n;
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
        return status.sstat_instrms < status.sstat_outstrms ? status.sstat_instrms : status.sstat_outstrms;
    case SCTP_SHUTDOWN_RECEIVED:
    case SCTP_SHUTDOWN_ACK_SENT:
        return -2;
    default:
        return -1;
    }
}

int32_t brtc_sctp_streams(Association *a) {
    pthread_mutex_lock(&lock);
    int count = streams(a);
    pthread_mutex_unlock(&lock);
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

int32_t brtc_sctp_read(Association *a, uint8_t *out, size_t cap,
                       uint16_t *sid, uint32_t *ppid, int32_t *eor) {
    pthread_mutex_lock(&lock);
    int n = 0;
    if (a->listener && (n = streams(a)) <= 0) goto done;
    struct sctp_rcvinfo info = {0};
    socklen_t len = sizeof(info);
    unsigned type = 0;
    int flags = 0;
    n = (int)usrsctp_recvv(a->socket, out, cap, NULL, NULL, &info, &len, &type, &flags);
    if (n < 0 && (errno == EWOULDBLOCK || errno == ENOTCONN)) n = 0;
    else if (n > 0 && (flags & MSG_NOTIFICATION)) n = reset_event(a, out, (size_t)n, cap);
    else if (n <= 0 || type != SCTP_RECVV_RCVINFO) n = -1;
    else {
        *sid = info.rcv_sid;
        *ppid = ntohl(info.rcv_ppid);
        *eor = (flags & MSG_EOR) != 0;
        if (!a->partial) a->first_tsn = info.rcv_tsn;
        a->partial += (size_t)n;
        if ((flags & MSG_TRUNC) || info.rcv_tsn != a->first_tsn ||
            (*eor && !valid_record(a, &info, a->partial))) n = -3;
        if (*eor || n == -3) a->partial = 0;
    }
done:
    pthread_mutex_unlock(&lock);
    return n;
}

int32_t brtc_sctp_send(Association *a, uint16_t sid, uint32_t ppid,
                       const uint8_t *data, size_t n) {
    if (!n || n > DATA_SLOTS * DATA_BYTES || sid >= 64) return 0;
    unsigned slots = (unsigned)((n + DATA_BYTES - 1) / DATA_BYTES);
    struct sctp_sndinfo info = {.snd_sid = sid, .snd_ppid = htonl(ppid)};
    struct sctp_status status = {0};
    socklen_t len = sizeof(status);
    pthread_mutex_lock(&lock);
    ssize_t result = -1;
    if (a->socket && !(a->resetting & (UINT64_C(1) << sid)) &&
        !usrsctp_getsockopt(a->socket, IPPROTO_SCTP, SCTP_STATUS, &status, &len) &&
        status.sstat_state == SCTP_ESTABLISHED &&
        status.sstat_unackdata + a->unsent + slots <= DATA_SLOTS) {
        // Without explicit EOR the nonblocking socket accepts one entire
        // message or none. Reserve first because sendv may emit immediately.
        a->unsent += slots;
        result = usrsctp_sendv(a->socket, data, n, NULL, 0, &info, sizeof(info),
                               SCTP_SENDV_SNDINFO, 0);
        if (result < 0) a->unsent -= slots;
    }
    pthread_mutex_unlock(&lock);
    return result == (ssize_t)n;
}
