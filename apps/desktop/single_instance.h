// One GUI process per role across all accounts, build directories and copies.
// Only the owner's private macOS directory carries launch requests.
#import <AppKit/AppKit.h>
#include <errno.h>
#include <fcntl.h>
#include <sys/file.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <unistd.h>

static NSString *desktopLockPath(const char *role) {
    return [NSString stringWithFormat:@"/Users/Shared/.local.bloodrtc.%s.lock", role];
}

static NSString *desktopSocketPath(const char *role) {
    char directory[PATH_MAX];
    size_t size = confstr(_CS_DARWIN_USER_TEMP_DIR, directory, sizeof directory);
    struct stat st;
    if (!size || size > sizeof directory || stat(directory, &st) ||
        st.st_uid != geteuid() || (st.st_mode & 0077)) return nil;
    return [[NSString stringWithUTF8String:directory]
        stringByAppendingPathComponent:[NSString stringWithFormat:@"local.bloodrtc.%s.sock", role]];
}

// The shared inode contains no data and is never removed or replaced. Reusing
// it avoids a race between the departing owner and simultaneous new launches.
static int openDesktopLock(const char *role) {
    const char *path = desktopLockPath(role).fileSystemRepresentation;
    int flags = O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC;
    int fd = open(path, flags | O_CREAT | O_EXCL, 0444);
    if (fd >= 0) {
        // A development shell may have a restrictive umask.
        if (fchmod(fd, 0444) == 0) return fd;
    } else if (errno == EEXIST) {
        fd = open(path, flags);
        struct stat st;
        if (fd >= 0 && !fstat(fd, &st) && S_ISREG(st.st_mode) && st.st_nlink == 1) return fd;
    }
    if (fd >= 0) close(fd);
    return -1;
}

static int desktopInbox = -1;
static struct sockaddr_un desktopEndpoint;
static void removeDesktopSocket(void) {
    // The kernel drops the lock at process exit, after this cleanup.
    if (desktopInbox >= 0) unlink(desktopEndpoint.sun_path);
}

// Returns 1 to start the GUI, 0 after forwarding, -1 on failure. Fail closed
// if the exclusive lock cannot be established. The helper and CLI demos do
// not call this function.
static int claimDesktopInstance(const char *role, const uint8_t *address, size_t length) {
    @autoreleasepool {
        uint8_t packet[1025] = {1};
        if (length >= sizeof packet || desktopInbox >= 0) return -1;
        if (length) memcpy(packet + 1, address, length);
        NSString *path = desktopSocketPath(role);
        if (![path getFileSystemRepresentation:desktopEndpoint.sun_path maxLength:sizeof desktopEndpoint.sun_path]) return -1;
        desktopEndpoint.sun_family = AF_UNIX;
        desktopEndpoint.sun_len = SUN_LEN(&desktopEndpoint);
        int lock = openDesktopLock(role);
        if (lock < 0) return -1;
        int fd = socket(AF_UNIX, SOCK_DGRAM, 0);
        int result = -1;
        if (fd >= 0 && !fcntl(fd, F_SETFD, FD_CLOEXEC) && !fcntl(fd, F_SETFL, O_NONBLOCK)) {
            // A simultaneous launch can observe the lock just before bind.
            // Retry briefly, also allowing takeover if the first app exits.
            for (int attempt = 0; attempt < 40; attempt++) {
                if (flock(lock, LOCK_EX | LOCK_NB) == 0) {
                    // Only the lock holder may remove an endpoint left by a crash.
                    struct stat st;
                    if (!lstat(desktopEndpoint.sun_path, &st)) {
                        if (!S_ISSOCK(st.st_mode) || st.st_uid != geteuid() || unlink(desktopEndpoint.sun_path)) break;
                    } else if (errno != ENOENT) break;
                    if (bind(fd, (struct sockaddr *)&desktopEndpoint, desktopEndpoint.sun_len)) break;
                    desktopInbox = fd;
                    atexit(removeDesktopSocket);
                    // Both descriptors live until exit, including during GUI teardown.
                    return 1;
                }
                if (errno != EWOULDBLOCK) break;
                if (sendto(fd, packet, length + 1, 0, (struct sockaddr *)&desktopEndpoint,
                           desktopEndpoint.sun_len) == (ssize_t)length + 1) {
                    result = 0;
                    break;
                }
                if (errno != ENOENT && errno != ECONNREFUSED && errno != EAGAIN && errno != ENOBUFS) break;
                usleep(10000);
            }
        }
        if (fd >= 0) close(fd);
        close(lock);
        return result;
    }
}

// The Blood window thread consumes one complete datagram at a time. Byte 0
// marks a reopen, any remaining bytes are the Viewer's --connect argument.
static size_t takeDesktopLaunch(uint8_t *packet, size_t capacity) {
    if (desktopInbox < 0 || !capacity) return 0;
    struct iovec data = {.iov_base = packet, .iov_len = capacity};
    struct msghdr message = {.msg_iov = &data, .msg_iovlen = 1};
    ssize_t n = recvmsg(desktopInbox, &message, MSG_DONTWAIT);
    if (n < 1 || (message.msg_flags & MSG_TRUNC) || packet[0] != 1) return 0;
    return (size_t)n;
}
