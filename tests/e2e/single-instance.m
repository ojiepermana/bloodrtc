// The same test executable plays both roles. No app or real role is launched.
#import <AppKit/AppKit.h>
#include <assert.h>
#include <fcntl.h>
#include <poll.h>
#include <spawn.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>
#import "../../apps/desktop/single_instance.h"

extern char **environ;
typedef struct { pid_t pid; int fd; } Child;

static char nextByte(int fd) {
    struct pollfd peer = {.fd=fd, .events=POLLIN};
    char byte;
    assert(poll(&peer, 1, 5000) == 1 && read(fd, &byte, 1) == 1);
    return byte;
}

// Wait at a barrier so fresh processes race the initial lock and socket setup.
static int contender(const char *role, const char *address) {
    assert(strlen(role) == 9 && (*role == 'h' || *role == 'v') &&
           strspn(role + 1, "0123456789abcdef") == 8);
    int fd = STDIN_FILENO;
    assert(write(fd, "R", 1) == 1);
    assert(nextByte(fd) == 'G');
    int result = claimDesktopInstance(role, (const uint8_t *)address, strlen(address));
    assert(result == 1 || result == 0);
    assert(write(fd, result ? "P" : "D", 1) == 1);
    if (!result) return 0;
    struct pollfd peer = {.fd=fd, .events=POLLIN};
    while (poll(&peer, 1, 5) == 0) {
        @autoreleasepool {
            uint8_t packet[1024];
            size_t n = takeDesktopLaunch(packet, sizeof packet);
            if (n) {
                assert(n <= sizeof packet && packet[0] == 1);
                assert(write(fd, packet, n) == (ssize_t)n);
            }
        }
    }
    return 0;
}

static Child start(char *executable, const char *role, const char *address) {
    int pair[2];
    assert(socketpair(AF_UNIX, SOCK_STREAM, 0, pair) == 0);
    assert(fcntl(pair[0], F_SETFD, FD_CLOEXEC) == 0);
    posix_spawn_file_actions_t actions;
    assert(!posix_spawn_file_actions_init(&actions));
    assert(!posix_spawn_file_actions_adddup2(&actions, pair[1], STDIN_FILENO));
    assert(!posix_spawn_file_actions_addclose(&actions, pair[1]));
    char *args[] = {executable, (char *)role, (char *)address, NULL};
    Child child = {.fd=pair[0]};
    assert(!posix_spawn(&child.pid, executable, &actions, NULL, args, environ));
    posix_spawn_file_actions_destroy(&actions);
    close(pair[1]);
    assert(nextByte(child.fd) == 'R');
    return child;
}

static void finish(Child child, BOOL crash) {
    if (crash) assert(kill(child.pid, SIGKILL) == 0);
    close(child.fd);
    int status;
    assert(waitpid(child.pid, &status, 0) == child.pid);
    if (crash) assert(WIFSIGNALED(status) && WTERMSIG(status) == SIGKILL);
    else assert(WIFEXITED(status) && WEXITSTATUS(status) == 0);
}

static void forwardLaunch(char *executable, const char *role, Child primary, const char *address) {
    Child duplicate = start(executable, role, address);
    assert(write(duplicate.fd, "G", 1) == 1);
    assert(nextByte(duplicate.fd) == 'D');
    finish(duplicate, NO);
    assert(nextByte(primary.fd) == 1);
    for (; *address; address++) assert(nextByte(primary.fd) == *address);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc == 3) return contender(argv[1], argv[2]);
        assert(argc == 1);
        NSString *suffix = [NSUUID.UUID.UUIDString substringToIndex:8].lowercaseString;
        NSString *host = [@"h" stringByAppendingString:suffix];
        NSString *viewer = [@"v" stringByAppendingString:suffix];
        enum { count = 4 };
        Child contenders[count], winner = {0};
        for (int i=0; i<count; i++) contenders[i] = start(argv[0], host.UTF8String, "");
        Child other = start(argv[0], viewer.UTF8String, "");
        for (int i=0; i<count; i++) assert(write(contenders[i].fd, "G", 1) == 1);
        assert(write(other.fd, "G", 1) == 1);
        assert(nextByte(other.fd) == 'P');
        for (int i=0; i<count; i++) {
            Child child = contenders[i];
            char result = nextByte(child.fd);
            if (result == 'P') {
                assert(!winner.pid);
                winner = child;
            } else {
                assert(result == 'D');
                finish(child, NO);
            }
        }
        assert(winner.pid);
        for (int i=1; i<count; i++) assert(nextByte(winner.fd) == 1);
        forwardLaunch(argv[0], host.UTF8String, winner, "");
        forwardLaunch(argv[0], viewer.UTF8String, other, "192.168.1.34:7445");
        forwardLaunch(argv[0], viewer.UTF8String, other, "Mac kantor 日本");
        finish(winner, YES);
        Child replacement = start(argv[0], host.UTF8String, "");
        assert(write(replacement.fd, "G", 1) == 1);
        assert(nextByte(replacement.fd) == 'P');
        forwardLaunch(argv[0], host.UTF8String, replacement, "");
        forwardLaunch(argv[0], viewer.UTF8String, other, "");
        finish(replacement, NO);
        finish(other, NO);
        for (NSString *role in @[host, viewer]) {
            unlink(desktopSocketPath(role.UTF8String).fileSystemRepresentation);
            unlink(desktopLockPath(role.UTF8String).fileSystemRepresentation);
        }
        puts("PASS independent Host and Viewer, concurrent launches, activation, address forwarding and crash recovery");
    }
}
