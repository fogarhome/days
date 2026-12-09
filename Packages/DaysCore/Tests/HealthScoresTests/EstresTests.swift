import Testing
import Foundation
@testable import HealthScores
import AppCore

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

private struct FuenteEnMemoria: FuenteDeSalud {
    let datos: [MuestraSalud]
    func muestras(_ tipo: TipoSalud, desde: Date, hasta: Date) -> [MuestraSalud] {
        datos.filter { $0.tipo == tipo && $0.inicio >= desde && $0.inicio < hasta }
            .sorted { $0.inicio < $1.inicio }
    }
}

private func pulso(_ bpm: Double, inicio: Date, duracion: TimeInterval = 0) -> MuestraSalud {
    MuestraSalud(tipo: .pulso, inicio: inicio,
                 fin: inicio.addingTimeInterval(duracion),
                 contenido: .cantidad(bpm, unidad: "count/min"), fuente: "test")
}

private func entreno(_ tipo: String, inicio: Date, fin: Date,
                     pulsoMedio: Double, pulsoMaximo: Double) -> MuestraSalud {
    MuestraSalud(tipo: .entreno, inicio: inicio, fin: fin,
                 contenido: .entreno(tipo: tipo, pulsoMedio: pulsoMedio, pulsoMaximo: pulsoMaximo),
                 fuente: "test")
}

private func sueno(_ fase: FaseSueno, inicio: Date, fin: Date) -> MuestraSalud {
    MuestraSalud(tipo: .sueno, inicio: inicio, fin: fin,
                 contenido: .faseSueno(fase), fuente: "test")
}

/// Crea una fuente con referencia estable (reposo ~60, máximo ~190) y 400 muestras previas
/// de pulso fuera del sueño para que la referencia de estrés no sea provisional.
private func fuenteConReferenciaEstable(
    cal: Calendar,
    dia: Date,
    extra: [MuestraSalud]
) -> FuenteEnMemoria {
    var muestras = extra

    // 14 días previos con sueño, entrenos y pulso diurno abundante
    for d in 1...14 {
        guard let diaPrev = cal.date(byAdding: .day, value: -d, to: cal.startOfDay(for: dia)) else { continue }
        // Sueño de 23:00 a 07:00
        muestras.append(sueno(.enCama,
                              inicio: diaPrev.addingTimeInterval(-8 * 3600),
                              fin: diaPrev))
        // Pulso dentro del sueño (no cuenta para estrés)
        muestras.append(pulso(55, inicio: diaPrev.addingTimeInterval(-4 * 3600)))
        // 30 muestras de pulso diurno a 70 lpm, cada 5 min desde las 09:00
        for m in 0..<30 {
            muestras.append(pulso(70, inicio: diaPrev.addingTimeInterval(9 * 3600 + Double(m) * 300)))
        }
    }

    // 3 entrenos para que PulsoReferencia no sea provisional
    for d in [5, 10, 15] {
        guard let diaE = cal.date(byAdding: .day, value: -d, to: cal.startOfDay(for: dia)) else { continue }
        let inicioE = diaE.addingTimeInterval(16 * 3600)
        muestras.append(entreno("Correr",
                                 inicio: inicioE,
                                 fin: inicioE.addingTimeInterval(3600),
                                 pulsoMedio: 150, pulsoMaximo: 190))
    }

    return FuenteEnMemoria(datos: muestras)
}

// MARK: - Tests de nivelEstres

@Suite("Nivel de estrés")
struct NivelEstresTests {
    @Test("Nivel 0 en ref o por debajo")
    func nivelCeroEnRef() {
        let t = PulsoTranquilo(ref: 70, escala: 5, provisional: false)
        #expect(nivelEstres(pulso: 70, tranquilo: t) == 0)
        #expect(nivelEstres(pulso: 60, tranquilo: t) == 0)
        #expect(nivelEstres(pulso: 50, tranquilo: t) == 0)
    }

