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

private func pulso(_ bpm: Double, inicio: Date) -> MuestraSalud {
    MuestraSalud(tipo: .pulso, inicio: inicio, fin: inicio,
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

/// Crea una fuente con historia mínima de 14 días para que el pulso de referencia de esfuerzo
/// (reposo ~60, máximo ~190) no sea provisional, pero SIN datos suficientes para Recuperación
/// (no hay resúmenes de VFC ni pulso reposo en sueño de 14 noches → Recuperación no `.lista`).
/// El despertar es a las 07:00 (sin noche de sueño del día).
private func fuenteSinRecuperacion(
    cal: Calendar,
    dia: Date,
    extra: [MuestraSalud]
) -> FuenteEnMemoria {
    var muestras = extra

    // 14 días previos: pulso diurno abundante para que PulsoTranquilo no sea provisional
    for d in 1...14 {
        guard let diaPrev = cal.date(byAdding: .day, value: -d, to: cal.startOfDay(for: dia)) else { continue }
        for m in 0..<30 {
            muestras.append(pulso(70, inicio: diaPrev.addingTimeInterval(9 * 3600 + Double(m) * 300)))
        }
    }

    // 3 entrenos para PulsoReferencia no provisional
    for d in [5, 10, 15] {
        guard let diaE = cal.date(byAdding: .day, value: -d, to: cal.startOfDay(for: dia)) else { continue }
        let inicioE = diaE.addingTimeInterval(16 * 3600)
        muestras.append(entreno("Correr", inicio: inicioE,
                                 fin: inicioE.addingTimeInterval(3600),
                                 pulsoMedio: 150, pulsoMaximo: 190))
    }

    return FuenteEnMemoria(datos: muestras)
}

// MARK: - Tests de energiaDia

@Suite("Energía del día")
struct EnergiaDiaTests {

    private let cal = calendarioUTC()

    @Test("Sin estrés ni entreno, cada tramo baja 0,25")
    func sinEstresNiEntreno() {
        let dia = fecha(cal, 2026, 3, 15)
        let finDia = fecha(cal, 2026, 3, 16)

        // Pulso bajo (65 lpm): estrés ≈ 0, reserva (65-60)/(190-60) = 0,038 < 0,30 → carga = 0
        // Repartir cada 15 min desde las 07:00 durante 2,5 h = 10 tramos
        var muestras: [MuestraSalud] = []
        for i in 0..<11 {
            muestras.append(pulso(65, inicio: fecha(cal, 2026, 3, 15, 7, i * 15)))
        }

        let fuente = fuenteSinRecuperacion(cal: cal, dia: dia, extra: muestras)
        let resultado = energiaDia(dia: dia, hasta: finDia, fuente: fuente, calendario: cal)!

        // Sin Recuperación → inicio 60, provisional
        #expect(resultado.inicio == 60)
        #expect(resultado.provisional)

        // Cada tramo: gasto = 0,5; recarga = 0,25; neto = −0,25
        // Tras 10 tramos: 60 − 2,5 = 57,5
        for i in 0..<10 {
            let baja = resultado.puntos[i].valor - resultado.puntos[i + 1].valor
            #expect(abs(baja - 0.25) < 0.01, "El tramo \(i) bajó \(baja), no 0,25")
        }
        let esperado = 60.0 - 10 * 0.25
        #expect(abs(resultado.puntos[10].valor - esperado) < 0.01,
                "Tras 10 tramos la energía debería ser \(esperado), fue \(resultado.puntos[10].valor)")
    }

    @Test("Un tramo de entreno baja más que uno tranquilo")
    func entrenoMas() {
        let dia = fecha(cal, 2026, 3, 15)
        let finDia = fecha(cal, 2026, 3, 16)

        // 2 tramos: el primero tranquilo (65 lpm), el segundo con entreno (160 lpm)
        let muestras: [MuestraSalud] = [
            // Tramo 1: 07:00–07:15 (tranquilo)
            pulso(65, inicio: fecha(cal, 2026, 3, 15, 7, 0)),
            // Tramo 2: 07:15–07:30 (entreno)
            pulso(160, inicio: fecha(cal, 2026, 3, 15, 7, 15)),
            entreno("Correr",
                    inicio: fecha(cal, 2026, 3, 15, 7, 15),
                    fin: fecha(cal, 2026, 3, 15, 7, 30),
                    pulsoMedio: 160, pulsoMaximo: 175),
            // Cierre
            pulso(65, inicio: fecha(cal, 2026, 3, 15, 7, 30)),
        ]

        let fuente = fuenteSinRecuperacion(cal: cal, dia: dia, extra: muestras)
        let resultado = energiaDia(dia: dia, hasta: finDia, fuente: fuente, calendario: cal)!

        // El primer tramo tiene gasto bajo; el segundo, más alto (con carga y sin recarga)
        let bajadaTranquilo = resultado.puntos[0].valor - resultado.puntos[1].valor
        let bajadaEntreno = resultado.puntos[1].valor - resultado.puntos[2].valor
        #expect(bajadaEntreno > bajadaTranquilo,
                "Entreno bajó \(bajadaEntreno), tranquilo bajó \(bajadaTranquilo)")
    }

    @Test("Nunca sale de 0 a 100")
    func nuncaSaleDeRango() {
        let dia = fecha(cal, 2026, 3, 15)
        let finDia = fecha(cal, 2026, 3, 16)

        // Pulso muy alto todo el día para agotar la energía
        var muestras: [MuestraSalud] = []
        for h in 7..<23 {
            for m in stride(from: 0, to: 60, by: 5) {
                muestras.append(pulso(180, inicio: fecha(cal, 2026, 3, 15, h, m)))
            }
        }

        let fuente = fuenteSinRecuperacion(cal: cal, dia: dia, extra: muestras)
        let resultado = energiaDia(dia: dia, hasta: finDia, fuente: fuente, calendario: cal)!

        for punto in resultado.puntos {
            #expect(punto.valor >= 0 && punto.valor <= 100,
                    "Energía fuera de rango: \(punto.valor)")
        }
    }

    @Test("Sin Recuperación, empieza en 60 provisional")
    func sinRecuperacion() {
        let dia = fecha(cal, 2026, 3, 15)
        let finDia = fecha(cal, 2026, 3, 16)

        let fuente = fuenteSinRecuperacion(cal: cal, dia: dia, extra: [
            pulso(70, inicio: fecha(cal, 2026, 3, 15, 10, 0))
        ])
        let resultado = energiaDia(dia: dia, hasta: finDia, fuente: fuente, calendario: cal)!
        #expect(resultado.inicio == 60)
        #expect(resultado.provisional)
    }

    @Test("Ahora es el último punto e inicio − gastado + recargado ≈ ahora")
    func contabilidad() {
        let dia = fecha(cal, 2026, 3, 15)
        let finDia = fecha(cal, 2026, 3, 16)

        // Patrón mixto para que haya gasto y recarga sin llegar a 0
        var muestras: [MuestraSalud] = []
        for h in 7..<14 {
            for m in stride(from: 0, to: 60, by: 15) {
                muestras.append(pulso(75, inicio: fecha(cal, 2026, 3, 15, h, m)))
            }
        }

        let fuente = fuenteSinRecuperacion(cal: cal, dia: dia, extra: muestras)
        let resultado = energiaDia(dia: dia, hasta: finDia, fuente: fuente, calendario: cal)!

        #expect(resultado.ahora == resultado.puntos.last!.valor)

        // La contabilidad debe cuadrar (sin recortes en 0/100)
        // Si no tocó 0 ni 100, inicio − gastado + recargado = ahora
        let nuncaToco = resultado.puntos.allSatisfy { $0.valor > 0 && $0.valor < 100 }
        #expect(nuncaToco)
        let esperado = resultado.inicio - resultado.gastado + resultado.recargado
        #expect(abs(esperado - resultado.ahora) < 0.01,
                "Contabilidad: \(resultado.inicio) − \(resultado.gastado) + \(resultado.recargado) = \(esperado), pero ahora = \(resultado.ahora)")
    }

    @Test("Sin pulso ni Recuperación devuelve nil")
    func sinDato() {
        let dia = fecha(cal, 2026, 3, 15)
        let finDia = fecha(cal, 2026, 3, 16)
        let fuente = FuenteEnMemoria(datos: [])
        #expect(energiaDia(dia: dia, hasta: finDia, fuente: fuente, calendario: cal) == nil)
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

/// Genera energía para los días de un escenario con WatchFalso.
private func generarEnergias(
    tramos: [Tramo],
    semilla: UInt64,
    inicio: Date,
    cal: Calendar,
    offsetDesde: Int,
    offsetHasta: Int
) -> [EnergiaDia] {
    let escenario = Escenario(inicio: inicio, tramos: tramos)
    let watchFalso = WatchFalso(perfil: .generico, escenario: escenario,
                                semilla: semilla, calendario: cal)

    var resultados: [EnergiaDia] = []
    for offset in offsetDesde..<offsetHasta {
        let d = cal.date(byAdding: .day, value: offset, to: inicio)!
        let dInicio = cal.startOfDay(for: d)
        let finDia = cal.date(byAdding: .day, value: 1, to: dInicio)!
        if let e = energiaDia(dia: d, hasta: finDia, fuente: watchFalso, calendario: cal) {
            resultados.append(e)
        }
    }
    return resultados
}

private let cincoSemillas: [UInt64] = [1, 2, 3, 4, 5]

@Test("En los días normal la energía acaba más baja que como empezó (media entre semillas)")
func energiaBajaDuranteElDia() {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)

    for semilla in cincoSemillas {
        let energias = generarEnergias(
            tramos: [.normal(dias: 28)],
            semilla: semilla, inicio: inicio, cal: cal,
            offsetDesde: 14, offsetHasta: 28)

        #expect(!energias.isEmpty, "Semilla \(semilla): sin días")
        #expect(energias.allSatisfy { $0.ahora < $0.inicio },
                "Semilla \(semilla): algún día normal no acabó con menos energía")
    }
}

