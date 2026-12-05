import Testing
import Foundation
@testable import HealthScores
import WatchFalso

// MARK: - Utilidades

private func calendarioUTC() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "UTC")!
    return cal
}

private func dia(_ cal: Calendar, _ anyo: Int, _ mes: Int, _ d: Int) -> Date {
    cal.date(from: DateComponents(year: anyo, month: mes, day: d))!
}

/// Genera resúmenes con días anteriores a `hoy` con valores que alternan
/// `base ± spread`, de modo que la línea base salga `base`.
private func resumenesConLineaBase(
    cal: Calendar,
    hoy: Date,
    base: [MetricaDiaria: Double],
    spread: [MetricaDiaria: Double] = [:],
    valoresHoy: [MetricaDiaria: Double]? = nil,
    sinRelojHoy: Bool = false,
    diasAnteriores: Int = 30
) -> [ResumenDiario] {
    var resumenes: [ResumenDiario] = []
    for offset in 1...diasAnteriores {
        let fecha = cal.date(byAdding: .day, value: -offset, to: hoy)!
        let d = cal.startOfDay(for: fecha)
        var valores: [MetricaDiaria: Double] = [:]
        for (metrica, b) in base {
            let s = spread[metrica] ?? 2.0
            valores[metrica] = offset % 2 == 1 ? b + s : b - s
        }
        resumenes.append(ResumenDiario(dia: d, valores: valores, sinReloj: false))
    }
    if !sinRelojHoy {
        let valHoy = valoresHoy ?? base
        resumenes.append(ResumenDiario(dia: hoy, valores: valHoy, sinReloj: false))
    } else {
        resumenes.append(ResumenDiario(dia: hoy, valores: [:], sinReloj: true))
    }
    return resumenes
}

private let baseCompleta: [MetricaDiaria: Double] = [
    .sdnnSueno: 50,
    .pulsoReposoSueno: 55,
    .duracionSueno: 7,
    .respiracionSueno: 15,
    .temperaturaMuneca: 36.5,
    .spo2Sueno: 96,
]

private let spreadUniforme: [MetricaDiaria: Double] = [
    .sdnnSueno: 2,
    .pulsoReposoSueno: 2,
    .duracionSueno: 0.5,
    .respiracionSueno: 1,
    .temperaturaMuneca: 0.3,
    .spo2Sueno: 1,
]

private func totalDias(_ tramos: [Tramo]) -> Int {
    tramos.reduce(0) { total, tramo in
        switch tramo {
        case .normal(let d), .pocoSueno(let d), .enfermo(let d),
             .entrenoFuerte(let d), .vacaciones(let d), .sinReloj(let d):
            return total + d
        }
    }
}

/// Genera resúmenes del Watch falso para un escenario con tramos dados.
private func generarResumenes(
    tramos: [Tramo],
    semilla: UInt64,
    inicio: Date,
    cal: Calendar
) -> [ResumenDiario] {
    let escenario = Escenario(inicio: inicio, tramos: tramos)
    let watchFalso = WatchFalso(perfil: .generico, escenario: escenario,
                                semilla: semilla, calendario: cal)
    let total = totalDias(tramos)
    let hasta = cal.date(byAdding: .day, value: total, to: inicio)!
    return resumenesDiarios(watchFalso, desde: inicio, hasta: hasta, calendario: cal)
}

// MARK: - Tests de motivoSinDato

@Test func motivoSinReloj() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // Día sin resumen → sinReloj
    let ayer = cal.date(byAdding: .day, value: -1, to: hoy)!
    let resumenesSinDia = resumenesConLineaBase(
        cal: cal, hoy: ayer, base: baseCompleta, spread: spreadUniforme
    )
    let m1 = motivoSinDato(.sdnnSueno, dia: hoy, resumenes: resumenesSinDia, calendario: cal)
    #expect(m1 == .sinReloj, "Sin resumen del día debería ser sinReloj")

    // Día con sinReloj → sinReloj
    let resumenes = resumenesConLineaBase(
        cal: cal, hoy: hoy, base: baseCompleta, spread: spreadUniforme, sinRelojHoy: true
    )
    let m2 = motivoSinDato(.sdnnSueno, dia: hoy, resumenes: resumenes, calendario: cal)
    #expect(m2 == .sinReloj, "Día con sinReloj debería ser sinReloj")
}

@Test func motivoSinLecturas() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // Día con reloj pero sin la métrica que preguntamos
    var valoresSinTemp = baseCompleta
    valoresSinTemp.removeValue(forKey: .temperaturaMuneca)
    let resumenes = resumenesConLineaBase(
        cal: cal, hoy: hoy, base: baseCompleta, spread: spreadUniforme,
        valoresHoy: valoresSinTemp
    )

    let m = motivoSinDato(.temperaturaMuneca, dia: hoy, resumenes: resumenes, calendario: cal)
    #expect(m == .sinLecturas, "Métrica sin valor debería ser sinLecturas")
}

