import Testing
import Foundation
@testable import HealthScores

// MARK: - Utilidades

private func calendarioUTC() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "UTC")!
    return cal
}

private func fecha(
    _ cal: Calendar,
    _ anyo: Int, _ mes: Int, _ dia: Int,
    _ hora: Int = 0, _ minuto: Int = 0
) -> Date {
    cal.date(from: DateComponents(year: anyo, month: mes, day: dia, hour: hora, minute: minuto))!
}

/// Crea una NocheSueno a mano con horarios explícitos.
private func nocheManual(
    cal: Calendar,
    dia: Date,
    minutosDormido: Double,
    acostarse: Date? = nil,
    despertar: Date? = nil
) -> NocheSueno {
    let inicio = acostarse ?? dia.addingTimeInterval(-minutosDormido * 60)
    let fin = despertar ?? dia

    return NocheSueno(
        dia: cal.startOfDay(for: dia),
        enCama: DateInterval(start: inicio, end: fin),
        tramos: [],
        minutosDormido: minutosDormido,
        minutosProfundo: nil,
        minutosREM: nil,
        despertares: 0,
        pulsoDormido: nil,
        pulsoVigilia: nil,
        acostarse: inicio,
        despertar: fin
    )
}

// MARK: - Tests de semanaSueno

@Test func semanaNilConMenosDe3Noches() {
    let cal = calendarioUTC()
    let hoy = fecha(cal, 2026, 3, 15)

    let noches = [
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 14), minutosDormido: 420),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 13), minutosDormido: 450),
    ]

    let resultado = semanaSueno(noches: noches, dia: hoy, referenciaHoras: 8, calendario: cal)
    #expect(resultado == nil, "Con solo 2 noches debería ser nil")
}

@Test func semanaConHuecosNoNegativa() {
    let cal = calendarioUTC()
    let hoy = fecha(cal, 2026, 3, 15)

    // 4 noches en 7 días, con huecos (reloj olvidado algunos días)
    let noches = [
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 15), minutosDormido: 420),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 13), minutosDormido: 390),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 11), minutosDormido: 480),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 10), minutosDormido: 450),
    ]

    let resultado = semanaSueno(noches: noches, dia: hoy, referenciaHoras: 8, calendario: cal)
    #expect(resultado != nil)
    #expect(resultado!.minimoHoras >= 0, "El mínimo no puede ser negativo")
    #expect(resultado!.maximoHoras >= resultado!.minimoHoras, "El máximo no puede ser menor que el mínimo")
    #expect(resultado!.mediaHoras >= 0, "La media no puede ser negativa")
}

@Test func frenteParecido() {
    let cal = calendarioUTC()
    let hoy = fecha(cal, 2026, 3, 15)

    // Media de 8 h con referencia 8 h → parecido (dentro de ±30 min)
    let noches = (0..<7).map { i in
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 15 - i), minutosDormido: 480)
    }

    let resultado = semanaSueno(noches: noches, dia: hoy, referenciaHoras: 8, calendario: cal)!
    #expect(resultado.frente == .parecido)
}

@Test func frenteMenos() {
    let cal = calendarioUTC()
    let hoy = fecha(cal, 2026, 3, 15)

    // Media de 6 h con referencia 8 h → menos (diferencia > 30 min)
    let noches = (0..<7).map { i in
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 15 - i), minutosDormido: 360)
    }

    let resultado = semanaSueno(noches: noches, dia: hoy, referenciaHoras: 8, calendario: cal)!
    #expect(resultado.frente == .menos)
}

@Test func frenteMas() {
    let cal = calendarioUTC()
    let hoy = fecha(cal, 2026, 3, 15)

    // Media de 9,5 h con referencia 8 h → mas (diferencia > 30 min)
    let noches = (0..<7).map { i in
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 15 - i), minutosDormido: 570)
    }

    let resultado = semanaSueno(noches: noches, dia: hoy, referenciaHoras: 8, calendario: cal)!
    #expect(resultado.frente == .mas)
}

