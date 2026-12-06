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

/// Crea una NocheSueno a mano con los valores dados.
private func nocheManual(
    cal: Calendar,
    dia: Date,
    minutosDormido: Double,
    minutosProfundo: Double? = nil,
    minutosREM: Double? = nil,
    enCamaMinutos: Double? = nil,
    despertares: Int = 0,
    pulsoDormido: Double? = nil,
    pulsoVigilia: Double? = nil
) -> NocheSueno {
    let enCamaMin = enCamaMinutos ?? minutosDormido
    let inicio = dia.addingTimeInterval(-enCamaMin * 60)
    let fin = dia

    // Si hay fases, generar tramos mínimos para que tieneFases funcione
    var tramos: [TramoFase] = []
    if let profundo = minutosProfundo {
        var t = inicio
        tramos.append(TramoFase(fase: .profundo, inicio: t, fin: t.addingTimeInterval(profundo * 60)))
        t = t.addingTimeInterval(profundo * 60)
        if let rem = minutosREM {
            tramos.append(TramoFase(fase: .rem, inicio: t, fin: t.addingTimeInterval(rem * 60)))
            t = t.addingTimeInterval(rem * 60)
        }
        let restoDormido = minutosDormido - profundo - (minutosREM ?? 0)
        if restoDormido > 0 {
            tramos.append(TramoFase(fase: .basico, inicio: t, fin: t.addingTimeInterval(restoDormido * 60)))
        }
    }

    return NocheSueno(
        dia: cal.startOfDay(for: dia),
        enCama: DateInterval(start: inicio, end: fin),
        tramos: tramos,
        minutosDormido: minutosDormido,
        minutosProfundo: minutosProfundo,
        minutosREM: minutosREM,
        despertares: despertares,
        pulsoDormido: pulsoDormido,
        pulsoVigilia: pulsoVigilia,
        acostarse: inicio,
        despertar: fin
    )
}

// MARK: - Tests de puntuación

@Test func nocheDeLibro100() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    // 8 h dormido, 15 % profundo, 22 % REM, 95 % eficiencia, 1 despertar,
    // pulso 12 % más bajo, referencia 8 h
    let dormido = 480.0  // 8 h
    let noche = nocheManual(
        cal: cal, dia: dia,
        minutosDormido: dormido,
        minutosProfundo: dormido * 0.15,    // 72 min, 15 % ≥ 12,5 %
        minutosREM: dormido * 0.22,         // 105,6 min, 22 % ≥ 20 %
        enCamaMinutos: dormido / 0.95,      // 95 % eficiencia
        despertares: 1,
        pulsoDormido: 55,
        pulsoVigilia: 55 / (1 - 0.12)       // caída del 12 % → ~62,5
    )

    let p = puntuacionSueno(noche, referenciaHoras: 8, referenciaProvisional: false)
    #expect(p.puntuacion == 100)
    #expect(p.contribuyentes.count == 6)
    for (_, v) in p.contribuyentes {
        #expect(v == 100)
    }
}

@Test func contribuyenteTiempoExtremos() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)
    let ref = 8.0

    // 100: dormido = referencia (480 min)
    let n100 = nocheManual(cal: cal, dia: dia, minutosDormido: 480, enCamaMinutos: 480)
    let p100 = puntuacionSueno(n100, referenciaHoras: ref, referenciaProvisional: false)
    #expect(p100.contribuyentes[.tiempo] == 100)

    // 0: dormido = referencia / 2 (240 min)
    let n0 = nocheManual(cal: cal, dia: dia, minutosDormido: 240, enCamaMinutos: 240)
    let p0 = puntuacionSueno(n0, referenciaHoras: ref, referenciaProvisional: false)
    #expect(p0.contribuyentes[.tiempo] == 0)

    // Mitad: dormido = 360 min (punto medio)
    let nMitad = nocheManual(cal: cal, dia: dia, minutosDormido: 360, enCamaMinutos: 360)
    let pMitad = puntuacionSueno(nMitad, referenciaHoras: ref, referenciaProvisional: false)
    #expect(pMitad.contribuyentes[.tiempo] == 50)
}

@Test func contribuyenteProfundoExtremos() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)
    let dormido = 480.0

    // 100: 12,5 % de dormido
    let n100 = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                           minutosProfundo: dormido * 0.125, minutosREM: dormido * 0.20,
                           enCamaMinutos: dormido)
    let p100 = puntuacionSueno(n100, referenciaHoras: 8, referenciaProvisional: false)
    #expect(p100.contribuyentes[.profundo] == 100)

    // 0: 0 % de dormido
    let n0 = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                         minutosProfundo: 0, minutosREM: dormido * 0.20,
                         enCamaMinutos: dormido)
    let p0 = puntuacionSueno(n0, referenciaHoras: 8, referenciaProvisional: false)
    #expect(p0.contribuyentes[.profundo] == 0)

    // Mitad: 6,25 %
    let nMitad = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                             minutosProfundo: dormido * 0.0625, minutosREM: dormido * 0.20,
                             enCamaMinutos: dormido)
    let pMitad = puntuacionSueno(nMitad, referenciaHoras: 8, referenciaProvisional: false)
    #expect(pMitad.contribuyentes[.profundo] == 50)
}

