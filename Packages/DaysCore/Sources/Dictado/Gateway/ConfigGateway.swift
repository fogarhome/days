// Configuración del adaptador del gateway de Fogar.
// Solo los adaptadores saben que esto existe.

import Foundation

public struct ConfigGateway: Codable, Sendable, Equatable {
    public let base: URL

    public init(base: URL) {
        self.base = base
    }

    /// Normaliza un texto libre en la URL base del gateway.
    ///
    /// Acepta `host`, `host:puerto` y `https://host[:puerto][/]`.
    /// Sin esquema pone `https://`; sin puerto, `8004`.
    /// Rechaza `http://`, otros esquemas y rutas distintas de `/`.
    public static func base(desde texto: String) -> URL? {
        let limpio = texto.trimmingCharacters(in: .whitespaces)
        guard !limpio.isEmpty else { return nil }

        // Rechazar esquemas que no sean https
        let minuscula = limpio.lowercased()
        if minuscula.hasPrefix("http://") || minuscula.hasPrefix("ws://") || minuscula.hasPrefix("wss://") {
            return nil
        }
        // Otros esquemas (ftp://, etc.)
        if !minuscula.hasPrefix("https://"), let colon = minuscula.firstIndex(of: ":") {
            let antes = minuscula[..<colon]
            if antes.allSatisfy(\.isLetter), minuscula[colon...].hasPrefix("://") {
                return nil
            }
        }

        let conEsquema: String
        if minuscula.hasPrefix("https://") {
            conEsquema = limpio
        } else {
            conEsquema = "https://\(limpio)"
        }

        guard let url = URL(string: conEsquema),
              let host = url.host, !host.isEmpty else {
            return nil
        }

        // Rechazar rutas distintas de "/" o vacía
        let ruta = url.path
        if !ruta.isEmpty && ruta != "/" {
            return nil
        }

        let puerto = url.port ?? 8004
        guard let resultado = URL(string: "https://\(host):\(puerto)") else {
            return nil
        }
        return resultado
    }

    /// URL de WebSocket para dictado: `wss://host:puerto/speech/dictation`.
    public var urlDictado: URL {
        var componentes = URLComponents()
        componentes.scheme = "wss"
        componentes.host = base.host
        componentes.port = base.port
        componentes.path = "/speech/dictation"
        return componentes.url!
    }
}
