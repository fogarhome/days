#if !TIENDA
import Foundation
import Security

/// Llavero para las credenciales de dictado.
/// kSecClassGenericPassword, servicio com.fogarhome.days.dictado,
/// kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly.
enum Llavero {
    private static let servicio = "com.fogarhome.days.dictado"

    static func guardar(_ valor: String, cuenta: String) throws {
        let datos = Data(valor.utf8)
        borrar(cuenta: cuenta)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servicio,
            kSecAttrAccount as String: cuenta,
            kSecValueData as String: datos,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let estado = SecItemAdd(query as CFDictionary, nil)
        guard estado == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(estado))
        }
    }

    static func leer(cuenta: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servicio,
            kSecAttrAccount as String: cuenta,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var resultado: AnyObject?
        let estado = SecItemCopyMatching(query as CFDictionary, &resultado)
        guard estado == errSecSuccess, let datos = resultado as? Data else { return nil }
        return String(data: datos, encoding: .utf8)
    }

    static func borrar(cuenta: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servicio,
            kSecAttrAccount as String: cuenta,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
#endif
