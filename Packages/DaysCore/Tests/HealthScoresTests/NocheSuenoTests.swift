import Testing
import Foundation
import AppCore
@testable import HealthScores

// MARK: - Fuente en memoria

private struct FuenteEnMemoria: FuenteDeSalud {
    let datos: [MuestraSalud]

    func muestras(_ tipo: TipoSalud, desde: Date, hasta: Date) -> [MuestraSalud] {
        datos.filter { $0.tipo == tipo && $0.inicio >= desde && $0.inicio < hasta }
            .sorted { $0.inicio < $1.inicio }
    }
}

// MARK: - Utilidades

private func calendarioUTC() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "UTC")!
    return cal
}

private func calendarioMadrid() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
    return cal
}

private func fecha(
    _ cal: Calendar,
    _ anyo: Int, _ mes: Int, _ dia: Int,
    _ hora: Int = 0, _ minuto: Int = 0
) -> Date {
    cal.date(from: DateComponents(year: anyo, month: mes, day: dia, hour: hora, minute: minuto))!
}

private func sueno(_ fase: FaseSueno, inicio: Date, fin: Date) -> MuestraSalud {
    MuestraSalud(tipo: .sueno, inicio: inicio, fin: fin, contenido: .faseSueno(fase), fuente: "test")
}

private func pulso(_ bpm: Double, inicio: Date) -> MuestraSalud {
    MuestraSalud(tipo: .pulso, inicio: inicio, fin: inicio.addingTimeInterval(300),
                 contenido: .cantidad(bpm, unidad: "count/min"), fuente: "test")
}

// MARK: - Tests

@Test func minutosDeCadaFase() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    let fuente = FuenteEnMemoria(datos: [
        sueno(.enCama, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 15, 7, 0)),
        sueno(.basico, inicio: fecha(cal, 2026, 3, 14, 23, 15), fin: fecha(cal, 2026, 3, 15, 1, 0)),   // 105 min
        sueno(.profundo, inicio: fecha(cal, 2026, 3, 15, 1, 0), fin: fecha(cal, 2026, 3, 15, 2, 30)),   // 90 min
        sueno(.rem, inicio: fecha(cal, 2026, 3, 15, 2, 30), fin: fecha(cal, 2026, 3, 15, 3, 0)),        // 30 min
        sueno(.basico, inicio: fecha(cal, 2026, 3, 15, 3, 0), fin: fecha(cal, 2026, 3, 15, 5, 0)),      // 120 min
        sueno(.profundo, inicio: fecha(cal, 2026, 3, 15, 5, 0), fin: fecha(cal, 2026, 3, 15, 5, 30)),   // 30 min
        sueno(.rem, inicio: fecha(cal, 2026, 3, 15, 5, 30), fin: fecha(cal, 2026, 3, 15, 6, 30)),       // 60 min
        sueno(.basico, inicio: fecha(cal, 2026, 3, 15, 6, 30), fin: fecha(cal, 2026, 3, 15, 7, 0)),     // 30 min
    ])

    let noche = nocheSueno(dia: dia, fuente: fuente, calendario: cal)!

    #expect(noche.tieneFases)
    #expect(abs(noche.minutosDormido - 465) < 0.01)      // 105+90+30+120+30+60+30
    #expect(abs(noche.minutosProfundo! - 120) < 0.01)    // 90+30
    #expect(abs(noche.minutosREM! - 90) < 0.01)          // 30+60
}

@Test func despertar4MinNoCuenta5MinSi() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    let fuente = FuenteEnMemoria(datos: [
        sueno(.enCama, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 15, 7, 0)),
        sueno(.basico, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 15, 1, 0)),
        sueno(.despierto, inicio: fecha(cal, 2026, 3, 15, 1, 0), fin: fecha(cal, 2026, 3, 15, 1, 4)),   // 4 min → no cuenta
        sueno(.basico, inicio: fecha(cal, 2026, 3, 15, 1, 4), fin: fecha(cal, 2026, 3, 15, 3, 0)),
        sueno(.despierto, inicio: fecha(cal, 2026, 3, 15, 3, 0), fin: fecha(cal, 2026, 3, 15, 3, 5)),   // 5 min → sí
        sueno(.basico, inicio: fecha(cal, 2026, 3, 15, 3, 5), fin: fecha(cal, 2026, 3, 15, 7, 0)),
    ])

    let noche = nocheSueno(dia: dia, fuente: fuente, calendario: cal)!
    #expect(noche.despertares == 1)
}

