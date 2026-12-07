import Foundation
import AppCore

// MARK: - Tipos públicos

public struct PulsoReferencia: Sendable, Equatable {
    public let reposo: Double
    public let maximo: Double
    public let provisional: Bool
}

public struct EsfuerzoEntreno: Sendable, Equatable {
    public let tipo: String
    public let inicio: Date
    public let fin: Date
    public let pulsoMedio: Double
    public let esfuerzo: Int
}

public struct EsfuerzoDia: Sendable, Equatable {
    public let dia: Date
    public let esfuerzo: Int
    public let activo: Int
    public let pasivo: Int
    public let entrenos: [EsfuerzoEntreno]
    public let minutosPorZona: [Int]           // 5 zonas, de la 1 a la 5
    public let referencia: PulsoReferencia
}

// MARK: - Funciones públicas

/// Pulso de referencia (reposo y máximo) a partir de los 60/90 días anteriores.
public func pulsoReferencia(
    _ fuente: any FuenteDeSalud,
    dia: Date,
    calendario: Calendar
) -> PulsoReferencia {
    let inicioDia = calendario.startOfDay(for: dia)

    // Reposo: mediana de pulsoReposoSueno de los 60 días anteriores
    let hace60 = calendario.date(byAdding: .day, value: -60, to: inicioDia)!
    let resumenes = resumenesDiarios(fuente, desde: hace60, hasta: inicioDia, calendario: calendario)
    let valoresReposo = resumenes.compactMap { $0.valores[.pulsoReposoSueno] }

    let reposo: Double
    var provisional = false
    if valoresReposo.count >= 7 {
        reposo = medianaOrdenada(valoresReposo.sorted())
    } else {
        reposo = 60
        provisional = true
    }

    // Máximo: el mayor pulsoMaximo de los entrenos de los 90 días anteriores
    let hace90 = calendario.date(byAdding: .day, value: -90, to: inicioDia)!
    let entrenosMuestras = fuente.muestras(.entreno, desde: hace90, hasta: inicioDia)
    let pulsosMaximos = entrenosMuestras.compactMap { m -> Double? in
        guard case .entreno(_, _, let pulsoMaximo) = m.contenido else { return nil }
        return pulsoMaximo
    }

    let maximo: Double
    if pulsosMaximos.count >= 3, let max = pulsosMaximos.max() {
        maximo = max
    } else {
        maximo = 190
        provisional = true
    }

    return PulsoReferencia(reposo: reposo, maximo: maximo, provisional: provisional)
}

/// Carga de Banister para un tramo: `minutos × reserva × 0,64 × e^(1,92 × reserva)`.
/// Devuelve 0 si la reserva es menor que 0,30.
public func carga(minutos: Double, reserva: Double) -> Double {
    guard reserva >= 0.30 else { return 0 }
    return minutos * reserva * 0.64 * exp(1.92 * reserva)
}

/// Esfuerzo a partir de la carga acumulada: `round(100 × (1 − e^(−carga / 60)))`, entre 0 y 100.
public func esfuerzo(carga: Double) -> Int {
    let raw = 100.0 * (1.0 - exp(-carga / 60.0))
    return max(0, min(100, Int(raw.rounded())))
}

