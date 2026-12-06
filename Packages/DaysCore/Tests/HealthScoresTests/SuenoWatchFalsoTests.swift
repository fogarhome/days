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

private func totalDias(_ tramos: [Tramo]) -> Int {
    tramos.reduce(0) { total, tramo in
        switch tramo {
        case .normal(let d), .pocoSueno(let d), .enfermo(let d),
             .entrenoFuerte(let d), .vacaciones(let d), .sinReloj(let d):
            return total + d
        }
    }
}

/// Genera noches del Watch falso para un escenario con tramos dados.
private func generarNoches(
    tramos: [Tramo],
    semilla: UInt64,
    inicio: Date,
    cal: Calendar
) -> [NocheSueno] {
    let escenario = Escenario(inicio: inicio, tramos: tramos)
    let watchFalso = WatchFalso(perfil: .generico, escenario: escenario,
                                semilla: semilla, calendario: cal)
    let total = totalDias(tramos)
    let hasta = cal.date(byAdding: .day, value: total, to: inicio)!
    return nochesSueno(watchFalso, desde: inicio, hasta: hasta, calendario: cal)
}

/// Media de la puntuación de sueño de las noches en el rango de offsets dado.
private func mediaPuntuaciones(
    noches: [NocheSueno],
    desde offsetDesde: Int,
    hasta offsetHasta: Int,
    inicio: Date,
    cal: Calendar
) -> Double? {
    var suma = 0.0
    var cuenta = 0
    for offset in offsetDesde..<offsetHasta {
        let d = cal.date(byAdding: .day, value: offset, to: inicio)!
        let dInicio = cal.startOfDay(for: d)
        guard let noche = noches.first(where: { cal.startOfDay(for: $0.dia) == dInicio }) else { continue }
        let ref = referenciaSueno(noches: noches, dia: noche.dia, calendario: cal)
        let p = puntuacionSueno(noche, referenciaHoras: ref.horas, referenciaProvisional: ref.provisional)
        suma += Double(p.puntuacion)
        cuenta += 1
    }
    guard cuenta > 0 else { return nil }
    return suma / Double(cuenta)
}

// MARK: - Tests con Watch falso (solo relaciones)

private let cincoSemillas: [UInt64] = [1, 2, 3, 4, 5]

@Test(arguments: cincoSemillas)
// Con datos inventados solo se prueban relaciones, no cifras exactas.
// En normal, como mucho 1 noche de cada 7 sale por debajo de 45.
func normalCasiNuncaBajoDe45(semilla: UInt64) {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)
    let noches = generarNoches(tramos: [.normal(dias: 60)], semilla: semilla,
                               inicio: inicio, cal: cal)

    var diasConDato = 0
    var diasBuenos = 0

    for offset in 14..<60 {
        let d = cal.date(byAdding: .day, value: offset, to: inicio)!
        let dInicio = cal.startOfDay(for: d)
        guard let noche = noches.first(where: { cal.startOfDay(for: $0.dia) == dInicio }) else { continue }
        let ref = referenciaSueno(noches: noches, dia: noche.dia, calendario: cal)
        let p = puntuacionSueno(noche, referenciaHoras: ref.horas, referenciaProvisional: ref.provisional)
        diasConDato += 1
        if p.puntuacion >= 45 { diasBuenos += 1 }
    }

    guard diasConDato > 0 else {
        Issue.record("Semilla \(semilla): ningún día con noche entre los días 15-60")
        return
    }

    let porcentaje = Double(diasBuenos) / Double(diasConDato)
    #expect(porcentaje >= 6.0 / 7.0,
            "Semilla \(semilla): solo \(diasBuenos)/\(diasConDato) (\(Int(porcentaje * 100))%) con ≥45")
}

@Test(arguments: cincoSemillas)
func pocoSuenoBajaPuntuacion(semilla: UInt64) {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)
    let noches = generarNoches(tramos: [.normal(dias: 40), .pocoSueno(dias: 7)],
                               semilla: semilla, inicio: inicio, cal: cal)

    guard let mediaNormal = mediaPuntuaciones(noches: noches, desde: 14, hasta: 40,
                                              inicio: inicio, cal: cal),
          let mediaPocoSueno = mediaPuntuaciones(noches: noches, desde: 40, hasta: 47,
                                                 inicio: inicio, cal: cal)
    else {
        Issue.record("Semilla \(semilla): faltan datos")
        return
    }

    #expect(mediaPocoSueno < mediaNormal,
            "Semilla \(semilla): poco sueño (\(Int(mediaPocoSueno))) debería ser menor que normal (\(Int(mediaNormal)))")
}

@Test(arguments: cincoSemillas)
func enfermoBajaPuntuacion(semilla: UInt64) {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)
    let noches = generarNoches(tramos: [.normal(dias: 40), .enfermo(dias: 7)],
                               semilla: semilla, inicio: inicio, cal: cal)

    guard let mediaNormal = mediaPuntuaciones(noches: noches, desde: 14, hasta: 40,
                                              inicio: inicio, cal: cal),
          let mediaEnfermo = mediaPuntuaciones(noches: noches, desde: 40, hasta: 47,
                                               inicio: inicio, cal: cal)
    else {
        Issue.record("Semilla \(semilla): faltan datos")
        return
    }

    #expect(mediaEnfermo < mediaNormal,
            "Semilla \(semilla): enfermo (\(Int(mediaEnfermo))) debería ser menor que normal (\(Int(mediaNormal)))")
}

@Test(arguments: cincoSemillas)
func regularidadVacacionesNoMejorQueNormal(semilla: UInt64) {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)

    let nochesNormal = generarNoches(tramos: [.normal(dias: 30)],
                                     semilla: semilla, inicio: inicio, cal: cal)
    let nochesVacaciones = generarNoches(tramos: [.vacaciones(dias: 30)],
                                         semilla: semilla, inicio: inicio, cal: cal)

    let ultimoDia = cal.date(byAdding: .day, value: 29, to: inicio)!

    let regNormal = regularidad(noches: nochesNormal, dia: ultimoDia, calendario: cal)
    let regVacaciones = regularidad(noches: nochesVacaciones, dia: ultimoDia, calendario: cal)

    guard let rn = regNormal, let rv = regVacaciones else {
        Issue.record("Semilla \(semilla): regularidad nil (normal: \(String(describing: regNormal)), vacaciones: \(String(describing: regVacaciones)))")
        return
    }

    // Orden: muyRegular (0, mejor) < regular (1) < variable (2, peor)
    let orden: (Regularidad) -> Int = { r in
        switch r {
        case .muyRegular: 0
        case .regular: 1
        case .variable: 2
        }
    }

    #expect(orden(rv) >= orden(rn),
            "Semilla \(semilla): vacaciones (\(rv)) no debería ser mejor que normal (\(rn))")
}