@Test func motivoCalibrando() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // Solo 5 días anteriores → calibrando(faltan: 9)
    let resumenes = resumenesConLineaBase(
        cal: cal, hoy: hoy, base: baseCompleta, spread: spreadUniforme,
        diasAnteriores: 5
    )
    let m = motivoSinDato(.sdnnSueno, dia: hoy, resumenes: resumenes, calendario: cal)
    #expect(m == .calibrando(faltan: 9),
            "Con 5 días anteriores, faltan debería ser 9, se obtuvo \(String(describing: m))")
}

@Test func motivoNilConLecturaLista() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    let resumenes = resumenesConLineaBase(
        cal: cal, hoy: hoy, base: baseCompleta, spread: spreadUniforme
    )
    let m = motivoSinDato(.sdnnSueno, dia: hoy, resumenes: resumenes, calendario: cal)
    #expect(m == nil, "Con lectura lista, motivoSinDato debería ser nil")
}

@Test func resumenesVaciosNoSeCaen() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    let p = puntuacionesDeRecuperacion(
        resumenes: [], desde: hoy, hasta: hoy, calendario: cal
    )
    #expect(p.isEmpty, "Sin resúmenes, no debería haber puntuaciones")

    let m = motivoSinDato(.sdnnSueno, dia: hoy, resumenes: [], calendario: cal)
    #expect(m == .sinReloj, "Sin resúmenes, motivoSinDato debería ser sinReloj")
}

@Test func cambioDeHoraNoDuplicaNiPierdeDias() {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Madrid")!

    let desde = dia(cal, 2026, 3, 1)
    let hasta = dia(cal, 2026, 4, 15)

    // Resúmenes desde enero para tener línea base lista
    let inicioResumenes = dia(cal, 2026, 1, 1)
    var resumenes: [ResumenDiario] = []
    var d = inicioResumenes
    while d <= hasta {
        let offsetDias = cal.dateComponents([.day], from: inicioResumenes, to: d).day ?? 0
        var valores: [MetricaDiaria: Double] = [:]
        for (metrica, b) in baseCompleta {
            let s = spreadUniforme[metrica] ?? 2.0
            valores[metrica] = offsetDias % 2 == 0 ? b + s : b - s
        }
        resumenes.append(ResumenDiario(dia: d, valores: valores, sinReloj: false))
        guard let sig = cal.date(byAdding: .day, value: 1, to: d) else { break }
        d = cal.startOfDay(for: sig)
    }

    let puntuaciones = puntuacionesDeRecuperacion(
        resumenes: resumenes, desde: desde, hasta: hasta, calendario: cal
    )

    // Del 1 de marzo al 15 de abril: 31 + 15 = 46 días
    let diasEsperados = cal.dateComponents([.day], from: desde, to: hasta).day! + 1
    #expect(puntuaciones.count == diasEsperados,
            "Esperados \(diasEsperados) días, obtenidos \(puntuaciones.count)")

    // Verificar que cada día está presente
    var dVerif = desde
    while dVerif <= hasta {
        let inicio = cal.startOfDay(for: dVerif)
        #expect(puntuaciones[inicio] != nil, "Falta el día \(inicio)")
        guard let sig = cal.date(byAdding: .day, value: 1, to: dVerif) else { break }
        dVerif = cal.startOfDay(for: sig)
    }
}

// MARK: - Tests con Watch falso

private let diezSemillas: [UInt64] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]

@Test(arguments: diezSemillas)
// Con datos inventados solo se prueban relaciones, no cifras exactas: el corte
// fino de «Bien» se calibra con los datos reales de Sito (capa 5, Fase 4).
// Lo que sí se exige: en una semana normal casi nunca sale «Suave» (< 45).
func semanaNormalCasiNuncaSaleSuave(semilla: UInt64) {
    let cal = calendarioUTC()
    let tramos: [Tramo] = [.normal(dias: 60)]
    let inicio = dia(cal, 2026, 1, 1)
    let resumenes = generarResumenes(tramos: tramos, semilla: semilla, inicio: inicio, cal: cal)

    var diasConDato = 0
    var diasBuenos = 0

    // Días 15 a 60 (offsets 14 a 59)
    for offset in 14..<60 {
        let d = cal.date(byAdding: .day, value: offset, to: inicio)!
        let r = recuperacion(dia: d, resumenes: resumenes, calendario: cal)
        if case .lista(let p, _, _) = r {
            diasConDato += 1
            if p >= 45 { diasBuenos += 1 }
        }
    }

    guard diasConDato > 0 else {
        Issue.record("Semilla \(semilla): ningún día con .lista entre los días 15-60")
        return
    }

    let porcentaje = Double(diasBuenos) / Double(diasConDato)
    #expect(porcentaje >= 0.85, // como mucho ~1 día de cada 7: alguna noche mala entra en lo normal
            "Semilla \(semilla): solo \(diasBuenos)/\(diasConDato) (\(Int(porcentaje * 100))%) con ≥45")
}