/// Esfuerzo del día completo. `nil` si no hay muestras de pulso fuera del sueño.
public func esfuerzoDia(
    dia: Date,
    fuente: any FuenteDeSalud,
    calendario: Calendar
) -> EsfuerzoDia? {
    let inicioDia = calendario.startOfDay(for: dia)
    guard let finDia = calendario.date(byAdding: .day, value: 1, to: inicioDia)
        .map({ calendario.startOfDay(for: $0) }) else { return nil }

    let ref = pulsoReferencia(fuente, dia: dia, calendario: calendario)

    // Tramos de sueño de esta noche (que termina en este día)
    let tramosSueno = tramosSuenoDia(fuente: fuente, dia: inicioDia, finDia: finDia, calendario: calendario)

    // Muestras de pulso del día, filtradas: fuera del sueño
    let prevDia = calendario.date(byAdding: .day, value: -1, to: inicioDia)
        .map { calendario.startOfDay(for: $0) } ?? inicioDia.addingTimeInterval(-86400)
    let todosPulsos = fuente.muestras(.pulso, desde: prevDia, hasta: finDia)
        .filter { $0.inicio >= inicioDia && $0.inicio < finDia }
    let pulsosFuera = todosPulsos.filter { m in
        !tramosSueno.contains { m.inicio >= $0.inicio && m.inicio < $0.fin }
    }

    guard !pulsosFuera.isEmpty else { return nil }

    // Entrenos del día
    let entrenosMuestras = fuente.muestras(.entreno, desde: inicioDia, hasta: finDia)
    let intervalosEntreno: [(inicio: Date, fin: Date, tipo: String, pulsoMedio: Double)] =
        entrenosMuestras.compactMap { m in
            guard case .entreno(let tipo, let pulsoMedio, _) = m.contenido else { return nil }
            return (m.inicio, m.fin, tipo, pulsoMedio)
        }

    // Calcular carga por muestra
    let guardia = ref.maximo - ref.reposo
    var cargaTotal = 0.0
    var cargaActiva = 0.0
    var cargaPasiva = 0.0
    var cargaPorEntreno: [Int: Double] = [:]  // índice → carga
    var minutosPorZona = [0, 0, 0, 0, 0]

    for (i, muestra) in pulsosFuera.enumerated() {
        guard case .cantidad(let bpm, _) = muestra.contenido else { continue }

        // Duración: hasta la siguiente muestra, máximo 10 min
        let duracion: TimeInterval
        if i + 1 < pulsosFuera.count {
            duracion = min(pulsosFuera[i + 1].inicio.timeIntervalSince(muestra.inicio), 600)
        } else {
            duracion = 600
        }
        let minutos = duracion / 60.0

        let reserva = guardia > 0 ? min(1, max(0, (bpm - ref.reposo) / guardia)) : 0

        // Zona
        let zona = zonaDeReserva(reserva)
        if let zona { minutosPorZona[zona - 1] += Int(minutos.rounded()) }

        let c = carga(minutos: minutos, reserva: reserva)
        cargaTotal += c

        // ¿Cae dentro de un entreno?
        let enEntreno = intervalosEntreno.enumerated().first { (_, e) in
            muestra.inicio >= e.inicio && muestra.inicio < e.fin
        }
        if let (idx, _) = enEntreno {
            cargaActiva += c
            cargaPorEntreno[idx, default: 0] += c
        } else {
            cargaPasiva += c
        }
    }

    let entrenosResultado: [EsfuerzoEntreno] = intervalosEntreno.enumerated().map { (idx, e) in
        EsfuerzoEntreno(
            tipo: e.tipo,
            inicio: e.inicio,
            fin: e.fin,
            pulsoMedio: e.pulsoMedio,
            esfuerzo: esfuerzo(carga: cargaPorEntreno[idx] ?? 0)
        )
    }

    return EsfuerzoDia(
        dia: inicioDia,
        esfuerzo: esfuerzo(carga: cargaTotal),
        activo: esfuerzo(carga: cargaActiva),
        pasivo: esfuerzo(carga: cargaPasiva),
        entrenos: entrenosResultado,
        minutosPorZona: minutosPorZona,
        referencia: ref
    )
}

/// Esfuerzos de cada día en `[desde, hasta)`.
public func esfuerzosDia(
    _ fuente: any FuenteDeSalud,
    desde: Date,
    hasta: Date,
    calendario: Calendar
) -> [EsfuerzoDia] {
    var resultado: [EsfuerzoDia] = []
    var dia = calendario.startOfDay(for: desde)
    let fin = calendario.startOfDay(for: hasta)

    while dia < fin {
        if let e = esfuerzoDia(dia: dia, fuente: fuente, calendario: calendario) {
            resultado.append(e)
        }
        guard let siguiente = calendario.date(byAdding: .day, value: 1, to: dia) else { break }
        dia = calendario.startOfDay(for: siguiente)
    }

    return resultado
}

// MARK: - Interno

/// Zona por reserva: 1 [0,30–0,50), 2 [0,50–0,60), 3 [0,60–0,70), 4 [0,70–0,80), 5 ≥ 0,80.
/// nil si la reserva está por debajo de 0,30.
private func zonaDeReserva(_ reserva: Double) -> Int? {
    switch reserva {
    case ..<0.30: return nil
    case 0.30..<0.50: return 1
    case 0.50..<0.60: return 2
    case 0.60..<0.70: return 3
    case 0.70..<0.80: return 4
    default: return 5
    }
}

/// Tramos de sueño del día: intervalos fusionados de enCama que terminan en [inicioDia, finDia).
private func tramosSuenoDia(
    fuente: any FuenteDeSalud,
    dia: Date,
    finDia: Date,
    calendario: Calendar
) -> [TramoSueno] {
    let prevDia = calendario.date(byAdding: .day, value: -1, to: dia)
        .map { calendario.startOfDay(for: $0) } ?? dia.addingTimeInterval(-86400)
    let todasSueno = fuente.muestras(.sueno, desde: prevDia, hasta: finDia)
    return todasSueno.compactMap { m -> TramoSueno? in
        guard case .faseSueno(.enCama) = m.contenido,
              m.fin > dia, m.fin <= finDia else { return nil }
        return TramoSueno(inicio: m.inicio, fin: m.fin)
    }
}

/// Mediana de un array ya ordenado.
private func medianaOrdenada(_ valores: [Double]) -> Double {
    let n = valores.count
    guard n > 0 else { return 0 }
    if n % 2 == 0 {
        return (valores[n / 2 - 1] + valores[n / 2]) / 2.0
    }
    return valores[n / 2]
}
