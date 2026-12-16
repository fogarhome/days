// Puerto de dictado: tipos y protocolos que ve toda la app.
// Nada aquí sabe qué proveedor hay detrás.

public enum MotivoCierre: Sendable, Equatable {
    case terminado, noDisponible, credencial
}

public struct CierreToma: Sendable, Equatable {
    public let texto: String
    public let completo: Bool
    public let motivo: MotivoCierre

    public init(texto: String, completo: Bool, motivo: MotivoCierre) {
        self.texto = texto
        self.completo = completo
        self.motivo = motivo
    }
}

public protocol TomaDictado: AnyObject, Sendable {
    func enviar(_ muestras: [Float]) async
    func terminar() async -> CierreToma
}

public protocol ProveedorDictado: Sendable {
    func empezarToma() async throws -> any TomaDictado
}

public enum TipoProveedor: String, Codable, Sendable, CaseIterable {
    case gateway
}
