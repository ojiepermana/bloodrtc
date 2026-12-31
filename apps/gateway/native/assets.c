// build.sh creates this header in an isolated build directory. Source-only
// builds can still run the Blood tests without a prebuilt browser module.
#include <stdint.h>
#include <string.h>

struct asset {
    const char *name;
    const unsigned char *bytes;
    size_t length;
};

#if __has_include("assets.inc")
#include "assets.inc"
#else
static const struct asset assets[] = {{NULL, NULL, 0}};
#endif

// Return the exact byte count on both the size query and the copy. Wasm
// contains embedded NULs, so the payload length never comes from strlen.
uint64_t gateway_asset(const unsigned char *name, size_t len, unsigned char *out, size_t capacity) {
    for (size_t i = 0; i < sizeof assets / sizeof assets[0]; ++i) {
        const struct asset *a = &assets[i];
        if (a->name && strlen(a->name) == len && !memcmp(a->name, name, len)) {
            if (capacity >= a->length) memcpy(out, a->bytes, a->length);
            return a->length;
        }
    }
    return 0;
}
