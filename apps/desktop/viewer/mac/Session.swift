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
// sent here. Streamly owns the actual ICE socket and its ephemeral port.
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
    let gateway: Gateway?
    let gatewaySlot: String
    private let relayID = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
    private(set) var gatewayError: Error?
    let id: Int
    private(set) var ip: String
    private(set) var hostKey: Data?
    var canMove: ((String) -> Bool)?
    private(set) var network: String
    private var direct = false
    private var renewal: Task<Void, Never>?
    // Empty until a trusted reconnect has both a local route and a fresh
    // challenge. No ICE socket or decoder is needed while offline.
    private(set) var local: String
    var reconnecting: Bool { expectedKey != nil }
    private(set) var retryDelay: TimeInterval = 0
    private var resumeChallenge: String?
    let expectedKey: Data?
    private(set) var signingPublicKey: Data?
    var remembered = false
    var answer = ""
    var playing = false
    private(set) var ended = false
    private(set) var signedOffer = false
    private(set) var loginRequired = false
    var onGatewayFailure: ((Error) -> Void)?
    var onChange: (() -> Void)?
    private var link: HostLink?
    private var task: Task<Void, Never>?

    init?(_ link: HostLink, id: Int, expectedKey: Data? = nil, hostKey: Data? = nil, gateway: Gateway? = nil) {
        self.gateway = gateway
        self.gatewaySlot = link.ip
        if let expectedKey {
            guard expectedKey.count == 65, link.token == nil else { return nil }
            local = ""
        } else if gateway != nil {
            local = ""
        } else {
            guard let route = localAddress(for: link.ip) else { return nil }
            local = route
        }
        self.hostKey = hostKey
        self.expectedKey = expectedKey
        self.id = id
        self.ip = gateway?.key(link.ip) ?? link.ip
        self.network = gateway == nil ? link.network : "Streamly Gate"
        self.link = link
    }

    func close() {
        renewal?.cancel()
        renewal = nil
        if !ended && (link == nil || direct) { gateway?.stop(relayID) }
        ended = true
        link = nil
        resumeChallenge = nil
        task?.cancel()
        task = nil
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    enum Reply {
        case answer(String)
        case retry
        case denied
    }
    private enum Failure: Error { case busy, invalid }

    func selectGatewayRoute() {
        guard let gateway, !ended, task == nil else { return }
        task = Task {
            defer { task = nil; onChange?() }
            do {
                try await prepareGateway(gateway, status: gateway.ready(gatewaySlot))
            } catch {
                guard !Task.isCancelled else { return }
                close()
                onGatewayFailure?(error)
            }
        }
    }

    private func prepareGateway(_ gateway: Gateway, status: Gateway.Presence?) async throws {
        try Task.checkCancellation()
        if let status, status.smart == true, let key = Data(base64Encoded: status.key),
           key.count == 65, await identity() != nil {
            hostKey = key
            let session = client()
            defer { session.invalidateAndCancel() }
            for (address, kind) in [(status.ip, "LAN"), (status.tail ?? "", "Tailscale")] {
                try Task.checkCancellation()
                guard let candidate = HostLink(address), candidate.ip == address, candidate.network == kind,
                      let route = localAddress(for: address), route != address,
                      kind == "LAN" ? WakeOnLAN.onLAN(candidate, from: route) : HostLink(route)?.network == kind,
                      let nonce = try? await challenge(session, at: address) else { continue }
                try Task.checkCancellation()
                try await gateway.lease(gatewaySlot, id: relayID, key: key, renew: false)
                if Task.isCancelled { gateway.stop(relayID); throw CancellationError() }
                direct = true
                link = candidate
                network = kind
                resumeChallenge = nonce
                local = route
                renewLease(gateway, key: key)
                return
            }
        }
        try Task.checkCancellation()
        guard let route = localAddress(for: gateway.profile.ip) else { throw GatewayError.unavailable }
        if reconnecting { resumeChallenge = try await gateway.challenge(gatewaySlot) }
        try Task.checkCancellation()
        network = "Relay"
        local = route
    }

    private func renewLease(_ gateway: Gateway, key: Data) {
        renewal = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(5))
                    guard let self, !ended else { return }
                    try await gateway.lease(gatewaySlot, id: relayID, key: key, renew: true)
                } catch {
                    guard !Task.isCancelled, let self else { return }
                    close()
                    onGatewayFailure?(error)
                    onChange?()
                    return
                }
            }
        }
    }

    private func identity() async -> ViewerIdentity? {
        await Task.detached { ViewerIdentity.current }.value
    }

    private static func transient(_ error: Error) -> Bool {
        if let failure = error as? GatewayError, [.busy, .unavailable, .expired].contains(failure) { return true }
        if case Failure.busy = error { return true }
        guard let failure = error as? URLError else { return false }
        switch failure.code {
        case .cannotConnectToHost, .timedOut, .networkConnectionLost, .notConnectedToInternet,
             .cannotFindHost, .dnsLookupFailed:
            return true
        default: return false
        }
    }

    private func client() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = reconnecting ? 25 : 65
        config.httpShouldSetCookies = false
        config.urlCache = nil
        return URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }

    // Keep only a cancellable readiness probe alive during sleep or outages.
    // The backoff also spans attempts that failed after the Host answered.
    func waitForHost(after delay: TimeInterval) {
        guard let expectedKey, !ended, task == nil, local.isEmpty else { return }
        retryDelay = delay
        task = Task {
            defer { task = nil; onChange?() }
            guard await identity()?.publicKey == expectedKey else { close(); return }
            let session = client()
            defer { session.invalidateAndCancel() }
            while !Task.isCancelled {
                do {
                    if retryDelay > 0 { try await Task.sleep(for: .seconds(retryDelay)) }
                    retryDelay = min(8, max(0.5, 2 * retryDelay))
                    if let gateway {
                        if gateway.paused { close(); return }
                        guard gateway.loaded, gateway.problem.isEmpty else { continue }
                        guard let status = gateway.presence[gatewaySlot], status.state != "changed",
                              let hostKey, Data(base64Encoded: status.key) == hostKey else { close(); return }
                        guard status.state != "busy" else { continue }
                        try await prepareGateway(gateway, status: status)
                        return
                    }
                    if try await prepareRoute(ip, session) { return }
                    if let hostKey, network == "LAN" {
                        for candidate in try await HostDiscovery.addresses(for: hostKey) where candidate != ip {
                            if try await prepareRoute(candidate, session) { return }
                        }
                    }
                } catch {
                    if Task.isCancelled { return }
                    if !Self.transient(error) { close(); return }
                }
            }
        }
    }

    private func prepareRoute(_ address: String, _ session: URLSession) async throws -> Bool {
        try Task.checkCancellation()
        guard let candidate = HostLink(address), localAddress(for: address) != nil,
              canMove?(address) != false else { return false }
        do {
            let nonce = try await challenge(session, at: address)
            try Task.checkCancellation()
            guard let route = localAddress(for: address), route != "0.0.0.0",
                  canMove?(address) != false else { return false }
            ip = address
            link = candidate
            local = route
            resumeChallenge = nonce
            return true
        } catch {
            if Self.transient(error) || (hostKey != nil && error is URLError) { return false }
            throw error
        }
    }

    func exchange(_ sdp: String, replyHandler: @escaping (Reply) -> Void) {
        guard let link, !local.isEmpty, task == nil, sdp.hasPrefix("v=0\r\n"), sdp.utf8.count <= 65536 else {
            replyHandler(.denied)
            return
        }
        self.link = nil
        task = Task {
            let result: Reply
            do {
                result = .answer(try await requestAnswer(sdp, link))
            } catch {
                if gateway != nil { gatewayError = error }
                // Never resubmit this SDP. A retry creates a new receiver,
                // obtains a new challenge and signs a new offer.
                result = reconnecting && Self.transient(error) ? .retry : .denied
            }
            task = nil
            if !ended { replyHandler(result) }
        }
    }

    private func requestAnswer(_ sdp: String, _ link: HostLink) async throws -> String {
        if let gateway, !direct {
            let body = Gateway.clean(sdp)
            var proof = [String:String]()
            if let status = try await gateway.ready(link.ip), let key = Data(base64Encoded: status.key),
               key.count == 65, let identity = await identity() {
                if reconnecting && (expectedKey != identity.publicKey || key != hostKey) { throw GatewayError.denied }
                let challenge: String?
                if reconnecting { challenge = resumeChallenge }
                else { challenge = try await gateway.challenge(link.ip) }
                let origin = "http://\(status.ip):7445"
                var request = URLRequest(url: URL(string: origin)!)
                request.httpBody = Data(body.utf8)
                guard let challenge, identity.sign(&request, origin: origin, challenge: challenge) else { throw GatewayError.invalid }
                proof = request.allHTTPHeaderFields ?? [:]
                signingPublicKey = identity.publicKey
                signedOffer = true
                hostKey = key
                onChange?()
            }
            try Task.checkCancellation()
            return try await gateway.offer(body, host: link.ip, session: relayID, resume: reconnecting, proof: proof)
        }
        let origin = "http://\(link.ip):7445"
        let path = reconnecting ? "/viewer/resume" : (link.token == nil ? "/viewer" : "/offer")
        var request = URLRequest(url: URL(string: origin + path)!, timeoutInterval: reconnecting ? 12 : 60)
        request.httpMethod = "POST"
        request.setValue(origin, forHTTPHeaderField: "Origin")
        request.setValue("application/sdp", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(sdp.utf8)
        let session = client()
        defer { session.invalidateAndCancel() }

        if let token = link.token {
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        } else {
            request.setValue("1", forHTTPHeaderField: "X-BloodRTC-Viewer")
            if let identity = await identity() {
                let nonce: String?
                if reconnecting || direct {
                    guard !reconnecting || identity.publicKey == expectedKey else { throw Failure.invalid }
                    guard localAddress(for: link.ip) == local else { throw URLError(.networkConnectionLost) }
                    nonce = resumeChallenge
                    resumeChallenge = nil
                } else {
                    // Only a user-initiated request can fall back to local approval.
                    nonce = try? await challenge(session, at: ip)
                }
                if let nonce, identity.sign(&request, origin: origin, challenge: nonce) {
                    signingPublicKey = identity.publicKey
                    signedOffer = true
                    onChange?()
                }
            }
            guard !loginRequired, !(reconnecting || direct) || signedOffer else { throw Failure.invalid }
        }
        try Task.checkCancellation()
        let proofNonce = UUID().uuidString
        if signedOffer && (network == "LAN" || direct) { request.setValue(proofNonce, forHTTPHeaderField: "X-Host-Nonce") }
        NSLog("Streamly: requesting remote session")
        let (data, response) = try await session.data(for: request)
        try checkResponse(response)
        if signedOffer && (network == "LAN" || direct) {
            let verified = HostDiscovery.verifiedKey(response, origin: origin, nonce: proofNonce, body: data)
            if let hostKey, verified != hostKey { throw Failure.invalid }
            hostKey = verified
        }
        guard data.count <= 65536, let answer = String(data: data, encoding: .utf8),
              answer.hasPrefix("v=0\r\n"), answer.split(separator: "\r\n").contains(where: {
                  $0.hasPrefix("o=- ") && $0.hasSuffix(" IN IP4 \(link.ip)")
              }) else { throw Failure.invalid }
        return answer
    }

    private func checkResponse(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { throw Failure.invalid }
        loginRequired = http.statusCode == 503 && http.value(forHTTPHeaderField: "X-BloodRTC-State") == "loggedOut"
        if reconnecting && http.statusCode == 409 { throw Failure.busy }
        guard http.statusCode == 200 else { throw Failure.invalid }
    }

    private func challenge(_ session: URLSession, at ip: String) async throws -> String {
        let origin = "http://\(ip):7445"
        let proofNonce = UUID().uuidString
        var probe = URLRequest(url: URL(string: origin + "/viewer/challenge")!, timeoutInterval: gateway == nil ? 4 : 1.5)
        probe.setValue("1", forHTTPHeaderField: "X-BloodRTC-Viewer")
        if reconnecting { probe.setValue("1", forHTTPHeaderField: "X-BloodRTC-Resume") }
        if hostKey != nil { probe.setValue(proofNonce, forHTTPHeaderField: "X-Host-Nonce") }
        let (data, response) = try await session.data(for: probe)
        if let hostKey, HostDiscovery.verifiedKey(response, origin: origin, nonce: proofNonce, body: data) != hostKey {
            // A different device may now own the old IP.
            throw Failure.busy
        }
        try checkResponse(response)
        guard data.count == 36, let nonce = String(data: data, encoding: .ascii),
              UUID(uuidString: nonce)?.uuidString == nonce else { throw Failure.invalid }
        return nonce
    }
}
