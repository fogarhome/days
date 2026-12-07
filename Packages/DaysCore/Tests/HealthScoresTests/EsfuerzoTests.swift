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

// MARK: - Tests de carga y esfuerzo (puntos conocidos)

@Suite("Carga y esfuerzo")
struct CargaEsfuerzoTests {
    @Test("Reserva por debajo de 0,30 no carga")
    func reservaBaja() {
        #expect(carga(minutos: 10, reserva: 0.29) == 0)
        #expect(carga(minutos: 10, reserva: 0.0) == 0)
        #expect(carga(minutos: 10, reserva: -0.1) == 0)
    }

    @Test("Reserva en el borde 0,30 sí carga")
    func reservaBorde() {
        let c = carga(minutos: 10, reserva: 0.30)
        #expect(c > 0)
    }

    @Test("Carga 0 → esfuerzo 0")
    func esfuerzoCero() {
        #expect(esfuerzo(carga: 0) == 0)
    }

    @Test("Carga 60 → esfuerzo 63")
    func esfuerzo60() {
        // 100 × (1 − e^(−1)) ≈ 63,21 → 63
        #expect(esfuerzo(carga: 60) == 63)
    }

    @Test("Esfuerzo máximo 100")
    func esfuerzoMaximo() {
        #expect(esfuerzo(carga: 10000) == 100)
    }

    @Test("Esfuerzo crece con la carga")
    func esfuerzoCreciente() {
        let e1 = esfuerzo(carga: 20)
        let e2 = esfuerzo(carga: 40)
        let e3 = esfuerzo(carga: 80)
        #expect(e1 < e2)
        #expect(e2 < e3)
    }
}

// MARK: - Tests de esfuerzoDia

@Suite("Esfuerzo del día")
struct EsfuerzoDiaTests {

    private let cal = calendarioUTC()

    @Test("Sin pulso devuelve nil")
    func sinPulso() {
        let dia = fecha(cal, 2026, 3, 15)
        let fuente = FuenteEnMemoria(datos: [])
        #expect(esfuerzoDia(dia: dia, fuente: fuente, calendario: cal) == nil)
    }