@Test("Lo gastado es, de media entre semillas, mayor en entrenoFuerte que en normal")
func gastadoMayorConEntreno() {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)

    var sumaGastadoFuerte = 0.0
    var cuentaFuerte = 0
    var sumaGastadoNormal = 0.0
    var cuentaNormal = 0

    for semilla in cincoSemillas {
        let energiasFuerte = generarEnergias(
            tramos: [.normal(dias: 14), .entrenoFuerte(dias: 14)],
            semilla: semilla, inicio: inicio, cal: cal,
            offsetDesde: 14, offsetHasta: 28)

        let energiasNormal = generarEnergias(
            tramos: [.normal(dias: 28)],
            semilla: semilla, inicio: inicio, cal: cal,
            offsetDesde: 14, offsetHasta: 28)

        for e in energiasFuerte {
            sumaGastadoFuerte += e.gastado
            cuentaFuerte += 1
        }
        for e in energiasNormal {
            sumaGastadoNormal += e.gastado
            cuentaNormal += 1
        }
    }

    guard cuentaFuerte > 0, cuentaNormal > 0 else {
        Issue.record("Faltan datos de energía")
        return
    }

    let mediaFuerte = sumaGastadoFuerte / Double(cuentaFuerte)
    let mediaNormal = sumaGastadoNormal / Double(cuentaNormal)

    #expect(mediaFuerte > mediaNormal,
            "Gastado entrenoFuerte (\(Int(mediaFuerte))) debería ser mayor que normal (\(Int(mediaNormal)))")
}

