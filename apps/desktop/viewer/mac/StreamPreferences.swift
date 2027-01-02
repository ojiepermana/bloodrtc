import AppKit

// Wire format shared with gateway/preferences.blood. Inherited fields do not
// change the Host's initial video or audio profile.
struct StreamOptions: Codable, Equatable {
    var display: UInt8 = 0
    var fps: UInt8 = 0
    var mbps: UInt8 = 0
    var volume: UInt8 = 255
    var reverse: UInt8 = 255
    var muted: UInt8 = 0

    static let rates: [UInt8] = [0, 5, 10, 20, 30, 50, 100]
    var valid: Bool {
        display <= 5 && (fps == 0 || (30...120).contains(fps)) && Self.rates.contains(mbps) &&
            (volume == 255 || volume <= 100) && (reverse == 255 || reverse <= 1) && muted <= 1
    }

    var snapshot: [String: Int] {
        ["display": Int(display), "fps": Int(fps), "mbps": Int(mbps),
         "volume": Int(volume), "reverse": Int(reverse), "muted": Int(muted)]
    }

    mutating func set(field: UInt8, value: UInt8) {
        switch field {
        case 1: volume = value
        case 2: fps = value
        case 3: mbps = value
        case 4: reverse = value
        case 5: muted = value
        case 6: display = value
        default: break
        }
    }

    @MainActor
    func edit(name: String, on window: NSWindow, save: @escaping (StreamOptions) -> Void) {
        let panel = NSAlert()
        panel.messageText = name
        panel.informativeText = "Pengaturan ini mengikuti akun Anda di gateway. Resolusi berlaku untuk Virtual Retina. FPS, bitrate, dan arah gulir memerlukan izin kontrol."
        panel.addButton(withTitle: "Simpan")
        panel.addButton(withTitle: "Batal")
        panel.addButton(withTitle: "Pulihkan bawaan")
        func menu(_ items: [String], _ index: Int) -> NSPopUpButton {
            let control = NSPopUpButton(frame: .zero, pullsDown: false)
            control.addItems(withTitles: items)
            control.selectItem(at: index)
            control.widthAnchor.constraint(equalToConstant: 200).isActive = true
            return control
        }
        let screen = menu(["Ikuti gateway", "Match Screen", "1440 × 900", "1280 × 720",
                           "1600 × 900", "1920 × 1080"], Int(display))
        let frames = menu(["Ikuti Host"] + (30...120).map { "\($0) FPS" }, fps == 0 ? 0 : Int(fps)-29)
        let bitrate = menu(["Ikuti Host"] + Self.rates.dropFirst().map { "\($0) Mbps" }, Self.rates.firstIndex(of: mbps) ?? 0)
        let level = menu(["Ikuti Host"] + (0...100).map { "\($0)%" }, volume == 255 ? 0 : Int(volume)+1)
        let scroll = menu(["Ikuti Host", "Normal", "Terbalik"], reverse == 255 ? 0 : Int(reverse)+1)
        let audio = NSButton(checkboxWithTitle: "Bisukan di Viewer", target: nil, action: nil)
        audio.state = muted == 1 ? .on : .off
        func row(_ title: String, _ control: NSControl) -> [NSView] {
            control.setAccessibilityLabel(title)
            return [NSTextField(labelWithString: title), control]
        }
        let grid = NSGridView(views: [row("Layar", screen), row("Frame rate", frames), row("Bitrate", bitrate),
                                     row("Volume", level), row("Arah gulir", scroll), row("Audio", audio)])
        grid.rowSpacing = 10
        grid.columnSpacing = 16
        grid.column(at: 0).xPlacement = .trailing
        grid.setFrameSize(grid.fittingSize)
        panel.accessoryView = grid
        panel.beginSheetModal(for: window) { response in
            if response == .alertThirdButtonReturn { save(StreamOptions()); return }
            guard response == .alertFirstButtonReturn else { return }
            let frame = frames.indexOfSelectedItem
            let volume = level.indexOfSelectedItem
            let direction = scroll.indexOfSelectedItem
            save(StreamOptions(display: UInt8(screen.indexOfSelectedItem), fps: frame == 0 ? 0 : UInt8(frame+29),
                               mbps: Self.rates[bitrate.indexOfSelectedItem], volume: volume == 0 ? 255 : UInt8(volume-1),
                               reverse: direction == 0 ? 255 : UInt8(direction-1), muted: audio.state == .on ? 1 : 0))
        }
    }
}
