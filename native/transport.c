// Opaque provider state. Only the session owner calls these operations.
// UDP endpoints cross the ABI as host-order (IPv4 << 16) | port.
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <pthread.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <openssl/err.h>
#include <openssl/rand.h>
#include <openssl/ssl.h>
#include <srtp2/srtp.h>
#include <zlib.h>

typedef struct {
    int fd;
    uint16_t port;
    SSL *ssl;
    srtp_t tx, rx;
} Transport;

uint64_t brtc_now(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (uint64_t)t.tv_sec * 1000 + t.tv_nsec / 1000000;
}

void brtc_free(Transport *t) {
    if (!t) return;
    if (t->tx) srtp_dealloc(t->tx);
    if (t->rx) srtp_dealloc(t->rx);
    SSL_free(t->ssl);
    if (t->fd >= 0) close(t->fd);
    free(t);
}

Transport *brtc_bind(void) {
    Transport *t = calloc(1, sizeof(*t));
    if (!t) return NULL;
    struct sockaddr_in a = {.sin_family = AF_INET};
    socklen_t size = sizeof(a);
    t->fd = socket(AF_INET, SOCK_DGRAM, 0);
    if (t->fd < 0 || fcntl(t->fd, F_SETFD, FD_CLOEXEC) < 0 ||
        fcntl(t->fd, F_SETFL, O_NONBLOCK) < 0 ||
        bind(t->fd, (struct sockaddr *)&a, size) ||
        getsockname(t->fd, (struct sockaddr *)&a, &size)) {
        brtc_free(t);
        return NULL;
    }
    t->port = ntohs(a.sin_port);
    return t;
}

uint16_t brtc_port(Transport *t) { return t->port; }

int32_t brtc_recv(Transport *t, uint8_t *data, size_t cap, uint64_t *source, uint32_t ms) {
    struct pollfd p = {.fd = t->fd, .events = POLLIN};
    int ready = poll(&p, 1, ms);
    if (ready <= 0) return ready < 0 && errno != EINTR ? -1 : 0;
    struct sockaddr_in a;
    socklen_t len = sizeof(a);
    ssize_t n = recvfrom(t->fd, data, cap, 0, (struct sockaddr *)&a, &len);
    if (n < 0) return errno == EAGAIN || errno == EINTR ? 0 : -1;
    *source = ((uint64_t)ntohl(a.sin_addr.s_addr) << 16) | ntohs(a.sin_port);
    return (int32_t)n;
}

int32_t brtc_send(Transport *t, uint64_t dest, const uint8_t *data, size_t n) {
    struct sockaddr_in a = {
        .sin_family = AF_INET, .sin_port = htons((uint16_t)dest),
        .sin_addr.s_addr = htonl((uint32_t)(dest >> 16))
    };
    ssize_t r = sendto(t->fd, data, n, 0, (struct sockaddr *)&a, sizeof(a));
    if (r < 0 && (errno == EAGAIN || errno == ENOBUFS || errno == EINTR)) return 0;
    return r == (ssize_t)n ? 1 : -1;
}

int32_t brtc_random(uint8_t *out, size_t n) { return RAND_bytes_ex(NULL, out, n, 0); }
uint32_t brtc_crc32(const uint8_t *data, size_t n) { return crc32_z(0, data, n); }

int32_t brtc_hmac(const uint8_t *key, size_t k, const uint8_t *data, size_t n,
                  uint8_t *out, size_t cap) {
    size_t len = 0;
    return EVP_Q_mac(NULL, "HMAC", NULL, "SHA1", NULL, key, k, data, n, out, cap, &len)
        && len == 20;
}

