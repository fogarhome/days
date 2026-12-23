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
        let limite = Task {
            try await Task.sleep(for: .seconds(Compartido.conexionMax))
            tarea.cancel()
        }
        defer { limite.cancel() }
        try await withTaskCancellationHandler {
            try await tarea.send(.string(saludo))
        } onCancel: {
            tarea.cancel()
        }
        return TomaGateway(tarea: tarea)
    }
}

// MARK: - Toma concreta

private final class TomaGateway: TomaDictado, @unchecked Sendable {
    private let tarea: URLSessionWebSocketTask
    private let recepcion: Task<ProtocoloGateway, Never>

    init(tarea: URLSessionWebSocketTask) {
        self.tarea = tarea
        // Se lee desde el principio: si no, los parciales se acumulan y frenan al servidor.
        recepcion = Task {
            var protocolo = ProtocoloGateway()
            while let mensaje = try? await tarea.receive() {
                if case .string(let texto) = mensaje { protocolo.recibir(texto) }
            }
            return protocolo
        }
    }

    func enviar(_ muestras: [Float]) async -> Bool {
        await mandar(.data(ProtocoloGateway.empaquetar(muestras)))
    }

    func terminar() async -> CierreToma {
        _ = await mandar(.string(ProtocoloGateway.fin))
        // El límite de tiempo lo pone quien llama, cancelando: así cubre también el envío.
        let protocolo = await withTaskCancellationHandler {
            await recepcion.value
        } onCancel: {
            tarea.cancel()
        }
        let codigo = tarea.closeCode.rawValue
        return protocolo.cerrar(codigo: codigo == 0 ? 1006 : codigo)
    }

    private func mandar(_ mensaje: URLSessionWebSocketTask.Message) async -> Bool {
        await withTaskCancellationHandler {
            (try? await tarea.send(mensaje)) != nil
        } onCancel: {
            tarea.cancel()
        }
    }
}
#endif
