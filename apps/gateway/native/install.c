#include <fcntl.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <unistd.h>

#pragma clang diagnostic ignored "-Wc23-extensions"
static const char installer[] = {
#embed "install.sh"
    , 0
};

// Replace the process so the CLI returns the installer or sudo exit status.
int32_t gateway_install(void) {
    if (geteuid() != 0) {
        char path[PATH_MAX];
        ssize_t len = readlink("/proc/self/exe", path, sizeof path);
        if (len <= 0 || len >= (ssize_t)sizeof path) return -1;
        path[len] = 0;
        execl("/usr/bin/sudo", "sudo", "--", path, "install", (char *)NULL);
        perror("Jalankan ./streamly-gate install sebagai root");
        return -1;
    }
    // Pin this exact executable even if the source path changes during install.
    int fd = open("/proc/self/exe", O_RDONLY);
    if (fd < 0) return -1;
    char source[64];
    snprintf(source, sizeof source, "/proc/self/fd/%d", fd);
    execl("/bin/sh", "sh", "-ec", installer, "streamly-gate install", source, (char *)NULL);
    perror("/bin/sh");
    close(fd);
    return -1;
}