    @Test("El pulso dentro del sueño no carga")
    func pulsoEnSueno() {
        let dia = fecha(cal, 2026, 3, 15)
        // Sueño de 23:00 del día anterior a 07:00
        let cama = sueno(.enCama,
                         inicio: fecha(cal, 2026, 3, 14, 23, 0),
                         fin: fecha(cal, 2026, 3, 15, 7, 0))
        // Pulso solo dentro del sueño: 03:00 y 04:00
        let p1 = pulso(80, inicio: fecha(cal, 2026, 3, 15, 3, 0))
        let p2 = pulso(85, inicio: fecha(cal, 2026, 3, 15, 4, 0))

        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: [cama, p1, p2])
        let resultado = esfuerzoDia(dia: dia, fuente: fuente, calendario: cal)
        // Sin pulso fuera del sueño → nil
        #expect(resultado == nil)
    }

    @Test("Una muestra seguida de un hueco de 3 h cuenta 10 min")
    func hueco3Horas() {
        let dia = fecha(cal, 2026, 3, 15)
        // Dos muestras a 3 h de distancia, a 150 lpm
        let p1 = pulso(150, inicio: fecha(cal, 2026, 3, 15, 10, 0))
        let p2 = pulso(150, inicio: fecha(cal, 2026, 3, 15, 13, 0))

        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: [p1, p2])
        let resultado = esfuerzoDia(dia: dia, fuente: fuente, calendario: cal)!

        // Referencia estable: reposo 60, máximo 190 → reserva = (150−60)/(190−60) ≈ 0,692
        // Cada muestra dura 10 min (máximo). Si no hubiera cap,
        // la primera duraría 180 min. Con el cap, solo cuenta 10.
        // Calculamos la carga esperada con 2 × 10 min a reserva ~0,692
        let reserva = (150.0 - 60.0) / (190.0 - 60.0)
        let cargaPorMuestra = carga(minutos: 10, reserva: reserva)
        let cargaEsperada = cargaPorMuestra * 2
        let esfuerzoEsperado = esfuerzo(carga: cargaEsperada)
        #expect(resultado.esfuerzo == esfuerzoEsperado)
    }

    @Test("Activo y pasivo por separado")
    func activoPasivo() {
        let dia = fecha(cal, 2026, 3, 15)
        // Entreno de 10:00 a 10:30
        let e = entreno("Correr", inicio: fecha(cal, 2026, 3, 15, 10, 0),
                        fin: fecha(cal, 2026, 3, 15, 10, 30),
                        pulsoMedio: 155, pulsoMaximo: 175)

        // Pulso durante el entreno (cada 5 min), y pulso pasivo
        var muestras: [MuestraSalud] = [e]
        for m in stride(from: 0, to: 30, by: 5) {
            muestras.append(pulso(155, inicio: fecha(cal, 2026, 3, 15, 10, m)))
        }
        // Pulso pasivo a las 15:00
        muestras.append(pulso(80, inicio: fecha(cal, 2026, 3, 15, 15, 0)))

        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: muestras)
        let resultado = esfuerzoDia(dia: dia, fuente: fuente, calendario: cal)!

        #expect(resultado.activo > 0)
        #expect(resultado.pasivo >= 0)
        #expect(resultado.entrenos.count == 1)
        #expect(resultado.entrenos[0].tipo == "Correr")
        #expect(resultado.entrenos[0].esfuerzo > 0)
    }

    @Test("Zonas en sus bordes")
    func zonasBordes() {
        let dia = fecha(cal, 2026, 3, 15)
        // Reposo 60, máximo 190, guardia = 130
        // Zona 1: reserva [0,30, 0,50) → pulso [60+39, 60+65) = [99, 125)
        // Zona 2: reserva [0,50, 0,60) → pulso [125, 138)
        // Zona 3: reserva [0,60, 0,70) → pulso [138, 151)
        // Zona 4: reserva [0,70, 0,80) → pulso [151, 164)
        // Zona 5: reserva ≥ 0,80    → pulso ≥ 164

        // Una muestra en cada zona, cada 5 min para que cuente exactamente 5 min
        let muestras: [MuestraSalud] = [
            pulso(100, inicio: fecha(cal, 2026, 3, 15, 10, 0)),   // reserva 0.308 → zona 1
            pulso(126, inicio: fecha(cal, 2026, 3, 15, 10, 5)),   // reserva 0.508 → zona 2
            pulso(139, inicio: fecha(cal, 2026, 3, 15, 10, 10)),  // reserva 0.608 → zona 3
            pulso(152, inicio: fecha(cal, 2026, 3, 15, 10, 15)),  // reserva 0.708 → zona 4
            pulso(165, inicio: fecha(cal, 2026, 3, 15, 10, 20)),  // reserva 0.808 → zona 5
        ]

        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: muestras)
        let resultado = esfuerzoDia(dia: dia, fuente: fuente, calendario: cal)!

        // Cada zona debería tener ~5 minutos
        for z in 0..<5 {
            #expect(resultado.minutosPorZona[z] > 0,
                    "Zona \(z + 1) debería tener minutos")
        }
    }

    @Test("Muestras de 5 s suman minutos de zona")
    func zonasConMuestrasDeCincoSegundos() {
        let dia = fecha(cal, 2026, 3, 15)
        // 30 min de pulso 140 (zona 3) con una muestra cada 5 s, como en un entreno
        let inicio = fecha(cal, 2026, 3, 15, 10, 0)
        let muestras = (0..<360).map { pulso(140, inicio: inicio.addingTimeInterval(Double($0) * 5)) }
        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: muestras)
        let resultado = esfuerzoDia(dia: dia, fuente: fuente, calendario: cal)!
        // 359 × 5 s + la última (10 min como máximo) ≈ 40 min
        #expect(resultado.minutosPorZona[2] >= 29)
    }

    @Test("Referencia provisional con pocos datos")
    func referenciaProvisional() {
        let cal = calendarioUTC()
        let dia = fecha(cal, 2026, 3, 15)
        // Solo unas muestras, sin historia → provisional
        let fuente = FuenteEnMemoria(datos: [
            pulso(120, inicio: fecha(cal, 2026, 3, 15, 12, 0))
        ])
        let resultado = esfuerzoDia(dia: dia, fuente: fuente, calendario: cal)!
        #expect(resultado.referencia.provisional)
        #expect(resultado.referencia.reposo == 60)
        #expect(resultado.referencia.maximo == 190)
    }

    @Test("Día del cambio de hora (29-03-2026, Europe/Madrid, 23 h)")
    func cambioDeHora() {
        let cal = calendarioMadrid()
        // El 29-03-2026 a las 02:00 pasa a las 03:00 → el día tiene 23 h
        let dia = fecha(cal, 2026, 3, 29)
        let diaSig = fecha(cal, 2026, 3, 30)

        // El día tiene 23 h, no 24
        let duracion = diaSig.timeIntervalSince(dia)
        #expect(duracion == 23 * 3600)

        // Pulso repartido por la mañana y la tarde
        var muestras: [MuestraSalud] = []
        for h in [8, 10, 14, 16, 18, 20] {
            muestras.append(pulso(100, inicio: fecha(cal, 2026, 3, 29, h, 0)))
        }
        let fuente = fuenteConReferenciaEstable(cal: cal, dia: dia, extra: muestras)
        let resultado = esfuerzoDia(dia: dia, fuente: fuente, calendario: cal)

        // Debe devolver un resultado, no nil ni duplicado
        #expect(resultado != nil)
        #expect(resultado!.esfuerzo > 0)
        // El esfuerzo no debe ser anormalmente alto (no duplica)
        #expect(resultado!.esfuerzo < 50)
    }

    @Test("pulsoReferencia con historia suficiente no es provisional")
    func referenciaConHistoria() {
        let cal = calendarioUTC()
        let dia = fecha(cal, 2026, 3, 15)
        var muestras: [MuestraSalud] = []

        // 60 días de pulso reposo en sueño (necesitamos muestras de sueño + pulso)
        for d in 1...60 {
            let diaPrev = fecha(cal, 2026, 1, 14 + d)  // 15 ene a 15 mar
            let noche = sueno(.enCama,
                              inicio: diaPrev.addingTimeInterval(-8 * 3600),
                              fin: diaPrev)
            muestras.append(noche)
            // Pulso dentro del sueño
            muestras.append(pulso(55, inicio: diaPrev.addingTimeInterval(-4 * 3600)))
        }

        // 3 entrenos con pulso máximo conocido
        for d in [1, 8, 15] {
            let diaE = fecha(cal, 2026, 2, d, 10, 0)
            muestras.append(entreno("Correr",
                                     inicio: diaE,
                                     fin: diaE.addingTimeInterval(3600),
                                     pulsoMedio: 150, pulsoMaximo: 185))
        }

        let fuente = FuenteEnMemoria(datos: muestras)
        let ref = pulsoReferencia(fuente, dia: dia, calendario: cal)
        #expect(!ref.provisional)
        #expect(ref.reposo == 55)
        #expect(ref.maximo == 185)
    }
}