@Test("Inicio es, de media entre semillas, menor en enfermo que en normal")
func inicioMenorEnEnfermo() {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)

    var sumaInicioEnfermo = 0.0
    var cuentaEnfermo = 0
    var sumaInicioNormal = 0.0
    var cuentaNormal = 0

    for semilla in cincoSemillas {
        let energiasEnfermo = generarEnergias(
            tramos: [.normal(dias: 14), .enfermo(dias: 4)],
            semilla: semilla, inicio: inicio, cal: cal,
            offsetDesde: 14, offsetHasta: 18)

        let energiasNormal = generarEnergias(
            tramos: [.normal(dias: 18)],
            semilla: semilla, inicio: inicio, cal: cal,
            offsetDesde: 14, offsetHasta: 18)

        for e in energiasEnfermo {
            sumaInicioEnfermo += e.inicio
            cuentaEnfermo += 1
        }
        for e in energiasNormal {
            sumaInicioNormal += e.inicio
            cuentaNormal += 1
        }
    }

    guard cuentaEnfermo > 0, cuentaNormal > 0 else {
        Issue.record("Faltan datos de energía")
        return
    }

    let mediaEnfermo = sumaInicioEnfermo / Double(cuentaEnfermo)
    let mediaNormal = sumaInicioNormal / Double(cuentaNormal)

    #expect(mediaEnfermo < mediaNormal,
            "Inicio enfermo (\(Int(mediaEnfermo))) debería ser menor que normal (\(Int(mediaNormal)))")
}
