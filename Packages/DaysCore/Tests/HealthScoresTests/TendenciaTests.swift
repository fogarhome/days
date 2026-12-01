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

// MARK: - Tests

@Test func subidaClaraSeDetecta() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 11, 30)

    var serie: [Date: Double] = [:]

    // Línea base: 60 días con variación natural (48–52) antes del tramo de 7 días.
    // Tramo: hoy a hoy-6 (7 días). Referencia base: hoy-7.
    // Ventana base: hoy-8 a hoy-67.
    for offset in 8...67 {
        let fecha = cal.date(byAdding: .day, value: -offset, to: hoy)!
        let valor = 50.0 + Double(offset % 5) - 2 // varía entre 48 y 52
        serie[cal.startOfDay(for: fecha)] = valor
    }

    // 7 días del tramo con valores claramente altos
    for offset in 0..<7 {
        let fecha = cal.date(byAdding: .day, value: -offset, to: hoy)!
        serie[cal.startOfDay(for: fecha)] = 70
    }

    let resultado = tendencia(serie, hasta: hoy, dias: 7, excluidos: [], calendario: cal)
    #expect(resultado == .sube)
}

@Test func ruidoDaSinCambioClaro() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 11, 30)

    var serie: [Date: Double] = [:]

    // Línea base con variación natural
    for offset in 8...67 {
        let fecha = cal.date(byAdding: .day, value: -offset, to: hoy)!
        let valor = 50.0 + Double(offset % 5) - 2
        serie[cal.startOfDay(for: fecha)] = valor
    }

    // 7 días del tramo con valores cercanos a la media (dentro del ruido)
    for offset in 0..<7 {
        let fecha = cal.date(byAdding: .day, value: -offset, to: hoy)!
        serie[cal.startOfDay(for: fecha)] = 50
    }

    let resultado = tendencia(serie, hasta: hoy, dias: 7, excluidos: [], calendario: cal)
    #expect(resultado == .sinCambioClaro)
}

@Test func pocosDatosDaNil() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 11, 30)

    var serie: [Date: Double] = [:]

    // Línea base suficiente
    for offset in 8...67 {
        let fecha = cal.date(byAdding: .day, value: -offset, to: hoy)!
        serie[cal.startOfDay(for: fecha)] = 50
    }

    // Solo 1 dato en el tramo de 7 días (necesita al menos max(2, 7/2) = 3)
    serie[hoy] = 70

    let resultado = tendencia(serie, hasta: hoy, dias: 7, excluidos: [], calendario: cal)
    #expect(resultado == nil)
}
