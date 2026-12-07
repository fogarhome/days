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
    let hace60 = calendario.date(byAdding: .day, value: -60, to: inicioDia)!
    let hace90 = calendario.date(byAdding: .day, value: -90, to: inicioDia)!
    return pulsoReferencia(
        dia: inicioDia,
        resumenes: resumenesDiarios(fuente, desde: hace60, hasta: inicioDia, calendario: calendario),
        entrenos: maximosEntreno(fuente, desde: hace90, hasta: inicioDia),
        calendario: calendario)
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
    esfuerzoDia(dia: dia, fuente: fuente,
                referencia: pulsoReferencia(fuente, dia: dia, calendario: calendario),
                calendario: calendario)
}

func esfuerzoDia(
    dia: Date,
    fuente: any FuenteDeSalud,
    referencia ref: PulsoReferencia,
    calendario: Calendar
) -> EsfuerzoDia? {
    let inicioDia = calendario.startOfDay(for: dia)
    guard let finDia = calendario.date(byAdding: .day, value: 1, to: inicioDia)
        .map({ calendario.startOfDay(for: $0) }) else { return nil }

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
    var minutosPorZona = [0.0, 0.0, 0.0, 0.0, 0.0]  // se redondea al final: las muestras de 5 s valen 0,08 min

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
        if let zona { minutosPorZona[zona - 1] += minutos }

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
        minutosPorZona: minutosPorZona.map { Int($0.rounded()) },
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
    guard dia < fin else { return [] }

    // Se lee todo una vez: antes cada día releía sus 60-90 días anteriores (O(n²)).
    let hace90 = calendario.date(byAdding: .day, value: -91, to: dia)!
    let fuenteMemo = FuenteEnMemoria(fuente, desde: hace90,
                                     hasta: fin.addingTimeInterval(2 * 86_400))
    let resumenes = resumenesDiarios(fuenteMemo,
                                     desde: calendario.date(byAdding: .day, value: -60, to: dia)!,
                                     hasta: fin, calendario: calendario)
    let entrenos = maximosEntreno(fuenteMemo, desde: hace90, hasta: fin)

    while dia < fin {
        let ref = pulsoReferencia(dia: dia, resumenes: resumenes, entrenos: entrenos, calendario: calendario)
        if let e = esfuerzoDia(dia: dia, fuente: fuenteMemo, referencia: ref, calendario: calendario) {
            resultado.append(e)
        }
        guard let siguiente = calendario.date(byAdding: .day, value: 1, to: dia) else { break }
        dia = calendario.startOfDay(for: siguiente)
    }

    return resultado
}

// MARK: - Interno

/// Pulso de referencia de `dia` a partir de resúmenes y entrenos ya leídos (filtra sus ventanas de 60 y 90 días).
func pulsoReferencia(
    dia: Date,
    resumenes: [ResumenDiario],
    entrenos: [(inicio: Date, maximo: Double)],
    calendario: Calendar
) -> PulsoReferencia {
    let inicioDia = calendario.startOfDay(for: dia)
    let hace60 = calendario.date(byAdding: .day, value: -60, to: inicioDia)!
    let hace90 = calendario.date(byAdding: .day, value: -90, to: inicioDia)!

    // Reposo: mediana de pulsoReposoSueno de los 60 días anteriores
    let valoresReposo = resumenes
        .filter { $0.dia >= hace60 && $0.dia < inicioDia }
        .compactMap { $0.valores[.pulsoReposoSueno] }
    let reposo: Double
    var provisional = false
    if valoresReposo.count >= 7 {
        reposo = medianaOrdenada(valoresReposo.sorted())
    } else {
        reposo = 60
        provisional = true
    }

    // Máximo: el mayor pulsoMaximo de los entrenos de los 90 días anteriores
    let pulsosMaximos = entrenos.filter { $0.inicio >= hace90 && $0.inicio < inicioDia }.map(\.maximo)
    let maximo: Double
    if pulsosMaximos.count >= 3, let max = pulsosMaximos.max() {
        maximo = max
    } else {
        maximo = 190
        provisional = true
    }
    return PulsoReferencia(reposo: reposo, maximo: maximo, provisional: provisional)
}

private func maximosEntreno(_ fuente: any FuenteDeSalud, desde: Date, hasta: Date) -> [(inicio: Date, maximo: Double)] {
    fuente.muestras(.entreno, desde: desde, hasta: hasta).compactMap { m in
        guard case .entreno(_, _, let pulsoMaximo) = m.contenido else { return nil }
        return (m.inicio, pulsoMaximo)
    }
}

/// Copia en memoria de una fuente para `[desde, hasta)`. Lo que cae fuera se pide a la original.
private struct FuenteEnMemoria: FuenteDeSalud {
    let original: any FuenteDeSalud
    let desde: Date
    let hasta: Date
    let porTipo: [TipoSalud: [MuestraSalud]]

    init(_ original: any FuenteDeSalud, desde: Date, hasta: Date) {
        self.original = original
        self.desde = desde
        self.hasta = hasta
        var d: [TipoSalud: [MuestraSalud]] = [:]
        for tipo in TipoSalud.allCases { d[tipo] = original.muestras(tipo, desde: desde, hasta: hasta) }
        porTipo = d
    }

    func muestras(_ tipo: TipoSalud, desde: Date, hasta: Date) -> [MuestraSalud] {
        guard desde >= self.desde, hasta <= self.hasta, let todas = porTipo[tipo] else {
            return original.muestras(tipo, desde: desde, hasta: hasta)
        }
        // Ordenadas por inicio: búsqueda binaria del primer índice.
        var lo = 0, hi = todas.count
        while lo < hi { let mid = (lo + hi) / 2; if todas[mid].inicio < desde { lo = mid + 1 } else { hi = mid } }
        var res: [MuestraSalud] = []
        var i = lo
        while i < todas.count, todas[i].inicio < hasta { res.append(todas[i]); i += 1 }
        return res
    }
}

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