@Test func contribuyenteREMExtremos() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)
    let dormido = 480.0

    // 100: 20 %
    let n100 = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                           minutosProfundo: dormido * 0.125, minutosREM: dormido * 0.20,
                           enCamaMinutos: dormido)
    let p100 = puntuacionSueno(n100, referenciaHoras: 8, referenciaProvisional: false)
    #expect(p100.contribuyentes[.rem] == 100)

    // 0: 0 %
    let n0 = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                         minutosProfundo: dormido * 0.125, minutosREM: 0,
                         enCamaMinutos: dormido)
    let p0 = puntuacionSueno(n0, referenciaHoras: 8, referenciaProvisional: false)
    #expect(p0.contribuyentes[.rem] == 0)

    // Mitad: 10 %
    let nMitad = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                             minutosProfundo: dormido * 0.125, minutosREM: dormido * 0.10,
                             enCamaMinutos: dormido)
    let pMitad = puntuacionSueno(nMitad, referenciaHoras: 8, referenciaProvisional: false)
    #expect(pMitad.contribuyentes[.rem] == 50)
}

@Test func contribuyenteEficienciaExtremos() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)
    let dormido = 480.0

    // 100: eficiencia 90 %
    let n100 = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                           enCamaMinutos: dormido / 0.90)
    let p100 = puntuacionSueno(n100, referenciaHoras: 8, referenciaProvisional: false)
    #expect(p100.contribuyentes[.eficiencia] == 100)

    // 0: eficiencia 70 %
    let n0 = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                         enCamaMinutos: dormido / 0.70)
    let p0 = puntuacionSueno(n0, referenciaHoras: 8, referenciaProvisional: false)
    #expect(p0.contribuyentes[.eficiencia] == 0)

    // Mitad: eficiencia 80 %
    let nMitad = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                             enCamaMinutos: dormido / 0.80)
    let pMitad = puntuacionSueno(nMitad, referenciaHoras: 8, referenciaProvisional: false)
    #expect(pMitad.contribuyentes[.eficiencia] == 50)
}

@Test func contribuyenteContinuidadExtremos() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)
    let dormido = 480.0

    // 100: 0 despertares
    let n100 = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                           enCamaMinutos: dormido, despertares: 0)
    let p100 = puntuacionSueno(n100, referenciaHoras: 8, referenciaProvisional: false)
    #expect(p100.contribuyentes[.continuidad] == 100)

    // 100: 1 despertar
    let n100b = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                            enCamaMinutos: dormido, despertares: 1)
    let p100b = puntuacionSueno(n100b, referenciaHoras: 8, referenciaProvisional: false)
    #expect(p100b.contribuyentes[.continuidad] == 100)

    // 0: 6 despertares
    let n0 = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                         enCamaMinutos: dormido, despertares: 6)
    let p0 = puntuacionSueno(n0, referenciaHoras: 8, referenciaProvisional: false)
    #expect(p0.contribuyentes[.continuidad] == 0)

    // Lineal: 3 despertares → (6-3)/(6-1)*100 = 60
    let nMitad = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                             enCamaMinutos: dormido, despertares: 3)
    let pMitad = puntuacionSueno(nMitad, referenciaHoras: 8, referenciaProvisional: false)
    #expect(pMitad.contribuyentes[.continuidad] == 60)
}

@Test func contribuyenteCaidaPulsoExtremos() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)
    let dormido = 480.0

    // 100: caída del 10 %
    let n100 = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                           enCamaMinutos: dormido, pulsoDormido: 63, pulsoVigilia: 70) // (70-63)/70 = 10 %
    let p100 = puntuacionSueno(n100, referenciaHoras: 8, referenciaProvisional: false)
    #expect(p100.contribuyentes[.caidaPulso] == 100)

    // 0: caída del 0 % (pulso igual)
    let n0 = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                         enCamaMinutos: dormido, pulsoDormido: 70, pulsoVigilia: 70) // 0 %
    let p0 = puntuacionSueno(n0, referenciaHoras: 8, referenciaProvisional: false)
    #expect(p0.contribuyentes[.caidaPulso] == 0)

    // Mitad: caída del 5 %
    let nMitad = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                             enCamaMinutos: dormido, pulsoDormido: 66.5, pulsoVigilia: 70) // 5 %
    let pMitad = puntuacionSueno(nMitad, referenciaHoras: 8, referenciaProvisional: false)
    #expect(pMitad.contribuyentes[.caidaPulso] == 50)
}

@Test func masNoSuma() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    // 10 h dormidas con referencia 8 → tiempo sigue siendo 100
    let noche = nocheManual(cal: cal, dia: dia, minutosDormido: 600, enCamaMinutos: 600)
    let p = puntuacionSueno(noche, referenciaHoras: 8, referenciaProvisional: false)
    #expect(p.contribuyentes[.tiempo] == 100)
}

