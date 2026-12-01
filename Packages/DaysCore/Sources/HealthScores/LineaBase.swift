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
    // Si el día no tiene valor, .sinDato
    guard let valorDia = serie[dia] else { return .sinDato }

    // Recoger los valores de la ventana de 60 días anteriores a `dia`, sin `dia` ni excluidos
    let ventana = valoresEnVentana(dia: dia, serie: serie, excluidos: excluidos,
                                   dias: 60, calendario: calendario)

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
    let recientes = diasConDatoRecientes(dia: dia, serie: serie, excluidos: excluidos,
                                          dias: 7, calendario: calendario)
    if recientes < 4 {
        confianza = nivelInferior(confianza)
    }

    return .lista(valor: valorDia, lineaBase: base, banda: banda,
                  estado: estado, confianza: confianza)
}

// MARK: - Privado

/// Valores de la serie en la ventana de `dias` días anteriores a `dia`,
/// excluyendo el propio `dia` y los días en `excluidos`.
private func valoresEnVentana(
    dia: Date,
    serie: [Date: Double],
    excluidos: Set<Date>,
    dias: Int,
    calendario: Calendar
) -> [Double] {
    var valores: [Double] = []
    for offset in 1...dias {
        guard let fecha = calendario.date(byAdding: .day, value: -offset, to: dia) else { continue }
        let inicio = calendario.startOfDay(for: fecha)
        if excluidos.contains(inicio) { continue }
        if let valor = serie[inicio] { valores.append(valor) }
    }
    return valores
}

/// Número de días con dato en los `dias` días anteriores a `dia` (sin el propio `dia`).
private func diasConDatoRecientes(
    dia: Date,
    serie: [Date: Double],
    excluidos: Set<Date>,
    dias: Int,
    calendario: Calendar
) -> Int {
    var cuenta = 0
    for offset in 1...dias {
        guard let fecha = calendario.date(byAdding: .day, value: -offset, to: dia) else { continue }
        let inicio = calendario.startOfDay(for: fecha)
        if excluidos.contains(inicio) { continue }
        if serie[inicio] != nil { cuenta += 1 }
    }
    return cuenta
}

/// Baja un nivel de confianza (mínimo .baja).
private func nivelInferior(_ confianza: Confianza) -> Confianza {
    switch confianza {
    case .alta: return .media
    case .media: return .baja
    case .baja: return .baja
    }
}

/// Mediana de un array de Double. Devuelve nil si está vacío.
private func mediana(_ valores: [Double]) -> Double? {
    guard !valores.isEmpty else { return nil }
    let ordenados = valores.sorted()
    let n = ordenados.count
    if n % 2 == 0 {
        return (ordenados[n / 2 - 1] + ordenados[n / 2]) / 2.0
    }
    return ordenados[n / 2]
}
