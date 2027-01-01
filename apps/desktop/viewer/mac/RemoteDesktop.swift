import AppKit
import Combine

@MainActor
private final class DesktopAdapter: NSObject {
    private let history = ConnectionHistory()
    private var observer: AnyCancellable?
    private var checks: [String: Task<Void, Never>] = [:]
    private let root: NSView
    private var serial = 0
    private var sessions: [Session] = []
    private var selected: Session?
    private var dirty = true
    private var error = ""
    private var code = ""
    private var loading = false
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
        installMenu()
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

    private func loadCode() {
        guard !loading && code.isEmpty else { return }
        loading = true
        Task { [weak self] in
            let result = await Task.detached { ViewerIdentity.current?.code }.value
            guard let self else { return }
            self.code = result ?? ""
            self.loading = false
            self.dirty = true
            if result == nil { self.error = "Keychain tidak tersedia. Gunakan persetujuan manual." }
        }
    }

    private func start(_ address: String, source: ConnectionSource) {
        guard let link = HostLink(address) else {
            error = "Masukkan IPv4 LAN, IPv4 Tailscale, atau tautan lengkap dari Host."
            return
        }
        if source == .quick && link.token == nil { loadCode() }
        if let prior = sessions.first(where: { $0.ip == link.ip }) {
            if source == .history && !prior.ended { display(prior); return }
            remove(prior)
        }
        serial += 1
        guard let session = Session(link, source: source, id: serial) else {
            error = "Rute jaringan tidak tersedia."
            return
        }
        sessions.append(session)
        display(session)
    }

    func stop() {
        settings.close()
        if let menu = NSApp.mainMenu?.items.first?.submenu {
            for item in menu.items where item.target === self { menu.removeItem(item) }
        }
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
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
            case "code": loadCode()
            case "quick": start(value, source: .quick)
            case "history": start(value, source: .history)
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
                    if let response { session.answer = response } else { session.close() }
                    self.dirty = true
                }
            case "playing":
                if let session = sessions.first(where: { $0.id == Int(value) && !$0.ended }) {
                    session.playing = true
                    history.record(session.ip)
                }
            case "ended": sessions.first { $0.id == Int(value) }?.close()
            case "fullscreen": root.window?.toggleFullScreen(nil)
            default: break
            }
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
        let state: [String: Any] = [
            "hide_grid": settings.hideGrid, "reduce_motion": settings.reduceMotion,
            "group_name": savedGroup?.name ?? "",
            "context": context, "menu": menuAction, "target": menuTarget,
            "peers": peers, "buttons": buttons, "added": addedDevice.map { [$0] } ?? [],
            "recent": rows, "sessions": sessions.map(\.ip), "selected": selected?.ip ?? "",
            "network": selected?.network ?? "", "code": code, "error": error
        ]
        let data = try? JSONSerialization.data(withJSONObject: state)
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
