#if !TIENDA
import Dictado
import Foundation

/// Adaptador de `ProveedorDictado` para el gateway de Fogar.
/// El único sitio de la app que conoce el gateway.
struct ProveedorGateway: ProveedorDictado {
    private let config: ConfigGateway
    private let clave: String

    init(config: ConfigGateway, clave: String) {
        self.config = config
        self.clave = clave
    }

    func empezarToma() async throws -> any TomaDictado {
        let sesion = URLSession.shared
        let tarea = sesion.webSocketTask(with: config.urlDictado)
        tarea.resume()
        let saludo = ProtocoloGateway.saludo(clave: clave)
        try await tarea.send(.string(saludo))
        return TomaGateway(tarea: tarea)
    }
}

// MARK: - Toma concreta

private final class TomaGateway: TomaDictado, @unchecked Sendable {
    private let tarea: URLSessionWebSocketTask
    private let protocolo = Mutex(ProtocoloGateway())

    init(tarea: URLSessionWebSocketTask) {
        self.tarea = tarea
    }

    func enviar(_ muestras: [Float]) async {
        let datos = ProtocoloGateway.empaquetar(muestras)
        try? await tarea.send(.data(datos))
    }

    func terminar() async -> CierreToma {
        // Enviar fin
        try? await tarea.send(.string(ProtocoloGateway.fin))

        // Leer mensajes hasta que el servidor cierre
        while tarea.state == .running {
            do {
                let mensaje = try await tarea.receive()
                switch mensaje {
                case .string(let texto):
                    protocolo.withLock { $0.recibir(texto) }
                case .data:
                    break
                @unknown default:
                    break
                }
            } catch {
                break
            }
        }

        let codigo = Int(tarea.closeCode.rawValue)
        let codigoFinal = codigo == 0 ? 1006 : codigo
        return protocolo.withLock { $0.cerrar(codigo: codigoFinal) }
    }
}

// MARK: - Mutex simple para Sendable

private final class Mutex<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) {
        self.value = value
    }

    func withLock<T>(_ body: (inout Value) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body(&value)
    }
}
#endif