// MARK: - Helper: fuente con referencia estable

/// Crea una fuente con historia suficiente para que la referencia no sea provisional
/// (reposo ~60, máximo ~190), más las muestras extra del test.
private func fuenteConReferenciaEstable(
    cal: Calendar,
    dia: Date,
    extra: [MuestraSalud]
) -> FuenteEnMemoria {
    var muestras = extra

    // 10 días de sueño con pulso reposo ~60 (suficiente para ≥7)
    for d in 1...10 {
        guard let diaPrev = cal.date(byAdding: .day, value: -d, to: cal.startOfDay(for: dia)) else { continue }
        let noche = sueno(.enCama,
                          inicio: diaPrev.addingTimeInterval(-8 * 3600),
                          fin: diaPrev)
        muestras.append(noche)
        muestras.append(pulso(60, inicio: diaPrev.addingTimeInterval(-4 * 3600)))
    }

    // 3 entrenos con pulso máximo 190
    for d in [5, 10, 15] {
        guard let diaE = cal.date(byAdding: .day, value: -d, to: cal.startOfDay(for: dia)) else { continue }
        let inicioE = diaE.addingTimeInterval(10 * 3600)
        muestras.append(entreno("Correr",
                                 inicio: inicioE,
                                 fin: inicioE.addingTimeInterval(3600),
                                 pulsoMedio: 150, pulsoMaximo: 190))
    }

    return FuenteEnMemoria(datos: muestras)
}
