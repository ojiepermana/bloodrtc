#import "tailnet.h"
#import "viewer_trust.h"
#include <arpa/inet.h>
#include <fcntl.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <unistd.h>
#import <SystemConfiguration/SystemConfiguration.h>

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wc23-extensions"
static const unsigned char page[] = {
#embed "viewer.html"
};
#pragma clang diagnostic pop

// The UI loop owns discovery, one listener per shared address and one session.
@interface ShareRoute : NSObject
@property NSString *ip, *label, *origin, *ticket;
@property NSString *challenge;
@property double challengeExpiry;
@property unsigned index;
@property uint32_t mask;
@property uint64_t key;
@property BOOL tail;
@property int fd;
@end
@implementation ShareRoute
- (instancetype)init {
    if ((self = [super init])) _fd = -1;
    return self;
}
- (void)dealloc { if (_fd >= 0) close(_fd); }
@end

static NSArray<ShareRoute *> *routes;
static ShareRoute *selected;
static NSString *requester;
NSString *browserPeer(void) { return requester; }
static NSTask *probe;
static NSPipe *output;
static double deadline, refreshAt, probeAt;
static NSString *tailIPString;
static NSURL *directory;
static uint64_t nextKey;
static double now(void) { return NSProcessInfo.processInfo.systemUptime; }

@interface TailRequest : NSObject
@property ShareRoute *route;
@property int fd;
@property NSString *peer;
@property double expires;
@property NSMutableData *input;
@property NSData *reply;
@property size_t sent;
@property BOOL waiting;
@end
@implementation TailRequest
- (void)dealloc { close(_fd); }
@end
static NSMutableArray<TailRequest *> *clients;

void tail_stop(void) {
    if (probe.running) [probe terminate];
    probe = nil;
    output = nil;
    clients = nil;
    routes = nil;
    verifiedViewer = nil;
    selected = nil;
    requester = nil;
    directory = nil;
    tailIPString = nil;
    refreshAt = probeAt = 0;
}

NSString *tail_address(void) { return selected.ip; }

static BOOL tailIP(struct in_addr ip) {
    return (ntohl(ip.s_addr) & 0xffc00000u) == 0x64400000u;
}

static BOOL localIP(struct in_addr ip) {
    uint32_t n = ntohl(ip.s_addr);
    return (n >> 24) == 10 || (n >> 20) == 0xac1 || (n >> 16) == 0xc0a8;
}

// Check the Tailscale client independently of the local network list.
static void checkTailnet(void) {
    if (probe) {
        if (probe.running && now() < deadline) return;
        tailIPString = nil;
        if (probe.running) [probe terminate];
        else if (!probe.terminationStatus) {
            NSData *data = [output.fileHandleForReading readDataToEndOfFile];
            NSDictionary *status = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([status isKindOfClass:NSDictionary.class] && [status[@"BackendState"] isEqual:@"Running"] &&
                [status[@"TailscaleIPs"] isKindOfClass:NSArray.class]) {
                for (NSString *ip in status[@"TailscaleIPs"]) {
                    struct in_addr addr;
                    if ([ip isKindOfClass:NSString.class] && inet_pton(AF_INET,ip.UTF8String,&addr)==1 && tailIP(addr)) {
                        tailIPString = ip;
                        break;
                    }
                }
            }
        }
        probe = nil;
        output = nil;
        refreshAt = 0;
    }
    if (now() < probeAt) return;
    probeAt = now() + 15;
    probe = [NSTask new];
    probe.executableURL = [NSURL fileURLWithPath:@"/Applications/Tailscale.app/Contents/MacOS/Tailscale"];
    probe.arguments = @[@"status", @"--json", @"--peers=false"];
    output = [NSPipe pipe];
    probe.standardOutput = output;
    probe.standardError = NSFileHandle.fileHandleWithNullDevice;
    deadline = now() + 5;
    if (![probe launchAndReturnError:nil]) {
        probe = nil;
        output = nil;
        tailIPString = nil;
    }
}

