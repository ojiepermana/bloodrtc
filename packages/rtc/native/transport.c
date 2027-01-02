// Only the session owner uses provider pointers. Other threads may request
// work or shutdown using a non-reusable token.
// The Blood ABI uses host-order words. Only the socket boundary maps IPv4
// into IPv6, so SDP and received endpoints have identical keys.
#ifdef __APPLE__
#include <mach/mach_time.h>
#endif
#include "platform.h"
#include <errno.h>
#include <limits.h>
#ifdef _WIN32
#include <mstcpip.h>
// Some MinGW headers omit this Winsock control (see tailrtc/src/tailrtc.c).
#ifndef SIO_UDP_CONNRESET
#define SIO_UDP_CONNRESET _WSAIOW(IOC_VENDOR, 12)
#endif
#else
#include <fcntl.h>
#include <poll.h>
#include <unistd.h>
#endif
#include <stdatomic.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <openssl/err.h>
#include <openssl/rand.h>
#include <openssl/ssl.h>
#include <srtp2/srtp.h>
#include <zlib.h>

enum { MAX_SOURCES = 16, REPLAY_WINDOW = 64, CONTROL_TRAILER = 4 + 10 };
enum { STOP_NONE, STOP_REQUESTED, STOP_IO };

typedef struct {
    uint32_t ssrc;
    uint32_t newest;
    uint64_t seen;
} ControlSource;

typedef struct Transport {
#ifdef _WIN32
    SOCKET fd;
    WSAEVENT network;
    HANDLE wake;
    DWORD callback_thread;
#else
    int fd;
    int wake[2];
    pthread_t callback_thread;
#endif
    uint16_t port;
    int dual;
    uint64_t token;
    struct Transport *next;
    atomic_int stopping;
    int in_callback;
    SSL *ssl;
    srtp_t tx, rx, video;
    uint32_t senders[MAX_SOURCES];
    ControlSource receivers[MAX_SOURCES];
    size_t sender_count, receiver_count;
} Transport;

// The registry protects token lookup and callback admission, never a callback
// or a blocking socket operation. Waiters look up the token again on wake, so
// none can retain an address after the I/O owner frees it.
static StreamlyRtcMutex lifecycle = STREAMLY_RTC_MUTEX_INIT;
#ifdef _WIN32
static CONDITION_VARIABLE released = CONDITION_VARIABLE_INIT;
#else
static pthread_cond_t released = PTHREAD_COND_INITIALIZER;
#endif
static Transport *running;
static uint64_t next_token;

uint64_t streamly_rtc_start(Transport *t) {
#ifndef _WIN32
    struct pollfd p[] = {{.fd = t->fd, .events = POLLIN},
                         {.fd = t->wake[0], .events = POLLIN}};
    int n;
    do { n = poll(p, 2, 0); } while (n < 0 && errno == EINTR);
    if (n < 0 || ((p[0].revents | p[1].revents) & (POLLERR | POLLHUP | POLLNVAL)))
        return 0;
#endif
    streamly_rtc_lock(&lifecycle);
    uint64_t token = 0;
    if (!t->token && next_token != UINT64_MAX) {
        token = t->token = ++next_token;
        t->next = running;
        running = t;
    }
    streamly_rtc_unlock(&lifecycle);
    return token;
}

int32_t streamly_rtc_stopping(Transport *t) { return atomic_load(&t->stopping) != STOP_NONE; }

// Return the previous state. Only the first caller can change it.
static int claim_stop(Transport *t, int cause) {
    int previous = STOP_NONE;
    atomic_compare_exchange_strong(&t->stopping, &previous, cause);
    return previous;
}

int32_t streamly_rtc_stop(Transport *t) {
    return claim_stop(t, STOP_REQUESTED);
}

static int32_t io_failure(Transport *t) {
    claim_stop(t, STOP_IO);
    return -1;
}

static Transport *lookup(uint64_t token) {
    Transport *t = running;
    while (t && t->token != token) t = t->next;
    return t;
}

static int callback_thread(Transport *t) {
#ifdef _WIN32
    return t->in_callback && t->callback_thread == GetCurrentThreadId();
#else
    return t->in_callback && pthread_equal(t->callback_thread, pthread_self());
#endif
}

// Never allow a synchronous producer to wait for its own callback.
int32_t streamly_rtc_worker(uint64_t token) {
    streamly_rtc_lock(&lifecycle);
    Transport *t = lookup(token);
    int status = !t || streamly_rtc_stopping(t) ? -1 : !callback_thread(t);
    streamly_rtc_unlock(&lifecycle);
    return status;
}

static void signal_owner(Transport *t) {
#ifdef _WIN32
    SetEvent(t->wake);
#else
    // A full nonblocking pipe already guarantees a wakeup.
    while (write(t->wake[1], "x", 1) < 0 && errno == EINTR) {}
#endif
}

void streamly_rtc_wake(uint64_t token) {
    streamly_rtc_lock(&lifecycle);
    Transport *t = lookup(token);
    if (t && !streamly_rtc_stopping(t)) signal_owner(t);
    streamly_rtc_unlock(&lifecycle);
}