@Test func sinFasesSinProfundoNiREM() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    // Sin fases: sin minutosProfundo ni minutosREM
    let noche = nocheManual(cal: cal, dia: dia, minutosDormido: 480, enCamaMinutos: 500)
    let p = puntuacionSueno(noche, referenciaHoras: 8, referenciaProvisional: false)

    #expect(p.contribuyentes[.profundo] == nil)
    #expect(p.contribuyentes[.rem] == nil)
    // Los demás siguen presentes
    #expect(p.contribuyentes[.tiempo] != nil)
    #expect(p.contribuyentes[.eficiencia] != nil)
    #expect(p.contribuyentes[.continuidad] != nil)
    // Sin pulso tampoco
    #expect(p.contribuyentes[.caidaPulso] == nil)

    // Pesos repartidos entre tiempo, eficiencia y continuidad
    // Resultado acotado ≥ 1
    #expect(p.puntuacion >= 1)
    #expect(p.puntuacion <= 100)
}

@Test func sinPulsoSinCaidaPulso() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    // Con fases pero sin pulso
    let dormido = 480.0
    let noche = nocheManual(cal: cal, dia: dia, minutosDormido: dormido,
                           minutosProfundo: dormido * 0.15, minutosREM: dormido * 0.20,
                           enCamaMinutos: dormido)
    let p = puntuacionSueno(noche, referenciaHoras: 8, referenciaProvisional: false)

    #expect(p.contribuyentes[.caidaPulso] == nil)
    #expect(p.contribuyentes[.tiempo] != nil)
    #expect(p.contribuyentes[.profundo] != nil)
    #expect(p.contribuyentes[.rem] != nil)
}

// MARK: - Tests de referencia

@Test func referenciaMedianaAcotada() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    // 15 noches de 6 h → mediana 6, acotada a 7
    var noches: [NocheSueno] = []
    for i in 1...15 {
        let d = fecha(cal, 2026, 3, 15 - i)
        noches.append(nocheManual(cal: cal, dia: d, minutosDormido: 360, enCamaMinutos: 360))
    }
    let ref = referenciaSueno(noches: noches, dia: dia, calendario: cal)
    #expect(abs(ref.horas - 7) < 0.01)
    #expect(!ref.provisional)
}

@Test func referenciaMedianaAcotadaArriba() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    // 15 noches de 10 h → mediana 10, acotada a 9
    var noches: [NocheSueno] = []
    for i in 1...15 {
        let d = fecha(cal, 2026, 3, 15 - i)
        noches.append(nocheManual(cal: cal, dia: d, minutosDormido: 600, enCamaMinutos: 600))
    }
    let ref = referenciaSueno(noches: noches, dia: dia, calendario: cal)
    #expect(abs(ref.horas - 9) < 0.01)
    #expect(!ref.provisional)
}

@Test func referenciaProvisionalConMenosDe14Noches() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    var noches: [NocheSueno] = []
    for i in 1...13 {
        let d = fecha(cal, 2026, 3, 15 - i)
        noches.append(nocheManual(cal: cal, dia: d, minutosDormido: 420, enCamaMinutos: 420))
    }
    let ref = referenciaSueno(noches: noches, dia: dia, calendario: cal)
    #expect(abs(ref.horas - 8) < 0.01)
    #expect(ref.provisional)
}

@Test func referenciaSoloUsaNochesAnteriores() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    // 14 noches anteriores + la noche del mismo día (no debería contar)
    var noches: [NocheSueno] = []
    for i in 1...14 {
        let d = fecha(cal, 2026, 3, 15 - i)
        noches.append(nocheManual(cal: cal, dia: d, minutosDormido: 480, enCamaMinutos: 480))
    }
    noches.append(nocheManual(cal: cal, dia: dia, minutosDormido: 300, enCamaMinutos: 300))

    let ref = referenciaSueno(noches: noches, dia: dia, calendario: cal)
    #expect(abs(ref.horas - 8) < 0.01)
    #expect(!ref.provisional)
}

@Test func referenciaMedianaPar() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    // 14 noches: 7 de 7,5 h y 7 de 8,5 h → mediana = 8 h
    var noches: [NocheSueno] = []
    for i in 1...7 {
        let d = fecha(cal, 2026, 3, 15 - i)
        noches.append(nocheManual(cal: cal, dia: d, minutosDormido: 450, enCamaMinutos: 450))
    }
    for i in 8...14 {
        let d = fecha(cal, 2026, 3, 15 - i)
        noches.append(nocheManual(cal: cal, dia: d, minutosDormido: 510, enCamaMinutos: 510))
    }
    let ref = referenciaSueno(noches: noches, dia: dia, calendario: cal)
    #expect(abs(ref.horas - 8) < 0.01)
    #expect(!ref.provisional)
}

@Test func puntuacionAcotadaEntre1Y100() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    // Noche pésima: todo en 0
    let noche = nocheManual(cal: cal, dia: dia, minutosDormido: 0.1,
                           enCamaMinutos: 600, despertares: 10,
                           pulsoDormido: 80, pulsoVigilia: 70)
    let p = puntuacionSueno(noche, referenciaHoras: 8, referenciaProvisional: false)
    #expect(p.puntuacion >= 1)
    #expect(p.puntuacion <= 100)
}