static NSDictionary *physicalPorts(void) {
    NSMutableDictionary *ports = [NSMutableDictionary dictionary];
    NSArray *interfaces = CFBridgingRelease(SCNetworkInterfaceCopyAll());
    for (id item in interfaces) {
        SCNetworkInterfaceRef iface = (__bridge SCNetworkInterfaceRef)item;
        NSString *name = (__bridge NSString *)SCNetworkInterfaceGetBSDName(iface);
        NSString *type = (__bridge NSString *)SCNetworkInterfaceGetInterfaceType(iface);
        if (!name) continue;
        if ([type isEqual:(__bridge NSString *)kSCNetworkInterfaceTypeIEEE80211]) ports[name] = @"Wi-Fi";
        else if ([type isEqual:(__bridge NSString *)kSCNetworkInterfaceTypeEthernet]) ports[name] = @"Ethernet";
    }
    return ports;
}

static BOOL listenOnRoute(ShareRoute *route);

static void discover(void) {
    refreshAt = now() + 2;
    NSDictionary *ports = physicalPorts();
    NSMutableArray *found = [NSMutableArray array];
    struct ifaddrs *list = NULL;
    if (getifaddrs(&list)) return;
    for (struct ifaddrs *it = list; it; it = it->ifa_next) {
        if (!it->ifa_addr || it->ifa_addr->sa_family != AF_INET || !(it->ifa_flags & IFF_UP)) continue;
        struct in_addr addr = ((struct sockaddr_in *)it->ifa_addr)->sin_addr;
        NSString *ip = [NSString stringWithUTF8String:inet_ntoa(addr)];
        NSString *name = [NSString stringWithUTF8String:it->ifa_name];
        BOOL tail = [name hasPrefix:@"utun"] && [ip isEqual:tailIPString];
        if (!tail && (!ports[name] || !localIP(addr) || !it->ifa_netmask)) continue;
        unsigned index = if_nametoindex(it->ifa_name);
        if (!index) continue;
        uint32_t mask = tail ? 0 : ((struct sockaddr_in *)it->ifa_netmask)->sin_addr.s_addr;
        if (!tail && !mask) continue;
        ShareRoute *route = nil;
        for (ShareRoute *old in routes) {
            if (old.index == index && old.mask == mask && [old.ip isEqual:ip]) { route = old; break; }
        }
        if (!route) {
            route = [ShareRoute new];
            route.key = ++nextKey;
            route.ip = ip;
            route.index = index;
            route.mask = mask;
            route.tail = tail;
            route.label = tail ? @"Tailscale" : ports[name];
            route.origin = [NSString stringWithFormat:@"http://%@:7445", ip];
        }
        if (listenOnRoute(route)) [found addObject:route];
    }
    freeifaddrs(list);
    routes = [found sortedArrayUsingComparator:^NSComparisonResult(ShareRoute *a, ShareRoute *b) {
        if (a.tail != b.tail) return a.tail ? NSOrderedDescending : NSOrderedAscending;
        return [a.ip compare:b.ip options:NSNumericSearch];
    }];
    for (NSInteger i=(NSInteger)clients.count-1; i>=0; i--) {
        if (![routes containsObject:clients[i].route]) [clients removeObjectAtIndex:i];
    }
}

NSString *networkRows(void) {
    NSMutableArray *rows = [NSMutableArray array];
    for (ShareRoute *r in routes) [rows addObject:[NSString stringWithFormat:@"%@|%@|%@", @(r.key),r.label,r.ip]];
    return [rows componentsJoinedByString:@"\n"];
}

static BOOL configure(int fd) {
    int yes = 1;
    return fd >= 0 && !fcntl(fd, F_SETFD, FD_CLOEXEC) && !fcntl(fd, F_SETFL, O_NONBLOCK)
        && !setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, sizeof yes);
}

// Remote listens on each eligible interface. Only copying a browser link
// issues a token for /offer. Native requests use a separate approval path.
static BOOL listenOnRoute(ShareRoute *route) {
    if (route.fd >= 0) return YES;
    struct sockaddr_in local = {.sin_len=sizeof local, .sin_family=AF_INET, .sin_port=htons(7445)};
    if (inet_pton(AF_INET,route.ip.UTF8String,&local.sin_addr) != 1) return NO;
    unsigned index = route.index;
    int fd = socket(AF_INET,SOCK_STREAM,0), yes = 1;
    if (!configure(fd) || setsockopt(fd,IPPROTO_IP,IP_BOUND_IF,&index,sizeof index)
        || setsockopt(fd,SOL_SOCKET,SO_REUSEADDR,&yes,sizeof yes)
        || bind(fd,(struct sockaddr *)&local,sizeof local) || listen(fd,8)) {
        if (fd >= 0) close(fd);
        return NO;
    }
    route.fd = fd;
    return YES;
}

