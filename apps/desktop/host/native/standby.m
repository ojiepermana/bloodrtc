// A separate, unprivileged process. No GUI, offer handling, file access,
// user preferences, keys or Tailscale subprocesses belong here.
#import "lan.h"
#include <poll.h>
#include <pwd.h>
#include <sys/stat.h>

static BOOL atLoginWindow(uid_t owner, NSString *user) {
    return owner == 0 && (!user || [user isEqual:@"loginwindow"]);
}

static BOOL loggedOut(void) {
    // SystemConfiguration may also return nil on error. Require ownership
    // of /dev/console to have returned to the system as well.
    struct stat info;
    if (stat("/dev/console", &info)) return NO;
    return atLoginWindow(info.st_uid, CFBridgingRelease(SCDynamicStoreCopyConsoleUser(NULL, NULL, NULL)));
}

static NSData *standbyResponse(NSString *ip, NSData *request, BOOL extraBytes) {
    NSString *head = [[NSString alloc] initWithData:request encoding:NSASCIIStringEncoding];
    NSArray *lines = [head componentsSeparatedByString:@"\r\n"];
    NSDictionary *headers = requestHeaders(lines);
    BOOL status = !extraBytes && [lines.firstObject isEqual:@"GET / HTTP/1.1"] &&
        [headers[@"host"] isEqual:[ip stringByAppendingString:@":7445"]] &&
        [headers[@"x-bloodrtc-status"] isEqual:@"1"] && !headers[@"authorization"] &&
        (!headers[@"content-length"] || [headers[@"content-length"] isEqual:@"0"]);
    // Preserve the Viewer's last known name without exposing the machine's
    // name, previous console user's name or any trusted device information.
    NSString *body = status ? @"{\"service\":\"BloodRTC\",\"name\":\"\",\"state\":\"loggedOut\"}" : @"";
    NSString *response = [NSString stringWithFormat:@"HTTP/1.1 %@\r\nX-BloodRTC-State: loggedOut\r\n"
        "Content-Type: application/json\r\nContent-Length: %lu\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n%@",
        status ? @"200 OK" : @"503 Service Unavailable", (unsigned long)body.length, body];
    return [response dataUsingEncoding:NSASCIIStringEncoding];
}

// One bounded request per connection, independent of the console event loop.
static void serve(int fd, NSString *ip, BOOL (^isLoggedOut)(void)) {
    NSMutableData *request = [NSMutableData data];
    NSData *separator = [@"\r\n\r\n" dataUsingEncoding:NSASCIIStringEncoding];
    double deadline = NSProcessInfo.processInfo.systemUptime + 2;
    struct pollfd client = {.fd=fd, .events=POLLIN};
    while (request.length < 8192) {
        double remaining = deadline - NSProcessInfo.processInfo.systemUptime;
        if (remaining <= 0 || poll(&client, 1, (int)(remaining * 1000)) <= 0) return;
        uint8_t bytes[2048];
        ssize_t count = recv(fd, bytes, MIN(sizeof bytes, 8192 - request.length), 0);
        if (count <= 0) return;
        [request appendBytes:bytes length:count];
        NSRange end = [request rangeOfData:separator options:0 range:NSMakeRange(0,request.length)];
        if (end.location == NSNotFound) continue;
        BOOL extraBytes = NSMaxRange(end) != request.length;
        [request setLength:end.location];
        NSData *response = standbyResponse(ip, request, extraBytes);
        if (!isLoggedOut()) return;
        size_t sent = 0;
        while (sent < response.length) {
            ssize_t n = send(fd, (const uint8_t *)response.bytes + sent, response.length - sent, 0);
            if (n <= 0) return;
            sent += n;
        }
        return;
    }
}

static void acceptStatus(int listener, NSString *ip, uint32_t mask) {
    static unsigned active;
    struct sockaddr_in peer = {0};
    socklen_t length = sizeof peer;
    int fd = accept(listener, (struct sockaddr *)&peer, &length);
    if (fd < 0) return;
    if (active >= 8 || !sameLAN(peer.sin_addr, ip, mask) || !configure(fd) || !loggedOut()) {
        close(fd);
        return;
    }
    active++;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        @autoreleasepool {
            serve(fd, ip, ^BOOL { return loggedOut(); });
            close(fd);
            dispatch_async(dispatch_get_main_queue(), ^{ active--; });
        }
    });
}

static void refreshStandby(void) {
    static NSDictionary<NSArray *, dispatch_source_t> *listeners;
    static BOOL retryScheduled;
    __block BOOL retry = NO;
    NSMutableDictionary *next = [NSMutableDictionary dictionary];
    if (loggedOut()) {
        BOOL listed = visitAddresses(nil, ^(NSString *ip, NSString *label, unsigned index, uint32_t mask, BOOL tail) {
            NSArray *key = @[ip, @(index), @(mask)];
            if (listeners[key]) { next[key] = listeners[key]; return; }
            int fd = listenOnAddress(ip, index, 7445);
            if (fd < 0) { retry = YES; return; }
            dispatch_source_t source = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, fd, 0, dispatch_get_main_queue());
            dispatch_source_set_event_handler(source, ^{ @autoreleasepool { acceptStatus(fd,ip,mask); } });
            dispatch_source_set_cancel_handler(source, ^{ close(fd); });
            next[key] = source;
            dispatch_resume(source);
        });
        if (!listed) retry = YES;
    }
    for (NSArray *key in listeners) {
        if (!next[key]) dispatch_source_cancel(listeners[key]);
    }
    listeners = next;
    // Retry only failed binds or discovery. An outgoing Host can retain
    // its port for longer than the initial logout notification.
    if (retry && !retryScheduled) {
        retryScheduled = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            retryScheduled = NO;
            @autoreleasepool { refreshStandby(); }
        });
    }
}

static void consoleChange(SCDynamicStoreRef store, CFArrayRef keys, void *context) {
    @autoreleasepool { refreshStandby(); }
    // Allow the outgoing GUI Host time to release its sockets at logout.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        @autoreleasepool { refreshStandby(); }
    });
}

int main(void) {
    @autoreleasepool {
        struct passwd *account = getpwnam("nobody");
        if (!account || geteuid() == 0 || geteuid() != account->pw_uid) return 1;
        SCDynamicStoreRef store = SCDynamicStoreCreate(NULL, CFSTR("Streamly Host Standby"), consoleChange, NULL);
        NSArray *keys = @[CFBridgingRelease(SCDynamicStoreKeyCreateConsoleUser(NULL))];
        NSArray *patterns = @[@"State:/Network/Interface/[^/]+/IPv4"];
        if (!store || !SCDynamicStoreSetNotificationKeys(store, (__bridge CFArrayRef)keys, (__bridge CFArrayRef)patterns)
            || !SCDynamicStoreSetDispatchQueue(store, dispatch_get_main_queue())) return 1;
        refreshStandby();
    }
    dispatch_main();
}