    @Test("Nivel 3 a partir de ref + 3 × escala")
    func nivelTresEnMaximo() {
        let t = PulsoTranquilo(ref: 70, escala: 5, provisional: false)
        // ref + 3 × escala = 85
        #expect(nivelEstres(pulso: 85, tranquilo: t) == 3)
        #expect(nivelEstres(pulso: 90, tranquilo: t) == 3)
        #expect(nivelEstres(pulso: 100, tranquilo: t) == 3)
    }

    @Test("Nivel intermedio")
    func nivelIntermedio() {
        let t = PulsoTranquilo(ref: 70, escala: 10, provisional: false)
        // (80 − 70) / 10 = 1
        let nivel = nivelEstres(pulso: 80, tranquilo: t)
        #expect(abs(nivel - 1.0) < 0.001)
    }
}

// MARK: - Tests de estresDia

@Suite("Estrés del día")
struct EstresDiaTests {

    private let cal = calendarioUTC()

    @Test("Sin muestras que cuenten devuelve nil")
    func sinMuestras() {
        let dia = fecha(cal, 2026, 3, 15)
        let fuente = FuenteEnMemoria(datos: [])
        #expect(estresDia(dia: dia, fuente: fuente, calendario: cal) == nil)
    }

    @Test("Una muestra dentro del sueño no cuenta")
    func muestraEnSueno() {
        let dia = fecha(cal, 2026, 3, 15)
        let cama = sueno(.enCama,
                         inicio: fecha(cal, 2026, 3, 14, 23, 0),
                         fin: fecha(cal, 2026, 3, 15, 7, 0))
        // Solo pulso dentro del sueño
        let p = pulso(120, inicio: fecha(cal, 2026, 3, 15, 3, 0))

        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: [cama, p])
        let resultado = estresDia(dia: dia, fuente: fuente, calendario: cal)
        // No hay pulso fuera del sueño y entrenos → nil
        #expect(resultado == nil)
    }

    @Test("El sueño que empieza antes de medianoche no cuenta como despierto")
    func suenoAntesDeMedianoche() {
        let dia = fecha(cal, 2026, 3, 15)
        let cama = sueno(.enCama,
                         inicio: fecha(cal, 2026, 3, 15, 23, 0),
                         fin: fecha(cal, 2026, 3, 16, 7, 0))
        let despierto = pulso(90, inicio: fecha(cal, 2026, 3, 15, 12, 0))
        let dormido = pulso(50, inicio: fecha(cal, 2026, 3, 15, 23, 30))

        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: [cama, despierto, dormido])
        let resultado = estresDia(dia: dia, fuente: fuente, calendario: cal)!
        // Solo cuenta la muestra de las 12:00
        #expect(resultado.minutosPorBanda.reduce(0, +) == 10)
        #expect(resultado.tramos[94] == nil)
    }

    @Test("Un entreno que cruza la medianoche descarta las muestras del día siguiente")
    func entrenoQueCruzaMedianoche() {
        let dia = fecha(cal, 2026, 3, 15)
        let e = entreno("Correr",
                        inicio: fecha(cal, 2026, 3, 14, 23, 30),
                        fin: fecha(cal, 2026, 3, 15, 0, 30),
                        pulsoMedio: 150, pulsoMaximo: 180)
        let p = pulso(150, inicio: fecha(cal, 2026, 3, 15, 0, 15))

        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: [e, p])
        #expect(estresDia(dia: dia, fuente: fuente, calendario: cal) == nil)
    }

    @Test("Una muestra dentro de un entreno no cuenta")
    func muestraEnEntreno() {
        let dia = fecha(cal, 2026, 3, 15)
        let e = entreno("Correr",
                        inicio: fecha(cal, 2026, 3, 15, 10, 0),
                        fin: fecha(cal, 2026, 3, 15, 11, 0),
                        pulsoMedio: 150, pulsoMaximo: 180)
        // Pulso solo dentro del entreno
        let p = pulso(150, inicio: fecha(cal, 2026, 3, 15, 10, 30))

        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: [e, p])
        let resultado = estresDia(dia: dia, fuente: fuente, calendario: cal)
        #expect(resultado == nil)
    }

    @Test("Una muestra 5 minutos después de un entreno no cuenta")
    func muestraTrasEntreno() {
        let dia = fecha(cal, 2026, 3, 15)
        let e = entreno("Correr",
                        inicio: fecha(cal, 2026, 3, 15, 10, 0),
                        fin: fecha(cal, 2026, 3, 15, 11, 0),
                        pulsoMedio: 150, pulsoMaximo: 180)
        // Pulso 5 min después del entreno (dentro de los 10 min de exclusión)
        let p = pulso(120, inicio: fecha(cal, 2026, 3, 15, 11, 5))

        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: [e, p])
        let resultado = estresDia(dia: dia, fuente: fuente, calendario: cal)
        #expect(resultado == nil)
    }

    @Test("Una muestra 11 minutos después de un entreno sí cuenta")
    func muestraDespuesDeExclusion() {
        let dia = fecha(cal, 2026, 3, 15)
        let e = entreno("Correr",
                        inicio: fecha(cal, 2026, 3, 15, 10, 0),
                        fin: fecha(cal, 2026, 3, 15, 11, 0),
                        pulsoMedio: 150, pulsoMaximo: 180)
        // Pulso 11 min después: fuera de la exclusión de 10 min
        let p = pulso(80, inicio: fecha(cal, 2026, 3, 15, 11, 11))

        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: [e, p])
        let resultado = estresDia(dia: dia, fuente: fuente, calendario: cal)
        #expect(resultado != nil)
    }

    @Test("Un hueco de 3 h pesa 10 minutos")
    func hueco3Horas() {
        let dia = fecha(cal, 2026, 3, 15)
        // Dos muestras a 3 h de distancia, misma intensidad
        let p1 = pulso(90, inicio: fecha(cal, 2026, 3, 15, 10, 0))
        let p2 = pulso(90, inicio: fecha(cal, 2026, 3, 15, 13, 0))

        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: [p1, p2])
        let resultado = estresDia(dia: dia, fuente: fuente, calendario: cal)!

        // Ambas muestras valen 10 min (cap), total 20 min
        let totalMinutos = resultado.minutosPorBanda.reduce(0, +)
        #expect(totalMinutos == 20)
    }

    @Test("Con menos de 300 muestras previas, referencia provisional")
    func referenciaProvisional() {
        let dia = fecha(cal, 2026, 3, 15)
        // Solo una muestra, sin historia → provisional
        let fuente = FuenteEnMemoria(datos: [
            pulso(80, inicio: fecha(cal, 2026, 3, 15, 12, 0))
        ])
        let resultado = estresDia(dia: dia, fuente: fuente, calendario: cal)!
        #expect(resultado.tranquilo.provisional)
        // Provisional: ref = reposo (60) + 10 = 70, escala = 6
        #expect(resultado.tranquilo.ref == 70)
        #expect(resultado.tranquilo.escala == 6)
    }

    @Test("Referencia no provisional con historia suficiente")
    func referenciaNoProvisional() {
        let cal = calendarioUTC()
        let dia = fecha(cal, 2026, 3, 15)
        // fuenteConReferenciaEstable da 14 × 30 = 420 muestras diurnas
        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: [
            pulso(75, inicio: fecha(cal, 2026, 3, 15, 12, 0))
        ])
        let resultado = estresDia(dia: dia, fuente: fuente, calendario: cal)!
        #expect(!resultado.tranquilo.provisional)
    }

    @Test("El estrés del día está entre 0 y 3")
    func estresEnRango() {
        let dia = fecha(cal, 2026, 3, 15)
        let pulsos: [Double] = [60, 180, 75, 165, 90, 150, 105, 135, 120, 180]
        let muestras = (0..<10).map {
            pulso(pulsos[$0], inicio: fecha(cal, 2026, 3, 15, 10, $0 * 5))
        }
        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: muestras)
        let resultado = estresDia(dia: dia, fuente: fuente, calendario: cal)!
        #expect(resultado.estres >= 0)
        #expect(resultado.estres <= 3)
    }

    @Test("Día del cambio de hora (29-03-2026, Europe/Madrid, 23 h) da 92 tramos")
    func cambioDeHora() {
        let cal = calendarioMadrid()
        let dia = fecha(cal, 2026, 3, 29)

        // Pulso repartido por la mañana y la tarde
        var muestras: [MuestraSalud] = []
        for h in [8, 10, 14, 16, 18, 20] {
            muestras.append(pulso(80, inicio: fecha(cal, 2026, 3, 29, h, 0)))
        }
        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: muestras)
        let resultado = estresDia(dia: dia, fuente: fuente, calendario: cal)

        #expect(resultado != nil)
        #expect(resultado!.tramos.count == 92)
    }
}

