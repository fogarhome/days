import Foundation

// MARK: - Tipos públicos

public enum Comparacion: Sendable, Equatable {
    case parecido, menos, mas
}

public struct SemanaSueno: Sendable, Equatable {
    public let minimoHoras: Double
    public let maximoHoras: Double
    public let mediaHoras: Double
    public let frente: Comparacion
}

public enum Regularidad: Sendable, Equatable {
    case muyRegular, regular, variable
}

// MARK: - Funciones públicas

/// Resumen de la semana de sueño: noches de los últimos 7 días.
/// `nil` con menos de 3 noches.
public func semanaSueno(
    noches: [NocheSueno],
    dia: Date,
    referenciaHoras: Double,
    calendario: Calendar
) -> SemanaSueno? {
    let inicioDia = calendario.startOfDay(for: dia)
    guard let limiteInferior = calendario.date(byAdding: .day, value: -6, to: inicioDia) else { return nil }
    let desde = calendario.startOfDay(for: limiteInferior)

    let recientes = noches.filter { noche in
        let d = calendario.startOfDay(for: noche.dia)
        return d >= desde && d <= inicioDia
    }

    guard recientes.count >= 3 else { return nil }

    let horas = recientes.map { $0.minutosDormido / 60 }
    let media = horas.reduce(0, +) / Double(horas.count)

    let diferencia = media - referenciaHoras
    let frente: Comparacion
    if abs(diferencia) <= 0.5 {
        frente = .parecido
    } else if diferencia < 0 {
        frente = .menos
    } else {
        frente = .mas
    }

    return SemanaSueno(
        minimoHoras: horas.min()!,
        maximoHoras: horas.max()!,
        mediaHoras: media,
        frente: frente
    )
}

/// Regularidad de horarios de las últimas 14 noches.
/// `nil` con menos de 5 noches.
public func regularidad(
    noches: [NocheSueno],
    dia: Date,
    calendario: Calendar
) -> Regularidad? {
    let inicioDia = calendario.startOfDay(for: dia)
    guard let limiteInferior = calendario.date(byAdding: .day, value: -13, to: inicioDia) else { return nil }
    let desde = calendario.startOfDay(for: limiteInferior)

    let recientes = noches.filter { noche in
        let d = calendario.startOfDay(for: noche.dia)
        return d >= desde && d <= inicioDia
    }

    guard recientes.count >= 5 else { return nil }

    let horasAcostarse = recientes.map { horaDelDia($0.acostarse, calendario: calendario) }
    let horasDespertar = recientes.map { horaDelDia($0.despertar, calendario: calendario) }

    let desvMinutos = max(
        desviacionTipica(horasAcostarse) * 60,
        desviacionTipica(horasDespertar) * 60
    )

    if desvMinutos <= 30 {
        return .muyRegular
    } else if desvMinutos <= 60 {
        return .regular
    } else {
        return .variable
    }
}

// MARK: - Privado

/// Hora del día con corrección de medianoche: las horas < 12 cuentan como continuación
/// de la tarde (00:30 → 24,5; 01:00 → 25,0).
private func horaDelDia(_ fecha: Date, calendario: Calendar) -> Double {
    let c = calendario.dateComponents([.hour, .minute, .second], from: fecha)
    let total = Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60 + Double(c.second ?? 0) / 3600
    return total < 12 ? total + 24 : total
}

/// Desviación típica poblacional.
private func desviacionTipica(_ valores: [Double]) -> Double {
    guard !valores.isEmpty else { return 0 }
    let n = Double(valores.count)
    let media = valores.reduce(0, +) / n
    let varianza = valores.reduce(0.0) { $0 + ($1 - media) * ($1 - media) } / n
    return varianza.squareRoot()
}
