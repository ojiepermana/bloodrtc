import AppKit
import Combine

@MainActor
private final class DesktopAdapter {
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
    private var mouseMonitor: Any?
    private var buttons: [[String: Int]] = []

    init?() {
        guard let root = NSApp.windows.first(where: { $0.title == "Remote Desktop" })?.contentView else { return nil }
        self.root = root
        // Blood UI delivers left-button events directly. AppKit handles secondary
        // and middle buttons separately. Forward only events on this window.
        mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [
            .rightMouseDown, .rightMouseUp, .rightMouseDragged,
            .otherMouseDown, .otherMouseUp, .otherMouseDragged
        ]) { [weak self] event in
            guard let self, event.window === self.root.window, let session = self.selected,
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
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
        for task in checks.values { task.cancel() }
        for session in sessions { remove(session) }
    }

    // Command names and the snapshot schema are shared with workspace_view.blood.
    func update(_ command: String, value: String) -> Data? {
        if !command.isEmpty {
            dirty = true
            error = ""
            switch command {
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
        let state: [String: Any] = [
            "peers": peers, "buttons": buttons,
            "recent": rows, "sessions": sessions.map(\.ip), "selected": selected?.ip ?? "",
            "network": selected?.network ?? "", "code": code, "error": error
        ]
        let data = try? JSONSerialization.data(withJSONObject: state)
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
    if desktop == nil { desktop = DesktopAdapter() }
    guard let desktop else { return -1 }
    let value = String(decoding: UnsafeBufferPointer(start: input, count: size), as: UTF8.self)
    guard let data = desktop.update(action, value: value) else { return 0 }
    guard data.count <= capacity else { return -1 }
    data.copyBytes(to: output, count: data.count)
    return data.count
}
