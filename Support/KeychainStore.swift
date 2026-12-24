import Foundation
import Security

/// Minimal Keychain wrapper for storing secrets: one API key per AI provider, keyed by
/// `AIProvider.keychainAccount`.
///
/// Secrets must not live in `UserDefaults` (plain text, backed up, readable). The Keychain keeps
/// them encrypted, and every item here is stored `ThisDeviceOnly`: never synced, and never restored
/// to another device from a backup.
///
/// **Do not add `kSecAttrService` or `kSecAttrAccessGroup` to these queries later.** Generic-password
/// identity is (service, account, access group). Every key this app writes is stored with neither,
/// so a query that names one would match none of them and every existing user's key would silently
/// disappear. Distinct account strings already keep each provider's key apart.
enum KeychainStore {
    /// Store (or clear, when `value` is empty) a string under `key`.
    static func set(_ value: String, for key: String) {
        guard !value.isEmpty else {
            delete(key)
            return
        }
        let data = Data(value.utf8)
        let status = SecItemUpdate(query(for: key) as CFDictionary,
                                   [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var add = query(for: key)
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            log(SecItemAdd(add as CFDictionary, nil), "store the key for \(key)")
        } else {
            log(status, "update the key for \(key)")
        }
    }

    /// Read the string stored under `key`, or nil if absent.
    static func get(_ key: String) -> String? {
        var query = query(for: key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            log(status, "read the key for \(key)")
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    // MARK: Private

    private static func query(for key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
        ]
    }

    private static func delete(_ key: String) {
        log(SecItemDelete(query(for: key) as CFDictionary), "clear the key for \(key)")
    }

    /// A discarded `OSStatus` is how a Keychain failure hides: a key that appears to save, because
    /// the typed value lives in `AISettings` for the rest of the session, and is gone by the next
    /// launch. `errSecItemNotFound` is ordinary: there was nothing to read or remove.
    private static func log(_ status: OSStatus, _ action: String) {
        guard status != errSecSuccess, status != errSecItemNotFound else { return }
        let detail = SecCopyErrorMessageString(status, nil) as String? ?? "OSStatus \(status)"
        AppLog.error(.app, "Keychain couldn't \(action): \(detail) (\(status))")
    }
}
