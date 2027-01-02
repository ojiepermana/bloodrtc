import Foundation
import Darwin

// A one-use handoff between two Viewer processes in the same development
// build. The Host remains the only source of permissions.
struct ViewerRebuild: Codable {
    struct Target: Codable {
        let ip: String
        let publicKey: Data
        let hostKey: Data?

        @MainActor init?(_ session: Session) {
            guard !session.ended else { return nil }
            if session.playing, session.signedOffer, session.remembered, let key = session.signingPublicKey {
                publicKey = key
            } else if session.reconnecting, !session.playing, let key = session.expectedKey {
                // A Viewer build can immediately follow a Host build.
                publicKey = key
            } else {
                return nil
            }
            hostKey = session.hostKey
            ip = session.ip
        }
    }

    let targets: [Target]
    let selected: String?

    private static func snapshot(_ pid: pid_t) -> URL? {
        var path = [CChar](repeating: 0, count: Int(PATH_MAX))
        let size = confstr(_CS_DARWIN_USER_TEMP_DIR, &path, path.count)
        guard size > 0, size <= path.count else { return nil }
        let marker = URL(fileURLWithPath: String(cString: path)).appendingPathComponent("local.streamly.rebuild.\(pid)")
        var info = stat()
        guard lstat(marker.path, &info) == 0, info.st_mode & S_IFMT == S_IFDIR,
              info.st_uid == geteuid(), info.st_mode & 0o077 == 0,
              (0...30).contains(time(nil) - info.st_birthtimespec.tv_sec) else { return nil }
        return marker.appendingPathComponent("viewer.json")
    }

    @MainActor static func save(_ sessions: [Session], selected: Session?) {
        guard let url = snapshot(getpid()) else { return }
        let targets = sessions.filter { $0.gateway == nil }.compactMap { Target($0) }
        guard !targets.isEmpty else { return }
        let focus = targets.first { $0.ip == selected?.ip }?.ip
        do {
            try JSONEncoder().encode(Self(targets: targets, selected: focus)).write(to: url, options: .atomic)
        } catch {
            NSLog("Streamly: could not save active sessions before rebuild")
        }
    }

    static func take() -> Self? {
        guard let previous = ProcessInfo.processInfo.environment["STREAMLY_REBUILD_FROM"],
              let pid = pid_t(previous), pid > 0, pid != getpid(), let url = snapshot(pid) else { return nil }
        defer { try? FileManager.default.removeItem(at: url) }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }
}
