import Foundation

// MARK: - Tipos públicos

public enum ContribuyenteSueno: String, Sendable, CaseIterable {
    case tiempo, profundo, rem, eficiencia, continuidad, caidaPulso

    public var peso: Double {
        switch self {
        case .tiempo:       return 0.35
        case .profundo:     return 0.15
        case .rem:          return 0.15
        case .eficiencia:   return 0.15
        case .continuidad:  return 0.10
        case .caidaPulso:   return 0.10
        }
    }
}

public struct PuntuacionSueno: Sendable, Equatable {
    public let puntuacion: Int
    public let contribuyentes: [ContribuyenteSueno: Int]   // 0…100; falta si no hay dato
    public let referenciaHoras: Double
    public let referenciaProvisional: Bool
}

// MARK: - Funciones públicas

/// Referencia de tiempo dormido: mediana de las noches de los 90 días anteriores a `dia`,
/// acotada entre 7 y 9 h. Con menos de 14 noches: 8 h y provisional.
public func referenciaSueno(
    noches: [NocheSueno],
    dia: Date,
    calendario: Calendar
) -> (horas: Double, provisional: Bool) {
    let inicioDia = calendario.startOfDay(for: dia)

    let anteriores = noches.filter {
        calendario.startOfDay(for: $0.dia) < inicioDia
    }

    guard anteriores.count >= 14 else {
        return (horas: 8, provisional: true)
    }

    let horas = anteriores.map { $0.minutosDormido / 60 }.sorted()
    let mediana: Double
    let n = horas.count
    if n % 2 == 1 {
        mediana = horas[n / 2]
    } else {
        mediana = (horas[n / 2 - 1] + horas[n / 2]) / 2
    }

    return (horas: min(9, max(7, mediana)), provisional: false)
}

/// Puntuación de sueño de una noche con la referencia dada.
public func puntuacionSueno(
    _ noche: NocheSueno,
    referenciaHoras: Double,
    referenciaProvisional: Bool
) -> PuntuacionSueno {
    var valores: [ContribuyenteSueno: Int] = [:]

    // tiempo: 100 cuando dormido ≥ referencia, 0 cuando ≤ referencia / 2
    let refMin = referenciaHoras * 60
    let dormidoMin = noche.minutosDormido
    valores[.tiempo] = puntuacionLineal(valor: dormidoMin, cero: refMin / 2, cien: refMin)

    // profundo: 100 cuando ≥ 12,5 % de dormido, 0 cuando 0 %
    if let profundo = noche.minutosProfundo {
        let pct = dormidoMin > 0 ? profundo / dormidoMin : 0
        valores[.profundo] = puntuacionLineal(valor: pct, cero: 0, cien: 0.125)
    }

    // rem: 100 cuando ≥ 20 % de dormido, 0 cuando 0 %
    if let rem = noche.minutosREM {
        let pct = dormidoMin > 0 ? rem / dormidoMin : 0
        valores[.rem] = puntuacionLineal(valor: pct, cero: 0, cien: 0.20)
    }

    // eficiencia: 100 cuando ≥ 90 %, 0 cuando ≤ 70 %
    let enCamaMin = noche.enCama.duration / 60
    let eficiencia = enCamaMin > 0 ? dormidoMin / enCamaMin : 0
    valores[.eficiencia] = puntuacionLineal(valor: eficiencia, cero: 0.70, cien: 0.90)

    // continuidad: 100 con 0 o 1 despertar, 0 con ≥ 6
    let contVal: Double
    if noche.despertares <= 1 {
        contVal = 100
    } else if noche.despertares >= 6 {
        contVal = 0
    } else {
        // Lineal entre 2 y 5 despertares (desde 100 en 1 hasta 0 en 6)
        contVal = Double(6 - noche.despertares) / Double(6 - 1) * 100
    }
    valores[.continuidad] = min(100, max(0, Int(contVal.rounded())))

    // caidaPulso: 100 cuando (vigilia − dormido) / vigilia ≥ 10 %, 0 cuando ≤ 0 %
    if let pDormido = noche.pulsoDormido, let pVigilia = noche.pulsoVigilia, pVigilia > 0 {
        let caida = (pVigilia - pDormido) / pVigilia
        valores[.caidaPulso] = puntuacionLineal(valor: caida, cero: 0, cien: 0.10)
    }

    // Suma ponderada con pesos repartidos entre los que tienen dato
    // Siempre en el mismo orden: el de un diccionario cambia en cada arranque, y con él el medio punto.
    let conDato = ContribuyenteSueno.allCases.filter { valores[$0] != nil }
    let sumaPesos = conDato.reduce(0.0) { $0 + $1.peso }
    let puntuacionCruda = sumaPesos > 0
        ? conDato.reduce(0.0) { $0 + $1.peso * Double(valores[$1] ?? 0) } / sumaPesos
        : 0

    let puntuacion = min(100, max(1, Int(puntuacionCruda.rounded())))

    return PuntuacionSueno(
        puntuacion: puntuacion,
        contribuyentes: valores,
        referenciaHoras: referenciaHoras,
        referenciaProvisional: referenciaProvisional
    )
}

// MARK: - Privado

/// Puntuación lineal 0…100 entre `cero` y `cien`, acotada.
private func puntuacionLineal(valor: Double, cero: Double, cien: Double) -> Int {
    guard cien != cero else { return valor >= cien ? 100 : 0 }
    let t = (valor - cero) / (cien - cero)
    let acotado = min(1, max(0, t))
    return Int((acotado * 100).rounded())
}
