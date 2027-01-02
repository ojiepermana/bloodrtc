import AppKit
import CryptoKit
import Security

struct GatewayProfile: Codable {
    let id: String
    var name: String
    let ip: String
    let port: UInt16
    let username: String
    let fingerprint: String
    var matchScreen: Bool
    var collapsed: Bool?
    var autoLogin: Bool?

    var origin: String { "https://\(ip):\(port)" }

    private var key: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "local.bloodrtc.viewer.gateway",
         kSecAttrAccount as String: "\(id)|\(origin)|\(fingerprint)|\(username)"]
    }

    func password() throws -> String {
        var query = key
        query[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data, let password = String(data: data, encoding: .utf8)
        else { throw GatewayError.keychain }
        return password
    }

    func store(_ password: String) throws {
        var item = key
        item[kSecValueData as String] = Data(password.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { throw GatewayError.keychain }
    }

    func forget() throws {
        let status = SecItemDelete(key as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw GatewayError.keychain }
    }
}

enum GatewayError: LocalizedError {
    case wakeUnavailable, invalid, login, keychain, busy, denied, unavailable, expired, unsupported
    var errorDescription: String? {
        switch self {
        case .wakeUnavailable: return "Host sedang dipakai atau belum siap dibangunkan. Tunggu 10 detik dan periksa statusnya."
        case .unavailable: return "Host tidak tersedia atau permintaan ditolak."
        case .expired: return "Sesi gateway berakhir. Muat ulang untuk masuk."
        case .unsupported: return "Versi gateway belum mendukung status host."
        case .invalid: return "Respons gateway tidak valid."
        case .login: return "Login gagal. Periksa nama pengguna dan kata sandi."
        case .keychain: return "Keychain tidak dapat mengakses kata sandi gateway."
        case .busy: return "Host sedang dipakai."
        case .denied: return "Akses ditolak atau sesi berakhir. Muat ulang gateway."
        }
    }
}

private final class GatewayTLS: NSObject, URLSessionTaskDelegate {
    let pin: String
    init(_ pin: String) { self.pin = pin }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard !pin.isEmpty, let trust = challenge.protectionSpace.serverTrust else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        guard let leaf = (SecTrustCopyCertificateChain(trust) as? [SecCertificate])?.first,
              SHA256.hash(data: SecCertificateCopyData(leaf) as Data).map({ String(format: "%02x", $0) }).joined() == pin
        else { completionHandler(.cancelAuthenticationChallenge, nil); return }
        completionHandler(.useCredential, URLCredential(trust: trust))
    }
}

@MainActor
final class Gateway {
    var profile: GatewayProfile
    private let client: URLSession
    private var cookie = ""
    private(set) var hosts = [String: String]()
    struct Presence: Decodable, Equatable {
        let ip: String
        let key: String
        let state: String
        let smart: Bool?
        let tail: String?
        let wake: Bool?
    }
    private(set) var presence: [String: Presence] = [:]
    var problem = ""
    var paused = false
    var monitor: Task<Void, Never>?
    private var lastRenewal = Date.distantPast
    var loading = false
    var loaded = false

    init(_ profile: GatewayProfile) {
        self.profile = profile
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        client = URLSession(configuration: config, delegate: GatewayTLS(profile.fingerprint), delegateQueue: nil)
    }

    deinit { monitor?.cancel(); client.invalidateAndCancel() }

    func key(_ host: String) -> String { "gw/\(profile.id)/\(host)" }

    var snapshot: [String: Any] {
        let rows = hosts.sorted { $0.value.localizedStandardCompare($1.value) == .orderedAscending }
        let status: String
        if !problem.isEmpty { status = problem }
        else if !syncError.isEmpty { status = "Sinkronisasi tertunda" }
        else if !loaded { status = loading ? "Memuat…" : "Muat ulang untuk masuk" }
        else if !pending.isEmpty { status = "Menyimpan pengaturan…" }
        else { status = hosts.isEmpty ? "Belum ada host" : "" }
        let list: [[String: Any]] = rows.map { slot, name in
            let live = presence[slot]
            return ["id": key(slot), "name": name, "ip": live?.ip ?? slot,
                    "wake": problem.isEmpty && live?.wake == true, "state": problem.isEmpty ? live?.state ?? "" : "unknown"]
        }
        return ["id": profile.id, "name": profile.name, "status": status,
                "collapsed": profile.collapsed ?? false, "hosts": list, "preferences": supportsPreferences]
    }