@Test func nocheSinFases() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    // enCama de 8 h con 30 min despierto → 450 min dormido
    let fuente = FuenteEnMemoria(datos: [
        sueno(.enCama, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 15, 7, 0)),
        sueno(.despierto, inicio: fecha(cal, 2026, 3, 15, 2, 0), fin: fecha(cal, 2026, 3, 15, 2, 30)),
    ])

    let noche = nocheSueno(dia: dia, fuente: fuente, calendario: cal)!

    #expect(!noche.tieneFases)
    #expect(noche.minutosProfundo == nil)
    #expect(noche.minutosREM == nil)
    #expect(abs(noche.minutosDormido - 450) < 0.01)
    // despierto de 30 min → 1 despertar
    #expect(noche.despertares == 1)
}

@Test func pulsoDormidoMedia() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    let fuente = FuenteEnMemoria(datos: [
        sueno(.enCama, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 15, 7, 0)),
        sueno(.basico, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 15, 7, 0)),
        // Pulsos dentro del sueño
        pulso(50, inicio: fecha(cal, 2026, 3, 15, 0, 0)),
        pulso(60, inicio: fecha(cal, 2026, 3, 15, 2, 0)),
        pulso(70, inicio: fecha(cal, 2026, 3, 15, 4, 0)),
    ])

    let noche = nocheSueno(dia: dia, fuente: fuente, calendario: cal)!
    #expect(abs(noche.pulsoDormido! - 60) < 0.01) // (50+60+70)/3
}

@Test func pulsoVigiliaPer10() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    // Pulso de vigilia del día anterior (14 de marzo), 9:00-21:00
    // 10 muestras → P10 = el menor
    var datos: [MuestraSalud] = [
        sueno(.enCama, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 15, 7, 0)),
        sueno(.basico, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 15, 7, 0)),
    ]
    for i in 0..<10 {
        datos.append(pulso(Double(70 + i * 2), inicio: fecha(cal, 2026, 3, 14, 9 + i, 0)))
    }

    let fuente = FuenteEnMemoria(datos: datos)
    let noche = nocheSueno(dia: dia, fuente: fuente, calendario: cal)!
    // Valores: 70,72,74,76,78,80,82,84,86,88 → P10 = 70 (índice 0)
    #expect(abs(noche.pulsoVigilia! - 70) < 0.01)
}

@Test func sinPulsoDevuelveNil() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    let fuente = FuenteEnMemoria(datos: [
        sueno(.enCama, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 15, 7, 0)),
        sueno(.basico, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 15, 7, 0)),
    ])

    let noche = nocheSueno(dia: dia, fuente: fuente, calendario: cal)!
    #expect(noche.pulsoDormido == nil)
    #expect(noche.pulsoVigilia == nil)
}

@Test func nocheCruzaMedianocheAsignadaAlDiaDeDespertar() {
    let cal = calendarioUTC()
    let nov29 = fecha(cal, 2026, 11, 29)
    let nov30 = fecha(cal, 2026, 11, 30)

    let fuente = FuenteEnMemoria(datos: [
        sueno(.enCama, inicio: fecha(cal, 2026, 11, 29, 23, 0), fin: fecha(cal, 2026, 11, 30, 7, 0)),
        sueno(.basico, inicio: fecha(cal, 2026, 11, 29, 23, 0), fin: fecha(cal, 2026, 11, 30, 7, 0)),
    ])

    // No hay noche el 29 (el sueño se apunta al 30)
    let noche29 = nocheSueno(dia: nov29, fuente: fuente, calendario: cal)
    #expect(noche29 == nil)

    let noche30 = nocheSueno(dia: nov30, fuente: fuente, calendario: cal)
    #expect(noche30 != nil)
    #expect(noche30!.dia == nov30)
    #expect(abs(noche30!.minutosDormido - 480) < 0.01) // 8 h
}