int32_t streamly_rtc_close_wait(uint64_t token) {
    streamly_rtc_lock(&lifecycle);
    for (;;) {
        Transport *t = lookup(token);
        if (!t) break;
        if (claim_stop(t, STOP_REQUESTED) == STOP_NONE) signal_owner(t);
        if (callback_thread(t)) {
            streamly_rtc_unlock(&lifecycle);
            return 0;
        }
#ifdef _WIN32
        SleepConditionVariableSRW(&released, &lifecycle, INFINITE, 0);
#else
        pthread_cond_wait(&released, &lifecycle);
#endif
    }
    streamly_rtc_unlock(&lifecycle);
    return 1;
}

int32_t streamly_rtc_enter_callback(Transport *t, int32_t terminal) {
    streamly_rtc_lock(&lifecycle);
    int admitted = terminal || !streamly_rtc_stopping(t);
    if (admitted) {
#ifdef _WIN32
        t->callback_thread = GetCurrentThreadId();
#else
        t->callback_thread = pthread_self();
#endif
        t->in_callback = 1;
    }
    streamly_rtc_unlock(&lifecycle);
    return admitted;
}

void streamly_rtc_leave_callback(Transport *t) {
    streamly_rtc_lock(&lifecycle);
    t->in_callback = 0;
    streamly_rtc_unlock(&lifecycle);
}

// Consent age includes suspend. Keep the capture clock and public deadlines
// in their original domain. Zero means the age cannot be established.
uint64_t streamly_rtc_elapsed_ms(void) {
#ifdef _WIN32
    ULONGLONG ticks;
    QueryInterruptTime(&ticks);
    return ticks / 10000;
#elif defined(__APPLE__)
    mach_timebase_info_data_t scale;
    if (mach_timebase_info(&scale) != KERN_SUCCESS || !scale.denom) return 0;
    return (uint64_t)((__uint128_t)mach_continuous_time() * scale.numer / scale.denom / 1000000);
#elif defined(__linux__)
    struct timespec t;
    if (clock_gettime(CLOCK_BOOTTIME, &t)) return 0;
    return (uint64_t)t.tv_sec * 1000 + (uint64_t)t.tv_nsec / 1000000;
#else
    return 0;
#endif
}

uint64_t streamly_rtc_media_now_ns(void) {
#ifdef _WIN32
    LARGE_INTEGER ticks, frequency;
    if (!QueryPerformanceFrequency(&frequency) || !QueryPerformanceCounter(&ticks)) return 0;
    uint64_t hz = (uint64_t)frequency.QuadPart, count = (uint64_t)ticks.QuadPart;
    return count / hz * 1000000000ULL + count % hz * 1000000000ULL / hz;
#else
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (uint64_t)t.tv_sec * 1000000000ULL + (uint64_t)t.tv_nsec;
#endif
}

uint64_t streamly_rtc_now_us(void) { return streamly_rtc_media_now_ns() / 1000; }
uint64_t streamly_rtc_now(void) { return streamly_rtc_now_us() / 1000; }

uint64_t streamly_rtc_ntp(void) {
#ifdef _WIN32
    FILETIME stamp;
    GetSystemTimePreciseAsFileTime(&stamp);
    uint64_t ticks = ((uint64_t)stamp.dwHighDateTime << 32) | stamp.dwLowDateTime;
    // FILETIME counts 100 ns ticks since 1601, NTP seconds start in 1900.
    uint64_t seconds = ticks / 10000000 - 9435484800ULL;
    uint64_t micros = ticks % 10000000 / 10;
#else
    struct timespec t;
    if (clock_gettime(CLOCK_REALTIME, &t)) return 0;
    uint64_t micros = (uint64_t)t.tv_nsec / 1000;
    uint64_t seconds = (uint64_t)t.tv_sec + 2208988800ULL;
#endif
    return (seconds << 32) |
           ((micros << 32) / 1000000);
}

void streamly_rtc_free(Transport *t) {
    if (!t) return;
    if (t->tx) srtp_dealloc(t->tx);
    if (t->rx) srtp_dealloc(t->rx);
    if (t->video) srtp_dealloc(t->video);
    SSL_free(t->ssl);
#ifdef _WIN32
    if (t->fd != INVALID_SOCKET) closesocket(t->fd);
    if (t->network) WSACloseEvent(t->network);
    WSACleanup();
    streamly_rtc_lock(&lifecycle);
    if (t->wake) CloseHandle(t->wake);
#else
    if (t->fd >= 0) close(t->fd);
    streamly_rtc_lock(&lifecycle);
    if (t->wake[0] >= 0) close(t->wake[0]);
    if (t->wake[1] >= 0) close(t->wake[1]);
#endif
    int started = t->token != 0;
    if (started) {
        Transport **link = &running;
        while (*link != t) link = &(*link)->next;
        *link = t->next;
    }
    free(t);
#ifdef _WIN32
    if (started) WakeAllConditionVariable(&released);
#else
    if (started) pthread_cond_broadcast(&released);
#endif
    streamly_rtc_unlock(&lifecycle);
}

#ifdef _WIN32
static int nonblocking(SOCKET fd) {
    u_long on = 1;
    BOOL reset = FALSE;
    DWORD bytes;
    // A peer's ICMP port-unreachable must not poison the shared UDP socket.
    return ioctlsocket(fd, FIONBIO, &on) == 0 &&
           WSAIoctl(fd, SIO_UDP_CONNRESET, &reset, sizeof(reset), NULL, 0, &bytes, NULL, NULL) == 0;
}
#else
static int nonblocking(int fd) {
    return fcntl(fd, F_SETFD, FD_CLOEXEC) == 0 &&
           fcntl(fd, F_SETFL, O_NONBLOCK) == 0;
}
#endif

