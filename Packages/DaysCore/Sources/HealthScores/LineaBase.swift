import Foundation

// MARK: - Tipos públicos

/// Sentido de interpretación de una métrica: ¿más es mejor, peor o neutro?
public enum Sentido: Sendable {
    case masEsMejor, menosEsMejor, neutro
}

extension MetricaDiaria {
    /// Sentido de la métrica para la lectura frente a la línea base.
    public var sentido: Sentido {
        switch self {
        case .rmssdSueno, .rmssdDiurna, .sdnnSueno:
            return .masEsMejor
        case .pulsoReposoSueno, .respiracionSueno:
            return .menosEsMejor
        case .spo2Sueno, .temperaturaMuneca, .duracionSueno, .pasos:
            return .neutro
        }
    }
}

/// Estado de una lectura frente a la línea base.
public enum EstadoLectura: Sendable, Equatable {
    case normal, porEncima, porDebajo
}

/// Confianza en la línea base según la cantidad de datos disponibles.
public enum Confianza: Int, Sendable, Comparable, Equatable {
    case baja, media, alta
    public static func < (lhs: Confianza, rhs: Confianza) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// Resultado de leer una métrica para un día concreto.
public enum Lectura: Sendable, Equatable {
    /// No hay valor para ese día.
    case sinDato
    /// Hay pocos días con dato (entre 2 y 13): se muestra un rango.
    case calibrando(rango: ClosedRange<Double>, dias: Int)
    /// Línea base lista: valor del día, línea base, banda, estado y confianza.
    case lista(valor: Double, lineaBase: Double, banda: ClosedRange<Double>,
               estado: EstadoLectura, confianza: Confianza)
}

// MARK: - Función principal

/// Lee una métrica para un día concreto frente a su línea base.
///
/// - Parameters:
///   - metrica: La métrica a leer.
///   - dia: Inicio del día natural (como lo devuelve `Calendar.startOfDay`).
///   - serie: Valores diarios indexados por inicio de día.
///   - excluidos: Días a excluir del cálculo de la línea base (enfermo, sin reloj…).
///   - calendario: Calendario para calcular la ventana de 60 días.
/// - Returns: La lectura correspondiente.
public func lectura(
    _ metrica: MetricaDiaria,
    dia: Date,
    serie: [Date: Double],
    excluidos: Set<Date>,
    calendario: Calendar
) -> Lectura {
    lectura(metrica, dia: dia, serie: serie, excluidos: excluidos,
            anteriores: diasAnteriores(a: dia, calendario: calendario))
}

/// Los 60 días anteriores a `dia`, del más cercano al más lejano.
func diasAnteriores(a dia: Date, calendario: Calendar) -> [Date] {
    (1...60).compactMap {
        calendario.date(byAdding: .day, value: -$0, to: dia).map { calendario.startOfDay(for: $0) }
    }
}

/// `anteriores`: `diasAnteriores(a: dia)`. Calcular esas fechas es lo que más tarda, y sirven para todas las métricas.
func lectura(
    _ metrica: MetricaDiaria,
    dia: Date,
    serie: [Date: Double],
    excluidos: Set<Date>,
    anteriores: [Date]
) -> Lectura {
    // Si el día no tiene valor, .sinDato
    guard let valorDia = serie[dia] else { return .sinDato }

    // Recoger los valores de la ventana de 60 días anteriores a `dia`, sin `dia` ni excluidos
    let ventana = anteriores.compactMap { excluidos.contains($0) ? nil : serie[$0] }

    let diasConDato = ventana.count

    // Calibración según restricciones globales
    if diasConDato < 2 {
        return .sinDato
    }

    if diasConDato < 14 {
        let minimo = ventana.min()!
        let maximo = ventana.max()!
        return .calibrando(rango: minimo...maximo, dias: diasConDato)
    }

    // Línea base = mediana
    let base = mediana(ventana)!
    // Dispersión = MAD × 1,4826
    let mad = mediana(ventana.map { abs($0 - base) })!
    let dispersion = mad * 1.4826
    // Banda = línea base ± dispersión
    let banda = (base - dispersion)...(base + dispersion)

    // Estado: comparar el valor del día con la banda
    let estado: EstadoLectura
    if valorDia > banda.upperBound {
        estado = .porEncima
    } else if valorDia < banda.lowerBound {
        estado = .porDebajo
    } else {
        estado = .normal
    }

    // Confianza base
    var confianza: Confianza = diasConDato >= 30 ? .alta : .media

    // Si en los 7 días anteriores hay menos de 4 con dato, baja un nivel
    let recientes = anteriores.prefix(7).filter { !excluidos.contains($0) && serie[$0] != nil }.count
    if recientes < 4 {
        confianza = nivelInferior(confianza)
    }

    return .lista(valor: valorDia, lineaBase: base, banda: banda,
                  estado: estado, confianza: confianza)
}

// MARK: - Privado

/// Baja un nivel de confianza (mínimo .baja).
private func nivelInferior(_ confianza: Confianza) -> Confianza {
    switch confianza {
    case .alta: return .media
    case .media: return .baja
    case .baja: return .baja
    }
}