@Test func semanaSoloUsaUltimos7Dias() {
    let cal = calendarioUTC()
    let hoy = fecha(cal, 2026, 3, 15)

    // 3 noches dentro de la semana + 2 fuera (hace 8 y 9 días)
    let noches = [
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 15), minutosDormido: 420),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 12), minutosDormido: 420),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 9), minutosDormido: 420),
        // Estas no deberían contar
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 7), minutosDormido: 120),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 6), minutosDormido: 120),
    ]

    let resultado = semanaSueno(noches: noches, dia: hoy, referenciaHoras: 8, calendario: cal)!
    // Si contase las de fuera, la media bajaría mucho. Con solo las 3 interiores, media = 7 h.
    #expect(resultado.mediaHoras == 7, "La media debería ser 7 h, no contar las de fuera")
}

// MARK: - Tests de regularidad

@Test func regularidadNilConMenosDe5Noches() {
    let cal = calendarioUTC()
    let hoy = fecha(cal, 2026, 3, 15)

    let noches = (0..<4).map { i in
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 15 - i),
                    minutosDormido: 420,
                    acostarse: fecha(cal, 2026, 3, 14 - i, 23, 30),
                    despertar: fecha(cal, 2026, 3, 15 - i, 7, 0))
    }

    let resultado = regularidad(noches: noches, dia: hoy, calendario: cal)
    #expect(resultado == nil, "Con solo 4 noches debería ser nil")
}

@Test func regularidadConHorasQueCruzanMedianoche() {
    let cal = calendarioUTC()
    let hoy = fecha(cal, 2026, 3, 15)

    // 5 noches con acostarse alrededor de medianoche (23:50 y 00:10).
    // Sin corrección la desviación sería de horas; con corrección, ~20 min.
    let noches = [
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 15), minutosDormido: 420,
                    acostarse: fecha(cal, 2026, 3, 14, 23, 50),
                    despertar: fecha(cal, 2026, 3, 15, 7, 0)),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 14), minutosDormido: 420,
                    acostarse: fecha(cal, 2026, 3, 14, 0, 10),
                    despertar: fecha(cal, 2026, 3, 14, 7, 10)),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 13), minutosDormido: 420,
                    acostarse: fecha(cal, 2026, 3, 12, 23, 30),
                    despertar: fecha(cal, 2026, 3, 13, 7, 0)),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 12), minutosDormido: 420,
                    acostarse: fecha(cal, 2026, 3, 12, 0, 20),
                    despertar: fecha(cal, 2026, 3, 12, 7, 20)),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 11), minutosDormido: 420,
                    acostarse: fecha(cal, 2026, 3, 10, 23, 40),
                    despertar: fecha(cal, 2026, 3, 11, 7, 10)),
    ]

    let resultado = regularidad(noches: noches, dia: hoy, calendario: cal)
    #expect(resultado == .muyRegular,
            "Con horas alrededor de medianoche (23:50, 00:10…), la regularidad debería ser muyRegular, no \(String(describing: resultado))")
}

@Test func regularidadVariable() {
    let cal = calendarioUTC()
    let hoy = fecha(cal, 2026, 3, 15)

    // 5 noches con horarios muy dispersos → variable (desv > 60 min)
    let noches = [
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 15), minutosDormido: 420,
                    acostarse: fecha(cal, 2026, 3, 14, 21, 0),
                    despertar: fecha(cal, 2026, 3, 15, 4, 0)),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 14), minutosDormido: 420,
                    acostarse: fecha(cal, 2026, 3, 14, 2, 0),
                    despertar: fecha(cal, 2026, 3, 14, 9, 0)),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 13), minutosDormido: 420,
                    acostarse: fecha(cal, 2026, 3, 12, 22, 0),
                    despertar: fecha(cal, 2026, 3, 13, 5, 0)),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 12), minutosDormido: 420,
                    acostarse: fecha(cal, 2026, 3, 12, 3, 0),
                    despertar: fecha(cal, 2026, 3, 12, 10, 0)),
        nocheManual(cal: cal, dia: fecha(cal, 2026, 3, 11), minutosDormido: 420,
                    acostarse: fecha(cal, 2026, 3, 10, 23, 0),
                    despertar: fecha(cal, 2026, 3, 11, 6, 0)),
    ]

    let resultado = regularidad(noches: noches, dia: hoy, calendario: cal)
    #expect(resultado == .variable,
            "Con horarios dispersos (21 h, 02 h, 22 h, 03 h, 23 h), la regularidad debería ser variable, no \(String(describing: resultado))")
}
