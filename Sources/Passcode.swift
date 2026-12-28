import Foundation
import Security
import CommonCrypto

enum Passcode {
    private static func query(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "LockBrowser",
         kSecAttrAccount as String: key]
    }

    private static func read(_ key: String) -> Data? {
        var q = query(key)
        q[kSecReturnData as String] = true
        var out: AnyObject?
        return SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess ? out as? Data : nil
    }

    @discardableResult
    private static func write(_ key: String, _ data: Data) -> Bool {
        SecItemDelete(query(key) as CFDictionary)
        var q = query(key)
        q[kSecValueData as String] = data
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }

    private static func derive(_ pin: String, salt: [UInt8]) -> Data {
        var out = [UInt8](repeating: 0, count: 32)
        CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), pin, pin.utf8.count,
                             salt, salt.count,
                             CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                             200_000, &out, out.count)
        return Data(out)
    }

    static var isSet: Bool { read("pin") != nil }

    static func set(_ pin: String) -> Bool {
        var salt = [UInt8](repeating: 0, count: 16)
        guard SecRandomCopyBytes(kSecRandomDefault, salt.count, &salt) == errSecSuccess else { return false }
        return write("pin", Data(salt) + derive(pin, salt: salt))
    }

    static func check(_ pin: String) -> Bool {
        guard let stored = read("pin"), stored.count == 48 else { return false }
        return derive(pin, salt: [UInt8](stored.prefix(16))) == Data(stored.suffix(32))
    }

    // Fingerprint set that was approved with the passcode
    static var fingerprints: Data? {
        get { read("bio") }
        set { if let v = newValue { write("bio", v) } }
    }

    static func reset() {
        SecItemDelete(query("pin") as CFDictionary)
        SecItemDelete(query("bio") as CFDictionary)
    }
}
