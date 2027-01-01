import AppKit

@MainActor
final class ViewerSettings: NSWindowController {
    var changed: (() -> Void)?
    private let grid = NSButton(checkboxWithTitle: "Tampilkan grid Favorit di Semua Perangkat", target: nil, action: nil)
    private let motion = NSButton(checkboxWithTitle: "Animasikan pergeseran kartu", target: nil, action: nil)

    var hideGrid: Bool { grid.state == .off }
    var reduceMotion: Bool { motion.state == .off }

    init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 416, height: 162),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        super.init(window: window)
        window.title = "Pengaturan"
        window.isReleasedWhenClosed = false
        window.center()
        let heading = NSTextField(labelWithString: "Favorit")
        heading.font = .systemFont(ofSize: 17, weight: .semibold)
        let stack = NSStackView(views: [heading, grid, motion])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        let body = window.contentView!
        body.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: body.leadingAnchor, constant: 28),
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
        motion.isEnabled = !hideGrid
        changed?()
    }
}
