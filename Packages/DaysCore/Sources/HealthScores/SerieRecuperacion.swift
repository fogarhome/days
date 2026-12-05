import Foundation

// MARK: - Serie de Recuperación

/// Puntuación de cada día de [desde, hasta] que esté `.lista`.
/// Sirve para la tendencia del anillo.
public func puntuacionesDeRecuperacion(
    resumenes: [ResumenDiario],
    desde: Date,
    hasta: Date,
    calendario: Calendar
) -> [Date: Double] {
    var resultado: [Date: Double] = [:]
    var dia = calendario.startOfDay(for: desde)
    let fin = calendario.startOfDay(for: hasta)

    while dia <= fin {
        let r = recuperacion(dia: dia, resumenes: resumenes, calendario: calendario)
        if case .lista(let puntuacion, _, _) = r {
            resultado[dia] = Double(puntuacion)
        }
        guard let siguiente = calendario.date(byAdding: .day, value: 1, to: dia) else { break }
        dia = calendario.startOfDay(for: siguiente)
    }

    return resultado
}

// MARK: - Motivo de «sin dato»

/// Motivo por el que una métrica no tiene dato un día concreto.
public enum MotivoSinDato: Sendable, Equatable {
    case sinReloj
    case calibrando(faltan: Int)
    case sinLecturas
}

/// Devuelve el motivo por el que una métrica no tiene dato un día, o `nil` si la lectura está `.lista`.
///
/// - `.sinReloj` si no hay resumen de ese día o tiene `sinReloj`.
/// - `.sinLecturas` si hubo reloj pero la métrica no tiene valor ese día.
/// - `.calibrando(faltan:)` si tiene valor pero menos de 14 días anteriores con dato.
/// - `nil` si la lectura está `.lista`.
public func motivoSinDato(
    _ metrica: MetricaDiaria,
    dia: Date,
    resumenes: [ResumenDiario],
    calendario: Calendar
) -> MotivoSinDato? {
    let diaInicio = calendario.startOfDay(for: dia)

    // Construir series y excluidos
    var series: [MetricaDiaria: [Date: Double]] = [:]
    var excluidos: Set<Date> = []
    for r in resumenes {
        let d = calendario.startOfDay(for: r.dia)
        if r.sinReloj { excluidos.insert(d) }
        for (m, v) in r.valores { series[m, default: [:]][d] = v }
    }

    // ¿Hay resumen de ese día sin sinReloj?
    let resumen = resumenes.first { calendario.startOfDay(for: $0.dia) == diaInicio }
    guard let resumen, !resumen.sinReloj else {
        return .sinReloj
    }

    // ¿Tiene valor de esa métrica?
    guard resumen.valores[metrica] != nil else {
        return .sinLecturas
    }

    // Obtener la lectura
    let serie = series[metrica] ?? [:]
    let lect = lectura(metrica, dia: diaInicio, serie: serie,
                       excluidos: excluidos, calendario: calendario)

    if case .lista = lect { return nil }

    // Calibrando: contar días anteriores con dato en la ventana de 60
    var diasConDato = 0
    for offset in 1...60 {
        guard let fecha = calendario.date(byAdding: .day, value: -offset, to: diaInicio) else { continue }
        let inicio = calendario.startOfDay(for: fecha)
        if excluidos.contains(inicio) { continue }
        if serie[inicio] != nil { diasConDato += 1 }
    }

    return .calibrando(faltan: max(1, 14 - diasConDato))
}
