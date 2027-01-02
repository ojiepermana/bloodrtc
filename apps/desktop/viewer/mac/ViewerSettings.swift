import AppKit

@MainActor
final class ViewerSettings: NSWindowController {
    var changed: (() -> Void)?
    private let modes = NSPopUpButton(frame: .zero, pullsDown: false)
    private let defaults: UserDefaults
    var immersive: Int { modes.indexOfSelectedItem }

    private let grid = NSButton(checkboxWithTitle: "Tampilkan grid Favorit di Semua Perangkat", target: nil, action: nil)
    private let motion = NSButton(checkboxWithTitle: "Animasikan pergeseran kartu", target: nil, action: nil)

    var hideGrid: Bool { grid.state == .off }
    var reduceMotion: Bool { motion.state == .off }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 452, height: 316),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        super.init(window: window)
        window.title = "Pengaturan"
        window.isReleasedWhenClosed = false
        window.center()
        let heading = NSTextField(labelWithString: "Favorit")
        heading.font = .systemFont(ofSize: 17, weight: .semibold)
        let input = NSTextField(labelWithString: "Immersive Mode")
        input.font = heading.font
        modes.addItems(withTitles: ["Nonaktif", "Keyboard", "Mouse", "Keyboard dan Mouse"])
        modes.setAccessibilityLabel("Immersive Mode")
        let saved = defaults.integer(forKey: "BloodRTCImmersiveMode")
        modes.selectItem(at: (0...3).contains(saved) ? saved : 0)
        modes.target = self
        modes.action = #selector(updateOptions)
        let help = NSTextField(wrappingLabelWithString:
            "Berlaku saat Host mengizinkan kontrol. Tekan Ctrl+Option+Esc untuk melepas. Klik video untuk mengunci lagi.")
        help.font = .systemFont(ofSize: 12)
        help.textColor = .secondaryLabelColor
        let divider = NSBox()
        divider.boxType = .separator
        let stack = NSStackView(views: [input, modes, help, divider, heading, grid, motion])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        let body = window.contentView!
        body.addSubview(stack)
        NSLayoutConstraint.activate([
            help.widthAnchor.constraint(equalTo: stack.widthAnchor),
            divider.widthAnchor.constraint(equalTo: stack.widthAnchor),
            modes.widthAnchor.constraint(equalTo: stack.widthAnchor),
            stack.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: body.trailingAnchor, constant: -28),
            stack.centerYAnchor.constraint(equalTo: body.centerYAnchor)
        ])
        for option in [grid, motion] {
            option.state = .on
            option.target = self
            option.action = #selector(updateOptions)
            option.contentTintColor = NSColor(srgbRed: 0, green: 0.51, blue: 0.30, alpha: 1)
        }
    }

    required init?(coder: NSCoder) { nil }

    @objc private func updateOptions() {
        defaults.set(immersive, forKey: "BloodRTCImmersiveMode")
        motion.isEnabled = !hideGrid
        changed?()
    }
}
