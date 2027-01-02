import Foundation
import Darwin

enum WakeOnLAN {
    static func packet(_ mac: [UInt8]) -> [UInt8]? {
        guard mac.count == 6, mac[0] & 1 == 0, mac.contains(where: { $0 != 0 }) else { return nil }
        var bytes = [UInt8](repeating: 0xff, count: 6)
        for _ in 0..<16 { bytes += mac }
        return bytes
    }

    // Use the subnet of the last verified LAN address. Never broadcast
    // through a VPN, to an arbitrary routed address or to every interface.
    static func send(to host: HostLink, mac: [UInt8]) -> Bool {
        guard host.network == "LAN", host.token == nil, let packet = packet(mac) else { return false }
        return withSubnet(host) { index, _, broadcast in
            var index = index
            let fd = socket(AF_INET, SOCK_DGRAM, 0)
            guard fd >= 0 else { return false }
            defer { close(fd) }
            var yes: Int32 = 1
            guard index != 0,
                  setsockopt(fd, IPPROTO_IP, IP_BOUND_IF, &index, 4) == 0,
                  setsockopt(fd, SOL_SOCKET, SO_BROADCAST, &yes, 4) == 0 else { return false }
            var destination = sockaddr_in()
            destination.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            destination.sin_family = sa_family_t(AF_INET)
            destination.sin_port = UInt16(9).bigEndian
            destination.sin_addr.s_addr = broadcast
            return withUnsafePointer(to: &destination) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    sendto(fd, packet, packet.count, 0, $0, socklen_t(ptr.pointee.sin_len))
                }
            } == packet.count
        }
    }

    static func onLAN(_ host: HostLink, from local: String) -> Bool {
        withSubnet(host) { _, ip, _ in inet_addr(local) == ip }
    }

    private static func withSubnet(_ host: HostLink, perform: (UInt32, UInt32, UInt32) -> Bool) -> Bool {
        let target = inet_addr(host.ip)
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let list else { return false }
        defer { freeifaddrs(list) }
        var current: UnsafeMutablePointer<ifaddrs>? = list
        while let item = current?.pointee {
            current = item.ifa_next
            let flags = Int32(item.ifa_flags)
            guard flags & (IFF_UP | IFF_BROADCAST) == IFF_UP | IFF_BROADCAST,
                  flags & (IFF_LOOPBACK | IFF_POINTOPOINT) == 0,
                  let address = item.ifa_addr, address.pointee.sa_family == AF_INET,
                  let netmask = item.ifa_netmask else { continue }
            let ip = UnsafeRawPointer(address).load(as: sockaddr_in.self).sin_addr.s_addr
            let mask = UnsafeRawPointer(netmask).load(as: sockaddr_in.self).sin_addr.s_addr
            guard mask != 0, (~mask).bigEndian > 1, target & mask == ip & mask else { continue }
            guard target != ip, target != (ip | ~mask), target != (ip & mask) else { continue }
            if perform(if_nametoindex(item.ifa_name), ip, ip | ~mask) { return true }
        }
        return false
    }
}
