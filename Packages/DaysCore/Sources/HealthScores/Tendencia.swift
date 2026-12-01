import Foundation

// MARK: - Tipos públicos

/// Dirección de una tendencia respecto a la línea base.
public enum Direccion: Sendable, Equatable {
    case sube, baja, sinCambioClaro
}

// MARK: - Función principal

/// Calcula la tendencia de una serie en los últimos `dias` días hasta `dia`,
/// comparando la media del tramo con la línea base de los 60 días anteriores.
///
/// - Parameters:
///   - serie: Valores diarios indexados por inicio de día.
///   - dia: Día de referencia (incluido en el tramo).
///   - dias: Tamaño del tramo (3, 7, 14, 30, 90…).
///   - excluidos: Días a excluir (enfermo, sin reloj…).
///   - calendario: Calendario para la aritmética de fechas.
/// - Returns: La dirección, o `nil` si no hay datos suficientes.
public func tendencia(
    _ serie: [Date: Double],
    hasta dia: Date,
    dias: Int,
    excluidos: Set<Date>,
    calendario: Calendar
) -> Direccion? {
    // Recoger valores del tramo (los `dias` días desde dia-(dias-1) hasta dia)
    var valoresTramo: [Double] = []
    for offset in 0..<dias {
        guard let fecha = calendario.date(byAdding: .day, value: -offset, to: dia) else { continue }
        let inicio = calendario.startOfDay(for: fecha)
        if excluidos.contains(inicio) { continue }
        if let valor = serie[inicio] { valoresTramo.append(valor) }
    }

    let n = valoresTramo.count
    guard n >= max(2, dias / 2) else { return nil }

    // Referencia para la línea base: el día antes del inicio del tramo
    guard let refBase = calendario.date(byAdding: .day, value: -dias, to: dia) else { return nil }
    let refInicio = calendario.startOfDay(for: refBase)

    // Ventana de 60 días para la línea base (antes del tramo)
    var valoresBase: [Double] = []
    for offset in 1...60 {
        guard let fecha = calendario.date(byAdding: .day, value: -offset, to: refInicio) else { continue }
        let inicio = calendario.startOfDay(for: fecha)
        if excluidos.contains(inicio) { continue }
        if let valor = serie[inicio] { valoresBase.append(valor) }
    }

    // Sin línea base fiable no hay tendencia
    guard valoresBase.count >= 14 else { return nil }

    let lineaBase = mediana(valoresBase)!
    let mad = mediana(valoresBase.map { abs($0 - lineaBase) })!
    let dispersion = mad * 1.4826

    // Media del tramo
    let media = valoresTramo.reduce(0, +) / Double(n)

    // Umbral: 2 × dispersión / √n
    let umbral = 2 * dispersion / Double(n).squareRoot()
    let diferencia = media - lineaBase

    if diferencia > umbral {
        return .sube
    } else if diferencia < -umbral {
        return .baja
    } else {
        return .sinCambioClaro
    }
}

// MARK: - Privado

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