@Test(arguments: diezSemillas)
func enfermoBajaLaRecuperacion(semilla: UInt64) {
    let cal = calendarioUTC()
    let tramos: [Tramo] = [.normal(dias: 40), .enfermo(dias: 4)]
    let inicio = dia(cal, 2026, 1, 1)
    let resumenes = generarResumenes(tramos: tramos, semilla: semilla, inicio: inicio, cal: cal)

    // Media de días normales 15-40 (offsets 14 a 39)
    var sumaNormal = 0.0
    var cuentaNormal = 0
    for offset in 14..<40 {
        let d = cal.date(byAdding: .day, value: offset, to: inicio)!
        let r = recuperacion(dia: d, resumenes: resumenes, calendario: cal)
        if case .lista(let p, _, _) = r {
            sumaNormal += Double(p)
            cuentaNormal += 1
        }
    }

    // Media de los 4 días de enfermo (offsets 40 a 43)
    var sumaEnfermo = 0.0
    var cuentaEnfermo = 0
    for offset in 40..<44 {
        let d = cal.date(byAdding: .day, value: offset, to: inicio)!
        let r = recuperacion(dia: d, resumenes: resumenes, calendario: cal)
        if case .lista(let p, _, _) = r {
            sumaEnfermo += Double(p)
            cuentaEnfermo += 1
        }
    }

    guard cuentaNormal > 0, cuentaEnfermo > 0 else {
        Issue.record("Semilla \(semilla): faltan datos (normal: \(cuentaNormal), enfermo: \(cuentaEnfermo))")
        return
    }

    let mediaNormal = sumaNormal / Double(cuentaNormal)
    let mediaEnfermo = sumaEnfermo / Double(cuentaEnfermo)
    let diferencia = mediaNormal - mediaEnfermo

    #expect(diferencia >= 10,
            "Semilla \(semilla): enfermo (\(Int(mediaEnfermo))) debería ser ≥10 menos que normal (\(Int(mediaNormal))), diferencia = \(Int(diferencia))")
}

@Test(arguments: diezSemillas)
func pocoSuenoBajaLaRecuperacion(semilla: UInt64) {
    let cal = calendarioUTC()
    let tramos: [Tramo] = [.normal(dias: 40), .pocoSueno(dias: 5)]
    let inicio = dia(cal, 2026, 1, 1)
    let resumenes = generarResumenes(tramos: tramos, semilla: semilla, inicio: inicio, cal: cal)

    // Media de días normales 15-40 (offsets 14 a 39)
    var sumaNormal = 0.0
    var cuentaNormal = 0
    for offset in 14..<40 {
        let d = cal.date(byAdding: .day, value: offset, to: inicio)!
        let r = recuperacion(dia: d, resumenes: resumenes, calendario: cal)
        if case .lista(let p, _, _) = r {
            sumaNormal += Double(p)
            cuentaNormal += 1
        }
    }

    // Media de los 5 días de poco sueño (offsets 40 a 44)
    var sumaPocoSueno = 0.0
    var cuentaPocoSueno = 0
    for offset in 40..<45 {
        let d = cal.date(byAdding: .day, value: offset, to: inicio)!
        let r = recuperacion(dia: d, resumenes: resumenes, calendario: cal)
        if case .lista(let p, _, _) = r {
            sumaPocoSueno += Double(p)
            cuentaPocoSueno += 1
        }
    }

    guard cuentaNormal > 0, cuentaPocoSueno > 0 else {
        Issue.record("Semilla \(semilla): faltan datos")
        return
    }

    let mediaNormal = sumaNormal / Double(cuentaNormal)
    let mediaPocoSueno = sumaPocoSueno / Double(cuentaPocoSueno)
    let diferencia = mediaNormal - mediaPocoSueno

    #expect(diferencia >= 5,
            "Semilla \(semilla): poco sueño (\(Int(mediaPocoSueno))) debería ser ≥5 menos que normal (\(Int(mediaNormal))), diferencia = \(Int(diferencia))")
}

@Test(arguments: diezSemillas)
func relojOlvidadoEsSinDato(semilla: UInt64) {
    let cal = calendarioUTC()
    let tramos: [Tramo] = [.normal(dias: 30), .sinReloj(dias: 3)]
    let inicio = dia(cal, 2026, 1, 1)
    let resumenes = generarResumenes(tramos: tramos, semilla: semilla, inicio: inicio, cal: cal)

    // Los 3 últimos días (offsets 30, 31, 32) deberían ser sinDato
    for offset in 30..<33 {
        let d = cal.date(byAdding: .day, value: offset, to: inicio)!
        let r = recuperacion(dia: d, resumenes: resumenes, calendario: cal)
        #expect(r == .sinDato,
                "Semilla \(semilla), día \(offset + 1): esperaba sinDato, obtuvo \(r)")

        let m = motivoSinDato(.sdnnSueno, dia: d, resumenes: resumenes, calendario: cal)
        #expect(m == .sinReloj,
                "Semilla \(semilla), día \(offset + 1): esperaba sinReloj, obtuvo \(String(describing: m))")
    }
}
