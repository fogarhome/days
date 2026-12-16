// Contrato entre la app y el teclado: tipos compartidos por el contenedor de grupo.

import Foundation

public enum EstadoDictado: String, Codable, Sendable {
    case sinConfigurar, sinSesion, listo, escuchando, transcribiendo, noDisponible, sinPermisoMicro
}

public struct PeticionDictado: Codable, Sendable, Equatable {
    public let id: UUID
    public let hora: Date

    public init(id: UUID, hora: Date) {
        self.id = id
        self.hora = hora
    }

    public func valida(id: UUID, ahora: Date) -> Bool {
        self.id == id && ahora.timeIntervalSince(hora) < 30
    }
}

public struct OrdenDictado: Codable, Sendable, Equatable {
    public enum Tipo: String, Codable, Sendable { case empezar, parar }
    public let tipo: Tipo
    public let id: UUID

    public init(tipo: Tipo, id: UUID) {
        self.tipo = tipo
        self.id = id
    }
}

public struct ResultadoDictado: Codable, Sendable, Equatable {
    public let id: UUID
    public let texto: String
    public let completo: Bool
    public let hora: Date

    public init(id: UUID, texto: String, completo: Bool, hora: Date) {
        self.id = id
        self.texto = texto
        self.completo = completo
        self.hora = hora
    }

    public func vigente(ahora: Date) -> Bool {
        ahora.timeIntervalSince(hora) < 120
    }
}

public enum Compartido {
    public static let grupo = "group.com.fogarhome.days"
    public static let claveEstado = "dictado.estado"
    public static let clavePeticion = "dictado.peticion"
    public static let claveOrden = "dictado.orden"
    public static let claveResultado = "dictado.resultado"
    public static let claveResultadoUsado = "dictado.resultado.usado"
    public static let avisoEstado = "com.fogarhome.days.dictado.estado"
    public static let avisoOrden = "com.fogarhome.days.dictado.orden"
    public static let avisoResultado = "com.fogarhome.days.dictado.resultado"
    public static let sesionInactivaMax: TimeInterval = 300
}
