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
} Association;

static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static Association *all;
static uintptr_t token;
static uint64_t last_ms;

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
    int interleave = 0; // Deliver one record through MSG_EOR before starting another.
    struct linger abortive = {1, 0};
    return usrsctp_set_non_blocking(s, 1) == 0 &&
        usrsctp_setsockopt(s, SOL_SOCKET, SO_LINGER, &abortive, sizeof(abortive)) == 0 &&
        usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_NODELAY, &one, sizeof(one)) == 0 &&
        usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_FRAGMENT_INTERLEAVE, &interleave, sizeof(interleave)) == 0 &&
        usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_RECVRCVINFO, &one, sizeof(one)) == 0;
}

Association *brtc_sctp_new(uint16_t port, int32_t client) {
    Association *a = calloc(1, sizeof(*a));
    if (!a) return NULL;
    pthread_mutex_lock(&lock);
    if (!token) {
        usrsctp_init_nothreads(0, output, NULL);
        usrsctp_sysctl_set_sctp_ecn_enable(0);
        last_ms = brtc_now();
    }
    a->next = all;
    all = a;
    a->token = (void *)++token;
    usrsctp_register_address(a->token);
    struct sockaddr_conn addr = {
        .sconn_family = AF_CONN, .sconn_port = htons(port), .sconn_addr = a->token
    };
#ifdef __APPLE__
    addr.sconn_len = sizeof(addr);
#endif
    struct sctp_initmsg init = {.sinit_num_ostreams = 64, .sinit_max_instreams = 64};
    struct sctp_paddrparams path = {.spp_flags = SPP_PMTUD_DISABLE, .spp_pathmtu = 1100};
    path.spp_address.ss_family = AF_CONN;
    struct socket *s = usrsctp_socket(AF_CONN, SOCK_STREAM, IPPROTO_SCTP, NULL, NULL, 0, NULL);
    a->socket = s;
    if (!s || !configure(s) ||
        usrsctp_setsockopt(s, IPPROTO_SCTP, SCTP_INITMSG, &init, sizeof(init)) ||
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

void brtc_sctp_input(Association *a, const uint8_t *data, size_t n) {
    pthread_mutex_lock(&lock);
    usrsctp_conninput(a->token, data, n, 0);
    pthread_mutex_unlock(&lock);
}

int32_t brtc_sctp_packet(Association *a, uint8_t *out, size_t cap) {
    pthread_mutex_lock(&lock);
    uint64_t now = brtc_now();
    if (now > last_ms) {
        uint64_t elapsed = now - last_ms;
        last_ms = now;
        usrsctp_handle_timers(elapsed > 60000 ? 60000 : (uint32_t)elapsed);
    }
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

int32_t brtc_sctp_read(Association *a, uint8_t *out, size_t cap,
                       uint16_t *sid, uint32_t *ppid, int32_t *eor) {
    pthread_mutex_lock(&lock);
    int n = 0;
    if (a->listener) {
        a->socket = usrsctp_accept(a->listener, NULL, NULL);
        if (!a->socket) goto done;
        usrsctp_close(a->listener);
        a->listener = NULL;
        if (!configure(a->socket)) { n = -1; goto done; }
    }
    struct sctp_rcvinfo info = {0};
    socklen_t len = sizeof(info);
    unsigned type = 0;
    int flags = 0;
    n = (int)usrsctp_recvv(a->socket, out, cap, NULL, NULL, &info, &len, &type, &flags);
    if (n < 0 && (errno == EWOULDBLOCK || errno == ENOTCONN)) n = 0;
    else if (n <= 0 || (flags & MSG_NOTIFICATION) ||
             type != SCTP_RECVV_RCVINFO) n = -1;
    else {
        *sid = info.rcv_sid;
        *ppid = ntohl(info.rcv_ppid);
        *eor = (flags & MSG_EOR) != 0;
    }
done:
    pthread_mutex_unlock(&lock);
    return n;
}

int32_t brtc_sctp_send(Association *a, uint16_t sid, uint32_t ppid,
                       const uint8_t *data, size_t n) {
    struct sctp_sndinfo info = {.snd_sid = sid, .snd_ppid = htonl(ppid)};
    pthread_mutex_lock(&lock);
    ssize_t result = usrsctp_sendv(a->socket, data, n, NULL, 0, &info, sizeof(info),
                                   SCTP_SENDV_SNDINFO, 0);
    pthread_mutex_unlock(&lock);
    return result == (ssize_t)n;
}