NSString *networkLink(uint64_t key) {
    if (!directory || selected) return nil;
    for (ShareRoute *route in routes) {
        if (route.key != key || route.fd < 0) continue;
        if (!route.ticket) route.ticket = NSUUID.UUID.UUIDString;
        return [NSString stringWithFormat:@"%@/#%@",route.origin,route.ticket];
    }
    return nil;
}

int32_t tail_begin(NSURL *dir) {
    tail_stop();
    if (!dir) return -1;
    directory = dir;
    clients = [NSMutableArray array];
    return 0;
}

static void respond(TailRequest *c, NSString *status, NSString *type, NSData *body) {
    NSString *head = [NSString stringWithFormat:@"HTTP/1.1 %@\r\nContent-Type: %@\r\nContent-Length: %lu\r\n"
        "Cache-Control: no-store\r\nX-Frame-Options: DENY\r\nX-Content-Type-Options: nosniff\r\n"
        "Content-Security-Policy: default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; media-src blob:; img-src data:; frame-ancestors 'none'\r\n"
        "Connection: close\r\n\r\n", status, type, (unsigned long)body.length];
    NSMutableData *data = [[head dataUsingEncoding:NSASCIIStringEncoding] mutableCopy];
    if (body) [data appendData:body];
    c.reply = data;
    c.input = nil;
    c.waiting = NO;
}

