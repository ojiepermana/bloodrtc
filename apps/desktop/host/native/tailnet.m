#import "tailnet.h"
#import "viewer_trust.h"
#import "lan.h"
#import <net/if_dl.h>
#import "host_identity.h"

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
@property NSString *peer, *hostNonce;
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
    advertiseHost(NO, 0);
    routes = nil;
    verifiedViewer = nil;
    selected = nil;
    requester = nil;
    directory = nil;
    tailIPString = nil;
    refreshAt = probeAt = 0;
}

NSString *tail_address(void) { return selected.ip; }

// Only share the active adapter over the verified, granted RTC channel.
uint8_t desktop_wake_address(uint8_t *dst, size_t capacity) {
    if (!selected || selected.tail || capacity < 8 || !desktop_trust_grant()) return 0;
    struct ifaddrs *list = NULL;
    if (getifaddrs(&list)) return 0;
    uint8_t ok = 0;
    for (struct ifaddrs *it = list; it; it = it->ifa_next) {
        if (!it->ifa_addr || it->ifa_addr->sa_family != AF_LINK) continue;
        struct sockaddr_dl *link = (struct sockaddr_dl *)it->ifa_addr;
        if (link->sdl_index != selected.index || link->sdl_alen != 6) continue;
        const uint8_t *mac = (const uint8_t *)LLADDR(link);
        if ((mac[0] & 1) || !memcmp(mac, (uint8_t[6]){0}, 6)) break;
        dst[0] = 28;
        dst[1] = 4;
        memcpy(dst + 2, mac, 6);
        ok = 1;
        break;
    }
    freeifaddrs(list);
    return ok;
}

static BOOL tailIP(struct in_addr ip) {
    return (ntohl(ip.s_addr) & 0xffc00000u) == 0x64400000u;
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

static BOOL listenOnRoute(ShareRoute *route);

static void discover(void) {
    refreshAt = now() + 2;
    NSMutableArray *found = [NSMutableArray array];
    if (!visitAddresses(tailIPString, ^(NSString *ip, NSString *label, unsigned index, uint32_t mask, BOOL tail) {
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
            route.label = label;
            route.origin = [NSString stringWithFormat:@"http://%@:7445", ip];
        }
        if (listenOnRoute(route)) [found addObject:route];
    })) return;
    BOOL lan = NO;
    for (ShareRoute *route in found) if (!route.tail) lan = YES;
    advertiseHost(lan, 7445);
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

// Remote listens on each eligible interface. Only copying a browser link
// issues a token for /offer. Native requests use a separate approval path.
static BOOL listenOnRoute(ShareRoute *route) {
    if (route.fd >= 0) return YES;
    route.fd = listenOnAddress(route.ip, route.index, 7445);
    return route.fd >= 0;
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
        "%@Connection: close\r\n\r\n", status, type, (unsigned long)body.length,
        hostProof(c.route.origin, c.hostNonce, body)];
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
    NSDictionary *headers = requestHeaders(lines);
    if (!headers) return NO;
    NSString *origin = c.route.origin;
    NSString *ticket = c.route.ticket;
    if (![headers[@"host"] isEqual:[origin substringFromIndex:7]]) return NO;
    NSString *nonce = headers[@"x-host-nonce"];
    if (nonce && [[[NSUUID alloc] initWithUUIDString:nonce].UUIDString isEqual:nonce]) {
        loadHostIdentity();
        c.hostNonce = nonce;
    }
    // A route belongs to one offer only. Consuming any offer retires
    // all challenges when the signaling directory is replaced.
    if ([lines.firstObject isEqual:@"GET /viewer/challenge HTTP/1.1"] &&
        [headers[@"x-bloodrtc-viewer"] isEqual:@"1"]) {
        if (selected || ([headers[@"x-bloodrtc-resume"] isEqual:@"1"] && !hostConsoleReady())) {
            respond(c, @"409 Conflict", @"text/plain", nil);
            return YES;
        }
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
            NSMutableDictionary *status = [@{@"service":@"BloodRTC", @"name":name ?: @"Mac"} mutableCopy];
            // Advertise only a listening, verified Tailscale interface to LAN
            // heartbeat requests. The address is covered by the Host proof.
            if (c.hostNonce && !c.route.tail && [headers[@"x-bloodrtc-routes"] isEqual:@"1"]) {
                for (ShareRoute *r in routes) {
                    if (r.tail && r.fd >= 0 && [r.ip isEqual:tailIPString]) status[@"tail"] = r.ip;
                }
            }
            NSData *body = [NSJSONSerialization dataWithJSONObject:status options:0 error:nil];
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
    BOOL resume = [lines.firstObject isEqual:@"POST /viewer/resume HTTP/1.1"];
    BOOL direct = (resume || [lines.firstObject isEqual:@"POST /viewer HTTP/1.1"]) &&
        [headers[@"x-bloodrtc-viewer"] isEqual:@"1"] && !headers[@"authorization"];
    if ((selected && !resume) || (!browser && !direct) ||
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
    if (selected) {
        respond(c, @"409 Conflict", @"text/plain", nil);
        return YES;
    }
    NSData *offer = [c.input subdataWithRange:NSMakeRange(offset,n)];
    NSData *viewer = direct && now() < c.route.challengeExpiry
        ? verifyViewer(headers, origin, c.route.challenge, offer) : nil;
    // A recovery may only reuse an existing grant. Reject before publishing
    // the offer so a failed resume never opens the manual approval panel.
    if (resume && !viewerGrant(viewer, YES)) {
        respond(c, @"403 Forbidden", @"text/plain", nil);
        return YES;
    }
    if (resume && !hostConsoleReady()) {
        respond(c, @"409 Conflict", @"text/plain", nil);
        return YES;
    }
    if (![offer writeToURL:[directory URLByAppendingPathComponent:@"offer"] options:NSDataWritingAtomic error:nil]) return NO;
    verifiedViewer = viewer;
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
        sameLAN(peer.sin_addr, route.ip, route.mask);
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
