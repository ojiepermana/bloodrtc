import CryptoKit
import SystemConfiguration

extension ViewerIdentity {
    static var testIdentity: ViewerIdentity? {
        let url = URL(fileURLWithPath: ProcessInfo.processInfo.environment["STREAMLY_KEY"]!)
        if ProcessInfo.processInfo.environment["STREAMLY_MODE"] == "historyDeny" { return nil }
        if ProcessInfo.processInfo.environment["STREAMLY_MODE"] == "other" { return ViewerIdentity(key: .init()) }
        if let bytes = try? Data(contentsOf: url) {
            return try? ViewerIdentity(key: P256.Signing.PrivateKey(rawRepresentation: bytes))
        }
        let key = P256.Signing.PrivateKey()
        try! key.rawRepresentation.write(to: url, options: .atomic)
        return ViewerIdentity(key: key)
    }
}

// Appended only to the temporary ViewerKit used by tailnet.mjs --workspace.
// Drive the real Blood window through its own event queue, never system input.
extension DesktopAdapter {
    func inspect(_ action: String, _ value: String) -> Int? {
        switch action {
        case "lock": lockState = Int(value)!
        case "drop": dropState = Int(value)!
        case "transfer": transfer = Int(value)!
        case "probe":
            profile = value
            if wheel { wheel = false; return 1 }
        case "toolbar":
            if toolbarButton == value { toolbarButton = ""; return 1 }
        case "point":
            let p = value.components(separatedBy: ",")
            positions[p[0]] = CGPoint(x: Int(p[1])!, y: Int(p[2])!)
        case "size":
            if value != dimensions {
                dimensions = value
                changed = ProcessInfo.processInfo.systemUptime
                let p = value.split(separator:",").map { Int($0)! }
                let scale = max(1,960/Double(p[0]),640/Double(p[1]))
                resized = p[2] == 2*Int((scale*Double(p[0])).rounded()) && p[3] == 2*Int((scale*Double(p[1])).rounded()) && p[2] != 2880
                print("Virtual Retina stage and pixels", dimensions)
            }
        case "rendered":
            rendered = true
            renderedID = selected?.id ?? 0
        case "audio": audio = true
        default: return nil
        }
        return 0
    }

