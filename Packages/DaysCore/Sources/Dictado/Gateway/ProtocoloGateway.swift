// Lógica pura de una toma de /speech/dictation.
// No hace red: solo produce y consume los mensajes del protocolo.

import Foundation

public struct ProtocoloGateway: Sendable {
    private var transcripciones: [String] = []
    private var ultimoParcial: String?

    public init() {}

    // MARK: - Mensajes de salida

    public static func saludo(clave: String) -> String {
        // JSON determinista: las claves siempre en el mismo orden
        "{\"protocol\":5,\"token\":\"\(clave)\"}"
    }

    public static let fin: String = "{\"type\":\"end\"}"

    public static func empaquetar(_ muestras: [Float]) -> Data {
        var data = Data(capacity: muestras.count * MemoryLayout<Float>.size)
        for muestra in muestras {
            var valor = muestra.bitPattern.littleEndian
            withUnsafeBytes(of: &valor) { data.append(contentsOf: $0) }
        }
        return data
    }

    // MARK: - Mensajes de entrada

    public mutating func recibir(_ mensaje: String) {
        guard let datos = mensaje.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: datos) as? [String: Any],
              let tipo = json["type"] as? String else {
            return
        }

        switch tipo {
        case "transcription":
            if let texto = json["text"] as? String {
                let limpio = texto.trimmingCharacters(in: .whitespaces)
                if !limpio.isEmpty {
                    transcripciones.append(limpio)
                }
                ultimoParcial = nil
            }
        case "transcription_partial":
            if let texto = json["text"] as? String {
                let limpio = texto.trimmingCharacters(in: .whitespaces)
                ultimoParcial = limpio.isEmpty ? nil : limpio
            }
        default:
            break
        }
    }

    // MARK: - Estado

    /// Texto acumulado: las transcripciones finales unidas por un espacio.
    public var texto: String {
        transcripciones.joined(separator: " ")
    }

    /// Cierra la toma con el código WebSocket recibido.
    public func cerrar(codigo: Int) -> CierreToma {
        let motivo: MotivoCierre = switch codigo {
        case 1000: .terminado
        case 4010, 4200, 4011: .credencial
        default: .noDisponible
        }

        let textoFinal: String
        if motivo == .terminado {
            textoFinal = texto
        } else {
            // Con cierre anómalo, se añade el último parcial si lo hay
            if let parcial = ultimoParcial {
                let base = texto
                textoFinal = base.isEmpty ? parcial : "\(base) \(parcial)"
            } else {
                textoFinal = texto
            }
        }

        return CierreToma(
            texto: textoFinal,
            completo: motivo == .terminado,
            motivo: motivo
        )
    }
}
