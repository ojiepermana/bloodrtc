import AppKit
import Combine

@MainActor
private final class DesktopAdapter: NSObject {
    private let gateways = GatewayDirectory()
    private let history = ConnectionHistory()
    private var observer: AnyCancellable?
    private var checks: [String: Task<Void, Never>] = [:]
    private var lookups: [SavedAddress: Task<Void, Never>] = [:]
    private var moves: [[String: String]] = []
    private let root: NSView
    private var serial = 0
    private var wakeID: Int?
    private var fullScreenPoints = NSSize.zero
    private var matchScreen = UserDefaults.standard.object(forKey: "BloodRTCMatchScreen") as? Bool ?? true
    private var sessions: [Session] = []
    private var selected: Session?
    private var dirty = true
    private var error = ""
    private var code: String?
    private var viewerKey: Data?
    private let settings = ViewerSettings()
    private var localRequested = false
    private var mouseMonitor: Any?
    private var contextPoint: NSPoint?
    private var menuPoint = NSPoint.zero
    private var savedGroup: (original: String, name: String)?
    private var addedDevice: [String: Any]?
    private var buttons: [[String: Int]] = []

    init?(application: NSApplication) {
        guard let root = application.windows.first(where: { $0.title == "Remote Desktop" })?.contentView else { return nil }
        self.root = root
        super.init()
        settings.changed = { [weak self] in self?.dirty = true }
        gateways.changed = { [weak self] in self?.dirty = true }
        gateways.start()
        installMenu()
        if let catalog = try? DirectoryStore().load() { monitorSaved(catalog) }
        // Blood UI delivers left-button events directly. AppKit handles secondary
        // and middle buttons separately. Forward only events on this window.
        mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [
            .rightMouseDown, .rightMouseUp, .rightMouseDragged,
            .otherMouseDown, .otherMouseUp, .otherMouseDragged
        ]) { [weak self] event in
            guard let self, event.window === self.root.window else { return event }
            if event.type == .rightMouseDown, self.root.window?.attachedSheet == nil {
                self.contextPoint = event.locationInWindow
                self.dirty = true
                if self.selected == nil { return nil }
            }
            guard let session = self.selected,
                  session.playing, !session.ended, event.buttonNumber <= 2 else { return event }
            let point = event.locationInWindow
            let right = event.type == .rightMouseDown || event.type == .rightMouseUp || event.type == .rightMouseDragged
            let down = event.type == .rightMouseDown || event.type == .otherMouseDown
            let up = event.type == .rightMouseUp || event.type == .otherMouseUp
            self.buttons.append(["id": session.id, "x": Int(point.x * 16),
                "y": Int((self.root.bounds.height-point.y)*16), "mask": right ? 2 : 4,
                "phase": down ? 1 : up ? 2 : 0, "time": Int(event.timestamp * 1e9)])
            self.dirty = true
            return event
        }
        observer = history.objectWillChange.sink { [weak self] in self?.dirty = true }
        if let rebuild = ViewerRebuild.take() {
            for target in rebuild.targets where !sessions.contains(where: { $0.ip == target.ip }) {
                guard let link = HostLink(target.ip), link.ip == target.ip,
                      let session = makeSession(link, expectedKey: target.publicKey, hostKey: target.hostKey) else { continue }
                sessions.append(session)
                if target.ip == rebuild.selected { display(session) }
            }
        }
        // Initialize the same process-wide identity used by direct offers,
        // without blocking the UI while macOS unlocks the Keychain.
        Task { [weak self] in
            let result = await Task.detached { ViewerIdentity.current }.value
            self?.viewerKey = result?.publicKey
            self?.code = result?.code ?? ""
            self?.dirty = true
        }
    }

    private func installMenu() {
        let bar = NSApp.mainMenu ?? NSMenu()
        let menu: NSMenu
        if let existing = bar.items.first?.submenu {
            menu = existing
        } else {
            menu = NSMenu(title: "Remote Desktop")
            let item = NSMenuItem()
            item.submenu = menu
            bar.insertItem(item, at: 0)
            menu.addItem(withTitle: "Keluar dari Remote Desktop", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        }
        let index = menu.items.firstIndex(where: { $0.isSeparatorItem }) ?? 0
        let preferences = menu.insertItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",", at: index)
        preferences.target = self
        let local = menu.insertItem(withTitle: "Di Mac Saya", action: #selector(showLocal), keyEquivalent: "", at: index+1)
        local.target = self
        if index == 0 { menu.insertItem(.separator(), at: 2) }
        if NSApp.mainMenu == nil { NSApp.mainMenu = bar }
    }

    @objc private func showSettings() { settings.showWindow(nil) }

    @objc private func showLocal() {
        localRequested = true
        dirty = true
        root.window?.makeKeyAndOrderFront(nil)
    }

    func monitorSaved(_ catalog: Data) {
        let bindings = SavedAddress.bindings(in: catalog)
        for old in lookups.keys where !bindings.contains(old) { lookups.removeValue(forKey: old)?.cancel() }
        for saved in bindings where lookups[saved] == nil {
            lookups[saved] = Task { [weak self] in
                while !Task.isCancelled {
                    // The live session already resolves this key during recovery.
                    let active = self?.sessions.contains { !$0.ended && $0.gateway == nil && $0.hostKey == saved.key } ?? true
                    if !active, let ip = await ConnectionHistory.relocated(saved), !Task.isCancelled, let self {
                        self.moves.append(["host_key": saved.key.base64EncodedString(), "previous": saved.ip, "ip": ip])
                        self.history.relocate(saved.ip, to: ip)
                        self.dirty = true
                    }
                    try? await Task.sleep(for: .seconds(15))
                }
            }
        }
    }

    private func monitor() {
        let ips = Set(history.entries.map(\.ip))
        for ip in checks.keys where !ips.contains(ip) { checks.removeValue(forKey: ip)?.cancel() }
        for host in history.entries where checks[host.ip] == nil {
            checks[host.ip] = Task { [history] in
                while !Task.isCancelled {
                    await history.refresh(host)
                    try? await Task.sleep(for: .seconds(15))
                }
            }
        }
    }

    private func display(_ session: Session?) {
        selected = session
    }

    private func remove(_ session: Session) {
        if selected === session { display(nil) }
        session.close()
        sessions.removeAll { $0 === session }
    }

    private func start(_ address: String, source: ConnectionSource) {
        guard let link = HostLink(address) else {
            error = "Masukkan IPv4 LAN, IPv4 Tailscale, atau tautan lengkap dari Host."
            return
        }
        if let prior = sessions.first(where: { $0.ip == link.ip }) {
            if source == .history && !prior.ended { display(prior); return }
            remove(prior)
        }
        guard let session = makeSession(link) else {
            error = "Rute jaringan tidak tersedia."
            return
        }
        sessions.append(session)
        display(session)
    }

    private func wake(_ name: String) {
        guard let (link, hostKey, mac) = SavedAddress.wakeTarget(named: name) else {
            error = "Hubungkan lewat LAN sekali dengan Auto-connect untuk menyimpan alamat MAC Host."
            return
        }
        guard let viewerKey else {
            error = "Fingerprint Viewer belum tersedia. Periksa Keychain."
            return
        }
        let prior = sessions.first { !$0.ended && $0.gateway == nil && $0.hostKey == hostKey }
        if let prior, prior.playing { display(prior); return }
        if sessions.contains(where: { !$0.ended && $0.ip == link.ip && $0 !== prior }) {
            error = "Alamat IP ini sedang dipakai sesi lain."
            return
        }
        guard WakeOnLAN.send(to: link, mac: mac) else {
            error = "Paket Wake on LAN gagal dikirim. Pastikan kedua Mac berada di LAN yang sama."
            return
        }
        if let prior { wakeID = prior.id; display(prior); return }
        if let old = sessions.first(where: { $0.ip == link.ip && $0.ended }) { remove(old) }
        guard let session = makeSession(link, expectedKey: viewerKey, hostKey: hostKey) else { return }
        wakeID = session.id
        sessions.append(session)
        display(session)
    }

    private func makeSession(_ link: HostLink, expectedKey: Data? = nil, hostKey: Data? = nil, after delay: TimeInterval = 0, gateway: Gateway? = nil) -> Session? {
        serial += 1
        guard let session = Session(link, id: serial, expectedKey: expectedKey, hostKey: hostKey, gateway: gateway) else { return nil }
        session.canMove = { [weak self, weak session] ip in
            self?.sessions.contains { $0 !== session && $0.ip == ip } == false
        }
        session.onChange = { [weak self] in self?.dirty = true }
        session.onGatewayFailure = { [weak self, weak session] error in
            guard let self, let session, self.selected === session, let window = self.root.window else { return }
            self.gateways.showError(error, on: window)
        }
        if session.reconnecting { session.waitForHost(after: delay) }
        else if gateway != nil { session.selectGatewayRoute() }
        return session
    }

    // Only a previously playing, signed and remembered session (or its
    // interrupted recovery) may reconnect. Never infer intent from history.
    private func reconnect(_ id: Int?, immediately: Bool = false) {
        guard let index = sessions.firstIndex(where: { $0.id == id && !$0.ended }) else { return }
        let prior = sessions[index]
        let delay = immediately ? 0 : (prior.playing ? 0.5 : prior.retryDelay)
        guard let target = ViewerRebuild.Target(prior), let link = HostLink(prior.gateway == nil ? target.ip : prior.gatewaySlot),
              let next = makeSession(link, expectedKey: target.publicKey, hostKey: target.hostKey, after: delay, gateway: prior.gateway) else {
            prior.close()
            return
        }
        prior.close()
        if wakeID == prior.id { wakeID = next.id }
        sessions[index] = next
        if selected === prior { display(next) }
    }

    func stop() {
        ViewerRebuild.save(sessions, selected: selected)
        gateways.stop()
        settings.close()
        if let menu = NSApp.mainMenu?.items.first?.submenu {
            for item in menu.items where item.target === self { menu.removeItem(item) }
        }
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
        for task in lookups.values { task.cancel() }
        for task in checks.values { task.cancel() }
        for session in sessions { remove(session) }
    }

    // Command names and the snapshot schema are shared with workspace_view.blood.
    func update(_ command: String, value: String) -> Data? {
        var menuAction = ""
        var menuTarget = ""
        if !command.isEmpty {
            dirty = true
            error = ""
            switch command {
            case "app-settings": showSettings()
            case "add-group", "group-menu":
                guard let window = root.window, window.attachedSheet == nil,
                      let request = try? JSONDecoder().decode(GroupRequest.self, from: Data(value.utf8)) else { break }
                if command == "group-menu" {
                    let controller = SidebarMenu()
                    let menu = controller.makeMenu(for: .group)
                    menu.popUp(positioning: nil, at: root.convert(menuPoint, from: nil), in: root)
                    if controller.choice == "delete" {
                        menuAction = "delete-group"
                        menuTarget = request.original
                    }
                    guard controller.choice == "edit" else { break }
                }
                GroupSheet(request).present(on: window) { [weak self] name in
                    self?.savedGroup = (request.original, name)
                    self?.dirty = true
                }
            case "add-device", "device-menu":
                guard let window = root.window, window.attachedSheet == nil,
                      let request = try? JSONDecoder().decode(DeviceSheetRequest.self, from: Data(value.utf8)) else { break }
                if command == "device-menu" {
                    let controller = SidebarMenu()
                    let menu = controller.makeMenu(for: .device(favorite: request.favorite))
                    menu.popUp(positioning: nil, at: root.convert(menuPoint, from: nil), in: root)
                    if controller.choice != "edit" {
                        menuAction = controller.choice
                        menuTarget = request.original
                        break
                    }
                }
                DeviceSheet(request).present(on: window) { [weak self] device in
                    guard let self, let device else { return }
                    self.addedDevice = device
                    self.dirty = true
                }
            case "gateway-add":
                if let window = root.window { gateways.add(on: window) }
            case "gateway-refresh", "gateway-settings", "gateway-toggle":
                guard let window = root.window, let entry = gateways.entries.first(where: { $0.profile.id == value }) else { break }
                if command == "gateway-toggle" {
                    entry.profile.collapsed = !(entry.profile.collapsed ?? false)
                    gateways.save()
                    break
                }
                if command == "gateway-refresh" { gateways.reload(entry, on: window); break }
                gateways.settings(entry, on: window) { [weak self] in
                    guard let self else { return }
                    for session in self.sessions where session.gateway === entry { self.remove(session) }
                }
            case "gateway-option":
                let parts = value.split(separator: "|")
                guard parts.count == 3, let id = Int(parts[0]), let field = UInt8(parts[1]),
                      let setting = UInt8(parts[2]), let session = sessions.first(where: { $0.id == id }),
                      let gateway = session.gateway else { break }
                var options = gateway.options(session.gatewaySlot)
                options.set(field: field, value: setting)
                gateway.save(options, for: session.gatewaySlot)
            case "gateway-connect", "gateway-preferences", "gateway-wake":
                guard let entry = gateways.entries.first(where: { value.hasPrefix("gw/\($0.profile.id)/") }),
                      let host = entry.hosts.keys.first(where: { entry.key($0) == value }), let link = HostLink(host) else { break }
                if command == "gateway-wake" {
                    guard let window = root.window else { break }
                    Task {
                        do {
                            try await entry.wake(host)
                            let alert = NSAlert()
                            alert.messageText = "Paket Wake on LAN terkirim"
                            alert.informativeText = "Tunggu hingga Host online, lalu pilih Host untuk menghubungkan."
                            _ = await alert.beginSheetModal(for: window)
                        } catch { self.gateways.showError(error, on: window) }
                    }
                    break
                }
                if command == "gateway-preferences" {
                    guard let window = root.window, entry.supportsPreferences else { break }
                    entry.options(host).edit(name: entry.hosts[host] ?? host, on: window) { [weak entry] options in
                        entry?.save(options, for: host)
                    }
                    break
                }
                if let prior = sessions.first(where: { $0.ip == value }) {
                    if !prior.ended { display(prior); break }
                    remove(prior)
                }
                guard let session = makeSession(link, gateway: entry) else { error = "Rute gateway tidak tersedia."; break }
                sessions.append(session)
                display(session)
            case "wake": wake(value)
            case "quick": start(value, source: .quick)
            // Reopen an active session when selecting a saved address.
            case "directory-quick", "history": start(value, source: .history)
            case "home": display(nil)
            case "select": display(sessions.first { $0.ip == value })
            case "close":
                if let session = sessions.first(where: { $0.ip == value }) {
                    let active = selected === session
                    remove(session)
                    if active { display(sessions.last) }
                }
            case "forget": history.remove(value)
            case "offer":
                let parts = value.split(separator: "|", maxSplits: 1)
                guard parts.count == 2, let session = sessions.first(where: { $0.id == Int(parts[0]) }) else { break }
                session.exchange(String(parts[1])) { [weak self, weak session] response in
                    guard let self, let session, !session.ended else { return }
                    switch response {
                    case .answer(let answer): session.answer = answer
                    case .retry: self.reconnect(session.id)
                    case .denied:
                        session.close()
                        if let error = session.gatewayError, let window = self.root.window {
                            self.gateways.showError(error, on: window)
                        }
                    }
                    self.dirty = true
                }
            case "remembered":
                if let session = sessions.first(where: { $0.id == Int(value) && !$0.ended && $0.signedOffer }) {
                    session.remembered = true
                }
            case "restarting": reconnect(Int(value), immediately: true)
            case "stopped": sessions.first { $0.id == Int(value) }?.close()
            case "playing":
                if let session = sessions.first(where: { $0.id == Int(value) && !$0.ended }) {
                    if wakeID == session.id { wakeID = nil }
                    session.playing = true
                    if session.gateway == nil { history.record(session.ip) }
                }
            case "ended": reconnect(Int(value))
            case "match-screen":
                if let selected, let gateway = selected.gateway {
                    if gateway.supportsPreferences {
                        var options = gateway.options(selected.gatewaySlot)
                        let match = options.display == 0 ? gateway.profile.matchScreen : options.display == 1
                        options.display = match ? 2 : 1
                        gateway.save(options, for: selected.gatewaySlot)
                        break
                    }
                    gateway.profile.matchScreen.toggle()
                    gateways.save()
                    break
                }
                matchScreen.toggle()
                UserDefaults.standard.set(matchScreen, forKey: "BloodRTCMatchScreen")
            case "fullscreen": root.window?.toggleFullScreen(nil)
            default: break
            }
        }
        // Follow the screen containing this window, including changes of
        // display or scaled mode while full screen. Send logical points once.
        let window = root.window
        let points = window?.styleMask.contains(.fullScreen) == true ? window?.screen?.frame.size ?? .zero : .zero
        if points != fullScreenPoints {
            fullScreenPoints = points
            dirty = true
        }
        guard dirty else { return nil }
        dirty = false
        monitor()
        let rows: [[String: String]] = history.entries.map {
            ["ip": $0.ip, "network": $0.network, "name": history.name(for: $0), "status": history.status(for: $0).rawValue]
        }
        let peers: [[String: Any]] = sessions.map {
            ["ip": $0.ip, "id": $0.id, "local": $0.local, "answer": $0.answer, "ended": $0.ended]
        }
        var context: [Int] = []
        if let point = contextPoint {
            menuPoint = point
            contextPoint = nil
            context = [Int(point.x * 16), Int((root.bounds.height - point.y) * 16)]
        }
        if let savedGroup {
            menuAction = "save-group"
            menuTarget = savedGroup.original
        }
        if localRequested && menuAction.isEmpty {
            menuAction = "local-mac"
            localRequested = false
        }
        let gateway = selected?.gateway
        let slot = selected?.gatewaySlot ?? ""
        let synced = gateway?.supportsPreferences == true
        let options = synced ? gateway?.options(slot) ?? StreamOptions() : StreamOptions()
        let match = options.display == 0 ? gateway?.profile.matchScreen ?? matchScreen : options.display == 1
        let state: [String: Any] = [
            "immersive": settings.immersive,
            "gateways": gateways.entries.map(\.snapshot),
            "stream_options": options.snapshot, "sync_enabled": synced,
            "sync_label": gateway?.syncLabel(slot) ?? "",
            "match_screen": match, "screen_w": Int(points.width), "screen_h": Int(points.height),
            "waking": wakeID != nil && selected?.id == wakeID,
            "moves": moves, "host_key": selected?.gateway == nil ? selected?.hostKey?.base64EncodedString() ?? "" : "",
            "hide_grid": settings.hideGrid, "reduce_motion": settings.reduceMotion,
            "group_name": savedGroup?.name ?? "",
            "context": context, "menu": menuAction, "target": menuTarget,
            "peers": peers, "buttons": buttons, "added": addedDevice.map { [$0] } ?? [],
            "recent": rows, "sessions": sessions.map(\.ip), "selected": selected?.ip ?? "",
            "network": selected?.network ?? "", "code": code ?? "", "error": error,
            "loading_code": code == nil, "signed_offer": selected?.signedOffer ?? false,
            "reconnecting": selected.map { $0.reconnecting && !$0.playing } ?? false,
            "login_required": selected?.loginRequired ?? false
        ]
        let data = try? JSONSerialization.data(withJSONObject: state)
        moves.removeAll()
        savedGroup = nil
        addedDevice = nil
        buttons.removeAll(keepingCapacity: true)
        for session in sessions { session.answer = "" }
        return data
    }
}

