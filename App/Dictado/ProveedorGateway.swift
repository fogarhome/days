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

    func enviar(_ muestras: [Float]) async {
        try? await tarea.send(.data(ProtocoloGateway.empaquetar(muestras)))
    }

    func terminar() async -> CierreToma {
        try? await tarea.send(.string(ProtocoloGateway.fin))

        // Si el servidor no cierra, se corta y se entrega lo que haya llegado.
        let limite = Task { [tarea] in
            try await Task.sleep(for: .seconds(20))
            tarea.cancel()
        }
        let protocolo = await recepcion.value
        limite.cancel()

        let codigo = tarea.closeCode.rawValue
        return protocolo.cerrar(codigo: codigo == 0 ? 1006 : codigo)
    }
}
#endif
