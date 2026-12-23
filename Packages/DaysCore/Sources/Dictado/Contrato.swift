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
    public enum Tipo: String, Codable, Sendable { case empezar, parar, cancelar }
    public let tipo: Tipo
    public let id: UUID

    public init(tipo: Tipo, id: UUID) {
        self.tipo = tipo
        self.id = id
    }

    /// Orden para la toma en curso. Repite el id del canal, no uno en memoria: iOS puede haber
    /// creado otro teclado a media toma, y con otro id el texto no se escribiría.
    public static func paraTomaActual(
        _ tipo: Tipo, orden: OrdenDictado?, peticion: PeticionDictado?
    ) -> OrdenDictado {
        OrdenDictado(tipo: tipo, id: orden?.id ?? peticion?.id ?? UUID())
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
        ahora.timeIntervalSince(hora) < Compartido.resultadoVigente
    }

    /// Si el teclado puede escribirlo: es de su última toma, reciente y sin usar.
    public func pendiente(
        peticion: PeticionDictado?, orden: OrdenDictado?, usado: String?, ahora: Date
    ) -> Bool {
        !texto.isEmpty && vigente(ahora: ahora) && usado != id.uuidString
            && (id == peticion?.id || id == orden?.id)
    }
}

public enum Compartido {
    public static let grupo = "group.com.fogarhome.days"
    public static let claveEstado = "dictado.estado"
    public static let clavePeticion = "dictado.peticion"
    public static let claveOrden = "dictado.orden"
    public static let claveResultado = "dictado.resultado"
    /// Volumen de la voz (0…1) mientras escucha, para las ondas del teclado.
    public static let claveNivel = "dictado.nivel"
    public static let claveResultadoUsado = "dictado.resultado.usado"
    public static let avisoEstado = "com.fogarhome.days.dictado.estado"
    public static let avisoOrden = "com.fogarhome.days.dictado.orden"
    public static let avisoResultado = "com.fogarhome.days.dictado.resultado"
    /// Lo que espera el teclado a que days responda antes de darla por cerrada.
    public static let esperaRespuesta: TimeInterval = 1
    /// Lo que espera el teclado al texto tras parar. Más que `textoMax`, que es cuando se rinde days.
    public static let esperaTexto: TimeInterval = 30
    public static let textoMax: TimeInterval = 20
    public static let conexionMax: TimeInterval = 10
    /// Una toma olvidada no puede dejar el micrófono abierto sin fin.
    public static let tomaMax: TimeInterval = 600
    public static let resultadoVigente: TimeInterval = 120
    public static let sesionInactivaMax: TimeInterval = 300
}
