import Foundation
import Darwin

struct HostLink {
    let ip: String
    let network: String
    let token: String?

    init?(_ text: String) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let ip: String
        if value.hasPrefix("http://") {
            guard let url = URL(string: value), let host = url.host,
                  let ticket = url.fragment, UUID(uuidString: ticket) != nil,
                  value == "http://\(host):7445/#\(ticket)" else { return nil }
            ip = host
            token = ticket
        } else {
            ip = value.hasSuffix(":7445") ? String(value.dropLast(5)) : value
            token = nil
        }
        let bytes = ip.components(separatedBy: ".").compactMap { UInt8($0) }
        guard bytes.count == 4, bytes.map(String.init).joined(separator: ".") == ip else { return nil }
        switch (bytes[0], bytes[1]) {
        case (10, _), (172, 16...31), (192, 168): network = "LAN"
        case (100, 64...127): network = "Tailscale"
        default: return nil
        }
        self.ip = ip
    }
}

enum ConnectionSource {
    case quick, history
}

// Ask the OS which local IPv4 address reaches this host. No datagram is
// sent here. BloodRTC owns the actual ICE socket and its ephemeral port.
func localAddress(for host: String) -> String? {
    let fd = socket(AF_INET, SOCK_DGRAM, 0)
    guard fd >= 0 else { return nil }
    defer { close(fd) }
    var addr = sockaddr_in()
    addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
    addr.sin_family = sa_family_t(AF_INET)
    addr.sin_port = UInt16(7445).bigEndian
    guard inet_pton(AF_INET, host, &addr.sin_addr) == 1 else { return nil }
    var size = socklen_t(addr.sin_len)
    let ok = withUnsafeMutablePointer(to: &addr) { ptr in
        ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
            connect(fd, $0, size) == 0 && getsockname(fd, $0, &size) == 0
        }
    }
    guard ok else { return nil }
    return String(cString: inet_ntoa(addr.sin_addr))
}

// HTTP signaling only. Keep ticket and Keychain operations outside the media path.
@MainActor
final class Session: NSObject, URLSessionTaskDelegate {
    let id: Int
    let ip: String
    let network: String
    let local: String
    var answer = ""
    var playing = false
    private(set) var ended = false
    private let source: ConnectionSource
    private var link: HostLink?
    private var task: URLSessionDataTask?

    init?(_ link: HostLink, source: ConnectionSource, id: Int) {
        guard let local = localAddress(for: link.ip) else { return nil }
        self.local = local
        self.id = id
        self.ip = link.ip
        self.network = link.network
        self.link = link
        self.source = source
    }

    func close() {
        ended = true
        link = nil
        task?.cancel()
        task = nil
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    func exchange(_ sdp: String, replyHandler: @escaping (String?) -> Void) {
        guard let link, sdp.hasPrefix("v=0\r\n"), sdp.utf8.count <= 65536 else { replyHandler(nil); return }
        self.link = nil
        let origin = "http://\(link.ip):7445"
        let path = link.token == nil ? "/viewer" : "/offer"
        var request = URLRequest(url: URL(string: origin + path)!, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue(origin, forHTTPHeaderField: "Origin")
        if let token = link.token {
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        } else {
            request.setValue("1", forHTTPHeaderField: "X-BloodRTC-Viewer")
        }
        request.setValue("application/sdp", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(sdp.utf8)
        let session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: .main)
        // History always requests local approval, even on a paired Mac.
        if source == .quick, link.token == nil {
            let unsigned = request
            Task {
                let identity = await Task.detached { ViewerIdentity.current }.value
                guard !ended else {
                    session.invalidateAndCancel()
                    replyHandler(nil)
                    return
                }
                guard let identity else {
                    submit(unsigned, link, session, replyHandler)
                    return
                }
                challenge(identity, origin, unsigned, link, session, replyHandler)
            }
        } else {
            submit(request, link, session, replyHandler)
        }
    }

    private func challenge(_ identity: ViewerIdentity, _ origin: String, _ unsigned: URLRequest,
                           _ link: HostLink, _ session: URLSession,
                           _ replyHandler: @escaping (String?) -> Void) {
        var probe = URLRequest(url: URL(string: origin + "/viewer/challenge")!, timeoutInterval: 4)
        probe.setValue("1", forHTTPHeaderField: "X-BloodRTC-Viewer")
        task = session.dataTask(with: probe) { data, response, _ in
            MainActor.assumeIsolated {
                guard !self.ended else {
                    session.invalidateAndCancel()
                    replyHandler(nil)
                    return
                }
                var signed = unsigned
                if (response as? HTTPURLResponse)?.statusCode == 200, let data, data.count == 36,
                   let nonce = String(data: data, encoding: .ascii) {
                    identity.sign(&signed, origin: origin, challenge: nonce)
                }
                self.submit(signed, link, session, replyHandler)
            }
        }
        task?.resume()
    }

    private func submit(_ request: URLRequest, _ link: HostLink, _ session: URLSession,
                        _ replyHandler: @escaping (String?) -> Void) {
        task = session.dataTask(with: request) { data, response, error in
            guard error == nil, (response as? HTTPURLResponse)?.statusCode == 200,
                  let data, data.count <= 65536, let answer = String(data: data, encoding: .utf8),
                  answer.hasPrefix("v=0\r\n") else {
                replyHandler(nil)
                return
            }
            MainActor.assumeIsolated {
                guard !self.ended else { replyHandler(nil); return }
                guard answer.split(separator: "\r\n").contains(where: {
                    $0.hasPrefix("o=- ") && $0.hasSuffix(" IN IP4 \(link.ip)")
                }) else { replyHandler(nil); return }
                replyHandler(answer)
            }
        }
        task?.resume()
        session.finishTasksAndInvalidate()
    }
}
