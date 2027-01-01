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

    func name(for host: HostLink) -> String { names[host.ip] ?? "BloodRTC Host" }

    func status(for host: HostLink) -> HostStatus { statuses[host.ip] ?? .checking }

    func refresh(_ host: HostLink) async {
        let ip = host.ip
        guard entries.contains(where: { $0.ip == ip }) else { return }
        let result = try? await Self.fetchName(host)
        guard !Task.isCancelled, entries.contains(where: { $0.ip == ip }) else { return }
        let status: HostStatus = result == nil ? .offline : .online
        if status != statuses[ip] { statuses[ip] = status }
        if let result, !result.isEmpty, result != names[ip] {
            names[ip] = result
            defaults.set(names, forKey: Self.namesKey)
        }
    }

    // Older Hosts return the bundled HTML instead of a name.
    private nonisolated static func fetchName(_ host: HostLink) async throws -> String {
        var request = URLRequest(url: URL(string: "http://\(host.ip):7445/")!, timeoutInterval: 3)
        request.setValue("1", forHTTPHeaderField: "X-BloodRTC-Status")
        let (bytes, response) = try await StatusClient.session.bytes(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        var data = Data()
        for try await byte in bytes {
            guard data.count < 32768 else { throw URLError(.dataLengthExceedsMaximum) }
            data.append(byte)
        }
        if response.mimeType == "text/html",
           data.prefix(512).range(of: Data("<title>BloodRTC · Remote Desktop</title>".utf8)) != nil {
            return ""
        }
        struct StatusReply: Decodable { let service: String; let name: String }
        let reply = try JSONDecoder().decode(StatusReply.self, from: data)
        guard reply.service == "BloodRTC" else { throw URLError(.badServerResponse) }
        let clean = reply.name.components(separatedBy: .controlCharacters.union(.newlines))
            .joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        return String(clean.prefix(128))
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
