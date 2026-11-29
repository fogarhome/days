import Foundation

/// Un tramo de días con un patrón de comportamiento. Los escenarios se construyen encadenando tramos.
public enum Tramo: Sendable, Equatable {
    case normal(dias: Int)
    case pocoSueno(dias: Int)
    case enfermo(dias: Int)
    case entrenoFuerte(dias: Int)
    case vacaciones(dias: Int)
    case sinReloj(dias: Int)
}

/// Un escenario es una secuencia de tramos con una fecha de inicio. Define qué le pasa al cuerpo simulado.
public struct Escenario: Sendable {
    public let inicio: Date
    public let tramos: [Tramo]

    public init(inicio: Date, tramos: [Tramo]) {
        self.inicio = inicio
        self.tramos = tramos
    }

    // MARK: - Escenarios de serie

    public static func semanaNormal(desde: Date) -> Escenario {
        Escenario(inicio: desde, tramos: [.normal(dias: 7)])
    }

    public static func pocoSueno(desde: Date) -> Escenario {
        Escenario(inicio: desde, tramos: [.pocoSueno(dias: 5)])
    }

    public static func enfermo(desde: Date) -> Escenario {
        Escenario(inicio: desde, tramos: [.enfermo(dias: 4)])
    }

    public static func entrenoFuerte(desde: Date) -> Escenario {
        Escenario(inicio: desde, tramos: [.entrenoFuerte(dias: 7)])
    }

    public static func vacaciones(desde: Date) -> Escenario {
        Escenario(inicio: desde, tramos: [.vacaciones(dias: 7)])
    }

    public static func relojOlvidado(desde: Date) -> Escenario {
        Escenario(inicio: desde, tramos: [.sinReloj(dias: 3)])
    }
}