int32_t brtc_equal(const uint8_t *a, size_t n, const uint8_t *b, size_t m) {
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

int32_t brtc_identity(Transport *t, uint8_t *out, size_t cap) {
    SSL_CTX *ctx = SSL_CTX_new(DTLS_method());
    EVP_PKEY *key = EVP_PKEY_Q_keygen(NULL, NULL, "EC", "P-256");
    X509 *cert = X509_new();
    BIO *in = BIO_new(BIO_s_dgram_mem()), *outgoing = BIO_new(BIO_s_dgram_mem());
    uint64_t serial = 0;
    int ok = ctx && key && cert && in && outgoing &&
        RAND_bytes((unsigned char *)&serial, sizeof(serial)) == 1 &&
        X509_set_version(cert, 2) &&
        ASN1_INTEGER_set_uint64(X509_get_serialNumber(cert), serial | 1) &&
        X509_gmtime_adj(X509_getm_notBefore(cert), -3600) &&
        X509_gmtime_adj(X509_getm_notAfter(cert), 86400) &&
        X509_set_pubkey(cert, key) &&
        X509_NAME_add_entry_by_txt(X509_get_subject_name(cert), "CN", MBSTRING_ASC,
                                    (const unsigned char *)"bloodrtc", -1, -1, 0) &&
        X509_set_issuer_name(cert, X509_get_subject_name(cert)) &&
        X509_sign(cert, key, EVP_sha256()) && digest(cert, out, cap) &&
        SSL_CTX_set_min_proto_version(ctx, DTLS1_2_VERSION) &&
        SSL_CTX_set_max_proto_version(ctx, DTLS1_2_VERSION) &&
        SSL_CTX_use_certificate(ctx, cert) && SSL_CTX_use_PrivateKey(ctx, key) &&
        SSL_CTX_set_tlsext_use_srtp(ctx, "SRTP_AES128_CM_SHA1_80") == 0 &&
        (t->ssl = SSL_new(ctx));
    if (ok) {
        SSL_set_bio(t->ssl, in, outgoing);
        SSL_set_verify(t->ssl, SSL_VERIFY_PEER | SSL_VERIFY_FAIL_IF_NO_PEER_CERT, allow_self_signed);
        SSL_set_options(t->ssl, SSL_OP_NO_QUERY_MTU | SSL_OP_NO_RENEGOTIATION);
        SSL_set_mtu(t->ssl, 1200);
        DTLS_set_timer_cb(t->ssl, retransmit);
    } else {
        BIO_free(in);
        BIO_free(outgoing);
    }
    X509_free(cert);
    EVP_PKEY_free(key);
    SSL_CTX_free(ctx);
    return ok;
}

void brtc_role(Transport *t, int32_t client) {
    if (client) SSL_set_connect_state(t->ssl);
    else SSL_set_accept_state(t->ssl);
}

int32_t brtc_feed(Transport *t, const uint8_t *data, size_t n) {
    return BIO_write(SSL_get_rbio(t->ssl), data, (int)n) == (int)n;
}

int32_t brtc_drain(Transport *t, uint8_t *out, size_t cap) {
    BIO *b = SSL_get_wbio(t->ssl);
    return BIO_ctrl_pending(b) ? BIO_read(b, out, (int)cap) : 0;
}

static int outcome(SSL *ssl, int n) {
    if (n > 0) return n;
    switch (SSL_get_error(ssl, n)) {
        case SSL_ERROR_WANT_READ:
        case SSL_ERROR_WANT_WRITE: return 0;
        case SSL_ERROR_ZERO_RETURN: return -2;
        default:
            return ERR_GET_REASON(ERR_peek_last_error()) == SSL_R_PEER_DID_NOT_RETURN_A_CERTIFICATE ? -3 : -1;
    }
}

int32_t brtc_handshake(Transport *t) {
    ERR_clear_error();
    if (DTLSv1_handle_timeout(t->ssl) < 0) return -1;
    return outcome(t->ssl, SSL_do_handshake(t->ssl));
}

int32_t brtc_peer(Transport *t, uint8_t *out, size_t cap) {
    return digest(SSL_get0_peer_certificate(t->ssl), out, cap);
}

int32_t brtc_read(Transport *t, uint8_t *out, size_t cap) {
    ERR_clear_error();
    return outcome(t->ssl, SSL_read(t->ssl, out, (int)cap));
}

int32_t brtc_write(Transport *t, const uint8_t *data, size_t n) {
    ERR_clear_error();
    return SSL_write(t->ssl, data, (int)n) == (int)n;
}

static pthread_once_t once = PTHREAD_ONCE_INIT;
static int initialized;
static void init_srtp(void) { initialized = srtp_init() == srtp_err_status_ok; }

static int context(srtp_t *dst, int outbound, uint8_t *key) {
    srtp_policy_t p = {0};
    srtp_crypto_policy_set_aes_cm_128_hmac_sha1_80(&p.rtp);
    srtp_crypto_policy_set_aes_cm_128_hmac_sha1_80(&p.rtcp);
    p.ssrc.type = outbound ? ssrc_any_outbound : ssrc_any_inbound;
    p.key = key;
    p.window_size = 64;
    return srtp_create(dst, &p) == srtp_err_status_ok;
}

// RFC 5764 section 4.2. Never expose exporter bytes across the ABI.
int32_t brtc_install(Transport *t) {
    const SRTP_PROTECTION_PROFILE *p = SSL_get_selected_srtp_profile(t->ssl);
    if (!p || p->id != SRTP_AES128_CM_SHA1_80) return 0;
    pthread_once(&once, init_srtp);
    const char label[] = "EXTRACTOR-dtls_srtp";
    uint8_t material[60], keys[2][30];
    int ok = initialized && SSL_export_keying_material(t->ssl, material, sizeof(material),
                                                        label, sizeof(label)-1, NULL, 0, 0);
    if (ok) {
        for (int i = 0; i < 2; i++) {
            memcpy(keys[i], material + i*16, 16);
            memcpy(keys[i]+16, material + 32 + i*14, 14);
        }
        int server = SSL_is_server(t->ssl);
        ok = context(&t->tx, 1, keys[server]) && context(&t->rx, 0, keys[!server]);
    }
    OPENSSL_cleanse(material, sizeof(material));
    OPENSSL_cleanse(keys, sizeof(keys));
    return ok;
}

int32_t brtc_protect(Transport *t, uint8_t *packet, size_t cap, int32_t n) {
    int len = n;
    if (!t->tx || n < 12 || (size_t)n + SRTP_MAX_TRAILER_LEN > cap) return -1;
    return srtp_protect(t->tx, packet, &len) == srtp_err_status_ok ? len : -1;
}

int32_t brtc_control(Transport *t, uint8_t *packet, size_t n) {
    int len = (int)n;
    return t->rx && n >= 22 && srtp_unprotect_rtcp(t->rx, packet, &len) == srtp_err_status_ok;
}