typedef struct {
    uint32_t a, b, c, bits;
    uint8_t v6;
} IpAddress;

typedef struct {
    IpAddress ip;
    uint16_t port;
} Endpoint;

static IpAddress normalize(struct in6_addr addr) {
    uint32_t words[4];
    memcpy(words, &addr, sizeof(words));
    if (IN6_IS_ADDR_V4MAPPED(&addr)) return (IpAddress){.bits = ntohl(words[3])};
    return (IpAddress){ntohl(words[0]), ntohl(words[1]), ntohl(words[2]), ntohl(words[3]), 1};
}

static struct in6_addr as_ipv6(IpAddress ip) {
    uint32_t words[] = {htonl(ip.a), htonl(ip.b), htonl(ip.v6 ? ip.c : 0xffff), htonl(ip.bits)};
    struct in6_addr result;
    memcpy(&result, words, sizeof(result));
    return result;
}

int32_t streamly_rtc_parse6(const uint8_t *text, size_t n, IpAddress *ip) {
    char buf[INET6_ADDRSTRLEN];
    struct in6_addr addr;
    // Darwin also accepts a zone suffix. SDP carries no interface index.
    if (!n || n >= sizeof(buf) || memchr(text, 0, n) || memchr(text, '%', n)) return 0;
    memcpy(buf, text, n);
    buf[n] = 0;
    if (inet_pton(AF_INET6, buf, &addr) != 1) return 0;
    *ip = normalize(addr);
    return 1;
}

int32_t streamly_rtc_format6(const IpAddress *ip, uint8_t *out, size_t cap) {
    struct in6_addr addr = as_ipv6(*ip);
    if (cap < INET6_ADDRSTRLEN || !inet_ntop(AF_INET6, &addr, (char *)out, INET6_ADDRSTRLEN)) return -1;
    return (int32_t)strlen((char *)out);
}

static int bind_family(Transport *t, int family) {
#ifdef _WIN32
    SOCKET fd = WSASocketW(family, SOCK_DGRAM, 0, NULL, 0, WSA_FLAG_NO_HANDLE_INHERIT);
    if (fd == INVALID_SOCKET) return 0;
#else
    int fd = socket(family, SOCK_DGRAM, 0);
    if (fd < 0) return 0;
#endif
    struct sockaddr_in v4 = {.sin_family = AF_INET};
    struct sockaddr_in6 v6 = {.sin6_family = AF_INET6};
    int dual = family == AF_INET6;
    struct sockaddr *addr = dual ? (struct sockaddr *)&v6 : (struct sockaddr *)&v4;
    socklen_t size = dual ? sizeof(v6) : sizeof(v4);
    int off = 0;
    if (!nonblocking(fd) ||
        (dual && setsockopt(fd, IPPROTO_IPV6, IPV6_V6ONLY, (const char *)&off, sizeof(off))) ||
        bind(fd, addr, size) || getsockname(fd, addr, &size)) {
#ifdef _WIN32
        closesocket(fd);
#else
        close(fd);
#endif
        return 0;
    }
    t->fd = fd;
    t->dual = dual;
    t->port = ntohs(dual ? v6.sin6_port : v4.sin_port);
    return 1;
}

