import Foundation

// MARK: - Tipos públicos

/// Las seis señales que componen la puntuación de Recuperación.
public enum SenalRecuperacion: String, Sendable, CaseIterable {
    case vfc, pulsoReposo, sueno, respiracion, temperatura, saturacion

    /// Peso de la señal en la suma ponderada.
    public var peso: Double {
        switch self {
        case .vfc:          return 0.35
        case .pulsoReposo:  return 0.25
        case .sueno:        return 0.20
        case .respiracion:  return 0.10
        case .temperatura:  return 0.05
        case .saturacion:   return 0.05
        }
    }

    /// La métrica principal de esta señal (sin fallback).
    var metricaPrincipal: MetricaDiaria {
        switch self {
        case .vfc:          return .rmssdSueno
        case .pulsoReposo:  return .pulsoReposoSueno
        case .sueno:        return .duracionSueno
        case .respiracion:  return .respiracionSueno
        case .temperatura:  return .temperaturaMuneca
        case .saturacion:   return .spo2Sueno
        }
    }
}

/// Aporte de una señal al cálculo de la Recuperación.
public struct AporteRecuperacion: Sendable, Equatable {
    public let senal: SenalRecuperacion
    /// La métrica que se usó (en la VFC puede ser RMSSD o SDNN).
    public let metrica: MetricaDiaria
    public let lectura: Lectura
    /// nil si la lectura no está `.lista` o la banda mide 0.
    public let aporte: Double?

    public init(senal: SenalRecuperacion, metrica: MetricaDiaria,
                lectura: Lectura, aporte: Double?) {
        self.senal = senal
        self.metrica = metrica
        self.lectura = lectura
        self.aporte = aporte
    }
}

/// Resultado de la puntuación de Recuperación para un día.
public enum Recuperacion: Sendable, Equatable {
    case sinDato
    case calibrando(faltan: Int)
    case lista(puntuacion: Int, confianza: Confianza, aportes: [AporteRecuperacion])
}

/// Nivel cualitativo de la puntuación de Recuperación.
public enum NivelRecuperacion: Sendable, Equatable {
    case muyBien, bien, justo, suave
}

// MARK: - Funciones públicas

/// Devuelve el nivel cualitativo de una puntuación de Recuperación.
public func nivel(puntuacion: Int) -> NivelRecuperacion {
    switch puntuacion {
    case 85...100: return .muyBien
    case 60...84:  return .bien
    case 45...59:  return .justo
    default:       return .suave
    }
}

/// Calcula la Recuperación de un día a partir de los resúmenes diarios.
///
/// Los días con `sinReloj` se excluyen de las líneas base.
/// La VFC usa `rmssdSueno` si su lectura está `.lista`; si no, `sdnnSueno`.
public func recuperacion(
    dia: Date,
    resumenes: [ResumenDiario],
    calendario: Calendar
) -> Recuperacion {
    recuperacion(dia: dia, series: construirSeries(resumenes: resumenes, calendario: calendario), calendario: calendario)
}

/// Con las series ya construidas: quien puntúa muchos días las construye una vez.
func recuperacion(dia: Date, series datos: SeriesDiarias, calendario: Calendar) -> Recuperacion {
    let diaInicio = calendario.startOfDay(for: dia)
    let (series, excluidos) = datos

    // Obtener las lecturas de las seis señales
    let aportes = lecturasDeLasSeisSeñales(
        dia: diaInicio, series: series, excluidos: excluidos,
        anteriores: diasAnteriores(a: diaInicio, calendario: calendario)
    )

    // ¿El resumen de hoy tiene valor de VFC o de pulso?
    let vfcTieneValor = (series[.rmssdSueno]?[diaInicio] != nil)
                     || (series[.sdnnSueno]?[diaInicio] != nil)
    let pulsoTieneValor = series[.pulsoReposoSueno]?[diaInicio] != nil

    if !vfcTieneValor && !pulsoTieneValor {
        return .sinDato
    }

    // ¿Alguna de las dos clave tiene lectura .lista?
    let aporteVFC = aportes.first { $0.senal == .vfc }!
    let aportePulso = aportes.first { $0.senal == .pulsoReposo }!
    let vfcLista = esLecturaLista(aporteVFC.lectura)
    let pulsoLista = esLecturaLista(aportePulso.lectura)

    if !vfcLista && !pulsoLista {
        // Calibrando: faltan = 14 - max(días anteriores con dato de VFC, de pulso)
        let diasVFC = diasAnterioresConDato(
            metricasVFC, dia: diaInicio, series: series,
            excluidos: excluidos, calendario: calendario)
        let diasPulso = diasAnterioresConDato(
            [.pulsoReposoSueno], dia: diaInicio, series: series,
            excluidos: excluidos, calendario: calendario)
        let maxDias = max(diasVFC, diasPulso)
        let faltan = max(1, 14 - maxDias)
        return .calibrando(faltan: faltan)
    }

    let puntuacion = puntuacion(aportes: aportes)

    // Confianza: la más baja entre VFC y pulso que estén .lista
    let confianza = confianzaMinima(vfc: aporteVFC.lectura, pulso: aportePulso.lectura)

    return .lista(puntuacion: puntuacion, confianza: confianza, aportes: aportes)
}