@Test func nocheCambioDeHora() {
    // 29 de marzo de 2026 en Europe/Madrid: a las 2:00 se pasa a las 3:00
    let cal = calendarioMadrid()
    let dia = fecha(cal, 2026, 3, 29)

    let fuente = FuenteEnMemoria(datos: [
        sueno(.enCama, inicio: fecha(cal, 2026, 3, 28, 23, 0), fin: fecha(cal, 2026, 3, 29, 7, 0)),
        sueno(.basico, inicio: fecha(cal, 2026, 3, 28, 23, 0), fin: fecha(cal, 2026, 3, 29, 7, 0)),
    ])

    let noche = nocheSueno(dia: dia, fuente: fuente, calendario: cal)!

    #expect(noche.dia == dia)
    // 23:00→2:00 = 3h, se salta a 3:00, 3:00→7:00 = 4h → 7h en total
    #expect(abs(noche.minutosDormido - 420) < 0.01)
}

@Test func sinMuestrasDevuelveNil() {
    let cal = calendarioUTC()
    let fuente = FuenteEnMemoria(datos: [])
    let noche = nocheSueno(dia: fecha(cal, 2026, 3, 15), fuente: fuente, calendario: cal)
    #expect(noche == nil)
}

@Test func nochesSuenoDevuelveVariasNoches() {
    let cal = calendarioUTC()

    let fuente = FuenteEnMemoria(datos: [
        sueno(.enCama, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 15, 7, 0)),
        sueno(.basico, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 15, 7, 0)),
        sueno(.enCama, inicio: fecha(cal, 2026, 3, 15, 23, 0), fin: fecha(cal, 2026, 3, 16, 7, 0)),
        sueno(.basico, inicio: fecha(cal, 2026, 3, 15, 23, 0), fin: fecha(cal, 2026, 3, 16, 7, 0)),
    ])

    let noches = nochesSueno(fuente, desde: fecha(cal, 2026, 3, 15), hasta: fecha(cal, 2026, 3, 17), calendario: cal)
    #expect(noches.count == 2)
    #expect(noches[0].dia == fecha(cal, 2026, 3, 15))
    #expect(noches[1].dia == fecha(cal, 2026, 3, 16))
}

@Test func nocheSinFasesDespiertoEnLosBordes() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    // Lo despierto al principio y al final de la cama no es un despertar: aún no dormías o ya no.
    let fuente = FuenteEnMemoria(datos: [
        sueno(.enCama, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 15, 7, 0)),
        sueno(.despierto, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 14, 23, 30)),
        sueno(.despierto, inicio: fecha(cal, 2026, 3, 15, 6, 40), fin: fecha(cal, 2026, 3, 15, 7, 0)),
    ])

    let noche = nocheSueno(dia: dia, fuente: fuente, calendario: cal)!

    #expect(noche.despertares == 0)
    #expect(noche.acostarse == fecha(cal, 2026, 3, 14, 23, 30))
    #expect(noche.despertar == fecha(cal, 2026, 3, 15, 6, 40))
    #expect(abs(noche.minutosDormido - 430) < 0.01)
}

@Test func nocheSinFasesDespiertoFueraDeLaCamaYRepetido() {
    let cal = calendarioUTC()
    let dia = fecha(cal, 2026, 3, 15)

    // Un despierto que se sale de la cama solo cuenta lo de dentro, y repetido por dos fuentes cuenta una vez.
    let fuente = FuenteEnMemoria(datos: [
        sueno(.enCama, inicio: fecha(cal, 2026, 3, 14, 23, 0), fin: fecha(cal, 2026, 3, 15, 7, 0)),
        sueno(.despierto, inicio: fecha(cal, 2026, 3, 15, 6, 40), fin: fecha(cal, 2026, 3, 15, 7, 30)),
        sueno(.despierto, inicio: fecha(cal, 2026, 3, 15, 6, 40), fin: fecha(cal, 2026, 3, 15, 7, 30)),
    ])

    let noche = nocheSueno(dia: dia, fuente: fuente, calendario: cal)!

    #expect(abs(noche.minutosDormido - 460) < 0.01)
    #expect(noche.minutosDormido >= 0)
    #expect(noche.despertar == fecha(cal, 2026, 3, 15, 6, 40))
}
