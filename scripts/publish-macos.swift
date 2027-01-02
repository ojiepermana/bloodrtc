// Called only after the staged .app has been signed and verified.
import AppKit
import Darwin

let files = FileManager.default
let environment = ProcessInfo.processInfo.environment

func swapBundle(_ staged: URL, _ target: URL) throws {
    // Both paths are on the same volume. The caller cleans up the old copy.
    if renamex_np(staged.path, target.path, UInt32(RENAME_EXCL)) == 0 { return }
    guard errno == EEXIST, renamex_np(staged.path, target.path, UInt32(RENAME_SWAP)) == 0 else {
        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }
}

func run(_ executable: String, _ arguments: [String]) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    try process.run()
    process.waitUntilExit()
    if process.terminationStatus != 0 {
        throw PublishError("\(executable) exited with status \(process.terminationStatus)")
    }
}

struct PublishError: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { description = message }
}

// Only the GUI keeps this role's single_instance.h descriptor open. CLI demos,
// the logout service and other accounts must remain untouched.
func runningGUI(_ identifier: String) throws -> NSRunningApplication? {
    let path = "/Users/Shared/.\(identifier).lock"
    guard files.fileExists(atPath: path) else { return nil }
    var pids = [pid_t](repeating: 0, count: 16)
    let bytes = pids.withUnsafeMutableBytes {
        proc_listpidspath(UInt32(PROC_UID_ONLY), getuid(), path,
                          UInt32(PROC_LISTPIDSPATH_EXCLUDE_EVTONLY), $0.baseAddress, Int32($0.count))
    }
    guard bytes >= 0 else { throw PublishError("Cannot check running applications for \(identifier)") }
    for pid in pids.prefix(Int(bytes) / MemoryLayout<pid_t>.stride) {
        guard let app = NSRunningApplication(processIdentifier: pid), !app.isTerminated else { continue }
        if app.bundleIdentifier == identifier { return app }
        // Direct development executables can lack a bundle ID.
        let name = app.executableURL?.lastPathComponent
        if identifier == "local.bloodrtc.host", name == "rtchost" || name == "StreamlyHost" { return app }
        if identifier == "local.bloodrtc.viewer", name == "rtcviewer" || name == "RemoteDesktop" || name == "Streamly" { return app }
    }
    return nil
}

func waitUntil(_ condition: () throws -> Bool) rethrows -> Bool {
    let deadline = ProcessInfo.processInfo.systemUptime + 10
    repeat {
        if try condition() { return true }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
    } while ProcessInfo.processInfo.systemUptime < deadline
    return false
}

func restart(_ old: NSRunningApplication, _ identifier: String, at installed: URL) throws {
    // The old GUI checks this private marker only on Quit. The Host can
    // notify its peer over RTC and the Viewer can leave its active addresses.
    var path = [CChar](repeating: 0, count: Int(PATH_MAX))
    let size = confstr(_CS_DARWIN_USER_TEMP_DIR, &path, path.count)
    guard size > 0, size <= path.count else { throw PublishError("Cannot locate the macOS user temp directory") }
    let pid = old.processIdentifier
    let marker = URL(fileURLWithPath: String(cString: path)).appendingPathComponent("local.bloodrtc.rebuild.\(pid)")
    guard mkdir(marker.path, 0o700) == 0 else { throw PublishError("Cannot prepare restart for \(identifier)") }
    defer { try? files.removeItem(at: marker) }
    // Allow the normal Quit handler to close sessions and save the Viewer directory.
    guard old.terminate() || old.isTerminated, waitUntil({ old.isTerminated }) else {
        throw PublishError("Could not quit \(identifier). The new build is installed. Quit the old app before opening it.")
    }
    let snapshot = marker.appendingPathComponent("viewer.json")
    let restore = files.fileExists(atPath: snapshot.path)
    let arguments = restore ? ["--env", "BLOODRTC_REBUILD_FROM=\(pid)"] : []
    try run("/usr/bin/open", arguments + [installed.path])
    guard try waitUntil({
        guard let app = try runningGUI(identifier) else { return false }
        return app.processIdentifier != pid && !files.fileExists(atPath: snapshot.path) &&
            app.bundleURL?.resolvingSymlinksInPath().path == installed.resolvingSymlinksInPath().path
    }) else {
        throw PublishError("Could not confirm restart of \(installed.path)")
    }
    print("Restarted \(installed.path)")
}

func publish(_ staged: URL, _ target: URL) throws {
    guard staged.pathExtension == "app", target.lastPathComponent == staged.lastPathComponent else {
        throw PublishError("Staged and destination bundles must have the same .app name")
    }
    let output = target.deletingLastPathComponent().resolvingSymlinksInPath()
    let local = URL(fileURLWithPath: ".blood", isDirectory: true).resolvingSymlinksInPath()
    // Test fixtures and release packaging publish only to their own output.
    guard output.path == local.path, environment["RTC_BUILD_ONLY"] != "1" else {
        return try swapBundle(staged, target)
    }
    guard let identifier = Bundle(url: staged)?.bundleIdentifier, identifier.hasPrefix("local.bloodrtc."),
          let home = environment["HOME"], home.hasPrefix("/") else {
        throw PublishError("Invalid development app or home directory")
    }
    let apps = URL(fileURLWithPath: home).appendingPathComponent("Development/apps", isDirectory: true)
    try files.createDirectory(at: apps, withIntermediateDirectories: true)
    let installed = apps.appendingPathComponent(target.lastPathComponent)
    let temporary = apps.appendingPathComponent(".rtc-install-\(UUID().uuidString)")
    try files.createDirectory(at: temporary, withIntermediateDirectories: false)
    defer { try? files.removeItem(at: temporary) }
    let copy = temporary.appendingPathComponent(target.lastPathComponent)
    try files.copyItem(at: staged, to: copy)
    try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", copy.path])

    // Serialize concurrent publishers through startup of the replacement GUI.
    let lock = open(apps.path, O_DIRECTORY | O_RDONLY | O_CLOEXEC)
    guard lock >= 0 else { throw PublishError("Cannot open \(apps.path)") }
    defer { close(lock) }
    guard flock(lock, LOCK_EX) == 0 else { throw PublishError("Cannot lock \(apps.path)") }
    let old = try runningGUI(identifier)
    try swapBundle(staged, target)
    try swapBundle(copy, installed)
    if let old { try restart(old, identifier, at: installed) }
}

do {
    guard CommandLine.arguments.count == 3 else {
        throw PublishError("Usage: swift scripts/publish-macos.swift STAGED_APP TARGET_APP")
    }
    try publish(URL(fileURLWithPath: CommandLine.arguments[1]), URL(fileURLWithPath: CommandLine.arguments[2]))
} catch {
    fputs("publish-macos: \(error)\n", stderr)
    exit(1)
}