/// La puntuación con todas las señales en su valor de siempre.
public let partidaRecuperacion = 70

/// La puntuación sin redondear y lo que pone o quita cada señal que cuenta: suman la diferencia con la de partida.
private func desglose(_ aportes: [AporteRecuperacion]) -> (total: Double, partes: [(senal: SenalRecuperacion, puntos: Double)]) {
    let partida = Double(partidaRecuperacion)
    let conDato = aportes.compactMap { ap in ap.aporte.map { (senal: ap.senal, peso: ap.senal.peso, valor: $0) } }
    let pesos = conDato.map(\.peso).reduce(0, +)
    guard pesos > 0 else { return (partida, []) }
    let d = conDato.map { $0.peso * $0.valor }.reduce(0, +) / pesos
    // Subir y bajar tienen pendientes distintas: manda el signo del conjunto, y se topa en 100 y en 1.
    let tope = d >= 0 ? 1.8 : 3.0
    let porUnidad = (d >= 0 ? 100 - partida : partida - 1) / tope
    let recorte = abs(d) > tope ? tope / abs(d) : 1
    let partes = conDato.map { (senal: $0.senal, puntos: $0.peso * $0.valor / pesos * porUnidad * recorte) }
    return (partida + d * recorte * porUnidad, partes)
}

func puntuacion(aportes: [AporteRecuperacion]) -> Int {
    min(100, max(1, Int(desglose(aportes).total.rounded())))
}

/// Puntos enteros que pone o quita cada señal. Con `partidaRecuperacion` suman justo la puntuación.
/// Las señales que no cuentan hoy no salen.
public func puntosPorSenal(aportes: [AporteRecuperacion]) -> [SenalRecuperacion: Int] {
    let partes = desglose(aportes).partes
    var puntos = Dictionary(uniqueKeysWithValues: partes.map { ($0.senal, Int($0.puntos.rounded(.down))) })
    // Lo que falta por redondear va a las señales que más cerca estaban del punto siguiente.
    let faltan = puntuacion(aportes: aportes) - partidaRecuperacion - puntos.values.reduce(0, +)
    let porResto = partes.map { ($0.senal, $0.puntos - $0.puntos.rounded(.down)) }.sorted { $0.1 > $1.1 }
    for (senal, _) in porResto.prefix(max(0, faltan)) { puntos[senal, default: 0] += 1 }
    return puntos
}

// MARK: - Privado

typealias SeriesDiarias = (series: [MetricaDiaria: [Date: Double]], excluidos: Set<Date>)

/// Construye las series [Date: Double] por métrica y el conjunto de días excluidos.
func construirSeries(resumenes: [ResumenDiario], calendario: Calendar) -> SeriesDiarias {
    var series: [MetricaDiaria: [Date: Double]] = [:]
    var excluidos: Set<Date> = []

    for r in resumenes {
        let d = calendario.startOfDay(for: r.dia)
        if r.sinReloj {
            excluidos.insert(d)
        }
        for (metrica, valor) in r.valores {
            series[metrica, default: [:]][d] = valor
        }
    }

    return (series, excluidos)
}

