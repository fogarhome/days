import Foundation

// MARK: - Tipos públicos

public enum PosicionRango: Sendable, Equatable {
    case porDebajo, dentro, porEncima
}

public struct RangoEsfuerzo: Sendable, Equatable {
    public let bajo: Int
    public let alto: Int

    public func posicion(_ esfuerzo: Int) -> PosicionRango {
        if esfuerzo < bajo { return .porDebajo }
        if esfuerzo > alto { return .porEncima }
        return .dentro
    }
}

// MARK: - Funciones públicas

/// Rango de esfuerzo que te sienta bien hoy, según la mediana de los 14 días anteriores
/// y el nivel de recuperación. `nil` si hay menos de 7 días con dato.
public func rangoEsfuerzo(
    esfuerzos: [EsfuerzoDia],
    dia: Date,
    nivelRecuperacion: NivelRecuperacion?,
    calendario: Calendar
) -> RangoEsfuerzo? {
    let inicioDia = calendario.startOfDay(for: dia)

    // Esfuerzos de los 14 días anteriores (sin incluir hoy)
    let valores = esfuerzos.compactMap { e -> Int? in
        let d = calendario.startOfDay(for: e.dia)
        guard d < inicioDia else { return nil }
        let diff = calendario.dateComponents([.day], from: d, to: inicioDia).day ?? 0
        guard diff >= 1, diff <= 14 else { return nil }
        return e.esfuerzo
    }

    guard valores.count >= 7 else { return nil }

    let m = medianaEnteros(valores)

    let factor: Double
    switch nivelRecuperacion {
    case .muyBien: factor = 1.15
    case .bien:    factor = 1.0
    case .justo:   factor = 0.8
    case .suave:   factor = 0.6
    case nil:      factor = 1.0
    }

    let centro = m * factor
    let bajoRaw = Int((centro - 10).rounded())
    let altoRaw = Int((centro + 10).rounded())

    // Redondear a múltiplos de 5 y acotar entre 0 y 100
    let bajo = max(0, min(100, redondearA5(bajoRaw)))
    let alto = max(0, min(100, redondearA5(altoRaw)))

    return RangoEsfuerzo(bajo: bajo, alto: alto)
}

/// Banda de esfuerzo (percentil 25 a 75) de los 60 días anteriores a `dia`.
/// `nil` si no hay datos suficientes.
public func bandaEsfuerzo(
    esfuerzos: [EsfuerzoDia],
    dia: Date,
    calendario: Calendar
) -> ClosedRange<Double>? {
    let inicioDia = calendario.startOfDay(for: dia)

    let valores = esfuerzos.compactMap { e -> Double? in
        let d = calendario.startOfDay(for: e.dia)
        guard d < inicioDia else { return nil }
        let diff = calendario.dateComponents([.day], from: d, to: inicioDia).day ?? 0
        guard diff >= 1, diff <= 60 else { return nil }
        return Double(e.esfuerzo)
    }

    guard valores.count >= 2 else { return nil }

    let ordenados = valores.sorted()
    let p25 = percentil(ordenados, p: 0.25)
    let p75 = percentil(ordenados, p: 0.75)
    return p25...p75
}

/// Horas de sueño que te vendría bien esta noche.
/// La referencia de C1, más 30 min si esfuerzo ≥ 70, o 15 si ≥ 50;
/// más 30 min si está enfermo. Máximo 10 h.
public func suenoNecesario(
    referenciaHoras: Double,
    esfuerzoHoy: Int?,
    enfermo: Bool
) -> Double {
    var horas = referenciaHoras

    if let e = esfuerzoHoy {
        if e >= 70 {
            horas += 0.5   // 30 min
        } else if e >= 50 {
            horas += 0.25  // 15 min
        }
    }

    if enfermo {
        horas += 0.5       // 30 min
    }

    return min(10, horas)
}

// MARK: - Privado

/// Mediana de un array de enteros.
private func medianaEnteros(_ valores: [Int]) -> Double {
    let ordenados = valores.sorted()
    let n = ordenados.count
    if n % 2 == 0 {
        return Double(ordenados[n / 2 - 1] + ordenados[n / 2]) / 2.0
    }
    return Double(ordenados[n / 2])
}

/// Percentil interpolado de un array ya ordenado.
private func percentil(_ ordenados: [Double], p: Double) -> Double {
    let n = ordenados.count
    guard n > 0 else { return 0 }
    if n == 1 { return ordenados[0] }

    let k = p * Double(n - 1)
    let f = Int(k)
    let c = f + 1
    if c >= n { return ordenados[n - 1] }
    let d = k - Double(f)
    return ordenados[f] + d * (ordenados[c] - ordenados[f])
}

/// Redondea al múltiplo de 5 más cercano.
private func redondearA5(_ valor: Int) -> Int {
    ((valor + 2) / 5) * 5
}