    func exercise() async {
        let scenario = ProcessInfo.processInfo.environment["STREAMLY_MODE"]!
        guard let window = root.window, let address = readLine(), let link = HostLink(address) else { exit(2) }
        let ip = link.ip
        if scenario == "savedIdle" {
            for _ in 0..<75 {
                try? await Task.sleep(for: .milliseconds(100))
                precondition(sessions.isEmpty && selected == nil)
                if let data = try? DirectoryStore().load(), SavedAddress.bindings(in: data).contains(where: { $0.ip == ip }) { exit(0) }
            }
            exit(28)
        }
        let recovery = scenario == "recovery"
        if scenario == "wake" {
            for _ in 0..<30 where viewerKey == nil { try? await Task.sleep(for: .milliseconds(100)) }
            precondition(sessions.isEmpty)
            wake(ip)
            precondition(selected?.reconnecting == true)
            dirty = true
        }
        if scenario == "rebuildPair" || scenario == "rebuildResume" || scenario == "wake" || recovery {
            // Only the initial pairing is initiated by the test. Every later
            // stream must appear automatically and render a fresh frame.
            if scenario != "rebuildResume" && scenario != "wake" {
                start(ip, source: .quick)
                dirty = true
            }
            var last = 0
            var originalKey: Data?
            var retrying = false
            for _ in 0..<(recovery ? 950 : 360) {
                try? await Task.sleep(for: .milliseconds(100))
                guard let active = selected, active.id != last else { continue }
                if recovery && last != 0 && !retrying && active.reconnecting && !active.playing && !active.ended {
                    precondition(active.expectedKey == originalKey && active.ip == ip)
                    retrying = true
                    FileHandle.standardOutput.write(Data("retrying\n".utf8))
                }
                guard active.playing, active.remembered, active.signedOffer, !active.ended,
                      renderedID == active.id, !profile.isEmpty, let key = active.signingPublicKey else { continue }
                precondition(sessions.count == 1 && active.ip == ip && profile.hasPrefix("0,0,"))
                precondition(active.reconnecting == (scenario == "rebuildResume" || scenario == "wake" || last != 0))
                if let originalKey { precondition(key == originalKey) }
                else { originalKey = key }
                last = active.id
                FileHandle.standardOutput.write(Data("playing \(last)\n".utf8))
                if recovery && retrying {
                    // The driver now selects Stop Sharing. A retry must not
                    // replace the ended session even though the grant remains.
                    for _ in 0..<40 where !active.ended { try? await Task.sleep(for: .milliseconds(100)) }
                    precondition(active.ended)
                    try? await Task.sleep(for: .seconds(3))
                    precondition(sessions.count == 1 && selected === active && active.ended)
                    exit(0)
                }
                if scenario == "rebuildResume" || scenario == "wake" {
                    toolbarButton = "close"
                    for _ in 0..<20 where !sessions.isEmpty { try? await Task.sleep(for: .milliseconds(100)) }
                    precondition(sessions.isEmpty)
                    exit(0)
                }
            }
            exit(19)
        }
        let mode = ["manual":"silent", "manualAgain":"deny", "mainPair":"silent", "mainResume":"silent", "historyDeny":"deny", "historyApproved":"silent", "pair":"silent", "resume":"silent", "other":"deny", "revoked":"deny"][scenario] ?? scenario
        if scenario == "online" || scenario == "offline" {
            let suite = ProcessInfo.processInfo.environment["STREAMLY_KEY"]!
            let defaults = UserDefaults(suiteName: suite)!
            let history = ConnectionHistory(defaults: defaults)
            let name = SCDynamicStoreCopyComputerName(nil, nil) as String? ?? "Mac"
            if scenario == "online" { history.record(link.ip) }
            else {
                precondition(history.name(for: link) == name)
                precondition(history.status(for: link) == .checking)
            }
            await history.refresh(link)
            precondition(history.status(for: link) == (scenario == "online" ? .online : .offline))
            precondition(history.name(for: link) == name)
            if scenario == "offline" {
                history.remove(link.ip)
                precondition(ConnectionHistory(defaults: defaults).name(for: link) == "Streamly Host")
                defaults.removePersistentDomain(forName: suite)
            }
            exit(0)
        }
        let token = UUID().uuidString
        precondition(HostLink(" 192.168.1.20:7445 ")?.ip == "192.168.1.20")
        precondition(HostLink("100.127.255.254")?.network == "Tailscale")
        precondition(HostLink("10.0.0.1:9999") == nil)
        precondition(HostLink("http://10.0.0.1:7445/#\(token)")?.token == token)
        for ip in ["127.0.0.1", "100.128.0.1", "172.32.0.1", "10.0.0.1@example.org"] {
            precondition(HostLink(ip) == nil)
            precondition(HostLink("http://\(ip):7445/#\(token)") == nil)
        }
        precondition(HostLink("http://10.0.0.1:7445/#invalid") == nil)
        let fromHistory = scenario.hasPrefix("history")
        let defaults = history.defaults
        if fromHistory {
            history.record(ip)
            history.record("http://10.0.0.1:7445/#\(token)")
            history.record("10.1.2.3")
            history.record("10.1.2.3")
            precondition(ConnectionHistory(defaults: defaults).entries.map(\.ip) == ["10.1.2.3", ip])
        }
        func click(_ x: CGFloat, _ y: CGFloat, right: Bool = false) {
            for type in right ? [NSEvent.EventType.rightMouseDown, .rightMouseUp] : [.leftMouseDown, .leftMouseUp] {
                let event = NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: root.bounds.height-y),
                    modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
                NSApp.postEvent(event, atStart: false)
            }
        }
        func pause() async { try? await Task.sleep(for: .milliseconds(250)) }
        await pause()
        // On a single Mac, macOS can move the Viewer onto the synthetic
        // display as it changes mode. Start at the minimum window size to
        // avoid a resize feedback loop between the two test processes.
        let virtual = scenario == "historyApproved" || scenario.hasPrefix("pair") || scenario.hasPrefix("resume")
        if virtual {
            window.setContentSize(NSSize(width:900, height:600))
            await pause()
        }
        let cx = (root.bounds.width + 220) / 2
        if scenario == "workspace" {
            click(cx-120, root.bounds.height/2+34)
            await pause()
            for char in ip {
                let key = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, characters: String(char), charactersIgnoringModifiers: String(char),
                    isARepeat: false, keyCode: 0)!
                NSApp.postEvent(key, atStart: false)
            }
            await pause()
            click(cx+190, root.bounds.height/2+34)
        } else if scenario == "mainResume" {
            // A second command-line launch must hand the IP to this running
            // Viewer. Only this process has the fixture and can verify video.
            let duplicate = Process()
            duplicate.executableURL = Bundle.main.executableURL!
            duplicate.arguments = ["--connect", address]
            duplicate.standardInput = FileHandle.nullDevice
            try! duplicate.run()
            for _ in 0..<16 where duplicate.isRunning { await pause() }
            precondition(!duplicate.isRunning && duplicate.terminationStatus == 0)
        } else {
            start(address, source: fromHistory ? .history : .quick)
            dirty = true
        }
        for _ in 0..<44 {
            await pause()
            guard let session = selected else { continue }
            if mode == "deny" {
                if !session.ended { continue }
                precondition(!session.playing)
            } else {
                if !session.playing { continue }
                if virtual && (!resized || ProcessInfo.processInfo.systemUptime - changed < 1.2) { continue }
                await pause()
                let reusable = ["mainPair", "mainResume", "pair", "resume", "historyApproved",
                                "pairControl", "resumeControl"].contains(scenario)
                precondition((ViewerRebuild.Target(session) != nil) == reusable)
                precondition(profile == (mode == "observe" ? "0,1,37,60,30,1" :
                    mode == "control" ? "1,1,75,30,20,0" :
                    mode.hasSuffix("Control") ? "1,0,75,30,20,0" : "0,0,75,30,20,0"), profile)
                precondition(rendered)
                if let dir = ProcessInfo.processInfo.environment["STREAMLY_TEST_RR"] {
                    for _ in 0..<32 where !FileManager.default.fileExists(atPath:dir+"/rr-rejected") { await pause() }
                    await pause()
                }
                if scenario == "pair" {
                    let stage = dimensions
                    func waitForSize(_ suffix: String) async {
                        for _ in 0..<32 {
                            if dimensions.hasSuffix(suffix) { return }
                            await pause()
                        }
                        fatalError("Expected \(suffix), saw \(dimensions)")
                    }
                    testScreen = NSSize(width:1710,height:1107)
                    await waitForSize(",3420,2214")
                    _ = update("match-screen", value:"")
                    dirty = true
                    await waitForSize(",2880,1800")
                    testScreen = nil
                    _ = update("match-screen", value:"")
                    dirty = true
                    await waitForSize(stage)
                    print("PASS Match Screen full-screen, fixed and windowed Retina video")
                }
                if mode == "control" || mode == "observe" { precondition(audio) }
                if mode == "control" {
                    // Drag transfers work without enabling clipboard sharing.
                    let test = URL(fileURLWithPath:ProcessInfo.processInfo.environment["STREAMLY_KEY"]!).deletingLastPathComponent()
                    let project = test.appendingPathComponent("Proyek 日本語")
                    try! FileManager.default.createDirectory(at:project.appendingPathComponent("sub/empty"),withIntermediateDirectories:true)
                    let bytes = Data(repeating:37,count:3*1024*1024+17)
                    try! bytes.write(to:project.appendingPathComponent("sub/blob"))
                    try! Data().write(to:test.appendingPathComponent("empty.txt"))
                    func drag(_ role: String) {
                        try! Data().write(to:test.appendingPathComponent(role))
                    }
                    func dropPhase(_ phase: Int) async {
                        for _ in 0..<300 {
                            if dropState == phase { return }
                            try? await Task.sleep(for:.milliseconds(30))
                        }
                        NSLog("Expected drop phase %d, got %d",phase,dropState)
                        exit(17)
                    }
                    func dropClick(_ button: String) async {
                        await pause()
                        guard let position = positions[button] else { exit(18) }
                        click(position.x,position.y)
                    }
                    NSLog("Testing Viewer to Host drop")
                    let remote = test.appendingPathComponent("Remote")
                    let finderLocal = test.appendingPathComponent("Local")
                    for folder in [remote,finderLocal] {
                        try! FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
                    }
                    drag("viewer")
                    await dropPhase(3)
                    NSLog("Testing Finder name conflict")
                    drag("viewer")
                    await dropPhase(1)
                    NSLog("Testing remote Finder to local promise")
                    drag("icon")
                    drag("pull")
                    await dropPhase(4)
                    precondition(FileManager.default.fileExists(atPath:test.appendingPathComponent("complete").path))
                    precondition((try! Data(contentsOf:finderLocal.appendingPathComponent("Renamed/sub/blob"))) == bytes)
                    precondition(FileManager.default.fileExists(atPath:finderLocal.appendingPathComponent("Renamed/sub/empty").path))
                    precondition(try! FileManager.default.contentsOfDirectory(atPath:remote.path).count == 2)
                    NSLog("Testing cancellation of all Finder promises")
                    drag("cancel-pull")
                    drag("selection")
                    drag("pull")
                    await dropPhase(9)
                    await dropClick("cancel")
                    await dropPhase(2)
                    precondition(FileManager.default.fileExists(atPath:test.appendingPathComponent("batch-cancelled").path))
                    precondition(try! FileManager.default.contentsOfDirectory(atPath:finderLocal.path) == ["Renamed"])
                    NSLog("Testing one remote Finder selection with file and folder")
                    drag("selection")
                    drag("pull")
                    await dropPhase(9)
                    await dropPhase(4)
                    precondition(FileManager.default.fileExists(atPath:test.appendingPathComponent("batch-done").path))
                    precondition((try! Data(contentsOf:finderLocal.appendingPathComponent("Project copy/sub/blob"))) == bytes)
                    precondition(FileManager.default.fileExists(atPath:finderLocal.appendingPathComponent("Project copy/sub/empty").path))
                    precondition((try! Data(contentsOf:finderLocal.appendingPathComponent("empty.txt"))).isEmpty)
                    precondition(try! FileManager.default.contentsOfDirectory(atPath:finderLocal.path).count == 3)
                    NSLog("Testing invalid Finder target")
                    drag("invalid")
                    drag("viewer")
                    await dropPhase(1)
                    NSLog("Testing decline and cancellation")
                    drag("host")
                    await dropPhase(7)
                    await dropClick("cancel")
                    await dropPhase(2)
                    drag("host")
                    await dropPhase(7)
                    await dropClick("accept")
                    await dropPhase(9)
                    await dropClick("cancel")
                    await dropPhase(2)
                    NSLog("Testing Host to Viewer drop")
                    drag("host")
                    await dropPhase(7)
                    await dropClick("accept")
                    await dropPhase(4)
                    let inbox = test.appendingPathComponent("Streamly")
                    let items = try! FileManager.default.contentsOfDirectory(at:inbox,includingPropertiesForKeys:nil)
                    precondition(items.count == 1)
                    for item in items + [remote] {
                        let received = item.appendingPathComponent("Proyek 日本語/sub")
                        precondition(FileManager.default.fileExists(atPath:received.appendingPathComponent("empty").path))
                        precondition((try! Data(contentsOf:received.appendingPathComponent("blob"))) == bytes)
                        precondition((try! Data(contentsOf:item.appendingPathComponent("empty.txt"))).isEmpty)
                    }
                    toolbarButton = "settings"
                    await pause()
                    // Clipboards are private to this test. Copy a multi-packet UTF-8 message.
                    let board = NSPasteboard(name: .init(ProcessInfo.processInfo.environment["STREAMLY_BOARD"]!))
                    defer { board.releaseGlobally() }
                    func copy(_ value: String) {
                        board.clearContents()
                        precondition(board.setString(value, forType:.string))
                    }
                    NSLog("Testing clipboard consent")
                    copy("before consent")
                    toolbarButton = "clipboard"
                    await pause()
                    copy(String(repeating:"x",count:65537))
                    await pause()
                    board.clearContents()
                    board.declareTypes([.string, .init("org.nspasteboard.ConcealedType")], owner:nil)
                    board.setString("private fixture",forType:.string)
                    await pause()
                    let text = String(repeating:"Indonesia 日本語 🙂\n",count:240)
                    copy(text)
                    for _ in 0..<8 {
                        await pause()
                        if board.string(forType:.string) == "Host ✓\n" + text { break }
                    }
                    precondition(board.string(forType:.string) == "Host ✓\n" + text)
                    let hostBoard = NSPasteboard(name:.init(board.name.rawValue + "-host"))
                    defer { hostBoard.releaseGlobally() }
                    func waitFor(_ predicate: () -> Bool) async {
                        for _ in 0..<600 {
                            if predicate() { return }
                            try? await Task.sleep(for:.milliseconds(50))
                        }
                        precondition(predicate(),"Clipboard transfer timed out")
                    }
                    NSLog("Testing PNG")
                    func image(blue: Bool) -> NSBitmapImageRep {
                        let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:40,pixelsHigh:40,
                            bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,
                            bytesPerRow:0,bitsPerPixel:0)!
                        let pixel = bitmap.bitmapData!.advanced(by:4*bitmap.bytesPerRow+12)
                        pixel[blue ? 2 : 0] = 255
                        pixel[3] = 255
                        return bitmap
                    }
                    let png = image(blue:false).representation(using:.png,properties:[:])!
                    board.clearContents()
                    precondition(board.setData(png,forType:.png))
                    await waitFor { hostBoard.data(forType:.png) == png }
                    NSLog("Testing TIFF")
                    hostBoard.clearContents()
                    precondition(hostBoard.setData(image(blue:true).tiffRepresentation!,forType:.tiff))
                    await waitFor {
                        guard let data = board.data(forType:.png), data != png,
                            let result = NSBitmapImageRep(data:data) else { return false }
                        return result.pixelsWide == 40 && (result.colorAt(x:3,y:4)?.usingColorSpace(.deviceRGB)?.blueComponent ?? 0) > 0.9
                    }
                    NSLog("Testing multiple files")
                    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                    try! FileManager.default.createDirectory(at:folder,withIntermediateDirectories:false)
                    defer { try? FileManager.default.removeItem(at:folder) }
                    let original = folder.appendingPathComponent("Indonesia 日本語.bin")
                    let empty = folder.appendingPathComponent("empty.txt")
                    let payload = Data((0..<210000).map { UInt8(truncatingIfNeeded:$0) })
                    try! payload.write(to:original)
                    try! Data().write(to:empty)
                    func files(_ source: NSPasteboard) -> [URL] {
                        source.readObjects(forClasses:[NSURL.self],options:[.urlReadingFileURLsOnly:true]) as? [URL] ?? []
                    }
                    board.clearContents()
                    precondition(board.writeObjects([original as NSURL,empty as NSURL]))
                    await waitFor { files(hostBoard).count == 2 }
                    NSLog("Testing file contents")
                    let received = files(hostBoard)
                    precondition(received.map(\.lastPathComponent) == [original.lastPathComponent,empty.lastPathComponent])
                    precondition(received[0] != original && (try! Data(contentsOf:received[0])) == payload)
                    precondition((try! Data(contentsOf:received[1])).isEmpty)
                    let reply = folder.appendingPathComponent("reply.bin")
                    try! payload.write(to:reply)
                    hostBoard.clearContents()
                    precondition(hostBoard.writeObjects([reply as NSURL]))
                    await waitFor { files(board).first?.lastPathComponent == "reply.bin" }
                    NSLog("Testing reply file")
                    let local = files(board)[0]
                    precondition(local != reply && (try! Data(contentsOf:local)) == payload)
                    for url in [local,received[0]] {
                        let dir = url.deletingLastPathComponent()
                        precondition(dir.lastPathComponent.hasPrefix("Streamly-"))
                        try! FileManager.default.removeItem(at:dir)
                    }
                    NSLog("Testing cancellation and large folder")
                    let tree = folder.appendingPathComponent("Proyek 日本語")
                    let nested = tree.appendingPathComponent("sub/empty")
                    try! FileManager.default.createDirectory(at:nested,withIntermediateDirectories:true)
                    let large = tree.appendingPathComponent("sub/payload.bin")
                    var contents = Data(repeating:0x91,count:17*1024*1024+89)
                    contents[contents.count-1] = 0x73
                    try! contents.write(to:large)
                    let prior = hostBoard.changeCount
                    board.clearContents()
                    precondition(board.writeObjects([tree as NSURL]))
                    await waitFor { (1001...1099).contains(self.transfer) }
                    toolbarButton = "cancel"
                    await waitFor { self.transfer == 4 }
                    await pause()
                    precondition(hostBoard.changeCount == prior)
                    board.clearContents()
                    precondition(board.writeObjects([tree as NSURL]))
                    await waitFor { files(hostBoard).first?.lastPathComponent == tree.lastPathComponent }
                    let result = files(hostBoard)[0]
                    precondition(result != tree)
                    precondition(FileManager.default.fileExists(atPath:result.appendingPathComponent("sub/empty").path))
                    precondition((try! Data(contentsOf:result.appendingPathComponent("sub/payload.bin"))) == contents)
                    NSLog("Testing Host cancellation")
                    let beforeDownload = board.changeCount
                    hostBoard.clearContents()
                    precondition(hostBoard.writeObjects([large as NSURL]))
                    await waitFor { self.transfer == 4 }
                    precondition(board.changeCount == beforeDownload)
                    NSLog("Testing large file from Host")
                    hostBoard.clearContents()
                    precondition(hostBoard.writeObjects([large as NSURL]))
                    await waitFor { (2001...2099).contains(self.transfer) }
                    await waitFor { files(board).first?.lastPathComponent == large.lastPathComponent }
                    let receivedLarge = files(board)[0]
                    precondition(receivedLarge != large && (try! Data(contentsOf:receivedLarge)) == contents)
                    for url in [result,receivedLarge] {
                        let dir = url.deletingLastPathComponent()
                        precondition(dir.lastPathComponent.hasPrefix("Streamly-"))
                        try! FileManager.default.removeItem(at:dir)
                    }
                    await pause()
                    toolbarButton = "clipboard"
                    await pause()
                    copy("after stop")
                    await pause()
                    precondition(board.string(forType:.string) == "after stop")
                    // Use the actual layout of the Blood sliders.
                    for field in ["volume","fps","bitrate","scroll"] {
                        guard let point = positions[field] else { exit(10) }
                        click(point.x, point.y)
                        await pause()
                    }
                    precondition(profile == "1,1,37,60,30,1", profile)
                    toolbarButton = "settings"
                    await pause()
                }
                if scenario == "workspace" {
                    click(106, root.bounds.height-30)
                    await pause()
                    click(34, 64)
                    await pause()
                    guard selected == nil else { exit(5) }
                    click(34, 111)
                    await pause()
                    guard selected === session && !session.ended else { exit(6) }
                }
                let cx = (root.bounds.width + 220) / 2
                click(cx,root.bounds.height/2, right:true)
                await pause()
                if mode == "control" || mode.hasSuffix("Control") {
                    toolbarButton = "switch"
                    await pause()
                }
                if mode == "control" {
                    let stack = settings.window!.contentView!.subviews.first as! NSStackView
                    let modes = stack.arrangedSubviews.compactMap { $0 as? NSPopUpButton }.first!
                    for index in [1, 2, 3, 0] {
                        modes.selectItem(at: index)
                        precondition(modes.sendAction(modes.action, to: modes.target))
                        await pause()
                        precondition(lockState == index, "Immersive mode \(index) got \(lockState)")
                        if index == 0 { break }
                        if index == 1 {
                            NSApp.postEvent(NSEvent.keyEvent(with: .keyDown, location: .zero,
                                modifierFlags: .command, timestamp: ProcessInfo.processInfo.systemUptime,
                                windowNumber: window.windowNumber, context: nil, characters: ",",
                                charactersIgnoringModifiers: ",", isARepeat: false, keyCode: 43)!, atStart: false)
                            await pause()
                            if settings.window?.isVisible != false {
                                NSLog("Command-comma opened local settings while locked")
                                exit(31)
                            }
                        }
                        NSApp.postEvent(NSEvent.keyEvent(with: .keyDown, location: .zero,
                            modifierFlags: [.control, .option], timestamp: ProcessInfo.processInfo.systemUptime,
                            windowNumber: window.windowNumber, context: nil, characters: "\u{1b}",
                            charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53)!, atStart: false)
                        await pause()
                        let menu = NSApp.mainMenu!.items.first!.submenu!
                        precondition(menu.item(withTitle: "Settings…")?.keyEquivalent == ",")
                        precondition(lockState == 0, "Escape did not release mode \(index)")
                        click(cx,root.bounds.height/2)
                        await pause()
                        precondition(lockState == index, "Click did not restore mode \(index)")
                    }
                    print("PASS immersive keyboard, mouse, combined, escape and recapture")
                }
                click(cx,root.bounds.height/2)
                await pause()
                if mode == "control" || mode.hasSuffix("Control") {
                    for (code, text) in [(8,"c"), (9,"v"), (48,"\t"), (55,"")] {
                        // Command chords sometimes arrive without a matching keyUp.
                        NSApp.postEvent(NSEvent.keyEvent(with:code == 55 ? .flagsChanged : .keyDown,
                            location:.zero,modifierFlags:code == 55 ? [] : .command,
                            timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:window.windowNumber,
                            context:nil,characters:text,charactersIgnoringModifiers:text,isARepeat:false,keyCode:UInt16(code))!, atStart:false)
                    }
                    await pause()
                    guard let client = ([root] + root.subviews).compactMap({ $0 as? NSTextInputClient }).first else { exit(11) }
                    let none = NSRange(location:NSNotFound,length:0)
                    client.setMarkedText("nihon",selectedRange:NSRange(location:5,length:0),replacementRange:none)
                    await pause()
                    precondition(client.hasMarkedText())
                    client.insertText("日本語🙂", replacementRange:none)
                    await pause()
                }
                let key = NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:[],
                    timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:window.windowNumber,
                    context:nil,characters:"b",charactersIgnoringModifiers:"b",isARepeat:false,keyCode:11)!
                NSApp.postEvent(key, atStart:false)
                await pause()
                wheel = true
                await pause()
                toolbarButton = "close"
                for _ in 0..<8 where !sessions.isEmpty { await pause() }
                guard sessions.isEmpty else {
                    print("Toolbar did not close the session", toolbarButton, scenario)
                    exit(8)
                }
                precondition(ViewerRebuild.Target(session) == nil)
            }
            let expected = fromHistory ? (mode == "deny" ? ["10.1.2.3",ip] : [ip,"10.1.2.3"]) :
                (mode == "deny" ? [] : [ip])
            let saved = ConnectionHistory(defaults:defaults)
            precondition(saved.entries.map(\.ip) == expected && saved.entries.allSatisfy { $0.token == nil })
            exit(0)
        }
        print("Workspace could not play video",sessions.count,selected?.ended as Any)
        exit(7)
    }
}
