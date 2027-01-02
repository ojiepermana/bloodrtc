import Foundation
import CryptoKit
import Security

struct ViewerIdentity {
    private let key: P256.Signing.PrivateKey

    init(key: P256.Signing.PrivateKey) { self.key = key }

    // Never send a private key to the session or store it in preferences. If the
    // Keychain is unavailable the ordinary manual approval path still works.
    static let current = loadOrCreate()

    private static func loadOrCreate() -> ViewerIdentity? {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "local.streamly.viewer",
            kSecAttrAccount: "signing-p256-v1"
        ]
        var lookup = query
        lookup[kSecReturnData] = true
        var result: CFTypeRef?
        var status = SecItemCopyMatching(lookup as CFDictionary, &result)
        if status == errSecItemNotFound {
            let key = P256.Signing.PrivateKey()
            var item = query
            item[kSecValueData] = key.rawRepresentation
            item[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(item as CFDictionary, nil)
            if status == errSecSuccess { return ViewerIdentity(key: key) }
            // Another Viewer process may have created the same item at launch.
            guard status == errSecDuplicateItem else { return nil }
            status = SecItemCopyMatching(lookup as CFDictionary, &result)
        }
        guard status == errSecSuccess, let data = result as? Data,
              let key = try? P256.Signing.PrivateKey(rawRepresentation: data) else { return nil }
        return ViewerIdentity(key: key)
    }

    var publicKey: Data { key.publicKey.x963Representation }

    var code: String {
        SHA256.hash(data: publicKey).prefix(8)
            .map { String(format: "%02X", $0) }.joined()
    }

    func sign(_ request: inout URLRequest, origin: String, challenge: String) -> Bool {
        guard UUID(uuidString: challenge)?.uuidString == challenge,
              let offer = request.httpBody else { return false }
        let message = Data("Streamly viewer v1\n\(origin)\n\(challenge)\n".utf8) + offer
        guard let proof = try? key.signature(for: message) else { return false }
        request.setValue(challenge, forHTTPHeaderField: "X-Viewer-Challenge")
        request.setValue(publicKey.base64EncodedString(), forHTTPHeaderField: "X-Viewer-Key")
        request.setValue(proof.derRepresentation.base64EncodedString(), forHTTPHeaderField: "X-Viewer-Signature")
        return true
    }
}
