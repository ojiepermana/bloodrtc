// First-run identity for the Linux gateway. OpenSSL is linked into the
// executable, so provisioning also works without an openssl CLI or config.
#include <errno.h>
#include <fcntl.h>
#include <openssl/pem.h>
#include <openssl/x509v3.h>
#include <stdio.h>
#include <sys/stat.h>
#include <unistd.h>

static int extension(X509 *cert, int nid, const char *value) {
    X509_EXTENSION *ext = X509V3_EXT_conf_nid(NULL, NULL, nid, value);
    if (!ext) return 0;
    int ok = X509_add_ext(cert, ext, -1);
    X509_EXTENSION_free(ext);
    return ok;
}

static int create_identity(X509 *cert, EVP_PKEY *key, const char *names) {
    X509_NAME *subject = X509_get_subject_name(cert);
    BIGNUM *serial = BN_new();
    int ok = serial && BN_rand(serial, 128, BN_RAND_TOP_ONE, BN_RAND_BOTTOM_ANY) &&
             BN_to_ASN1_INTEGER(serial, X509_get_serialNumber(cert));
    BN_free(serial);
    return ok && subject && X509_set_version(cert, 2) &&
           X509_gmtime_adj(X509_getm_notBefore(cert), -300) &&
           X509_gmtime_adj(X509_getm_notAfter(cert), 365L * 86400) &&
           X509_set_pubkey(cert, key) &&
           X509_NAME_add_entry_by_txt(subject, "CN", MBSTRING_ASC,
               (const unsigned char *)"BloodRTC Gateway", -1, -1, 0) &&
           X509_set_issuer_name(cert, subject) &&
           extension(cert, NID_basic_constraints, "critical,CA:FALSE") &&
           extension(cert, NID_key_usage, "critical,digitalSignature") &&
           extension(cert, NID_ext_key_usage, "serverAuth") &&
           extension(cert, NID_subject_alt_name, names) &&
           X509_sign(cert, key, EVP_sha256()) > 0;
}

static int save_pair(const char *cert_path, const char *key_path, X509 *cert, EVP_PKEY *key) {
    // Exclusive creation protects existing files, including dangling symlinks.
    int flags = O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC;
    int k = open(key_path, flags, 0600);
    if (k < 0) return 0;
    int c = open(cert_path, flags, 0600);
    BIO *kb = BIO_new_fd(k, BIO_NOCLOSE);
    BIO *cb = c < 0 ? NULL : BIO_new_fd(c, BIO_NOCLOSE);
    int ok = kb && cb && PEM_write_bio_PrivateKey(kb, key, NULL, NULL, 0, NULL, NULL) &&
             PEM_write_bio_X509(cb, cert) && fsync(k) == 0 && fsync(c) == 0;
    BIO_free(kb);
    BIO_free(cb);
    if (close(k) != 0) ok = 0;
    if (c >= 0 && close(c) != 0) ok = 0;
    if (!ok) {
        if (c >= 0) unlink(cert_path);
        unlink(key_path);
    }
    return ok;
}

// Never replace an incomplete or invalid identity with a different one.
int gateway_provision(const char *cert_path, const char *key_path, const char *names) {
    struct stat st;
    int cert_missing = lstat(cert_path, &st) < 0 && errno == ENOENT;
    int key_missing = lstat(key_path, &st) < 0 && errno == ENOENT;
    if (!cert_missing && !key_missing) return 1;
    if (cert_missing != key_missing) {
        fprintf(stderr, "Pasangan TLS tidak lengkap. Pulihkan %s. Berkas lain dipertahankan.\n",
                cert_missing ? cert_path : key_path);
        return 0;
    }
    EVP_PKEY *key = EVP_PKEY_Q_keygen(NULL, NULL, "EC", "P-256");
    X509 *cert = X509_new();
    int ok = key && cert && create_identity(cert, key, names) &&
             save_pair(cert_path, key_path, cert, key);
    X509_free(cert);
    EVP_PKEY_free(key);
    if (ok) fprintf(stderr, "Sertifikat TLS mandiri dibuat di %s dan kunci privat di %s.\n",
                    cert_path, key_path);
    return ok;
}