    private struct Update: Encodable {
        let slot: String
        let options: StreamOptions
    }

    private var preferences: [String: StreamOptions] = [:]
    private var pending = Set<String>()
    private var writer: Task<Void, Never>?
    private var version: UInt64 = 0
    private(set) var supportsPreferences = false
    private(set) var syncError = ""
    var preferencesChanged: (() -> Void)?

    func options(_ slot: String) -> StreamOptions { preferences[slot] ?? StreamOptions() }

    func syncLabel(_ slot: String) -> String {
        if !syncError.isEmpty { return syncError }
        if !supportsPreferences { return "Perbarui Streamly Gate untuk sinkronisasi." }
        return pending.contains(slot) ? "Menyimpan ke gateway…" : "Pengaturan mengikuti akun Anda di gateway."
    }

    func save(_ options: StreamOptions, for slot: String) {
        guard supportsPreferences, hosts[slot] != nil, options.valid else { return }
        preferences[slot] = options
        pending.insert(slot)
        version &+= 1
        syncError = ""
        preferencesChanged?()
        writePending()
    }

    // One writer per account. Coalesce slider events and keep newer changes
    // pending when a response arrives for an earlier value.
    private func writePending() {
        guard writer == nil, !pending.isEmpty else { return }
        writer = Task { [weak self] in
            guard let self else { return }
            defer { writer = nil; preferencesChanged?() }
            while let slot = pending.first {
                do {
                    try await Task.sleep(for: .milliseconds(250))
                    guard pending.contains(slot), let value = preferences[slot] else { continue }
                    let body = try JSONEncoder().encode(Update(slot: slot, options: value))
                    _ = try await request("/preferences", body: String(decoding: body, as: UTF8.self))
                    if preferences[slot] == value { pending.remove(slot) }
                    version &+= 1
                    syncError = ""
                } catch {
                    syncError = "Belum tersimpan. Mencoba lagi saat tersambung."
                    return
                }
            }
        }
    }

    private func fetchPreferences(_ hosts: [String:String]) async {
        let before = version
        do {
            let data = try await request("/preferences.json")
            let rows = try JSONDecoder().decode([String:StreamOptions].self, from: data)
            guard rows.values.allSatisfy(\.valid) else { throw GatewayError.invalid }
            supportsPreferences = true
            if before == version {
                for slot in hosts.keys where !pending.contains(slot) { preferences[slot] = rows[slot] }
            }
            if pending.isEmpty { syncError = "" }
            else { writePending() }
        } catch GatewayError.unsupported {
            supportsPreferences = false
            syncError = ""
        } catch {
            syncError = "Sinkronisasi pengaturan tertunda."
        }
    }

