import Foundation

// WebKit can bind ICE to the default LAN interface even for a utun destination.
// Keep the ICE/DTLS/SRTP datagrams intact and let macOS route a connected UDP
// socket to the exact Tailscale address from the one-use link.
final class TailRoute {
    private let queue = DispatchQueue(label: "bloodrtc.viewer.tail")
    private var sources: [DispatchSourceRead] = []
    private var paired = false
    let answer: String

    init?(answer: String, host: String) {
        var lines = answer.components(separatedBy: "\r\n")
        let candidates = lines.indices.filter { lines[$0].hasPrefix("a=candidate:") }
        guard candidates.count == 1, let index = candidates.first else { return nil }
        var fields = lines[index].components(separatedBy: " ")
        guard fields.count == 8, fields[2] == "udp", fields[4] == host,
              let port = UInt16(fields[5]), port > 0 else { return nil }
        let local = socket(AF_INET, SOCK_DGRAM, 0)
        guard local >= 0 else { return nil }
        let remote = socket(AF_INET, SOCK_DGRAM, 0)
        var ready = false
        defer {
            if !ready { close(local); if remote >= 0 { close(remote) } }
        }
        var endpoint = sockaddr_in()
        endpoint.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        endpoint.sin_family = sa_family_t(AF_INET)
        endpoint.sin_addr.s_addr = inet_addr(host)
        endpoint.sin_port = port.bigEndian
        guard remote >= 0, withSockAddr(&endpoint, { connect(remote, $0, $1) }) == 0 else { return nil }
        endpoint.sin_addr.s_addr = inet_addr("127.0.0.1")
        endpoint.sin_port = 0
        guard withSockAddr(&endpoint, { bind(local, $0, $1) }) == 0 else { return nil }
        var size = socklen_t(endpoint.sin_len)
        guard withSockAddr(&endpoint, { addr,_ in getsockname(local, addr, &size) }) == 0 else { return nil }
        fields[4] = "127.0.0.1"
        fields[5] = String(UInt16(bigEndian: endpoint.sin_port))
        lines[index] = fields.joined(separator: " ")
        self.answer = lines.joined(separator: "\r\n")
        ready = true
        forward(from: local, to: remote, first: true)
        forward(from: remote, to: local, first: false)
    }

    private func forward(from source: Int32, to destination: Int32, first: Bool) {
        let reader = DispatchSource.makeReadSource(fileDescriptor: source, queue: queue)
        var buffer = [UInt8](repeating: 0, count: 65536)
        reader.setEventHandler { [weak self] in
            guard let self else { return }
            var peer = sockaddr_in()
            var size = socklen_t(MemoryLayout<sockaddr_in>.size)
            let n = withSockAddr(&peer) { addr,_ in
                recvfrom(source, &buffer, buffer.count, MSG_DONTWAIT, addr, &size)
            }
            guard n > 0 else { return }
            if first && !paired {
                guard withSockAddr(&peer, { connect(source, $0, $1) }) == 0 else { return }
                paired = true
            }
            if paired { _ = send(destination, buffer, n, MSG_DONTWAIT) }
        }
        reader.setCancelHandler { close(source) }
        sources.append(reader)
        reader.resume()
    }

    deinit { sources.forEach { $0.cancel() } }
}

private func withSockAddr<T>(_ address: inout sockaddr_in,
                             _ body: (UnsafeMutablePointer<sockaddr>, socklen_t) -> T) -> T {
    withUnsafeMutablePointer(to: &address) { pointer in
        pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
            body($0, socklen_t(MemoryLayout<sockaddr_in>.size))
        }
    }
}