// One request per connection. No proxying, chunked bodies or pipelining.
static BOOL parse(TailRequest *c) {
    NSData *separator = [@"\r\n\r\n" dataUsingEncoding:NSASCIIStringEncoding];
    NSRange end = [c.input rangeOfData:separator options:0 range:NSMakeRange(0,c.input.length)];
    if (end.location == NSNotFound) return c.input.length <= 8192;
    if (end.location > 8192) return NO;
    NSString *head = [[NSString alloc] initWithBytes:c.input.bytes length:end.location encoding:NSASCIIStringEncoding];
    NSArray *lines = [head componentsSeparatedByString:@"\r\n"];
    if (!lines.count) return NO;
    NSMutableDictionary *headers = [NSMutableDictionary dictionary];
    for (NSUInteger i=1; i<lines.count; i++) {
        NSString *line = lines[i];
        NSRange colon = [line rangeOfString:@":"];
        if (colon.location == NSNotFound || !colon.location) return NO;
        NSString *key = [line substringToIndex:colon.location].lowercaseString;
        if (headers[key] || [key isEqual:@"transfer-encoding"]) return NO;
        headers[key] = [[line substringFromIndex:colon.location+1] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    }
    NSString *origin = c.route.origin;
    NSString *ticket = c.route.ticket;
    if (![headers[@"host"] isEqual:[origin substringFromIndex:7]]) return NO;
    // A route belongs to one offer only. Consuming any offer retires
    // all challenges when the signaling directory is replaced.
    if (!selected && [lines.firstObject isEqual:@"GET /viewer/challenge HTTP/1.1"] &&
        [headers[@"x-bloodrtc-viewer"] isEqual:@"1"]) {
        if (!c.route.challenge || now() >= c.route.challengeExpiry) {
            c.route.challenge = NSUUID.UUID.UUIDString;
            c.route.challengeExpiry = now() + 60;
        }
        respond(c, @"200 OK", @"text/plain", [c.route.challenge dataUsingEncoding:NSASCIIStringEncoding]);
        return YES;
    }
    if ([lines.firstObject isEqual:@"GET / HTTP/1.1"]) {
        // A status check never creates an offer or consumes a browser ticket.
        if ([headers[@"x-bloodrtc-status"] isEqual:@"1"]) {
            NSString *name = CFBridgingRelease(SCDynamicStoreCopyComputerName(NULL, NULL));
            NSData *body = [NSJSONSerialization dataWithJSONObject:@{@"service":@"BloodRTC", @"name":name ?: @"Mac"}
                options:0 error:nil];
            respond(c, @"200 OK", @"application/json", body);
        } else {
            respond(c, @"200 OK", @"text/html; charset=utf-8", [NSData dataWithBytes:page length:sizeof page]);
        }
        return YES;
    }
    BOOL browser = [lines.firstObject isEqual:@"POST /offer HTTP/1.1"] && ticket &&
        [headers[@"authorization"] isEqual:[@"Bearer " stringByAppendingString:ticket]];
    // This marker selects the native protocol. Only a signed offer can
    // identify a returning viewer. Unsigned clients need local approval.
    BOOL direct = [lines.firstObject isEqual:@"POST /viewer HTTP/1.1"] &&
        [headers[@"x-bloodrtc-viewer"] isEqual:@"1"] && !headers[@"authorization"];
    if (selected || (!browser && !direct) ||
        ![headers[@"origin"] isEqual:origin] || ![headers[@"content-type"] isEqual:@"application/sdp"]) {
        respond(c, @"403 Forbidden", @"text/plain", nil);
        return YES;
    }
    NSString *length = headers[@"content-length"];
    NSInteger n = length.integerValue;
    if (n < 5 || n > 65536 || ![length isEqual:@(n).stringValue]) return NO;
    NSUInteger offset = NSMaxRange(end);
    if (c.input.length < offset + n) return YES;
    if (c.input.length != offset + n || memcmp((const char *)c.input.bytes+offset,"v=0\r\n",5)) return NO;
    NSData *offer = [c.input subdataWithRange:NSMakeRange(offset,n)];
    if (![offer writeToURL:[directory URLByAppendingPathComponent:@"offer"] options:NSDataWritingAtomic error:nil]) return NO;
    verifiedViewer = nil;
    if (direct && now() < c.route.challengeExpiry)
        verifiedViewer = verifyViewer(headers,origin,c.route.challenge,offer);
    selected = c.route;
    requester = c.peer;
    c.waiting = YES;
    c.input = nil;
    c.expires = now() + 75;
    return YES;
}

static BOOL step(TailRequest *c) {
    if (now() >= c.expires) return NO;
    if (c.waiting) {
        NSData *answer = [NSData dataWithContentsOfURL:[directory URLByAppendingPathComponent:@"answer"]];
        if (!answer) {
            // Closing the requesting tab cancels the pending approval.
            uint8_t byte;
            ssize_t n = recv(c.fd, &byte, 1, MSG_PEEK);
            return n < 0 && (errno == EAGAIN || errno == EINTR);
        }
        respond(c, @"200 OK", @"application/sdp", answer);
    }
    if (!c.reply) {
        uint8_t buf[16384];
        ssize_t n = recv(c.fd, buf, sizeof buf, 0);
        if (n < 0) return errno == EAGAIN || errno == EINTR;
        if (!n) return NO;
        [c.input appendBytes:buf length:n];
        if (!parse(c)) return NO;
        if (!c.reply) return YES;
    }
    ssize_t n = send(c.fd, (const char *)c.reply.bytes+c.sent, c.reply.length-c.sent, 0);
    if (n < 0) return errno == EAGAIN || errno == EINTR;
    c.sent += n;
    return c.sent < c.reply.length;
}

static void acceptRequest(ShareRoute *route) {
    if (route.fd < 0 || clients.count >= 8) return;
    struct sockaddr_in peer = {0};
    socklen_t size = sizeof peer;
    int fd = accept(route.fd, (struct sockaddr *)&peer, &size);
    if (fd < 0) return;
    BOOL allowed = route.tail ? tailIP(peer.sin_addr) :
        localIP(peer.sin_addr) && ((peer.sin_addr.s_addr ^ inet_addr(route.ip.UTF8String)) & route.mask) == 0;
    if (!allowed || !configure(fd)) { close(fd); return; }
    TailRequest *c = [TailRequest new];
    c.route = route;
    c.peer = [NSString stringWithUTF8String:inet_ntoa(peer.sin_addr)];
    c.fd = fd;
    c.input = [NSMutableData data];
    c.expires = now()+5;
    [clients addObject:c];
}

int32_t desktop_tail_poll(void) {
    @autoreleasepool {
        if (!directory) return 0;
        checkTailnet();
        if (now() >= refreshAt) discover();
        if (selected && ![routes containsObject:selected]) return -1;
        for (ShareRoute *route in routes) acceptRequest(route);
        for (NSInteger i=(NSInteger)clients.count-1; i>=0; i--) {
            if (!step(clients[i])) {
                if (clients[i].waiting) return -1;
                [clients removeObjectAtIndex:i];
            }
        }
        return 1;
    }
}