    private func request(_ path: String, body: String? = nil, host: String? = nil,
                         session: String? = nil, proof: [String:String] = [:]) async throws -> Data {
        guard let url = URL(string: profile.origin + path) else { throw GatewayError.invalid }
        var req = URLRequest(url: url, timeoutInterval: path == "/offer" ? 60 : 12)
        if let body {
            req.httpMethod = "POST"
            req.httpBody = Data(body.utf8)
            req.setValue(profile.origin, forHTTPHeaderField: "Origin")
            let mime = host == nil ? "application/x-www-form-urlencoded" : "application/sdp"
            req.setValue(path == "/preferences" ? "application/json" : mime, forHTTPHeaderField: "Content-Type")
        }
        if !cookie.isEmpty { req.setValue(cookie, forHTTPHeaderField: "Cookie") }
        req.setValue(host, forHTTPHeaderField: "X-Host")
        req.setValue(session, forHTTPHeaderField: "X-Session")
        for (name, value) in proof { req.setValue(value, forHTTPHeaderField: name) }
        let (data, response) = try await client.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw GatewayError.invalid }
        if path == "/login" {
            guard http.statusCode == 303, let field = http.value(forHTTPHeaderField: "Set-Cookie"),
                  let pair = field.split(separator: ";").first, pair.hasPrefix("__Host-rtc="),
                  pair.count == 75, pair.dropFirst(11).allSatisfy({ $0.isHexDigit }) else { throw GatewayError.login }
            cookie = String(pair)
        } else if http.statusCode == 409 { throw GatewayError.busy }
        else if http.statusCode == 401 { throw GatewayError.expired }
        else if http.statusCode == 502 { throw GatewayError.unavailable }
        else if ["/status.json", "/preferences.json"].contains(path) && [400,403,404].contains(http.statusCode) { throw GatewayError.unsupported }
        else if !(200...299).contains(http.statusCode) { throw GatewayError.denied }
        return data
    }

    func refresh(password: String? = nil, manual: Bool = false) async throws {
        let reused = !cookie.isEmpty && password == nil
        if !reused {
            let secret: String
            if let password { secret = password }
            else {
                let saved = profile
                secret = try await Task.detached { try saved.password() }.value
                try Task.checkCancellation()
            }
            func form(_ value: String) -> String {
                value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
            }
            _ = try await request("/login", body: "email=\(form(profile.username))&password=\(form(secret))")
        }
        do {
            let data = try await request("/hosts.json")
            let list = try JSONDecoder().decode([String:String].self, from: data)
            guard list.keys.allSatisfy({ HostLink($0)?.ip == $0 }) else { throw GatewayError.invalid }
            let live: [String:Presence]
            do {
                live = try JSONDecoder().decode([String:Presence].self, from: await request("/status.json"))
            } catch GatewayError.unsupported { live = [:] }
            try Task.checkCancellation()
            guard live.values.allSatisfy({ HostLink($0.ip)?.ip == $0.ip }) else { throw GatewayError.invalid }
            pending = pending.filter { list[$0] != nil }
            preferences = preferences.filter { list[$0.key] != nil }
            await fetchPreferences(list)
            try Task.checkCancellation()
            presence = live.filter { list[$0.key] != nil }
            hosts = list
            loaded = true
            problem = ""
        } catch GatewayError.expired {
            cookie = ""
            hosts = [:]
            loaded = false
            presence = [:]
            // Avoid competing forever with another client using the same account.
            if reused && (manual || (profile.autoLogin != false && Date().timeIntervalSince(lastRenewal) > 300)) {
                lastRenewal = Date()
                return try await refresh()
            }
            throw GatewayError.expired
        }
    }

    // A newly registered Host can still be waiting for its first heartbeat.
    // Give it a chance to supply its identity before requesting manual approval.
    func ready(_ slot: String) async throws -> Presence? {
        for _ in 0..<12 {
            if presence[slot]?.state != "checking" { break }
            try await Task.sleep(for: .milliseconds(500))
        }
        guard hosts[slot] != nil, presence[slot]?.state != "changed" else { throw GatewayError.denied }
        return presence[slot]
    }

    func lease(_ slot: String, id: String, key: Data, renew: Bool) async throws {
        _ = try await request(renew ? "/direct/renew" : "/direct", body: "ip=" + slot,
                              session: id, proof: ["X-Host-Key": key.base64EncodedString()])
    }

    func wake(_ slot: String) async throws {
        guard presence[slot]?.wake == true else { throw GatewayError.unavailable }
        do { _ = try await request("/wake", body: "ip=" + slot) }
        catch GatewayError.busy { throw GatewayError.wakeUnavailable }
    }

    func challenge(_ slot: String) async throws -> String {
        let data = try await request("/challenge", body: "ip=" + slot)
        guard let value = String(data: data, encoding: .utf8), UUID(uuidString: value)?.uuidString == value
        else { throw GatewayError.invalid }
        return value
    }

    // Sign the exact bytes forwarded by clean_offer on the gateway.
    static func clean(_ sdp: String) -> String {
        sdp.components(separatedBy: "\r\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("a=candidate:") && $0 != "a=end-of-candidates" }
            .map { $0 + "\r\n" }.joined()
    }

    func offer(_ sdp: String, host: String, session: String, resume: Bool = false,
               proof: [String:String] = [:]) async throws -> String {
        let destination = presence[host]?.ip ?? host
        guard !resume || !proof.isEmpty else { throw GatewayError.denied }
        let data = try await request(resume ? "/resume" : "/offer", body: sdp, host: host, session: session, proof: proof)
        // The relay rewrites media and ICE but keeps the Host's SDP origin.
        // Blood's native receiver requires a single address across all three.
        guard data.count <= 65536, let answer = String(data: data, encoding: .utf8),
              answer.hasPrefix("v=0\r\no=- "), let origin = answer.components(separatedBy: "\r\n").dropFirst().first,
              origin.hasSuffix(" IN IP4 \(destination)"),
              answer.contains("a=candidate:1 1 udp 2122260223 \(profile.ip) \(profile.port) typ host\r\n")
        else { throw GatewayError.invalid }
        return answer.replacingOccurrences(of: origin, with: String(origin.dropLast(destination.count)) + profile.ip)
    }

    func stop(_ id: String) {
        Task { _ = try? await request("/stop", body: "", session: id) }
    }
}

