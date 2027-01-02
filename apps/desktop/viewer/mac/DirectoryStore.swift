import Foundation

struct DirectoryStore {
    private let file: URL

    init() throws {
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                  appropriateFor: nil, create: true)
        file = support.appendingPathComponent("local.streamly.viewer", isDirectory: true)
            .appendingPathComponent("directory.json")
    }

    func load() throws -> Data? {
        do {
            let data = try Data(contentsOf: file)
            guard !data.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
            return data
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    func save(_ data: Data) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try data.write(to: file, options: .atomic)
    }
}

// Project only the bindings needed for discovery. Blood owns the full catalog.
struct SavedAddress: Hashable {
    let ip: String
    let key: Data

    private struct Catalog: Decodable {
        struct Device: Decodable {
            let name: String
            let ip: String
            let host_key: String?
            let wake_mac: [UInt8]?
        }
        let devices: [Device]
        let version: Int
    }

    static func wakeTarget(named name: String) -> (HostLink, Data, [UInt8])? {
        guard let data = try? DirectoryStore().load(),
              let catalog = try? JSONDecoder().decode(Catalog.self, from: data), catalog.version == 1,
              let device = catalog.devices.first(where: { $0.name == name }),
              let host = HostLink(device.ip), host.network == "LAN", host.token == nil,
              let raw = device.host_key, let key = Data(base64Encoded: raw), key.count == 65, key.first == 4,
              let mac = device.wake_mac, WakeOnLAN.packet(mac) != nil else { return nil }
        return (host, key, mac)
    }

    static func bindings(in data: Data) -> Set<SavedAddress> {
        guard let catalog = try? JSONDecoder().decode(Catalog.self, from: data), catalog.version == 1 else { return [] }
        return Set(catalog.devices.compactMap { device in
            guard let host = HostLink(device.ip), host.token == nil, host.network == "LAN",
                  let raw = device.host_key, let key = Data(base64Encoded: raw),
                  key.count == 65, key.first == 4 else { return nil }
            return SavedAddress(ip: host.ip, key: key)
        })
    }
}
