// Blood owns the sockets and keeps an SSL handle with each pending approval.
#include <arpa/inet.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <openssl/ssl.h>
#include <openssl/err.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <sys/stat.h>

static SSL_CTX *ctx;


uint32_t gateway_mask(uint32_t ip) {
    struct ifaddrs *list;
    if (getifaddrs(&list)) return 0;
    uint32_t mask = 0;
    for (struct ifaddrs *it = list; it; it = it->ifa_next) {
        if (!it->ifa_addr || !it->ifa_netmask || it->ifa_addr->sa_family != AF_INET ||
            !(it->ifa_flags & IFF_UP) || it->ifa_flags & (IFF_LOOPBACK | IFF_POINTOPOINT) ||
            !strncmp(it->ifa_name, "tailscale", 9)) continue;
        if (ntohl(((struct sockaddr_in *)it->ifa_addr)->sin_addr.s_addr) == ip)
            mask = ntohl(((struct sockaddr_in *)it->ifa_netmask)->sin_addr.s_addr);
    }
    freeifaddrs(list);
    return mask;
}

int gateway_provision(const char *cert_path, const char *key_path, const char *names);

int32_t gateway_init(const unsigned char *names, size_t len, unsigned char *fingerprint, size_t capacity) {
    signal(SIGPIPE, SIG_IGN);
    umask(0077);
    ctx = SSL_CTX_new(TLS_server_method());
    const char *cert = getenv("CERT"), *key = getenv("KEY");
    if (!cert && !key) {
        cert = "gateway-cert.pem";
        key = "gateway-key.pem";
    }
    if (!ctx || !cert || !key || !*cert || !*key || capacity != 32 || len >= 512) return 0;
    char san[512];
    memcpy(san, names, len);
    san[len] = 0;
    unsigned int size = 0;
    return gateway_provision(cert, key, san) &&
           SSL_CTX_set_min_proto_version(ctx, TLS1_2_VERSION) &&
           SSL_CTX_use_certificate_chain_file(ctx, cert) == 1 &&
           SSL_CTX_use_PrivateKey_file(ctx, key, SSL_FILETYPE_PEM) == 1 &&
           SSL_CTX_check_private_key(ctx) == 1 &&
           X509_digest(SSL_CTX_get0_certificate(ctx), EVP_sha256(), fingerprint, &size) && size == 32;
}

int32_t gateway_ready(int32_t fd, int32_t ms) {
    struct pollfd p = {fd, POLLIN, 0};
    return poll(&p, 1, ms);
}

uint64_t gateway_accept(int32_t fd) {
    struct timeval timeout = {5, 0};
    if (setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof timeout) ||
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof timeout)) return 0;
    ERR_clear_error();
    SSL *client = SSL_new(ctx);
    if (!client || !SSL_set_fd(client, fd) || SSL_accept(client) != 1) {
        SSL_free(client);
        return 0;
    }
    return (uintptr_t)client;
}

uint32_t gateway_peer(int32_t fd) {
    struct sockaddr_in peer;
    socklen_t size = sizeof peer;
    if (getpeername(fd, (struct sockaddr *)&peer, &size)) return 0;
    return ntohl(peer.sin_addr.s_addr);
}

int32_t gateway_read(uint64_t handle, unsigned char *data, size_t size) {
    SSL *client = (SSL *)(uintptr_t)handle;
    return SSL_read(client, data, (int)size);
}

// No pipelining. A close during approval must also close the LAN request.
int32_t gateway_disconnected(uint64_t handle) {
    SSL *client = (SSL *)(uintptr_t)handle;
    unsigned char byte;
    return gateway_ready(SSL_get_fd(client), 0) > 0 && SSL_peek(client, &byte, 1) <= 0;
}

void gateway_write(uint64_t handle, const unsigned char *data, size_t size) {
    SSL *client = (SSL *)(uintptr_t)handle;
    if (SSL_write_ex(client, data, size, &size)) SSL_shutdown(client);
}

void gateway_close(uint64_t handle) {
    SSL_free((SSL *)(uintptr_t)handle);
}

int32_t gateway_equal(const unsigned char *a, size_t n, const unsigned char *b, size_t m) {
    return n == m && !CRYPTO_memcmp(a, b, n);
}