@MainActor
final class GatewayDirectory {
    private let defaultsKey = "BloodRTCGateways"
    private(set) var entries: [Gateway] = []
    var changed: (() -> Void)?

    init() {
        if let data = UserDefaults.standard.data(forKey: defaultsKey),
           let profiles = try? JSONDecoder().decode([GatewayProfile].self, from: data) {
            entries = profiles.map(Gateway.init)
        }
    }

    func start() {
        for entry in entries where entry.profile.autoLogin != false { watch(entry) }
    }

    func stop() {
        for entry in entries { entry.monitor?.cancel() }
    }

    private func watch(_ entry: Gateway) {
        entry.monitor?.cancel()
        entry.preferencesChanged = { [weak self] in self?.changed?() }
        entry.monitor = Task { [weak self, weak entry] in
            while !Task.isCancelled {
                if let entry, !entry.loading && !entry.paused { await self?.poll(entry) }
                if entry == nil { return }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    private func poll(_ entry: Gateway, manual: NSWindow? = nil) async {
        guard !entry.loading else { return }
        entry.loading = true
        if !entry.loaded { changed?() }
        defer { entry.loading = false; changed?() }
        do { try await entry.refresh(manual: manual != nil) }
        catch {
            guard !Task.isCancelled else { return }
            if let failure = error as? GatewayError, [.login, .keychain, .expired, .denied].contains(failure) {
                entry.paused = true
                entry.problem = "Periksa akun gateway"
            } else { entry.problem = "Streamly Gate tidak terhubung" }
            if let manual { showError(error, on: manual) }
        }
    }

    func remove(_ entry: Gateway) {
        entry.monitor?.cancel()
        entries.removeAll { $0 === entry }
        save()
    }

    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(entries.map(\.profile)), forKey: defaultsKey)
        changed?()
    }

    func showError(_ error: Error, on window: NSWindow) {
        let alert = NSAlert()
        alert.messageText = "Streamly Gate"
        alert.informativeText = error.localizedDescription
        alert.beginSheetModal(for: window)
    }

    func reload(_ entry: Gateway, on window: NSWindow) {
        guard !entry.loading else { return }
        entry.paused = false
        Task {
            await poll(entry, manual: window)
            if entries.contains(where: { $0 === entry }) && entry.monitor == nil { watch(entry) }
        }
    }

    func settings(_ entry: Gateway, on window: NSWindow, disconnect: @escaping () -> Void) {
        let alert = NSAlert()
        alert.messageText = entry.profile.name
        alert.informativeText = "\(entry.profile.origin)\n\(entry.profile.username)"
        let match = NSButton(checkboxWithTitle: "Match Screen untuk Virtual Retina", target: nil, action: nil)
        match.state = entry.profile.matchScreen ? .on : .off
        match.sizeToFit()
        alert.accessoryView = match
        alert.addButton(withTitle: "Simpan")
        alert.addButton(withTitle: "Batal")
        alert.addButton(withTitle: "Edit Streamly Gate…")
        alert.addButton(withTitle: "Hapus Streamly Gate…").hasDestructiveAction = true
        alert.beginSheetModal(for: window) { result in
            if result == .alertFirstButtonReturn {
                entry.profile.matchScreen = match.state == .on
                self.save()
            } else if result == .alertThirdButtonReturn {
                self.add(on: window, editing: entry, disconnect: disconnect)
            } else if result.rawValue == NSApplication.ModalResponse.alertFirstButtonReturn.rawValue + 3 {
                let confirm = NSAlert()
                confirm.messageText = "Hapus gateway \(entry.profile.name)?"
                confirm.informativeText = "Sesi gateway ini akan ditutup dan kata sandi di Keychain akan dihapus."
                confirm.addButton(withTitle: "Hapus").hasDestructiveAction = true
                confirm.addButton(withTitle: "Batal")
                confirm.beginSheetModal(for: window) { result in
                    guard result == .alertFirstButtonReturn else { return }
                    do {
                        try entry.profile.forget()
                        disconnect()
                        self.remove(entry)
                    } catch { self.showError(error, on: window) }
                }
            }
        }
    }

    func add(on window: NSWindow, editing old: Gateway? = nil, disconnect: @escaping () -> Void = {}) {
        let alert = NSAlert()
        alert.messageText = old == nil ? "Tambah Streamly Gate" : "Edit Streamly Gate"
        alert.informativeText = "Untuk sertifikat mandiri, masukkan sidik jari SHA-256 dari terminal gateway. Login baru mengakhiri sesi lain pada akun yang sama."
        let submit = alert.addButton(withTitle: "Masuk dan Simpan")
        alert.addButton(withTitle: "Batal")
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        func field(_ label: String, _ hint: String, secure: Bool = false) -> NSTextField {
            let input: NSTextField = secure ? NSSecureTextField() : NSTextField()
            input.placeholderString = hint
            input.setAccessibilityLabel(label)
            input.bezelStyle = .roundedBezel
            input.cell?.isScrollable = true
            input.cell?.usesSingleLineMode = true
            input.widthAnchor.constraint(equalToConstant: 328).isActive = true
            stack.addArrangedSubview(NSTextField(labelWithString: label))
            stack.addArrangedSubview(input)
            return input
        }
        let name = field("Nama gateway", "Kantor")
        let ip = field("Alamat IPv4", "192.168.1.10")
        let port = field("Port HTTPS", "8443")
        port.stringValue = "8443"
        let user = field("Nama pengguna atau email", "gateway")
        let pass = field("Kata sandi", "Disimpan di Keychain", secure: true)
        let fingerprint = field("SHA-256 sertifikat (opsional)", "Kosongkan untuk sertifikat tepercaya")
        let match = NSButton(checkboxWithTitle: "Match Screen untuk Virtual Retina", target: nil, action: nil)
        let automatic = NSButton(checkboxWithTitle: "Masuk otomatis saat Viewer dibuka", target: nil, action: nil)
        automatic.state = old?.profile.autoLogin == false ? .off : .on
        match.state = old?.profile.matchScreen == false ? .off : .on
        if let p = old?.profile {
            name.stringValue = p.name
            ip.stringValue = p.ip
            port.stringValue = String(p.port)
            user.stringValue = p.username
            fingerprint.stringValue = p.fingerprint
            pass.placeholderString = "Kosongkan jika akun dan alamat tetap"
        }
        stack.addArrangedSubview(automatic)
        stack.addArrangedSubview(match)
        let status = NSTextField(wrappingLabelWithString: "")
        status.textColor = .systemRed
        status.widthAnchor.constraint(equalToConstant: 328).isActive = true
        status.heightAnchor.constraint(equalToConstant: 48).isActive = true
        stack.addArrangedSubview(status)
        stack.setFrameSize(stack.fittingSize)
        alert.accessoryView = stack
        alert.window.initialFirstResponder = name
        let action = GatewaySubmit()
        submit.target = action
        submit.action = #selector(GatewaySubmit.submit)
        action.run = {
            let title = name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            let address = ip.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            let username = user.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            let pin = fingerprint.stringValue.lowercased().filter { !$0.isWhitespace && $0 != ":" }
            var parsed = in_addr()
            guard !title.isEmpty, !username.isEmpty,
                  inet_pton(AF_INET, address, &parsed) == 1, let number = UInt16(port.stringValue), number >= 1024,
                  pin.isEmpty || (pin.count == 64 && pin.allSatisfy({ $0.isHexDigit })) else {
                status.stringValue = "Lengkapi data dan periksa IPv4, port (1024–65535), serta sidik jari."
                return
            }
            guard !self.entries.contains(where: { $0 !== old && ($0.profile.name.localizedCaseInsensitiveCompare(title) == .orderedSame || ($0.profile.ip == address &&
                $0.profile.port == number && $0.profile.username.lowercased() == username.lowercased())) }) else {
                status.stringValue = "Nama atau akun gateway ini sudah tersimpan."
                return
            }
            let unchanged = old?.profile.ip == address && old?.profile.port == number &&
                old?.profile.username == username && old?.profile.fingerprint == pin
            if pass.stringValue.isEmpty {
                guard unchanged, let old else {
                    status.stringValue = "Masukkan kata sandi untuk akun atau alamat baru."
                    return
                }
                old.profile.name = title
                old.profile.matchScreen = match.state == .on
                old.profile.autoLogin = automatic.state == .on
                if automatic.state == .on && old.monitor == nil { self.watch(old) }
                self.save()
                window.endSheet(alert.window)
                return
            }
            let profile = GatewayProfile(id: UUID().uuidString, name: title, ip: address, port: number,
                                         username: username, fingerprint: pin, matchScreen: match.state == .on, collapsed: old?.profile.collapsed, autoLogin: automatic.state == .on)
            let gateway = Gateway(profile)
            let secret = pass.stringValue
            let paused = old?.paused ?? false
            old?.paused = true
            let controls: [NSControl] = [name, ip, port, user, pass, fingerprint, automatic, match, submit]
            controls.forEach { $0.isEnabled = false }
            status.stringValue = "Mengambil daftar host…"
            action.task = Task {
                do {
                    defer { old?.paused = paused }
                    while old?.loading == true { try await Task.sleep(for: .milliseconds(100)) }
                    try Task.checkCancellation()
                    try await gateway.refresh(password: secret)
                    try Task.checkCancellation()
                    try profile.store(secret)
                    if let old, let index = self.entries.firstIndex(where: { $0 === old }) {
                        do { try old.profile.forget() }
                        catch { try? profile.forget(); throw error }
                        old.monitor?.cancel()
                        disconnect()
                        self.entries[index] = gateway
                    } else { self.entries.append(gateway) }
                    self.watch(gateway)
                    self.save()
                    window.endSheet(alert.window)
                } catch {
                    status.stringValue = error.localizedDescription
                    controls.forEach { $0.isEnabled = true }
                }
            }
        }
        alert.beginSheetModal(for: window) { _ in
            action.task?.cancel()
            action.run = nil
        }
    }
}

@MainActor
private final class GatewaySubmit: NSObject {
    var task: Task<Void, Never>?
    var run: (() -> Void)?
    @objc func submit() { run?() }
}
