import Foundation

// MARK: - Tipos públicos

/// Estado del cuerpo elegido por el usuario.
public enum EstadoCuerpo: String, Sendable, CaseIterable, Codable {
    case activo, enfermo, lesionado, descansando
}

/// Duración del estado al ponerlo.
public enum DuracionEstado: String, Sendable, CaseIterable, Codable {
    case hastaManana, sieteDias, catorceDias, indefinido

    /// Inicio del día en que deja de valer; `nil` si no tiene fecha.
    public func hasta(desde: Date, calendario: Calendar) -> Date? {
        let dias: Int? = switch self {
        case .hastaManana: 1
        case .sieteDias:   7
        case .catorceDias: 14
        case .indefinido:  nil
        }
        return dias.map { calendario.date(byAdding: .day, value: $0, to: calendario.startOfDay(for: desde))! }
    }
}

/// Estado persistido con fecha de vencimiento.
public struct EstadoGuardado: Sendable, Equatable, Codable {
    public let estado: EstadoCuerpo
    /// nil = hasta que lo cambie.
    public let hasta: Date?
    /// Lo que se eligió, para enseñarlo al volver a abrir. `nil` en lo guardado antes de que existiera.
    public let duracion: DuracionEstado?

    public init(estado: EstadoCuerpo, duracion: DuracionEstado, desde: Date, calendario: Calendar) {
        self.estado = estado
        self.duracion = duracion
        self.hasta = duracion.hasta(desde: desde, calendario: calendario)
    }
}

// MARK: - Funciones públicas

/// Devuelve el estado vigente: si no hay guardado o ya venció, `activo`.
public func estadoVigente(_ guardado: EstadoGuardado?, ahora: Date) -> EstadoCuerpo {
    guard let guardado else { return .activo }
    guard let hasta = guardado.hasta else { return guardado.estado }
    return ahora >= hasta ? .activo : guardado.estado
}

/// Las señales de recuperación que están claramente fuera de lo normal en la dirección que indica enfermedad (pulso arriba, VFC abajo,
/// temperatura arriba, respiración arriba). Solo cuentan lecturas `.lista`
/// a más de 1,5 medias anchuras de la línea base y, como mínimo, 3 lpm,
/// un 10 % de VFC, 0,3 °C o 1 rpm.
public func senalesDeAviso(_ senales: [AporteRecuperacion]) -> [AporteRecuperacion] {
    senales.filter { aporte in
        guard case .lista(let valor, let lineaBase, let banda, _, _) = aporte.lectura else {
            return false
        }
        let mediaAnchura = (banda.upperBound - banda.lowerBound) / 2
        // La banda de una media nocturna puede ser estrechísima: cada señal pide además un mínimo absoluto.
        let minimo: Double
        switch aporte.senal {
        case .pulsoReposo: minimo = 3          // lpm
        case .vfc:         minimo = 0.10 * lineaBase
        case .temperatura: minimo = 0.3        // °C
        case .respiracion: minimo = 1          // rpm
        default:           minimo = 0
        }
        let umbral = max(1.5 * mediaAnchura, minimo)

        return switch aporte.senal {
        case .pulsoReposo, .temperatura, .respiracion: valor > lineaBase + umbral
        case .vfc: valor < lineaBase - umbral
        default: false
        }
    }
}

/// Con dos o más señales de aviso, Fogar pregunta cómo te encuentras.
public func avisoPosibleEnfermedad(senales: [AporteRecuperacion]) -> Bool {
    senalesDeAviso(senales).count >= 2
}