/// Obtiene la lectura de cada señal, resolviendo el fallback de la VFC.
private func lecturasDeLasSeisSeñales(
    dia: Date,
    series: [MetricaDiaria: [Date: Double]],
    excluidos: Set<Date>,
    anteriores: [Date]
) -> [AporteRecuperacion] {
    SenalRecuperacion.allCases.map { senal in
        let (metrica, lect) = lecturaDeSenal(
            senal, dia: dia, series: series, excluidos: excluidos, anteriores: anteriores
        )
        let aporte = calcularAporte(senal: senal, lectura: lect)
        return AporteRecuperacion(senal: senal, metrica: metrica, lectura: lect, aporte: aporte)
    }
}

/// Obtiene la lectura y la métrica usada para una señal.
/// En la VFC: usa RMSSD si su lectura está `.lista`; si no, SDNN.
private func lecturaDeSenal(
    _ senal: SenalRecuperacion,
    dia: Date,
    series: [MetricaDiaria: [Date: Double]],
    excluidos: Set<Date>,
    anteriores: [Date]
) -> (MetricaDiaria, Lectura) {
    if senal == .vfc {
        let serieRMSSD = series[.rmssdSueno] ?? [:]
        let lectRMSSD = lectura(.rmssdSueno, dia: dia, serie: serieRMSSD,
                                excluidos: excluidos, anteriores: anteriores)
        if esLecturaLista(lectRMSSD) {
            return (.rmssdSueno, lectRMSSD)
        }
        let serieSDNN = series[.sdnnSueno] ?? [:]
        let lectSDNN = lectura(.sdnnSueno, dia: dia, serie: serieSDNN,
                               excluidos: excluidos, anteriores: anteriores)
        return (.sdnnSueno, lectSDNN)
    }

    let metrica = senal.metricaPrincipal
    let serie = series[metrica] ?? [:]
    let lect = lectura(metrica, dia: dia, serie: serie,
                       excluidos: excluidos, anteriores: anteriores)
    return (metrica, lect)
}

/// Calcula el aporte numérico de una señal. nil si la lectura no está `.lista` o la banda mide 0.
private func calcularAporte(senal: SenalRecuperacion, lectura lect: Lectura) -> Double? {
    guard case .lista(let valor, let lineaBase, let banda, _, _) = lect else { return nil }

    let anchura = banda.upperBound - banda.lowerBound
    guard anchura > 0 else { return nil }

    let mediaAnchura = anchura / 2.0
    let z = (valor - lineaBase) / mediaAnchura

    let aSinAcotar: Double
    switch senal {
    case .vfc:
        aSinAcotar = z
    case .pulsoReposo:
        aSinAcotar = -z
    case .sueno, .saturacion:
        aSinAcotar = min(0, z + 1)
    case .respiracion:
        aSinAcotar = min(0, 1 - z)
    case .temperatura:
        aSinAcotar = -max(0, abs(z) - 1)
    }

    return min(3, max(-3, aSinAcotar))
}

/// Las dos métricas que pueden ser la VFC.
private let metricasVFC: [MetricaDiaria] = [.rmssdSueno, .sdnnSueno]

private func esLecturaLista(_ lect: Lectura) -> Bool {
    if case .lista = lect { return true }
    return false
}

/// Días anteriores con dato de cualquiera de las `metricas` indicadas,
/// en la ventana de 60 días, excluyendo días con `sinReloj`.
private func diasAnterioresConDato(
    _ metricas: [MetricaDiaria],
    dia: Date,
    series: [MetricaDiaria: [Date: Double]],
    excluidos: Set<Date>,
    calendario: Calendar
) -> Int {
    var cuenta = 0
    for offset in 1...60 {
        guard let fecha = calendario.date(byAdding: .day, value: -offset, to: dia) else { continue }
        let inicio = calendario.startOfDay(for: fecha)
        if excluidos.contains(inicio) { continue }
        for m in metricas {
            if series[m]?[inicio] != nil {
                cuenta += 1
                break
            }
        }
    }
    return cuenta
}

/// Confianza mínima entre las lecturas `.lista` de VFC y pulso.
private func confianzaMinima(vfc: Lectura, pulso: Lectura) -> Confianza {
    var confianzas: [Confianza] = []
    if case .lista(_, _, _, _, let c) = vfc { confianzas.append(c) }
    if case .lista(_, _, _, _, let c) = pulso { confianzas.append(c) }
    return confianzas.min() ?? .baja
}
