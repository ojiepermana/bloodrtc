import Foundation
import CryptoKit
import Darwin

// Resolve only the previously paired service. Bonjour supplies hints, never trust.
@MainActor
final class HostDiscovery: NSObject, NetServiceDelegate {
    static func addresses(for key: Data) async throws -> [String] {
        let name = SHA256.hash(data: key).prefix(8).map { String(format: "%02X", $0) }.joined()
        let service = NetService(domain: "local.", type: "_bloodrtc._tcp.", name: name)
        let delegate = HostDiscovery()
        service.delegate = delegate
        service.resolve(withTimeout: 3)
        defer { service.stop(); withExtendedLifetime(delegate) {} }
        for _ in 0..<30 {
            try await Task.sleep(for: .milliseconds(100))
            let addresses = (service.addresses ?? []).compactMap { bytes -> String? in
                guard bytes.count >= MemoryLayout<sockaddr_in>.size else { return nil }
                let socket = bytes.withUnsafeBytes { $0.loadUnaligned(as: sockaddr_in.self) }
                guard socket.sin_family == AF_INET else { return nil }
                let ip = String(cString: inet_ntoa(socket.sin_addr))
                return HostLink(ip)?.network == "LAN" ? ip : nil
            }
            if !addresses.isEmpty {
                // A cached Bonjour result can contain only a virtual adapter.
                // Include the other LAN addresses of this same .local service.
                guard let host = service.hostName, host.lowercased().hasSuffix(".local.") else { return addresses }
                let extra = await Task.detached { ipv4Addresses(host) }.value
                try Task.checkCancellation()
                return addresses + extra.filter { !addresses.contains($0) }
            }
        }
        return []
    }

    private nonisolated static func ipv4Addresses(_ host: String) -> [String] {
        var hints = addrinfo()
        hints.ai_family = AF_INET
        hints.ai_socktype = SOCK_STREAM
        var head: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, nil, &hints, &head) == 0, let head else { return [] }
        defer { freeaddrinfo(head) }
        var current: UnsafeMutablePointer<addrinfo>? = head
        var result: [String] = []
        while let entry = current?.pointee {
            current = entry.ai_next
            var chars = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
            guard getnameinfo(entry.ai_addr, entry.ai_addrlen, &chars, socklen_t(chars.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let ip = String(cString: chars)
            if HostLink(ip)?.network == "LAN" && !result.contains(ip) { result.append(ip) }
        }
        return result
    }

    nonisolated static func verifiedKey(_ response: URLResponse, origin: String, nonce: String, body: Data) -> Data? {
        guard let http = response as? HTTPURLResponse,
              let key = http.value(forHTTPHeaderField: "X-Host-Key").flatMap({ Data(base64Encoded: $0) }),
              let pub = try? P256.Signing.PublicKey(x963Representation: key),
              let proof = http.value(forHTTPHeaderField: "X-Host-Proof").flatMap({ Data(base64Encoded: $0) }),
              let signature = try? P256.Signing.ECDSASignature(derRepresentation: proof) else { return nil }
        let message = Data("BloodRTC host v1\n\(origin)\n\(nonce)\n".utf8) + body
        return pub.isValidSignature(signature, for: message) ? key : nil
    }
}
