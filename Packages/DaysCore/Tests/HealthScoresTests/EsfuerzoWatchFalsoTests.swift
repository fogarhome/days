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

/// Genera esfuerzos con WatchFalso para un escenario dado.
private func generarEsfuerzos(
    tramos: [Tramo],
    semilla: UInt64,
    inicio: Date,
    cal: Calendar
) -> [EsfuerzoDia] {
    let escenario = Escenario(inicio: inicio, tramos: tramos)
    let watchFalso = WatchFalso(perfil: .generico, escenario: escenario,
                                semilla: semilla, calendario: cal)
    let total = totalDias(tramos)
    let hasta = cal.date(byAdding: .day, value: total, to: inicio)!
    return esfuerzosDia(watchFalso, desde: inicio, hasta: hasta, calendario: cal)
}

/// Media de esfuerzo total en el rango de offsets [desde, hasta).
private func mediaEsfuerzo(
    esfuerzos: [EsfuerzoDia],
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
        guard let e = esfuerzos.first(where: { cal.startOfDay(for: $0.dia) == dInicio }) else { continue }
        suma += Double(e.esfuerzo)
        cuenta += 1
    }
    guard cuenta > 0 else { return nil }
    return suma / Double(cuenta)
}

/// Media de esfuerzo activo en el rango de offsets [desde, hasta).
private func mediaActivo(
    esfuerzos: [EsfuerzoDia],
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
        guard let e = esfuerzos.first(where: { cal.startOfDay(for: $0.dia) == dInicio }) else { continue }
        suma += Double(e.activo)
        cuenta += 1
    }
    guard cuenta > 0 else { return nil }
    return suma / Double(cuenta)
}

// MARK: - Tests con Watch falso (solo relaciones)

private let cincoSemillas: [UInt64] = [1, 2, 3, 4, 5]

@Test(arguments: cincoSemillas)
// entrenoFuerte > normal > vacaciones en esfuerzo medio.
func esfuerzoMedioEntrenoFuerteMayorQueNormalMayorQueVacaciones(semilla: UInt64) {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)

    let esfFuerte = generarEsfuerzos(
        tramos: [.normal(dias: 14), .entrenoFuerte(dias: 14)],
        semilla: semilla, inicio: inicio, cal: cal)
    let esfNormal = generarEsfuerzos(
        tramos: [.normal(dias: 28)],
        semilla: semilla, inicio: inicio, cal: cal)
    let esfVacaciones = generarEsfuerzos(
        tramos: [.normal(dias: 14), .vacaciones(dias: 14)],
        semilla: semilla, inicio: inicio, cal: cal)

    guard let mediaFuerte = mediaEsfuerzo(esfuerzos: esfFuerte, desde: 14, hasta: 28,
                                           inicio: inicio, cal: cal),
          let mediaNormal = mediaEsfuerzo(esfuerzos: esfNormal, desde: 14, hasta: 28,
                                           inicio: inicio, cal: cal),
          let mediaVacaciones = mediaEsfuerzo(esfuerzos: esfVacaciones, desde: 14, hasta: 28,
                                               inicio: inicio, cal: cal)
    else {
        Issue.record("Semilla \(semilla): faltan datos de esfuerzo")
        return
    }

    #expect(mediaFuerte > mediaNormal,
            "Semilla \(semilla): entrenoFuerte (\(Int(mediaFuerte))) debería ser mayor que normal (\(Int(mediaNormal)))")
    #expect(mediaNormal > mediaVacaciones,
            "Semilla \(semilla): normal (\(Int(mediaNormal))) debería ser mayor que vacaciones (\(Int(mediaVacaciones)))")
}

@Test(arguments: cincoSemillas)
// En los días de enfermo, el esfuerzo activo medio es 0.
func enfermoActivoCero(semilla: UInt64) {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)

    let esfuerzos = generarEsfuerzos(
        tramos: [.normal(dias: 14), .enfermo(dias: 4)],
        semilla: semilla, inicio: inicio, cal: cal)

    // Buscar los 4 días de enfermo (offsets 14…17)
    var activosEnfermo: [Int] = []
    for offset in 14..<18 {
        let d = cal.date(byAdding: .day, value: offset, to: inicio)!
        let dInicio = cal.startOfDay(for: d)
        if let e = esfuerzos.first(where: { cal.startOfDay(for: $0.dia) == dInicio }) {
            activosEnfermo.append(e.activo)
        }
        // Si no hay dato (esfuerzoDia devolvió nil), activo = 0 implícito
    }

    // Todos los que tengan dato deberían tener activo 0 (no hay entrenos en enfermo)
    for activo in activosEnfermo {
        #expect(activo == 0,
                "Semilla \(semilla): esfuerzo activo en día enfermo debería ser 0, fue \(activo)")
    }
}

@Test(arguments: cincoSemillas)
// Los días con entreno tienen más esfuerzo que los días sin entreno del mismo escenario.
func diasConEntrenoMasEsfuerzo(semilla: UInt64) {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)

    let esfuerzos = generarEsfuerzos(
        tramos: [.normal(dias: 60)],
        semilla: semilla, inicio: inicio, cal: cal)

    // Separar días con y sin entreno (a partir del día 14 para datos estables)
    var sumaConEntreno = 0.0
    var cuentaConEntreno = 0
    var sumaSinEntreno = 0.0
    var cuentaSinEntreno = 0

    for offset in 14..<60 {
        let d = cal.date(byAdding: .day, value: offset, to: inicio)!
        let dInicio = cal.startOfDay(for: d)
        guard let e = esfuerzos.first(where: { cal.startOfDay(for: $0.dia) == dInicio }) else { continue }
        if !e.entrenos.isEmpty {
            sumaConEntreno += Double(e.esfuerzo)
            cuentaConEntreno += 1
        } else {
            sumaSinEntreno += Double(e.esfuerzo)
            cuentaSinEntreno += 1
        }
    }

    guard cuentaConEntreno > 0, cuentaSinEntreno > 0 else {
        Issue.record("Semilla \(semilla): no hay días con y sin entreno (con: \(cuentaConEntreno), sin: \(cuentaSinEntreno))")
        return
    }

    let mediaConEntreno = sumaConEntreno / Double(cuentaConEntreno)
    let mediaSinEntreno = sumaSinEntreno / Double(cuentaSinEntreno)

    #expect(mediaConEntreno > mediaSinEntreno,
            "Semilla \(semilla): con entreno (\(Int(mediaConEntreno))) debería ser mayor que sin entreno (\(Int(mediaSinEntreno)))")
}

@Test("esfuerzosDia da lo mismo que esfuerzoDia día a día")
func esfuerzosDiaIgualQueDiaADia() {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)
    let escenario = Escenario(inicio: inicio, tramos: [.normal(dias: 70), .entrenoFuerte(dias: 5), .enfermo(dias: 4)])
    let watch = WatchFalso(perfil: .generico, escenario: escenario, semilla: 2, calendario: cal)
    // Días 68 a 75: con historia previa y cruzando de normal a entreno fuerte y a enfermo
    let desde = cal.date(byAdding: .day, value: 68, to: inicio)!
    let hasta = cal.date(byAdding: .day, value: 76, to: inicio)!
    let rango = esfuerzosDia(watch, desde: desde, hasta: hasta, calendario: cal)
    var uno: [EsfuerzoDia] = []
    var d = desde
    while d < hasta {
        if let e = esfuerzoDia(dia: d, fuente: watch, calendario: cal) { uno.append(e) }
        d = cal.date(byAdding: .day, value: 1, to: d)!
    }
    #expect(rango == uno)
    #expect(!rango.isEmpty)
}
