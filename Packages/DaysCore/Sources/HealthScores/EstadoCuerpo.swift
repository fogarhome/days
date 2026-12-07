import Foundation

// MARK: - Tipos públicos

/// Estado del cuerpo elegido por el usuario.
public enum EstadoCuerpo: String, Sendable, CaseIterable, Codable {
    case activo, enfermo, lesionado, descansando
}

/// Duración del estado al ponerlo.
public enum DuracionEstado: Sendable, Equatable, CaseIterable {
    case hastaManana, sieteDias, catorceDias, indefinido
}

/// Estado persistido con fecha de vencimiento.
public struct EstadoGuardado: Sendable, Equatable, Codable {
    public let estado: EstadoCuerpo
    /// nil = hasta que lo cambie.
    public let hasta: Date?

    public init(estado: EstadoCuerpo, duracion: DuracionEstado, desde: Date, calendario: Calendar) {
        self.estado = estado
        let inicioDia = calendario.startOfDay(for: desde)
        switch duracion {
        case .hastaManana:
            self.hasta = calendario.date(byAdding: .day, value: 1, to: inicioDia)!
        case .sieteDias:
            self.hasta = calendario.date(byAdding: .day, value: 7, to: inicioDia)!
        case .catorceDias:
            self.hasta = calendario.date(byAdding: .day, value: 14, to: inicioDia)!
        case .indefinido:
            self.hasta = nil
        }
    }
}

// MARK: - Funciones públicas

/// Devuelve el estado vigente: si no hay guardado o ya venció, `activo`.
public func estadoVigente(_ guardado: EstadoGuardado?, ahora: Date) -> EstadoCuerpo {
    guard let guardado else { return .activo }
    guard let hasta = guardado.hasta else { return guardado.estado }
    return ahora >= hasta ? .activo : guardado.estado
}

/// Devuelve `true` si 2 o más señales de recuperación están claramente fuera
/// de lo normal en la dirección que indica enfermedad (pulso arriba, VFC abajo,
/// temperatura arriba, respiración arriba). Solo cuentan lecturas `.lista`
/// a más de 1,5 medias anchuras de la línea base y, como mínimo, 3 lpm,
/// un 10 % de VFC, 0,3 °C o 1 rpm.
public func avisoPosibleEnfermedad(senales: [AporteRecuperacion]) -> Bool {
    var cuenta = 0
    for aporte in senales {
        guard case .lista(let valor, let lineaBase, let banda, _, _) = aporte.lectura else {
            continue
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

        switch aporte.senal {
        case .pulsoReposo where valor > lineaBase + umbral:
            cuenta += 1
        case .vfc where valor < lineaBase - umbral:
            cuenta += 1
        case .temperatura where valor > lineaBase + umbral:
            cuenta += 1
        case .respiracion where valor > lineaBase + umbral:
            cuenta += 1
        default:
            break
        }
    }
    return cuenta >= 2
}