// MARK: - Tests con Watch falso (solo relaciones)

import WatchFalso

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

/// Genera estrés con WatchFalso para un escenario dado.
private func generarEstres(
    tramos: [Tramo],
    semilla: UInt64,
    inicio: Date,
    cal: Calendar
) -> [EstresDia] {
    let escenario = Escenario(inicio: inicio, tramos: tramos)
    let watchFalso = WatchFalso(perfil: .generico, escenario: escenario,
                                semilla: semilla, calendario: cal)
    let total = totalDias(tramos)
    let hasta = cal.date(byAdding: .day, value: total, to: inicio)!
    return estresesDia(desde: inicio, hasta: hasta, fuente: watchFalso, calendario: cal)
}

/// Media de minutos en banda alta en el rango de offsets [desde, hasta).
private func mediaMinutosAlta(
    estreses: [EstresDia],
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
        guard let e = estreses.first(where: { cal.startOfDay(for: $0.dia) == dInicio }) else { continue }
        suma += Double(e.minutosPorBanda[2])  // banda alta
        cuenta += 1
    }
    guard cuenta > 0 else { return nil }
    return suma / Double(cuenta)
}

private let cincoSemillas: [UInt64] = [1, 2, 3, 4, 5]

@Test("Los minutos en banda alta son, de media entre semillas, más en pocoSueno que en normal")
func minutosAltaMasEnPocoSueno() {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)

    var sumaPocoSueno = 0.0
    var sumaNormal = 0.0
    var cuentaOk = 0

    for semilla in cincoSemillas {
        let estrNormal = generarEstres(
            tramos: [.normal(dias: 28)],
            semilla: semilla, inicio: inicio, cal: cal)
        let estrPocoSueno = generarEstres(
            tramos: [.normal(dias: 14), .pocoSueno(dias: 14)],
            semilla: semilla, inicio: inicio, cal: cal)

        guard let mediaNormal = mediaMinutosAlta(estreses: estrNormal, desde: 14, hasta: 28,
                                                  inicio: inicio, cal: cal),
              let mediaPocoSueno = mediaMinutosAlta(estreses: estrPocoSueno, desde: 14, hasta: 28,
                                                     inicio: inicio, cal: cal)
        else { continue }

        sumaPocoSueno += mediaPocoSueno
        sumaNormal += mediaNormal
        cuentaOk += 1
    }

    guard cuentaOk > 0 else {
        Issue.record("Ninguna semilla produjo datos de estrés")
        return
    }

    let mediaPocoSueno = sumaPocoSueno / Double(cuentaOk)
    let mediaNormal = sumaNormal / Double(cuentaOk)

    #expect(mediaPocoSueno > mediaNormal,
            "Media entre semillas: pocoSueno (\(Int(mediaPocoSueno))) debería ser mayor que normal (\(Int(mediaNormal)))")
}

@Test(arguments: cincoSemillas)
// El estrés del día está siempre entre 0 y 3.
func estresEnRangoConWatchFalso(semilla: UInt64) {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)

    let estreses = generarEstres(
        tramos: [.normal(dias: 14), .pocoSueno(dias: 7), .entrenoFuerte(dias: 7)],
        semilla: semilla, inicio: inicio, cal: cal)

    #expect(!estreses.isEmpty)
    for e in estreses {
        #expect(e.estres >= 0 && e.estres <= 3,
                "Semilla \(semilla): estrés \(e.estres) fuera de rango en día \(e.dia)")
    }
}
