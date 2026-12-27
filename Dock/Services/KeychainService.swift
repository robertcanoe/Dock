import Foundation
import Security

/// Guarda secretos. Los tests lo sustituyen por uno en memoria.
protocol SecretStoring: Sendable {
    func read(_ name: String) -> String?
    /// Con `nil`, lo borra.
    func save(_ secret: String?, as name: String) throws
}

struct KeychainError: LocalizedError, Equatable {
    let status: OSStatus

    var errorDescription: String? { "No se ha podido guardar en el llavero del iPhone (error \(status))." }
}

/// Llavero del iPhone. Los secretos no salen de este dispositivo ni entran en sus copias de seguridad.
struct KeychainService: SecretStoring {
    var service = "com.robertcanoe.Dock"

    func read(_ name: String) -> String? {
        var query = item(name)
        query[kSecReturnData] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    func save(_ secret: String?, as name: String) throws {
        let deletion = SecItemDelete(item(name) as CFDictionary)
        guard deletion == errSecSuccess || deletion == errSecItemNotFound else { throw KeychainError(status: deletion) }
        guard let secret else { return }

        var new = item(name)
        new[kSecValueData] = Data(secret.utf8)
        new[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(new as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    private func item(_ name: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: name]
    }
}
