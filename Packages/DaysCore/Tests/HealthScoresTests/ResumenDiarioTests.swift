import Testing
import Foundation
import AppCore
@testable import HealthScores

// MARK: - Fuente en memoria para tests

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

private func fecha(
    _ cal: Calendar,
    _ anyo: Int, _ mes: Int, _ dia: Int,
    _ hora: Int = 0, _ minuto: Int = 0
) -> Date {
    cal.date(from: DateComponents(year: anyo, month: mes, day: dia, hour: hora, minute: minuto))!
}

private func muestra(
    _ tipo: TipoSalud,
    inicio: Date, fin: Date,
    contenido: ContenidoSalud
) -> MuestraSalud {
    MuestraSalud(tipo: tipo, inicio: inicio, fin: fin, contenido: contenido, fuente: "test")
}

// MARK: - Tests

@Test func nocheQueCruzaMedianocheVaAlDiaDeDespertar() {
    let cal = calendarioUTC()
    let acostarse = fecha(cal, 2026, 11, 29, 23, 0)
    let despertar = fecha(cal, 2026, 11, 30, 7, 0)
    let nov29 = fecha(cal, 2026, 11, 29)
    let nov30 = fecha(cal, 2026, 11, 30)
    let dec1 = fecha(cal, 2026, 12, 1)

    let fuente = FuenteEnMemoria(datos: [
        // Sueño que cruza medianoche
        muestra(.sueno, inicio: acostarse, fin: despertar, contenido: .faseSueno(.enCama)),
        // Pulso nocturno (dentro del sueño)
        muestra(.pulso, inicio: acostarse, fin: acostarse.addingTimeInterval(300),
                contenido: .cantidad(60, unidad: "count/min")),
        // Pulso diurno en el 29 (para que no sea sinReloj)
        muestra(.pulso, inicio: fecha(cal, 2026, 11, 29, 12), fin: fecha(cal, 2026, 11, 29, 12, 5),
                contenido: .cantidad(72, unidad: "count/min")),
        // Pulso diurno en el 30
        muestra(.pulso, inicio: fecha(cal, 2026, 11, 30, 12), fin: fecha(cal, 2026, 11, 30, 12, 5),
                contenido: .cantidad(72, unidad: "count/min")),
    ])

    let resumenes = resumenesDiarios(fuente, desde: nov29, hasta: dec1, calendario: cal)

    #expect(resumenes.count == 2)

    // Nov 29 no tiene sueño (el que cruzó medianoche se apunta al 30)
    let r29 = resumenes[0]
    #expect(r29.dia == nov29)
    #expect(r29.valores[.duracionSueno] == nil)

    // Nov 30 tiene el sueño de 8 h
    let r30 = resumenes[1]
    #expect(r30.dia == nov30)
    #expect(r30.valores[.duracionSueno] != nil)
    #expect(abs(r30.valores[.duracionSueno]! - 8.0) < 0.01)
}

@Test func siestaCercanaSeFunde() {
    let cal = calendarioUTC()
    let acostarse = fecha(cal, 2026, 11, 29, 23, 0)
    let despertar = fecha(cal, 2026, 11, 30, 7, 0)
    let siesta1Inicio = fecha(cal, 2026, 11, 30, 7, 10) // 10 min después → se funde
    let siesta1Fin = fecha(cal, 2026, 11, 30, 7, 30)
    let nov30 = fecha(cal, 2026, 11, 30)
    let dec1 = fecha(cal, 2026, 12, 1)

    let fuente = FuenteEnMemoria(datos: [
        muestra(.sueno, inicio: acostarse, fin: despertar, contenido: .faseSueno(.enCama)),
        muestra(.sueno, inicio: siesta1Inicio, fin: siesta1Fin, contenido: .faseSueno(.enCama)),
        // Pulso para que no sea sinReloj
        muestra(.pulso, inicio: fecha(cal, 2026, 11, 30, 12), fin: fecha(cal, 2026, 11, 30, 12, 5),
                contenido: .cantidad(72, unidad: "count/min")),
    ])

    let resumenes = resumenesDiarios(fuente, desde: nov30, hasta: dec1, calendario: cal)

    #expect(resumenes.count == 1)
    // Duración fusionada: 23:00 → 7:30 = 8,5 h
    let horas = resumenes[0].valores[.duracionSueno]!
    #expect(abs(horas - 8.5) < 0.01)
}

@Test func cambioDeHoraUnResumenPorDia() {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Madrid")!

    let desde = cal.date(from: DateComponents(year: 2026, month: 10, day: 19))!
    let hasta = cal.date(from: DateComponents(year: 2026, month: 11, day: 2))! // 14 días

    // Un pulso por día para que no sean sinReloj
    var datos: [MuestraSalud] = []
    var dia = desde
    for _ in 0..<14 {
        let momento = cal.date(byAdding: .hour, value: 12, to: dia)!
        datos.append(muestra(.pulso, inicio: momento, fin: momento.addingTimeInterval(300),
                             contenido: .cantidad(70, unidad: "count/min")))
        dia = cal.startOfDay(for: cal.date(byAdding: .day, value: 1, to: dia)!)
    }

    let fuente = FuenteEnMemoria(datos: datos)
    let resumenes = resumenesDiarios(fuente, desde: desde, hasta: hasta, calendario: cal)

    #expect(resumenes.count == 14)

    // Todas las fechas distintas
    let fechas = Set(resumenes.map(\.dia))
    #expect(fechas.count == 14)
}

@Test func diaSinDatosMarcaSinReloj() {
    let cal = calendarioUTC()
    let nov30 = fecha(cal, 2026, 11, 30)
    let dec1 = fecha(cal, 2026, 12, 1)

    let fuente = FuenteEnMemoria(datos: [])
    let resumenes = resumenesDiarios(fuente, desde: nov30, hasta: dec1, calendario: cal)

    #expect(resumenes.count == 1)
    #expect(resumenes[0].sinReloj == true)
}
