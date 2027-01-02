#include <arpa/inet.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <net/if_arp.h>
#include <stdint.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

// Read only the kernel's existing entry on the configured LAN, immediately
// after the TLS gateway has verified the Host's signed status response.
int32_t gateway_neighbor(uint32_t lan, uint32_t ip, unsigned char *mac, size_t capacity) {
    if (capacity != 6 || lan == ip) return 0;
    struct ifaddrs *list = NULL;
    if (getifaddrs(&list)) return 0;
    struct arpreq req = {0};
    for (const struct ifaddrs *it = list; it; it = it->ifa_next) {
        if (!it->ifa_addr || it->ifa_addr->sa_family != AF_INET || !it->ifa_netmask ||
            !(it->ifa_flags & IFF_BROADCAST) || !(it->ifa_flags & IFF_UP)) continue;
        if (ntohl(((struct sockaddr_in *)it->ifa_addr)->sin_addr.s_addr) != lan) continue;
        uint32_t mask = ntohl(((struct sockaddr_in *)it->ifa_netmask)->sin_addr.s_addr);
        if (!mask || ((ip ^ lan) & mask) || strlen(it->ifa_name) >= sizeof req.arp_dev) continue;
        strcpy(req.arp_dev, it->ifa_name);
        break;
    }
    freeifaddrs(list);
    if (!req.arp_dev[0]) return 0;
    struct sockaddr_in addr = {.sin_family=AF_INET, .sin_addr.s_addr=htonl(ip)};
    memcpy(&req.arp_pa, &addr, sizeof addr);
    int fd = socket(AF_INET, SOCK_DGRAM|SOCK_CLOEXEC, 0);
    if (fd < 0) return 0;
    int ok = ioctl(fd,SIOCGARP,&req)==0 && (req.arp_flags & ATF_COM) &&
             req.arp_ha.sa_family == ARPHRD_ETHER;
    close(fd);
    if (ok) memcpy(mac,req.arp_ha.sa_data,6);
    return ok;
}

int32_t gateway_broadcast(uint32_t lan, uint32_t mask, const unsigned char *packet, size_t n) {
    if (n != 102 || !mask || ~mask < 3) return 0;
    int fd = socket(AF_INET, SOCK_DGRAM|SOCK_CLOEXEC, 0);
    if (fd < 0) return 0;
    int yes = 1;
    struct sockaddr_in source = {.sin_family=AF_INET, .sin_addr.s_addr=htonl(lan)};
    struct sockaddr_in dest = {.sin_family=AF_INET, .sin_port=htons(9), .sin_addr.s_addr=htonl(lan | ~mask)};
    int ok = !bind(fd,(struct sockaddr *)&source,sizeof source) &&
        !setsockopt(fd,SOL_SOCKET,SO_BROADCAST,&yes,sizeof yes) &&
        sendto(fd,packet,n,MSG_DONTROUTE,(struct sockaddr *)&dest,sizeof dest)==(ssize_t)n;
    close(fd);
    return ok;
}
