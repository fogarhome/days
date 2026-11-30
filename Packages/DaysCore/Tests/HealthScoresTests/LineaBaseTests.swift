import Testing
import Foundation
@testable import HealthScores

// MARK: - Utilidades

private func calendarioUTC() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "UTC")!
    return cal
}

private func dia(_ cal: Calendar, _ anyo: Int, _ mes: Int, _ d: Int) -> Date {
    cal.date(from: DateComponents(year: anyo, month: mes, day: d))!
}

/// Genera una serie con `valor` para los `n` días anteriores a `ref` (sin incluir `ref`).
private func serieDias(
    _ cal: Calendar,
    ref: Date,
    n: Int,
    valor: Double
) -> [Date: Double] {
    var serie: [Date: Double] = [:]
    for offset in 1...n {
        let fecha = cal.date(byAdding: .day, value: -offset, to: ref)!
        serie[cal.startOfDay(for: fecha)] = valor
    }
    return serie
}

// MARK: - Tests

@Test func unaNocheRaraNoMueveLaBase() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 11, 30)

    // 59 días a 50
    var serie = serieDias(cal, ref: hoy, n: 59, valor: 50)
    // Uno de esos días cambia a 90 (noche rara), el primero de la ventana
    let diaRaro = cal.date(byAdding: .day, value: -30, to: hoy)!
    serie[cal.startOfDay(for: diaRaro)] = 90

    // Valor del día actual
    serie[hoy] = 52

    let resultado = lectura(.pulsoReposoSueno, dia: hoy, serie: serie,
                            excluidos: [], calendario: cal)

    guard case .lista(_, let lineaBase, _, _, _) = resultado else {
        Issue.record("Se esperaba .lista, se obtuvo \(resultado)")
        return
    }

    // La base debe moverse menos de 1 respecto a 50
    #expect(abs(lineaBase - 50) < 1)
}

@Test func calibracionPorDias() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 11, 30)

    // --- 1 día con dato → sinDato (menos de 2) ---
    var serie1 = serieDias(cal, ref: hoy, n: 1, valor: 50)
    serie1[hoy] = 50
    let r1 = lectura(.pulsoReposoSueno, dia: hoy, serie: serie1,
                     excluidos: [], calendario: cal)
    #expect(r1 == .sinDato)

    // --- 5 días con dato → calibrando ---
    var serie5 = serieDias(cal, ref: hoy, n: 5, valor: 50)
    serie5[hoy] = 50
    let r5 = lectura(.pulsoReposoSueno, dia: hoy, serie: serie5,
                     excluidos: [], calendario: cal)
    guard case .calibrando(_, let dias5) = r5 else {
        Issue.record("Se esperaba .calibrando con 5 días, se obtuvo \(r5)")
        return
    }
    #expect(dias5 == 5)

    // --- 20 días con dato → lista con confianza media ---
    var serie20 = serieDias(cal, ref: hoy, n: 20, valor: 50)
    serie20[hoy] = 50
    let r20 = lectura(.pulsoReposoSueno, dia: hoy, serie: serie20,
                      excluidos: [], calendario: cal)
    guard case .lista(_, _, _, _, let confianza20) = r20 else {
        Issue.record("Se esperaba .lista con 20 días, se obtuvo \(r20)")
        return
    }
    #expect(confianza20 == .media)

    // --- 40 días con dato → lista con confianza alta ---
    var serie40 = serieDias(cal, ref: hoy, n: 40, valor: 50)
    serie40[hoy] = 50
    let r40 = lectura(.pulsoReposoSueno, dia: hoy, serie: serie40,
                      excluidos: [], calendario: cal)
    guard case .lista(_, _, _, _, let confianza40) = r40 else {
        Issue.record("Se esperaba .lista con 40 días, se obtuvo \(r40)")
        return
    }
    #expect(confianza40 == .alta)
}

@Test func excluidosNoCuentan() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 11, 30)

    // 20 días con dato (suficiente para .lista)
    var serie = serieDias(cal, ref: hoy, n: 20, valor: 50)
    serie[hoy] = 50

    // Excluir 10 de ellos → quedan 10, que sigue siendo calibrando (< 14)
    var excluidos: Set<Date> = []
    for offset in 1...10 {
        let fecha = cal.date(byAdding: .day, value: -offset, to: hoy)!
        excluidos.insert(cal.startOfDay(for: fecha))
    }

    let resultado = lectura(.pulsoReposoSueno, dia: hoy, serie: serie,
                            excluidos: excluidos, calendario: cal)

    guard case .calibrando(_, let dias) = resultado else {
        Issue.record("Se esperaba .calibrando, se obtuvo \(resultado)")
        return
    }
    #expect(dias == 10)
}

@Test func huecoRecienteBajaLaConfianza() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 11, 30)

    // 40 días con dato → normalmente .alta
    var serie = serieDias(cal, ref: hoy, n: 40, valor: 50)
    serie[hoy] = 50

    // Quitar los 7 días anteriores a hoy (solo quedan 33 en la ventana lejana,
    // pero 0 en los 7 recientes → baja la confianza)
    for offset in 1...7 {
        let fecha = cal.date(byAdding: .day, value: -offset, to: hoy)!
        serie.removeValue(forKey: cal.startOfDay(for: fecha))
    }

    let resultado = lectura(.pulsoReposoSueno, dia: hoy, serie: serie,
                            excluidos: [], calendario: cal)

    guard case .lista(_, _, _, _, let confianza) = resultado else {
        Issue.record("Se esperaba .lista, se obtuvo \(resultado)")
        return
    }

    // 33 días ≥ 30 → alta, pero sin datos recientes → baja un nivel → media
    #expect(confianza == .media)
}

@Test func estadoPorEncimaYPorDebajo() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 11, 30)

    // 30 días todos a 50 → base 50, dispersión 0, banda [50, 50]
    var serie = serieDias(cal, ref: hoy, n: 30, valor: 50)

    // Valor por encima
    serie[hoy] = 55
    let arriba = lectura(.pulsoReposoSueno, dia: hoy, serie: serie,
                         excluidos: [], calendario: cal)
    guard case .lista(_, _, _, let estado1, _) = arriba else {
        Issue.record("Se esperaba .lista, se obtuvo \(arriba)")
        return
    }
    #expect(estado1 == .porEncima)

    // Valor por debajo
    serie[hoy] = 45
    let abajo = lectura(.pulsoReposoSueno, dia: hoy, serie: serie,
                        excluidos: [], calendario: cal)
    guard case .lista(_, _, _, let estado2, _) = abajo else {
        Issue.record("Se esperaba .lista, se obtuvo \(abajo)")
        return
    }
    #expect(estado2 == .porDebajo)

    // Valor normal (igual a la base)
    serie[hoy] = 50
    let normal = lectura(.pulsoReposoSueno, dia: hoy, serie: serie,
                         excluidos: [], calendario: cal)
    guard case .lista(_, _, _, let estado3, _) = normal else {
        Issue.record("Se esperaba .lista, se obtuvo \(normal)")
        return
    }
    #expect(estado3 == .normal)
}