Transport *streamly_rtc_bind(void) {
    Transport *t = calloc(1, sizeof(*t));
    if (!t) return NULL;
    atomic_init(&t->stopping, STOP_NONE);
#ifdef _WIN32
    WSADATA data;
    if (WSAStartup(MAKEWORD(2, 2), &data)) { free(t); return NULL; }
    t->fd = INVALID_SOCKET;
    t->network = WSACreateEvent();
    t->wake = CreateEventW(NULL, FALSE, FALSE, NULL);
    if (!t->network || !t->wake || (!bind_family(t, AF_INET6) && !bind_family(t, AF_INET)) ||
        WSAEventSelect(t->fd, t->network, FD_READ | FD_WRITE)) {
#else
    t->fd = t->wake[0] = t->wake[1] = -1;
    if ((!bind_family(t, AF_INET6) && !bind_family(t, AF_INET)) ||
        pipe(t->wake) || !nonblocking(t->wake[0]) || !nonblocking(t->wake[1])) {
#endif
        streamly_rtc_free(t);
        return NULL;
    }
    return t;
}

uint16_t streamly_rtc_port(Transport *t) { return t->port; }
int32_t streamly_rtc_dual(Transport *t) { return t->dual; }

static int32_t receive(Transport *t, uint8_t *data, size_t cap, Endpoint *source,
                       uint32_t ms, int32_t *writable) {
#ifdef _WIN32
    HANDLE events[] = {t->wake, t->network};
    if (writable) *writable = 0;
    const uint64_t until = streamly_rtc_now() + ms;
    for (;;) {
        DWORD ready = WaitForMultipleObjects(2, events, FALSE, ms);
        if (ready == WAIT_TIMEOUT || ready == WAIT_OBJECT_0 || streamly_rtc_stopping(t)) return 0;
        WSANETWORKEVENTS io;
        if (ready != WAIT_OBJECT_0 + 1 || WSAEnumNetworkEvents(t->fd, t->network, &io))
            return io_failure(t);
        if (io.lNetworkEvents & FD_WRITE) {
            if (io.iErrorCode[FD_WRITE_BIT]) return io_failure(t);
            if (writable) *writable = 1;
        }
        if (io.lNetworkEvents & FD_READ) {
            if (io.iErrorCode[FD_READ_BIT]) return io_failure(t);
            break;
        }
        // The initial FD_WRITE can arrive while only a read is requested.
        uint64_t now = streamly_rtc_now();
        if ((writable && *writable) || now >= until) return 0;
        ms = (uint32_t)(until - now);
    }
#else
    struct pollfd p[] = {{.fd = t->fd, .events = POLLIN | (writable ? POLLOUT : 0)},
                         {.fd = t->wake[0], .events = POLLIN}};
    if (writable) *writable = 0;
    const uint64_t until = streamly_rtc_now() + ms;
    int ready;
    for (;;) {
        ready = poll(p, 2, ms);
        if (ready >= 0) break;
        if (errno != EINTR) return io_failure(t);
        uint64_t now = streamly_rtc_now();
        if (now >= until) return 0;
        ms = (uint32_t)(until - now);
    }
    if (!ready) return 0;
    if (streamly_rtc_stopping(t)) return 0;
    if ((p[0].revents | p[1].revents) & (POLLERR | POLLHUP | POLLNVAL)) return io_failure(t);
    if (p[1].revents & POLLIN) {
        uint8_t signals[64];
        if (read(t->wake[0], signals, sizeof signals) < 0 && errno != EINTR && errno != EAGAIN)
            return io_failure(t);
    }
    if (writable) *writable = !!(p[0].revents & POLLOUT);
    if (!(p[0].revents & POLLIN)) return 0;
#endif
    struct sockaddr_storage a;
    socklen_t len = sizeof(a);
#ifdef _WIN32
    if (cap > INT_MAX) return io_failure(t);
    int n = recvfrom(t->fd, (char *)data, (int)cap, 0, (struct sockaddr *)&a, &len);
    if (n == SOCKET_ERROR) {
        int e = WSAGetLastError();
        return e == WSAEWOULDBLOCK || e == WSAEINTR || e == WSAEMSGSIZE ? 0 : io_failure(t);
    }
#else
    ssize_t n = recvfrom(t->fd, data, cap, 0, (struct sockaddr *)&a, &len);
    if (n < 0) return errno == EAGAIN || errno == EINTR ? 0 : io_failure(t);
#endif
    if (a.ss_family == AF_INET6) {
        const struct sockaddr_in6 *v6 = (const struct sockaddr_in6 *)&a;
        *source = (Endpoint){normalize(v6->sin6_addr), ntohs(v6->sin6_port)};
    } else if (a.ss_family == AF_INET) {
        const struct sockaddr_in *v4 = (const struct sockaddr_in *)&a;
        *source = (Endpoint){.ip.bits = ntohl(v4->sin_addr.s_addr), .port = ntohs(v4->sin_port)};
    } else return 0;
    return (int32_t)n;
}

int32_t streamly_rtc_recv(Transport *t, uint8_t *data, size_t cap, Endpoint *source, uint32_t ms) {
    return receive(t, data, cap, source, ms, NULL);
}

int32_t streamly_rtc_recv_writable(Transport *t, uint8_t *data, size_t cap, Endpoint *source,
                           uint32_t ms, int32_t *writable) {
    return receive(t, data, cap, source, ms, writable);
}

static int32_t send_datagram(Transport *t, const Endpoint *dest, const uint8_t *data, size_t n,
                             int fatal) {
    if (n > INT_MAX) return -1;
    struct sockaddr_in v4 = {.sin_family = AF_INET, .sin_port = htons(dest->port)};
    struct sockaddr_in6 v6 = {.sin6_family = AF_INET6, .sin6_port = htons(dest->port)};
    if (t->dual) v6.sin6_addr = as_ipv6(dest->ip);
    else if (dest->ip.v6) return -1;
    else v4.sin_addr.s_addr = htonl(dest->ip.bits);
    const struct sockaddr *addr = t->dual ? (const struct sockaddr *)&v6 : (const struct sockaddr *)&v4;
    socklen_t size = t->dual ? sizeof(v6) : sizeof(v4);
    streamly_rtc_lock(&lifecycle);
    if (streamly_rtc_stopping(t)) {
        streamly_rtc_unlock(&lifecycle);
        return -1;
    }
#ifdef _WIN32
    int r = sendto(t->fd, (const char *)data, (int)n, 0, addr, size);
    int error = r == SOCKET_ERROR ? WSAGetLastError() : 0;
    int result;
    if (r >= 0 && (size_t)r == n) result = 1;
    else if (error == WSAEINTR) result = 3;
    else if (error == WSAENOBUFS) result = 2;
    else if (error == WSAEWOULDBLOCK) result = 0;
    else result = (fatal || error == WSAENOTSOCK) ? io_failure(t) : -1;
#else
    ssize_t r = sendto(t->fd, data, n, 0, addr, size);
    int error = r < 0 ? errno : 0;
    int result;
    if (r == (ssize_t)n) result = 1;
    else if (error == EINTR) result = 3;
    else if (error == ENOBUFS) result = 2;
    else if (error == EAGAIN || error == EWOULDBLOCK) result = 0;
    else result = (fatal || error == EBADF || error == ENOTSOCK) ? io_failure(t) : -1;
#endif
    streamly_rtc_unlock(&lifecycle);
    return result;
}

// Paced originals and DTLS distinguish writable, buffer and interrupt retries.
// Other paths keep their previous sent / transient / failed contract.
int32_t streamly_rtc_send_video(Transport *t, const Endpoint *dest, const uint8_t *data, size_t n) {
    return send_datagram(t, dest, data, n, 0);
}

int32_t streamly_rtc_send_dtls(Transport *t, const Endpoint *dest, const uint8_t *data, size_t n) {
    return send_datagram(t, dest, data, n, 1);
}

static int32_t send_once(Transport *t, const Endpoint *dest, const uint8_t *data, size_t n, int fatal) {
    int32_t result = send_datagram(t, dest, data, n, fatal);
    return result > 1 ? 0 : result;
}

int32_t streamly_rtc_send(Transport *t, const Endpoint *dest, const uint8_t *data, size_t n) {
    return send_once(t, dest, data, n, 1);
}

int32_t streamly_rtc_send_candidate(Transport *t, const Endpoint *dest, const uint8_t *data, size_t n) {
    return send_once(t, dest, data, n, 0);
}

// A repair is disposable. A later NACK can request a fresh packet.
int32_t streamly_rtc_send_rtx(Transport *t, const Endpoint *dest, const uint8_t *data, size_t n) {
    return send_once(t, dest, data, n, 0);
}

int32_t streamly_rtc_random(uint8_t *out, size_t n) { return RAND_bytes_ex(NULL, out, n, 0); }
uint32_t streamly_rtc_crc32(const uint8_t *data, size_t n) { return crc32_z(0, data, n); }

int32_t streamly_rtc_hmac(const uint8_t *key, size_t k, const uint8_t *data, size_t n,
                  uint8_t *out, size_t cap) {
    size_t len = 0;
    return EVP_Q_mac(NULL, "HMAC", NULL, "SHA1", NULL, key, k, data, n, out, cap, &len)
        && len == 20;
}

int32_t streamly_rtc_equal(const uint8_t *a, size_t n, const uint8_t *b, size_t m) {
    return n == m && CRYPTO_memcmp(a, b, n) == 0;
}

// WebRTC authenticates the certificate against the signaling fingerprint
// after the handshake. CA trust cannot authenticate a self-signed peer.
static int allow_self_signed(int ok, X509_STORE_CTX *ctx) {
    (void)ok;
    (void)ctx;
    return 1;
}

static unsigned retransmit(SSL *ssl, unsigned micros) {
    (void)ssl;
    return !micros ? 250000 : micros >= 8000000 ? 16000000 : micros * 2;
}

static int digest(X509 *cert, uint8_t *out, size_t cap) {
    unsigned len = 0;
    return cap == 32 && cert && X509_digest(cert, EVP_sha256(), out, &len) && len == 32;
}

static SSL *new_dtls(SSL_CTX *ctx) {
    SSL *ssl = SSL_new(ctx);
    BIO *in = BIO_new(BIO_s_dgram_mem()), *out = BIO_new(BIO_s_dgram_mem());
    if (!ssl || !in || !out) {
        BIO_free(in);
        BIO_free(out);
        SSL_free(ssl);
        return NULL;
    }
    SSL_set_bio(ssl, in, out);
    SSL_set_verify(ssl, SSL_VERIFY_PEER | SSL_VERIFY_FAIL_IF_NO_PEER_CERT, allow_self_signed);
    SSL_set_options(ssl, SSL_OP_NO_QUERY_MTU | SSL_OP_NO_RENEGOTIATION);
    SSL_set_mtu(ssl, 1200);
    DTLS_set_timer_cb(ssl, retransmit);
    return ssl;
}

int32_t streamly_rtc_identity(Transport *t, uint8_t *out, size_t cap) {
    SSL_CTX *ctx = SSL_CTX_new(DTLS_method());
    EVP_PKEY *key = EVP_PKEY_Q_keygen(NULL, NULL, "EC", "P-256");
    X509 *cert = X509_new();
    uint64_t serial = 0;
    int ok = ctx && key && cert &&
        RAND_bytes((unsigned char *)&serial, sizeof(serial)) == 1 &&
        X509_set_version(cert, 2) &&
        ASN1_INTEGER_set_uint64(X509_get_serialNumber(cert), serial | 1) &&
        X509_gmtime_adj(X509_getm_notBefore(cert), -3600) &&
        X509_gmtime_adj(X509_getm_notAfter(cert), 86400) &&
        X509_set_pubkey(cert, key) &&
        X509_NAME_add_entry_by_txt(X509_get_subject_name(cert), "CN", MBSTRING_ASC,
                                    (const unsigned char *)"streamlyrtc", -1, -1, 0) &&
        X509_set_issuer_name(cert, X509_get_subject_name(cert)) &&
        X509_sign(cert, key, EVP_sha256()) && digest(cert, out, cap) &&
        SSL_CTX_set_min_proto_version(ctx, DTLS1_2_VERSION) &&
        SSL_CTX_set_max_proto_version(ctx, DTLS1_2_VERSION) &&
        SSL_CTX_use_certificate(ctx, cert) && SSL_CTX_use_PrivateKey(ctx, key) &&
        SSL_CTX_set_tlsext_use_srtp(ctx, "SRTP_AES128_CM_SHA1_80") == 0 &&
        (t->ssl = new_dtls(ctx));
    X509_free(cert);
    EVP_PKEY_free(key);
    SSL_CTX_free(ctx);
    return ok;
}

static int initialized;
#ifdef _WIN32
static INIT_ONCE once = INIT_ONCE_STATIC_INIT;
static BOOL CALLBACK init_srtp(PINIT_ONCE state, PVOID arg, PVOID *ctx) {
    (void)state; (void)arg; (void)ctx;
    initialized = srtp_init() == srtp_err_status_ok;
    return TRUE;
}
static void ensure_srtp(void) { InitOnceExecuteOnce(&once, init_srtp, NULL, NULL); }
#else
static pthread_once_t once = PTHREAD_ONCE_INIT;
static void init_srtp(void) { initialized = srtp_init() == srtp_err_status_ok; }
static void ensure_srtp(void) { pthread_once(&once, init_srtp); }
#endif

int32_t streamly_rtc_role(Transport *t, int32_t client) {
    ensure_srtp();
    if (!initialized || !t->ssl || SSL_check_private_key(t->ssl) != 1) return 0;
    if (client) SSL_set_connect_state(t->ssl);
    else SSL_set_accept_state(t->ssl);
    return 1;
}

int32_t streamly_rtc_feed(Transport *t, const uint8_t *data, size_t n) {
    return BIO_write(SSL_get_rbio(t->ssl), data, (int)n) == (int)n;
}

int32_t streamly_rtc_drain(Transport *t, uint8_t *out, size_t cap) {
    BIO *b = SSL_get_wbio(t->ssl);
    return BIO_ctrl_pending(b) ? BIO_read(b, out, (int)cap) : 0;
}

static int outcome(SSL *ssl, int n) {
    if (n > 0) return n;
    switch (SSL_get_error(ssl, n)) {
        case SSL_ERROR_WANT_READ:
        case SSL_ERROR_WANT_WRITE: return 0;
        case SSL_ERROR_ZERO_RETURN: return -2;
        default: return -1;
    }
}

// A rejected Hello can leave a fatal alert or a replay entry behind. Parse it
// with the same DTLS configuration in isolation before selecting its path.
// The caller feeds the accepted record (including any following messages)
// to the live client, which keeps the random and transcript it already sent.
int32_t streamly_rtc_opening(Transport *t, const uint8_t *data, size_t n) {
    ERR_clear_error();
    SSL *trial = new_dtls(SSL_get_SSL_CTX(t->ssl));
    if (!trial) return -1;
    int client = !SSL_is_server(t->ssl);
    int accepted = 0;
    BIO *out = SSL_get_wbio(trial);
    if (client) {
        SSL_set_connect_state(trial);
        if (outcome(trial, SSL_do_handshake(trial)) != 0) goto done;
        // Discard the trial's initial ClientHello. HelloVerifyRequest sends
        // another ClientHello with the cookie and can leave the state unchanged.
        if (BIO_reset(out) != 1) {
            accepted = -1;
            goto done;
        }
    } else {
        SSL_set_accept_state(trial);
    }
    OSSL_HANDSHAKE_STATE before = SSL_get_state(trial);
    if (BIO_write(SSL_get_rbio(trial), data, (int)n) != (int)n) {
        accepted = -1;
        goto done;
    }
    if (outcome(trial, SSL_do_handshake(trial)) == 0 &&
        (BIO_ctrl_pending(out) > 0 || (client && SSL_get_state(trial) != before))) {
        accepted = 1;
        if (!client) {
            SSL_free(t->ssl);
            t->ssl = trial;
            trial = NULL;
        }
    }
done:
    SSL_free(trial);
    ERR_clear_error();
    return accepted;
}

int32_t streamly_rtc_handshake(Transport *t) {
    SSL *ssl = t->ssl;
    ERR_clear_error();
    if (DTLSv1_handle_timeout(ssl) < 0) return -1;
    int result = outcome(ssl, SSL_do_handshake(ssl));
    if (result != -1) return result;
    // An empty client Certificate has a dedicated OpenSSL error. A server
    // omitting its Certificate instead fails the client state transition,
    // or the length check if the certificate list was explicitly empty.
    // A certificate-less OpenSSL server can also send handshake_failure
    // instead of ServerHello. At that point it offered no peer identity.
    int reason = ERR_GET_REASON(ERR_peek_last_error());
    OSSL_HANDSHAKE_STATE state = SSL_get_state(ssl);
    if (reason == SSL_R_PEER_DID_NOT_RETURN_A_CERTIFICATE ||
        reason == SSL_R_NO_CERTIFICATES_RETURNED ||
        reason == SSL_R_SSLV3_ALERT_NO_CERTIFICATE ||
        (state == TLS_ST_CW_CLNT_HELLO && reason == SSL_R_SSLV3_ALERT_HANDSHAKE_FAILURE) ||
        (state == TLS_ST_CR_CERT && reason == SSL_R_LENGTH_MISMATCH) ||
        ((state == TLS_ST_CR_SRVR_HELLO || state == TLS_ST_SW_SRVR_DONE) &&
         reason == SSL_R_UNEXPECTED_MESSAGE)) return -3;
    return -1;
}

int32_t streamly_rtc_peer(Transport *t, uint8_t *out, size_t cap) {
    return digest(SSL_get0_peer_certificate(t->ssl), out, cap);
}

int32_t streamly_rtc_read(Transport *t, uint8_t *out, size_t cap) {
    if (!t->tx || !t->rx) return -1;
    ERR_clear_error();
    return outcome(t->ssl, SSL_read(t->ssl, out, (int)cap));
}

int32_t streamly_rtc_write(Transport *t, const uint8_t *data, size_t n) {
    if (!t->tx || !t->rx) return 0;
    ERR_clear_error();
    int written = outcome(t->ssl, SSL_write(t->ssl, data, (int)n));
    if (written == 0) return 0;
    return written == (int)n ? 1 : -1;
}

static int context(srtp_t *dst, int outbound, uint8_t *key, uint32_t source, uint32_t repair, uint32_t audio) {
    srtp_policy_t p = {0};
    srtp_crypto_policy_set_aes_cm_128_hmac_sha1_80(&p.rtp);
    srtp_crypto_policy_set_aes_cm_128_hmac_sha1_80(&p.rtcp);
    p.ssrc.type = source ? ssrc_specific : (outbound ? ssrc_any_outbound : ssrc_any_inbound);
    p.ssrc.value = source;
    p.key = key;
    p.window_size = REPLAY_WINDOW;
    srtp_policy_t rtx = p;
    if (repair) {
        rtx.ssrc.value = repair;
        p.next = &rtx;
    }
    srtp_policy_t sound = p;
    if (audio) {
        sound.ssrc.value = audio;
        p.next = &sound;
    }
    return srtp_create(dst, &p) == srtp_err_status_ok;
}

// RFC 5764 section 4.2. Never expose exporter bytes across the ABI.
int32_t streamly_rtc_install(Transport *t, uint32_t source, uint32_t repair, uint32_t audio) {
    if (audio && (!source || source == audio || repair == audio)) return 0;
    if (repair && (!source || source == repair)) return 0;
    if (t->tx || t->rx || !SSL_is_init_finished(t->ssl) ||
        !SSL_get0_peer_certificate(t->ssl)) return 0;
    const SRTP_PROTECTION_PROFILE *p = SSL_get_selected_srtp_profile(t->ssl);
    if (!p || p->id != SRTP_AES128_CM_SHA1_80) return 0;
    ensure_srtp();
    const char label[] = "EXTRACTOR-dtls_srtp";
    uint8_t material[60], keys[2][30];
    srtp_t tx = NULL, rx = NULL, video = NULL;
    int ok = initialized && SSL_export_keying_material(t->ssl, material, sizeof(material),
                                                        label, sizeof(label)-1, NULL, 0, 0);
    if (ok) {
        for (int i = 0; i < 2; i++) {
            memcpy(keys[i], material + i*16, 16);
            memcpy(keys[i]+16, material + 32 + i*14, 14);
        }
        int server = SSL_is_server(t->ssl);
        ok = context(&tx, 1, keys[server], 0, 0, 0) && context(&rx, 0, keys[!server], 0, 0, 0);
        // Invalid RTCP can remove a stream from rx. Keep RTP replay
        // history on its own context, pinned to the negotiated SSRCs.
        if (ok && source) ok = context(&video, 0, keys[!server], source, repair, audio);
    }
    OPENSSL_cleanse(material, sizeof(material));
    OPENSSL_cleanse(keys, sizeof(keys));
    if (!ok) {
        if (tx) srtp_dealloc(tx);
        if (rx) srtp_dealloc(rx);
        if (video) srtp_dealloc(video);
        return 0;
    }
    t->tx = tx;
    t->rx = rx;
    t->video = video;
    return 1;
}

int32_t streamly_rtc_unprotect(Transport *t, uint8_t *packet, size_t n) {
    if (!t->video || n <= 22 || n > INT_MAX) return 0;
    int len = (int)n;
    if (srtp_unprotect(t->video, packet, &len) != srtp_err_status_ok) return 0;
    return len;
}

static uint32_t word(const uint8_t *p) {
    uint32_t v;
    memcpy(&v, p, sizeof(v));
    return ntohl(v);
}

// A libSRTP wildcard context creates a stream per SSRC. Bound that list
// before entering the provider. RTP and RTCP share each outbound stream.
static int32_t protect(Transport *t, uint8_t *packet, size_t cap, int32_t n, int control) {
    size_t room = control ? SRTP_MAX_SRTCP_TRAILER_LEN : SRTP_MAX_TRAILER_LEN;
    if (!t->tx || n < (control ? 8 : 12) || n > 65535 ||
        (size_t)n + room > cap || packet[0] >> 6 != 2) return -1;
    uint32_t sender = word(packet + (control ? 4 : 8));
    size_t i = 0;
    while (i < t->sender_count && t->senders[i] != sender) i++;
    if (i == MAX_SOURCES) return -1;
    int len = n;
    srtp_err_status_t result = control ? srtp_protect_rtcp(t->tx, packet, &len)
                                       : srtp_protect(t->tx, packet, &len);
    if (result != srtp_err_status_ok) return -1;
    if (i == t->sender_count) t->senders[t->sender_count++] = sender;
    return len;
}

int32_t streamly_rtc_protect(Transport *t, uint8_t *packet, size_t cap, int32_t n) {
    return protect(t, packet, cap, n, 0);
}

int32_t streamly_rtc_protect_control(Transport *t, uint8_t *packet, size_t cap, int32_t n) {
    return protect(t, packet, cap, n, 1);
}

// SDES chunks end with a zero item and zero padding to the next word.
// Their outer RTCP length alone cannot detect a truncated item or chunk.
static int valid_sdes(const uint8_t *p, size_t n, size_t chunks) {
    size_t at = 4;
    for (size_t i = 0; i < chunks; i++) {
        if (n - at < 8) return 0;
        at += 4; // SSRC or CSRC
        while (at < n && p[at]) {
            if (n - at < 2 || p[at + 1] > n - at - 2) return 0;
            at += 2 + p[at + 1];
        }
        if (at == n) return 0;
        do {
            if (p[at++]) return 0;
        } while (at % 4);
    }
    return at == n;
}

static int valid_bye(const uint8_t *p, size_t n, size_t sources) {
    size_t at = 4 + 4 * sources;
    if (at >= n) return at == n;
    at += 1 + p[at]; // optional reason
    if (at > n || n - at > 3) return 0;
    while (at < n) if (p[at++]) return 0;
    return 1;
}

// Count the delta bytes required by the status chunks without retaining
// feedback. Status 3 acknowledges receipt without a timestamp.
static int valid_twcc(const uint8_t *p, size_t n) {
    static const uint8_t delta_bytes[] = {0, 1, 2, 0};
    if (n < 22) return 0;
    size_t left = (p[14] << 8) | p[15];
    if (!left || left > 4096) return 0;
    size_t at = 20, deltas = 0;
    while (left) {
        if (n - at < 2) return 0;
        unsigned chunk = (p[at] << 8) | p[at + 1];
        at += 2;
        if (!(chunk & 0x8000)) {
            size_t run = chunk & 0x1fff;
            if (!run || run > left) return 0;
            deltas += run * delta_bytes[chunk >> 13];
            left -= run;
        } else {
            int bits = (chunk & 0x4000) ? 2 : 1;
            unsigned mask = (1u << bits) - 1;
            for (int shift = 14 - bits; shift >= 0 && left; shift -= bits) {
                deltas += delta_bytes[(chunk >> shift) & mask];
                left--;
            }
        }
    }
    at += deltas;
    // TWCC may use explicit RTCP padding or implicit zero word alignment.
    if (n % 4) return at == n;
    if (at > n || n - at > 3) return 0;
    while (at < n) if (p[at++]) return 0;
    return 1;
}

// Check the whole compound envelope before admitting a sender or a report.
// Feedback interpretation belongs to the session, after authentication.
static int valid_control(const uint8_t *p, size_t n) {
    while (n) {
        if (n < 4 || p[0] >> 6 != 2 || p[1] < 192 || p[1] > 223) return 0;
        size_t size = (((size_t)p[2] << 8) + p[3] + 1) * 4;
        if (size > n) return 0;
        size_t count = p[0] & 31;
        int twcc = p[1] == 205 && count == 15;
        size_t body = size;
        if (p[0] & 32) {
            size_t pad = p[size - 1];
            if (size != n || !pad || (!twcc && pad % 4) || pad > size - 4) return 0;
            body -= pad;
        }
        if (body < 8 ||
            (p[1] == 200 && body != 28 + 24 * count) ||
            (p[1] == 201 && body != 8 + 24 * count) ||
            (p[1] == 202 && !valid_sdes(p, body, count)) ||
            (p[1] == 203 && !valid_bye(p, body, count)) ||
            (p[1] == 204 && body < 12) ||
            ((p[1] == 205 || p[1] == 206) && body < 12) ||
            (p[1] == 205 && count == 1 && body < 16) ||
            (twcc && !valid_twcc(p, body)) ||
            (p[1] == 206 && count == 1 && body != 12) ||
            (p[1] == 206 && count == 4 && (body < 20 || (body - 12) % 8))) return 0;
        p += size;
        n -= size;
    }
    return 1;
}

int32_t streamly_rtc_control(Transport *t, uint8_t *packet, size_t n) {
    if (!t->rx || n < 8 + CONTROL_TRAILER || n > 65535 ||
        (n - CONTROL_TRAILER) % 4) return 0;
    uint32_t sender = word(packet + 4);
    uint32_t index = word(packet + n - CONTROL_TRAILER) & 0x7fffffff;
    size_t i = 0;
    while (i < t->receiver_count && t->receivers[i].ssrc != sender) i++;
    if (i == MAX_SOURCES) return 0;
    // libSRTP's policy window_size applies only to RTP. Its SRTCP replay
    // database has 128 entries and commits before RTCP parsing. Keep the
    // narrower session window across rejected authenticated compounds.
    ControlSource source = t->receivers[i];
    if (index > source.newest) {
        uint32_t advance = index - source.newest;
        source.seen = advance >= REPLAY_WINDOW ? 0 : source.seen << advance;
        source.newest = index;
    }
    uint32_t age = source.newest - index;
    if (age >= REPLAY_WINDOW || (source.seen & (UINT64_C(1) << age))) return 0;
    int len = (int)n;
    if (srtp_unprotect_rtcp(t->rx, packet, &len) != srtp_err_status_ok) return 0;
    if (!valid_control(packet, (size_t)len)) {
        // Undo the provider's speculative replay advance. Accepted history
        // remains in receivers[] even after the provider recreates a stream.
        srtp_remove_stream(t->rx, htonl(sender));
        return 0;
    }
    source.ssrc = sender;
    source.seen |= UINT64_C(1) << age;
    t->receivers[i] = source;
    if (i == t->receiver_count) t->receiver_count++;
    return len;
}
