import Foundation
import Combine

private final class StatusClient: NSObject, URLSessionTaskDelegate {
    static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForResource = 4
        config.httpShouldSetCookies = false
        config.urlCache = nil
        return URLSession(configuration: config, delegate: StatusClient(), delegateQueue: nil)
    }()

    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

enum HostStatus: String {
    case checking = "Memeriksa…"
    case online = "Online"
    case loggedOut = "Perlu login"
    case offline = "Offline"
}

@MainActor
final class ConnectionHistory: ObservableObject {
    private static let key = "BloodRTCRecentHosts"
    private static let namesKey = "BloodRTCHostNames"
    private static let limit = 20
    private let defaults: UserDefaults
    @Published private(set) var entries: [HostLink] = []

    @Published private var names: [String: String] = [:]
    @Published private var statuses: [String: HostStatus] = [:]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        var seen = Set<String>()
        for ip in defaults.stringArray(forKey: Self.key) ?? [] {
            guard let host = HostLink(ip), host.ip == ip, seen.insert(ip).inserted else { continue }
            entries.append(host)
            if entries.count == Self.limit { break }
        }
        names = defaults.dictionary(forKey: Self.namesKey) as? [String: String] ?? [:]
    }

    func name(for host: HostLink) -> String { names[host.ip] ?? "Streamly Host" }

    func status(for host: HostLink) -> HostStatus { statuses[host.ip] ?? .checking }

    func refresh(_ host: HostLink) async {
        let ip = host.ip
        guard entries.contains(where: { $0.ip == ip }) else { return }
        let result = try? await Self.fetchStatus(host)
        guard !Task.isCancelled, entries.contains(where: { $0.ip == ip }) else { return }
        let status = result?.status ?? .offline
        if status != statuses[ip] { statuses[ip] = status }
        if let name = result?.name, !name.isEmpty, name != names[ip] {
            names[ip] = name
            defaults.set(names, forKey: Self.namesKey)
        }
    }

    // Older Hosts return the bundled HTML instead of a name.
    private nonisolated static func fetchStatus(_ host: HostLink, expectedKey: Data? = nil) async throws -> (status: HostStatus, name: String) {
        var request = URLRequest(url: URL(string: "http://\(host.ip):7445/")!, timeoutInterval: 3)
        let nonce = UUID().uuidString
        if expectedKey != nil { request.setValue(nonce, forHTTPHeaderField: "X-Host-Nonce") }
        request.setValue("1", forHTTPHeaderField: "X-BloodRTC-Status")
        let (bytes, response) = try await StatusClient.session.bytes(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        var data = Data()
        for try await byte in bytes {
            guard data.count < 32768 else { throw URLError(.dataLengthExceedsMaximum) }
            data.append(byte)
        }
        if let expectedKey {
            guard let origin = request.url?.absoluteString.dropLast(),
                  HostDiscovery.verifiedKey(response, origin: String(origin), nonce: nonce, body: data) == expectedKey
            else { throw URLError(.badServerResponse) }
        }
        if response.mimeType == "text/html",
           ["Streamly", "BloodRTC · Remote Desktop"].contains(where: { title in
               data.prefix(512).range(of: Data("<title>\(title)</title>".utf8)) != nil
           }) {
            return (.online, "")
        }
        struct StatusReply: Decodable { let service: String; let name: String; let state: String? }
        let reply = try JSONDecoder().decode(StatusReply.self, from: data)
        guard reply.service == "BloodRTC" else { throw URLError(.badServerResponse) }
        if reply.state == "loggedOut" { return (.loggedOut, "") }
        let clean = reply.name.components(separatedBy: .controlCharacters.union(.newlines))
            .joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        return (.online, String(clean.prefix(128)))
    }

    // No SDP, Viewer identity or permission request is sent by this lookup.
    static func relocated(_ saved: SavedAddress) async -> String? {
        guard let addresses = try? await HostDiscovery.addresses(for: saved.key) else { return nil }
        let ordered = addresses.contains(saved.ip) ? [saved.ip] + addresses.filter { $0 != saved.ip } : addresses
        for ip in ordered {
            if Task.isCancelled { return nil }
            guard let host = HostLink(ip), let result = try? await fetchStatus(host, expectedKey: saved.key),
                  result.status == .online else { continue }
            return ip == saved.ip ? nil : ip
        }
        return nil
    }

    func relocate(_ old: String, to ip: String) {
        guard entries.contains(where: { $0.ip == old }), let host = HostLink(ip) else { return }
        names[ip] = names[old]
        statuses[ip] = .online
        save(entries.filter { $0.ip != ip }.map { $0.ip == old ? host : $0 })
    }

    // Rebuild from the bare address so a one-use ticket never enters history.
    func record(_ ip: String) {
        guard let host = HostLink(ip), host.ip == ip else { return }
        statuses[ip] = .online
        save([host] + entries.filter { $0.ip != ip }.prefix(Self.limit - 1))
    }

    func remove(_ ip: String) {
        save(entries.filter { $0.ip != ip })
    }

    private func save(_ hosts: [HostLink]) {
        entries = hosts
        let ips = hosts.map(\.ip)
        names = names.filter { ips.contains($0.key) }
        statuses = statuses.filter { ips.contains($0.key) }
        defaults.set(names, forKey: Self.namesKey)
        defaults.set(ips, forKey: Self.key)
    }
}
