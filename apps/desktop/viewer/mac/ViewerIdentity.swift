import Foundation
import CryptoKit
import Security

struct ViewerIdentity {
    private let key: P256.Signing.PrivateKey

    init(key: P256.Signing.PrivateKey) { self.key = key }

    // Never send a private key to the session or store it in preferences. If the
    // Keychain is unavailable the ordinary manual approval path still works.
    static let current: ViewerIdentity? = {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "local.bloodrtc.viewer",
            kSecAttrAccount: "signing-p256-v1"
        ]
        var lookup = query
        lookup[kSecReturnData] = true
        var result: CFTypeRef?
        switch SecItemCopyMatching(lookup as CFDictionary, &result) {
        case errSecSuccess:
            guard let data = result as? Data,
                  let key = try? P256.Signing.PrivateKey(rawRepresentation: data) else { return nil }
            return ViewerIdentity(key: key)
        case errSecItemNotFound:
            let key = P256.Signing.PrivateKey()
            var item = query
            item[kSecValueData] = key.rawRepresentation
            item[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { return nil }
            return ViewerIdentity(key: key)
        default: return nil
        }
    }()

    var code: String {
        SHA256.hash(data: key.publicKey.x963Representation).prefix(8)
            .map { String(format: "%02X", $0) }.joined()
    }

    func sign(_ request: inout URLRequest, origin: String, challenge: String) {
        guard UUID(uuidString: challenge)?.uuidString == challenge,
              let offer = request.httpBody else { return }
        let message = Data("BloodRTC viewer v1\n\(origin)\n\(challenge)\n".utf8) + offer
        guard let proof = try? key.signature(for: message) else { return }
        request.setValue(challenge, forHTTPHeaderField: "X-Viewer-Challenge")
        request.setValue(key.publicKey.x963Representation.base64EncodedString(), forHTTPHeaderField: "X-Viewer-Key")
        request.setValue(proof.derRepresentation.base64EncodedString(), forHTTPHeaderField: "X-Viewer-Signature")
    }
}
