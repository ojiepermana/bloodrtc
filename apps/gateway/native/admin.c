// Version 1 stores the email, a random salt and a PBKDF2-SHA256 verifier.
#include <errno.h>
#include <fcntl.h>
#include <openssl/evp.h>
#include <openssl/rand.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <strings.h>
#include <sys/stat.h>
#include <unistd.h>

struct account {
    unsigned char version;
    char email[255];
    unsigned char salt[16], verifier[32];
};
static struct account admin;

static int valid_email(const char *s) {
    const char *at = strchr(s, '@');
    if (!at || at == s || strchr(at + 1, '@') || at[1] == '.' || !strchr(at + 1, '.') ||
        s[strlen(s)-1] == '.' || strstr(s, "..")) return 0;
    for (; *s; ++s) if (*s <= 32 || *s >= 127 || *s == ':') return 0;
    return 1;
}

static int derive(const char *password, int length, const unsigned char salt[16], unsigned char out[32]) {
    return PKCS5_PBKDF2_HMAC(password, length, salt, 16,
                             600000, EVP_sha256(), 32, out);
}

static int valid_password(const unsigned char *password, size_t len) {
    size_t chars = 0;
    if (len > 255) return 0;
    for (size_t i = 0; i < len; i++) {
        if (password[i] < 32 || password[i] == 127) return 0;
        if ((password[i] & 0xc0) != 0x80) chars++;
    }
    return chars >= 15;
}

int32_t gateway_create_admin(void) {
    if (!isatty(STDIN_FILENO)) {
        fprintf(stderr, "Gunakan terminal interaktif untuk membuat admin.\n");
        return 0;
    }
    char email[257], password[257] = {0};
    fprintf(stderr, "Email admin pertama: ");
    if (!fgets(email, sizeof email, stdin)) return 0;
    size_t n = strcspn(email, "\r\n");
    email[n] = 0;
    if (n >= sizeof admin.email || !valid_email(email)) {
        fprintf(stderr, "Alamat email tidak valid.\n");
        return 0;
    }
    memcpy(admin.email, email, n + 1);
    admin.version = 1;
    int ok = EVP_read_pw_string(password, sizeof password, "Kata sandi admin (minimal 15 karakter, maks. 255 byte): ", 1) == 0 &&
             strlen(password) >= 15 && strlen(password) <= 255;
    ok = ok && valid_password((const unsigned char *)password, strlen(password));
    if (!ok) fprintf(stderr, "Kata sandi tidak valid atau konfirmasi tidak cocok.\n");
    ok = ok && RAND_bytes(admin.salt, sizeof admin.salt) && derive(password, strlen(password), admin.salt, admin.verifier);
    OPENSSL_cleanse(password, sizeof password);
    if (!ok) return 0;
    int fd = open("gateway-admin", O_WRONLY | O_CREAT | O_EXCL, 0600);
    if (fd < 0) { perror("gateway-admin"); return 0; }
    ok = write(fd, &admin, sizeof admin) == sizeof admin && fsync(fd) == 0;
    if (close(fd) || !ok) { unlink("gateway-admin"); return 0; }
    return 1;
}

int32_t gateway_load_admin(void) {
    int fd = open("gateway-admin", O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
    if (fd < 0) return errno == ENOENT ? 0 : -1;
    struct stat st;
    int ok = !fstat(fd, &st) && S_ISREG(st.st_mode) && !(st.st_mode & 077) &&
        st.st_size == sizeof admin && read(fd, &admin, sizeof admin) == sizeof admin &&
        admin.version == 1 && !admin.email[254] && valid_email(admin.email);
    close(fd);
    return ok ? 1 : -1;
}

int32_t gateway_login(const unsigned char *email, size_t n, const unsigned char *password, size_t len) {
    unsigned char check[32];
    if (!len || len > 255 || !derive((const char *)password, len, admin.salt, check)) return 0;
    int ok = !CRYPTO_memcmp(check, admin.verifier, sizeof check) &&
             n == strlen(admin.email) && !strncasecmp((const char *)email, admin.email, n);
    OPENSSL_cleanse(check, sizeof check);
    return ok;
}

uint32_t gateway_primary(unsigned char *out, size_t capacity) {
    size_t n = strlen(admin.email);
    if (n > capacity) return 0;
    memcpy(out, admin.email, n);
    return n;
}

int32_t gateway_email(const unsigned char *email, size_t n) {
    char text[255];
    if (n >= sizeof text || memchr(email, 0, n)) return 0;
    memcpy(text, email, n);
    text[n] = 0;
    return valid_email(text);
}

// All accounts use the same password policy and OpenSSL verifier as the installer.
int32_t gateway_make_secret(const unsigned char *password, size_t len, unsigned char *out, size_t capacity) {
    return capacity == 48 && valid_password(password, len) && RAND_bytes(out, 16) &&
           derive((const char *)password, len, out, out + 16);
}

int32_t gateway_check_secret(const unsigned char *password, size_t len, const unsigned char *record, size_t n) {
    unsigned char check[32];
    if (n != 48 || !len || len > 255 || !derive((const char *)password, len, record, check)) return 0;
    int ok = !CRYPTO_memcmp(check, record + 16, 32);
    OPENSSL_cleanse(check, sizeof check);
    return ok;
}