@MainActor private var desktop: DesktopAdapter?

@_cdecl("bloodrtc_desktop_update")
@MainActor
public func desktopUpdate(_ command: UnsafePointer<UInt8>?, _ count: Int,
                          _ input: UnsafePointer<UInt8>?, _ size: Int,
                          _ output: UnsafeMutablePointer<UInt8>, _ capacity: Int) -> Int {
    let action = String(decoding: UnsafeBufferPointer(start: command, count: count), as: UTF8.self)
    // Directory data travels separately from the live session snapshots.
    if action == "load-directory" || action == "save-directory" {
        do {
            let store = try DirectoryStore()
            if action == "save-directory" {
                guard let input, size > 0 else { return -1 }
                let catalog = Data(bytes: input, count: size)
                try store.save(catalog)
                desktop?.monitorSaved(catalog)
                return 0
            }
            guard let data = try store.load() else { return 0 }
            if data.count <= capacity { data.copyBytes(to: output, count: data.count) }
            return data.count
        } catch {
            NSLog("Remote Desktop directory: %@", error.localizedDescription)
            return -1
        }
    }
    if action == "stop" {
        desktop?.stop()
        desktop = nil
        return 0
    }
    if desktop == nil { desktop = DesktopAdapter(application: NSApp) }
    guard let desktop else { return -1 }
    let value = String(decoding: UnsafeBufferPointer(start: input, count: size), as: UTF8.self)
    guard let data = desktop.update(action, value: value) else { return 0 }
    guard data.count <= capacity else { return -1 }
    data.copyBytes(to: output, count: data.count)
    return data.count
}
