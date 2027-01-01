import AppKit

// The directory is owned by Blood. Only send a result after the user saves.
struct DeviceSheetRequest: Decodable {
    let original: String
    let endpoint: String
    let favorite: Bool
    let groups: [String]
    let selected: Int
    let names: [String]
    let addresses: [String]
}

@MainActor
final class DeviceSheet: NSObject, NSTextFieldDelegate {
    private let request: DeviceSheetRequest
    private let panel = NSPanel(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: false)
    private let name = NSTextField()
    private let ip = NSTextField()
    private let port = NSTextField()
    private let group = NSPopUpButton(frame: .zero, pullsDown: false)
    private let favorite = NSButton(checkboxWithTitle: "Tambahkan ke Favorit", target: nil, action: nil)
    private let warning = NSTextField(labelWithString: "")
    private var result: [String: Any]?

    init(_ request: DeviceSheetRequest) {
        self.request = request
        super.init()
        func label(_ text: String) -> NSTextField {
            let field = NSTextField(labelWithString: text)
            field.font = .systemFont(ofSize: 13, weight: .medium)
            return field
        }
        for (field, caption, hint) in [(name, "Nama perangkat", "Misalnya, PC Kantor"),
                                       (ip, "Alamat IP", "192.168.1.10"), (port, "Port", "7445")] {
            field.setAccessibilityLabel(caption)
            field.placeholderString = hint
            field.bezelStyle = .roundedBezel
            field.controlSize = .large
            field.font = .systemFont(ofSize: 14)
            field.cell?.usesSingleLineMode = true
            field.cell?.isScrollable = true
            field.delegate = self
        }
        name.stringValue = request.original
        let parts = request.endpoint.split(separator: ":", maxSplits: 1)
        ip.stringValue = parts.first.map(String.init) ?? ""
        port.stringValue = parts.count == 2 ? String(parts[1]) : "7445"
        favorite.state = request.favorite ? .on : .off
        port.widthAnchor.constraint(equalToConstant: 82).isActive = true
        let endpoint = NSStackView(views: [ip, label("Port"), port])
        endpoint.spacing = 10
        group.setAccessibilityLabel("Grup")
        group.controlSize = .large
        group.addItem(withTitle: "Tanpa grup")
        for title in request.groups { group.menu?.addItem(withTitle: title, action: nil, keyEquivalent: "") }
        group.selectItem(at: (0...request.groups.count).contains(request.selected) ? request.selected : 0)

        let grid = NSGridView(views: [
            [label("Nama perangkat"), name],
            [label("Alamat IP"), endpoint],
            [label("Grup"), group],
            [NSGridCell.emptyContentView, favorite]
        ])
        grid.columnSpacing = 16
        grid.rowSpacing = 14
        grid.yPlacement = .center
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).xPlacement = .fill
        grid.cell(atColumnIndex: 1, rowIndex: 3).xPlacement = .leading
        grid.column(at: 1).width = 320

        configureSheet(panel, caption: request.original.isEmpty ? "Tambah Perangkat" : "Edit Perangkat",
                       symbol: "desktopcomputer", grid: grid, name: name, warning: warning, target: self,
                       cancelAction: #selector(cancelSheet), saveAction: #selector(saveDevice))
    }

    func present(on parent: NSWindow, completion: @escaping ([String: Any]?) -> Void) {
        panel.appearance = parent.effectiveAppearance
        parent.beginSheet(panel) { [self] response in
            completion(response == .OK ? result : nil)
        }
    }

    func controlTextDidChange(_ notification: Notification) { warning.stringValue = "" }

    @objc private func cancelSheet() { panel.sheetParent?.endSheet(panel, returnCode: .cancel) }

    private func reject(_ field: NSTextField, _ message: String) {
        warning.stringValue = message
        field.selectText(nil)
    }

    @objc private func saveDevice() {
        let title = name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let address = ip.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let number = port.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title.count <= 80 else {
            return reject(name, "Masukkan nama perangkat sepanjang 1–80 karakter.")
        }
        var ipv4 = in_addr()
        guard inet_pton(AF_INET, address, &ipv4) == 1 else {
            return reject(ip, "Masukkan alamat IPv4 yang valid.")
        }
        guard number.allSatisfy({ $0.isNumber }), let value = UInt16(number), value > 0 else {
            return reject(port, "Gunakan port antara 1 dan 65535.")
        }
        let endpoint = value == 7445 ? address : "\(address):\(value)"
        guard !request.names.contains(title), !request.addresses.contains(title) else {
            return reject(name, "Nama perangkat sudah digunakan.")
        }
        guard !request.addresses.contains(endpoint), !request.names.contains(endpoint) else {
            return reject(ip, "Alamat dan port ini sudah digunakan.")
        }
        result = ["original": request.original, "name": title, "ip": address, "port": Int(value), "group": group.indexOfSelectedItem,
                  "favorite": favorite.state == .on, "network": HostLink(address)?.network ?? "—"]
        panel.sheetParent?.endSheet(panel, returnCode: .OK)
    }
}

