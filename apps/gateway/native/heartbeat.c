// Only the registered Host's status and Viewer challenge are queried.
// A discovered address is a hint. Blood checks its subnet and signed identity.
#include <arpa/inet.h>
#include <errno.h>
#include <openssl/evp.h>
#include <openssl/rand.h>
#include <openssl/x509.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

static int64_t millis(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1000LL + t.tv_nsec / 1000000;
}

int32_t gateway_nonce(unsigned char *out, size_t n) {
    unsigned char bytes[16];
    if (n != 36 || RAND_bytes(bytes, sizeof bytes) != 1) return 0;
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    const char *hex = "0123456789ABCDEF";
    for (int i=0; i<16; ++i) {
        if (i==4 || i==6 || i==8 || i==10) *out++ = '-';
        *out++ = hex[bytes[i] >> 4];
        *out++ = hex[bytes[i] & 15];
    }
    return 1;
}

static int decode_key(const unsigned char *key, size_t n, unsigned char raw[66]) {
    return n == 88 && key[87] == '=' && key[86] != '=' &&
           EVP_DecodeBlock(raw, key, 88) == 66 && raw[0] == 4;
}

int32_t gateway_verify_host(const unsigned char *key, size_t kn,
                            const unsigned char *proof, size_t pn,
                            const unsigned char *message, size_t len) {
    // SubjectPublicKeyInfo header for an uncompressed P-256 public key.
    unsigned char der[92] = {0x30,0x59,0x30,0x13,0x06,0x07,0x2a,0x86,0x48,0xce,0x3d,
        0x02,0x01,0x06,0x08,0x2a,0x86,0x48,0xce,0x3d,0x03,0x01,0x07,0x03,0x42,0x00};
    unsigned char signature[96];
    if (!decode_key(key,kn,der+26) || pn < 4 || pn > 128 || pn%4) return 0;
    int size = EVP_DecodeBlock(signature, proof, (int)pn);
    if (size < 3) return 0;
    size -= (proof[pn-1]=='=') + (proof[pn-2]=='=');
    const unsigned char *p = der;
    EVP_PKEY *pub = d2i_PUBKEY(NULL, &p, 91);
    EVP_MD_CTX *ctx = EVP_MD_CTX_new();
    int ok = ctx && pub && EVP_DigestVerifyInit(ctx,NULL,EVP_sha256(),NULL,pub)==1 &&
        EVP_DigestVerify(ctx,signature,size,message,len)==1;
    EVP_MD_CTX_free(ctx);
    EVP_PKEY_free(pub);
    return ok;
}

static int wait_io(int fd, short events, int64_t deadline) {
    int64_t left = deadline - millis();
    struct pollfd p = {fd, events, 0};
    return left > 0 && poll(&p,1,(int)left)>0 && (p.revents & events);
}

uint32_t gateway_probe(uint32_t ip, const unsigned char *request, size_t len,
                       unsigned char *out, size_t capacity) {
    struct sockaddr_in dest = {.sin_family=AF_INET, .sin_port=htons(7445), .sin_addr.s_addr=htonl(ip)};
    int fd = socket(AF_INET, SOCK_STREAM|SOCK_NONBLOCK|SOCK_CLOEXEC, 0);
    if (fd < 0) return 0;
    int64_t end = millis()+900;
    size_t used = 0;
    if ((connect(fd,(struct sockaddr *)&dest,sizeof dest)==0 || errno==EINPROGRESS) &&
        wait_io(fd,POLLOUT,end) && send(fd,request,len,MSG_NOSIGNAL)==(ssize_t)len) {
        while (used < capacity && wait_io(fd,POLLIN,end)) {
            ssize_t n=recv(fd,out+used,capacity-used,0);
            if (n<=0) break;
            used += n;
        }
    }
    close(fd);
    return (uint32_t)used;
}

// Legacy unicast mDNS query for the exact Bonjour service advertised by Host.
uint32_t gateway_locate(uint32_t lan, const unsigned char *key, size_t len) {
    unsigned char raw[66], digest[32];
    if (!decode_key(key,len,raw) || !EVP_Digest(raw,65,digest,NULL,EVP_sha256(),NULL)) return 0;
    unsigned char q[64] = {0,0,0,0,0,1};
    if (RAND_bytes(q,2)!=1) return 0;
    q[12]=16;
    for (int i=0;i<8;++i) snprintf((char *)q+13+i*2,3,"%02X",digest[i]);
    const unsigned char suffix[]="\x09_bloodrtc\x04_tcp\x05local\0\0\x21\0\x01";
    memcpy(q+29,suffix,sizeof suffix-1);
    struct sockaddr_in src={.sin_family=AF_INET,.sin_addr.s_addr=htonl(lan)};
    struct sockaddr_in dest={.sin_family=AF_INET,.sin_port=htons(5353),.sin_addr.s_addr=inet_addr("224.0.0.251")};
    int fd=socket(AF_INET,SOCK_DGRAM|SOCK_CLOEXEC,0);
    if (fd<0) return 0;
    unsigned char reply[2048];
    uint32_t found=0;
    socklen_t size=sizeof src;
    if (!bind(fd,(struct sockaddr *)&src,size) &&
        !setsockopt(fd,IPPROTO_IP,IP_MULTICAST_IF,&src.sin_addr,sizeof src.sin_addr) &&
        sendto(fd,q,29+sizeof suffix-1,0,(struct sockaddr *)&dest,size)>0 &&
        wait_io(fd,POLLIN,millis()+450) &&
        recvfrom(fd,reply,sizeof reply,0,(struct sockaddr *)&src,&size)>=12 &&
        src.sin_port==htons(5353) && !memcmp(reply,q,2) && (reply[2]&128) && (reply[6]||reply[7]))
        found=ntohl(src.sin_addr.s_addr);
    close(fd);
    return found;
}
