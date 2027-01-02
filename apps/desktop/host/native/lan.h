// Host and the optional logout status service use the same IPv4 restrictions.
#import <Foundation/Foundation.h>
#include <arpa/inet.h>
#include <fcntl.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <unistd.h>
#import <SystemConfiguration/SystemConfiguration.h>

static BOOL localIP(struct in_addr ip) {
    uint32_t n = ntohl(ip.s_addr);
    return (n >> 24) == 10 || (n >> 20) == 0xac1 || (n >> 16) == 0xc0a8;
}

static BOOL sameLAN(struct in_addr peer, NSString *ip, uint32_t mask) {
    return mask && localIP(peer) && ((peer.s_addr ^ inet_addr(ip.UTF8String)) & mask) == 0;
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

// Only the signed-in Host supplies a verified Tailscale address.
static BOOL visitAddresses(NSString *tailIPString, void (^visit)(NSString *, NSString *, unsigned, uint32_t, BOOL)) {
    NSDictionary *ports = physicalPorts();
    struct ifaddrs *list = NULL;
    if (getifaddrs(&list)) return NO;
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
        visit(ip, tail ? @"Tailscale" : ports[name], index, mask, tail);
    }
    freeifaddrs(list);
    return YES;
}

static BOOL configure(int fd) {
    int yes = 1;
    return fd >= 0 && !fcntl(fd, F_SETFD, FD_CLOEXEC) && !fcntl(fd, F_SETFL, O_NONBLOCK)
        && !setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, sizeof yes);
}

static int listenOnAddress(NSString *ip, unsigned index, uint16_t port) {
    struct sockaddr_in local = {.sin_len=sizeof local, .sin_family=AF_INET, .sin_port=htons(port)};
    if (inet_pton(AF_INET,ip.UTF8String,&local.sin_addr) != 1) return -1;
    int fd = socket(AF_INET,SOCK_STREAM,0), yes = 1;
    if (!configure(fd) || setsockopt(fd,IPPROTO_IP,IP_BOUND_IF,&index,sizeof index)
        || setsockopt(fd,SOL_SOCKET,SO_REUSEADDR,&yes,sizeof yes)
        || bind(fd,(struct sockaddr *)&local,sizeof local) || listen(fd,8)) {
        if (fd >= 0) close(fd);
        return -1;
    }
    return fd;
}

static NSDictionary *requestHeaders(NSArray<NSString *> *lines) {
    if (!lines.count) return nil;
    NSMutableDictionary *headers = [NSMutableDictionary dictionary];
    for (NSUInteger i=1; i<lines.count; i++) {
        NSString *line = lines[i];
        NSRange colon = [line rangeOfString:@":"];
        if (colon.location == NSNotFound || !colon.location) return nil;
        NSString *key = [line substringToIndex:colon.location].lowercaseString;
        if (headers[key] || [key isEqual:@"transfer-encoding"]) return nil;
        headers[key] = [[line substringFromIndex:colon.location+1] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    }
    return headers;
}