@MainActor
private func configureSheet(_ panel: NSPanel, caption: String, symbol: String, grid: NSGridView,
                            name: NSTextField, warning: NSTextField, target: NSObject,
                            cancelAction: Selector, saveAction: Selector) {
    panel.title = caption
    panel.titleVisibility = .hidden
    panel.titlebarAppearsTransparent = true
    panel.isReleasedWhenClosed = false
    panel.isFloatingPanel = false
    panel.hidesOnDeactivate = false
    panel.becomesKeyOnlyIfNeeded = false

    let icon = NSImageView()
    icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
    icon.symbolConfiguration = .init(pointSize: 23, weight: .medium)
    let accent = NSColor(srgbRed: 0, green: 0.51, blue: 0.30, alpha: 1)
    icon.contentTintColor = accent
    let title = NSTextField(labelWithString: panel.title)
    title.font = .systemFont(ofSize: 20, weight: .semibold)
    let header = NSStackView(views: [icon, title])
    header.spacing = 10

    warning.font = .systemFont(ofSize: 12)
    warning.textColor = .systemRed
    warning.setAccessibilityRole(.staticText)
    let cancel = NSButton(title: "Batal", target: target, action: cancelAction)
    let save = NSButton(title: "Simpan", target: target, action: saveAction)
    cancel.keyEquivalent = "\u{1b}"
    save.bezelColor = accent
    save.keyEquivalent = "\r"
    for button in [cancel, save] {
        button.bezelStyle = .rounded
        button.controlSize = .large
        button.widthAnchor.constraint(greaterThanOrEqualToConstant: 88).isActive = true
    }
    let actions = NSStackView(views: [cancel, save])
    actions.spacing = 8
    let body = NSView()
    for view in [header, grid, warning, actions] {
        view.translatesAutoresizingMaskIntoConstraints = false
        body.addSubview(view)
    }
    NSLayoutConstraint.activate([
        header.topAnchor.constraint(equalTo: body.topAnchor, constant: 22),
        header.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 26),
        grid.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 24),
        grid.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 26),
        grid.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -26),
        warning.topAnchor.constraint(equalTo: grid.bottomAnchor, constant: 10),
        warning.leadingAnchor.constraint(equalTo: grid.leadingAnchor),
        warning.trailingAnchor.constraint(equalTo: grid.trailingAnchor),
        warning.heightAnchor.constraint(equalToConstant: 18),
        actions.topAnchor.constraint(equalTo: warning.bottomAnchor, constant: 8),
        actions.trailingAnchor.constraint(equalTo: grid.trailingAnchor),
        actions.bottomAnchor.constraint(equalTo: body.bottomAnchor, constant: -22)
    ])
    panel.contentView = body
    panel.setContentSize(body.fittingSize)
    panel.initialFirstResponder = name
    panel.defaultButtonCell = save.cell as? NSButtonCell
}

struct GroupRequest: Decodable {
    let original: String
    let names: [String]
}

@MainActor
final class GroupSheet: NSObject, NSTextFieldDelegate {
    private let request: GroupRequest
    private let panel = NSPanel(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: false)
    private let name = NSTextField()
    private let warning = NSTextField(labelWithString: "")

    init(_ request: GroupRequest) {
        self.request = request
        super.init()
        name.stringValue = request.original
        name.setAccessibilityLabel("Nama grup")
        name.placeholderString = "Misalnya, Kantor"
        name.bezelStyle = .roundedBezel
        name.controlSize = .large
        name.font = .systemFont(ofSize: 14)
        name.cell?.usesSingleLineMode = true
        name.cell?.isScrollable = true
        name.delegate = self
        let label = NSTextField(labelWithString: "Nama grup")
        label.font = .systemFont(ofSize: 13, weight: .medium)
        let grid = NSGridView(views: [[label, name]])
        grid.columnSpacing = 16
        grid.yPlacement = .center
        grid.column(at: 1).width = 280
        grid.column(at: 1).xPlacement = .fill
        configureSheet(panel, caption: request.original.isEmpty ? "Tambah Grup" : "Edit Grup",
                       symbol: "folder", grid: grid, name: name, warning: warning, target: self,
                       cancelAction: #selector(cancelSheet), saveAction: #selector(saveGroup))
    }

    func present(on parent: NSWindow, completion: @escaping (String) -> Void) {
        panel.appearance = parent.effectiveAppearance
        parent.beginSheet(panel) { [self] response in
            if response == .OK { completion(name.stringValue) }
        }
    }

    func controlTextDidChange(_ notification: Notification) { warning.stringValue = "" }

    @objc private func cancelSheet() { panel.sheetParent?.endSheet(panel, returnCode: .cancel) }

    @objc private func saveGroup() {
        let title = name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty || title.count > 80 {
            warning.stringValue = "Masukkan nama grup sepanjang 1–80 karakter."
        } else if request.names.contains(where: { $0.caseInsensitiveCompare(title) == .orderedSame }) {
            warning.stringValue = "Nama grup sudah digunakan."
        } else {
            name.stringValue = title
            panel.sheetParent?.endSheet(panel, returnCode: .OK)
            return
        }
        name.selectText(nil)
    }
}

@MainActor
final class SidebarMenu: NSObject {
    enum Item { case group, device(favorite: Bool) }
    private(set) var choice = ""

    func makeMenu(for item: Item) -> NSMenu {
        let menu = NSMenu()
        func add(_ title: String, _ symbol: String, _ action: String) {
            let item = menu.addItem(withTitle: title, action: #selector(selectItem(_:)), keyEquivalent: "")
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            item.target = self
            item.representedObject = action
        }
        if case .device = item {
            add("Hubungkan", "desktopcomputer", "connect")
            menu.addItem(.separator())
        }
        add("Edit…", "pencil", "edit")
        if case .device(let favorite) = item {
            add(favorite ? "Hapus dari Favorit" : "Tambah ke Favorit", favorite ? "star.slash" : "star", "favorite")
        }
        menu.addItem(.separator())
        add("Hapus", "trash", "delete")
        return menu
    }

    @objc private func selectItem(_ sender: NSMenuItem) {
        choice = sender.representedObject as? String ?? ""
    }
}
