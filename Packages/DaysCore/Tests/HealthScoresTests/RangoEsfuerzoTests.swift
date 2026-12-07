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

/// Crea un EsfuerzoDia simplificado con solo el esfuerzo y el día.
private func esfuerzoDiaSimple(
    _ cal: Calendar,
    anyo: Int, mes: Int, d: Int,
    esfuerzo: Int
) -> EsfuerzoDia {
    EsfuerzoDia(
        dia: dia(cal, anyo, mes, d),
        esfuerzo: esfuerzo,
        activo: 0,
        pasivo: esfuerzo,
        entrenos: [],
        minutosPorZona: [0, 0, 0, 0, 0],
        referencia: PulsoReferencia(reposo: 60, maximo: 190, provisional: false)
    )
}

// MARK: - Tests de rangoEsfuerzo

@Suite("Rango de esfuerzo")
struct RangoEsfuerzoTests {

    private let cal = calendarioUTC()

    @Test("nil con 6 días de datos")
    func pocoDias() {
        // Solo 6 días en los 14 anteriores → nil
        let hoy = dia(cal, 2026, 3, 15)
        let esfuerzos = (1...6).map { d in
            esfuerzoDiaSimple(cal, anyo: 2026, mes: 3, d: 15 - d, esfuerzo: 50)
        }
        let rango = rangoEsfuerzo(esfuerzos: esfuerzos, dia: hoy,
                                   nivelRecuperacion: nil, calendario: cal)
        #expect(rango == nil)
    }

    @Test("Con 7 días devuelve rango")
    func sieteDias() {
        let hoy = dia(cal, 2026, 3, 15)
        let esfuerzos = (1...7).map { d in
            esfuerzoDiaSimple(cal, anyo: 2026, mes: 3, d: 15 - d, esfuerzo: 50)
        }
        let rango = rangoEsfuerzo(esfuerzos: esfuerzos, dia: hoy,
                                   nivelRecuperacion: nil, calendario: cal)
        #expect(rango != nil)
    }

    @Test("Factor muyBien = 1,15")
    func factorMuyBien() {
        let hoy = dia(cal, 2026, 3, 15)
        // Mediana = 60, factor 1,15 → centro 69 → [59, 79] → redondeado a 5: [60, 80]
        let esfuerzos = (1...10).map { d in
            esfuerzoDiaSimple(cal, anyo: 2026, mes: 3, d: 15 - d, esfuerzo: 60)
        }
        let rango = rangoEsfuerzo(esfuerzos: esfuerzos, dia: hoy,
                                   nivelRecuperacion: .muyBien, calendario: cal)!
        #expect(rango.bajo == 60)
        #expect(rango.alto == 80)
    }

    @Test("Factor bien = 1,0")
    func factorBien() {
        let hoy = dia(cal, 2026, 3, 15)
        let esfuerzos = (1...10).map { d in
            esfuerzoDiaSimple(cal, anyo: 2026, mes: 3, d: 15 - d, esfuerzo: 50)
        }
        let rango = rangoEsfuerzo(esfuerzos: esfuerzos, dia: hoy,
                                   nivelRecuperacion: .bien, calendario: cal)!
        // centro = 50 → [40, 60]
        #expect(rango.bajo == 40)
        #expect(rango.alto == 60)
    }

    @Test("Factor justo = 0,8")
    func factorJusto() {
        let hoy = dia(cal, 2026, 3, 15)
        let esfuerzos = (1...10).map { d in
            esfuerzoDiaSimple(cal, anyo: 2026, mes: 3, d: 15 - d, esfuerzo: 50)
        }
        let rango = rangoEsfuerzo(esfuerzos: esfuerzos, dia: hoy,
                                   nivelRecuperacion: .justo, calendario: cal)!
        // centro = 40 → [30, 50]
        #expect(rango.bajo == 30)
        #expect(rango.alto == 50)
    }

    @Test("Factor suave = 0,6")
    func factorSuave() {
        let hoy = dia(cal, 2026, 3, 15)
        let esfuerzos = (1...10).map { d in
            esfuerzoDiaSimple(cal, anyo: 2026, mes: 3, d: 15 - d, esfuerzo: 50)
        }
        let rango = rangoEsfuerzo(esfuerzos: esfuerzos, dia: hoy,
                                   nivelRecuperacion: .suave, calendario: cal)!
        // centro = 30 → [20, 40]
        #expect(rango.bajo == 20)
        #expect(rango.alto == 40)
    }

    @Test("Sin recuperación usa factor 1,0")
    func sinRecuperacion() {
        let hoy = dia(cal, 2026, 3, 15)
        let esfuerzos = (1...10).map { d in
            esfuerzoDiaSimple(cal, anyo: 2026, mes: 3, d: 15 - d, esfuerzo: 50)
        }
        let rango = rangoEsfuerzo(esfuerzos: esfuerzos, dia: hoy,
                                   nivelRecuperacion: nil, calendario: cal)!
        // Igual que .bien → [40, 60]
        #expect(rango.bajo == 40)
        #expect(rango.alto == 60)
    }

    @Test("Redondeo a 5")
    func redondeoA5() {
        let hoy = dia(cal, 2026, 3, 15)
        // Mediana = 43, factor 1,0 → centro 43 → [33, 53] → redondeado: [35, 55]
        let esfuerzos = (1...10).map { d in
            esfuerzoDiaSimple(cal, anyo: 2026, mes: 3, d: 15 - d, esfuerzo: 43)
        }
        let rango = rangoEsfuerzo(esfuerzos: esfuerzos, dia: hoy,
                                   nivelRecuperacion: .bien, calendario: cal)!
        #expect(rango.bajo == 35)
        #expect(rango.alto == 55)
    }

    @Test("Rango acotado en 0")
    func acotadoEnCero() {
        let hoy = dia(cal, 2026, 3, 15)
        // Mediana = 5, factor 0,6 → centro 3 → [-7, 13] → acotado y redondeado: [0, 15]
        let esfuerzos = (1...10).map { d in
            esfuerzoDiaSimple(cal, anyo: 2026, mes: 3, d: 15 - d, esfuerzo: 5)
        }
        let rango = rangoEsfuerzo(esfuerzos: esfuerzos, dia: hoy,
                                   nivelRecuperacion: .suave, calendario: cal)!
        #expect(rango.bajo == 0)
        #expect(rango.alto >= 0)
    }

    @Test("Rango acotado en 100")
    func acotadoEn100() {
        let hoy = dia(cal, 2026, 3, 15)
        // Mediana = 95, factor 1,15 → centro 109,25 → [99,25, 119,25] → acotado y redondeado: [100, 100]
        let esfuerzos = (1...10).map { d in
            esfuerzoDiaSimple(cal, anyo: 2026, mes: 3, d: 15 - d, esfuerzo: 95)
        }
        let rango = rangoEsfuerzo(esfuerzos: esfuerzos, dia: hoy,
                                   nivelRecuperacion: .muyBien, calendario: cal)!
        #expect(rango.alto == 100)
    }

    @Test("Posición porDebajo")
    func posicionPorDebajo() {
        let rango = RangoEsfuerzo(bajo: 40, alto: 60)
        #expect(rango.posicion(39) == .porDebajo)
        #expect(rango.posicion(0) == .porDebajo)
    }

    @Test("Posición dentro")
    func posicionDentro() {
        let rango = RangoEsfuerzo(bajo: 40, alto: 60)
        #expect(rango.posicion(40) == .dentro)
        #expect(rango.posicion(50) == .dentro)
        #expect(rango.posicion(60) == .dentro)
    }

    @Test("Posición porEncima")
    func posicionPorEncima() {
        let rango = RangoEsfuerzo(bajo: 40, alto: 60)
        #expect(rango.posicion(61) == .porEncima)
        #expect(rango.posicion(100) == .porEncima)
    }

    @Test("No cuenta el día de hoy ni días fuera de los 14 anteriores")
    func soloAnteriores() {
        let hoy = dia(cal, 2026, 3, 15)
        // 6 días en los 14 anteriores + el propio día → solo 6 anteriores → nil
        var esfuerzos = (1...6).map { d in
            esfuerzoDiaSimple(cal, anyo: 2026, mes: 3, d: 15 - d, esfuerzo: 50)
        }
        // Añadir el propio día y un día de hace 15
        esfuerzos.append(esfuerzoDiaSimple(cal, anyo: 2026, mes: 3, d: 15, esfuerzo: 50))
        esfuerzos.append(esfuerzoDiaSimple(cal, anyo: 2026, mes: 2, d: 28, esfuerzo: 50))

        let rango = rangoEsfuerzo(esfuerzos: esfuerzos, dia: hoy,
                                   nivelRecuperacion: nil, calendario: cal)
        #expect(rango == nil)
    }
}

// MARK: - Tests de bandaEsfuerzo

@Suite("Banda de esfuerzo")
struct BandaEsfuerzoTests {

    private let cal = calendarioUTC()

    @Test("Banda p25…p75 con datos uniformes")
    func bandaUniforme() {
        let hoy = dia(cal, 2026, 3, 15)
        // 20 días de esfuerzo 30 y 20 de esfuerzo 60
        var esfuerzos: [EsfuerzoDia] = []
        for d in 1...20 {
            esfuerzos.append(esfuerzoDiaSimple(cal, anyo: 2026, mes: 2, d: 13 + d, esfuerzo: 30))
        }
        for d in 1...20 {
            esfuerzos.append(esfuerzoDiaSimple(cal, anyo: 2026, mes: 3, d: d, esfuerzo: 60))
        }

        let banda = bandaEsfuerzo(esfuerzos: esfuerzos, dia: hoy, calendario: cal)
        #expect(banda != nil)
        #expect(banda!.lowerBound <= banda!.upperBound)
        // Con mitad 30 mitad 60, p25 ≈ 30, p75 ≈ 60
        #expect(banda!.lowerBound >= 29)
        #expect(banda!.upperBound <= 61)
    }

    @Test("nil sin datos")
    func sinDatos() {
        let hoy = dia(cal, 2026, 3, 15)
        let banda = bandaEsfuerzo(esfuerzos: [], dia: hoy, calendario: cal)
        #expect(banda == nil)
    }

    @Test("Solo días anteriores, no futuros")
    func soloAnteriores() {
        let hoy = dia(cal, 2026, 3, 15)
        // Solo un día futuro
        let esfuerzos = [esfuerzoDiaSimple(cal, anyo: 2026, mes: 3, d: 16, esfuerzo: 50)]
        let banda = bandaEsfuerzo(esfuerzos: esfuerzos, dia: hoy, calendario: cal)
        #expect(banda == nil)
    }
}

// MARK: - Tests de suenoNecesario

@Suite("Sueño necesario")
struct SuenoNecesarioTests {

    @Test("Sin esfuerzo ni enfermo: solo la referencia")
    func soloReferencia() {
        let h = suenoNecesario(referenciaHoras: 8, esfuerzoHoy: nil, enfermo: false)
        #expect(h == 8)
    }

    @Test("Esfuerzo 49: sin bonus")
    func esfuerzo49() {
        let h = suenoNecesario(referenciaHoras: 8, esfuerzoHoy: 49, enfermo: false)
        #expect(h == 8)
    }

    @Test("Esfuerzo 50: +15 min")
    func esfuerzo50() {
        let h = suenoNecesario(referenciaHoras: 8, esfuerzoHoy: 50, enfermo: false)
        #expect(h == 8.25)
    }

    @Test("Esfuerzo 69: +15 min (no llega a 70)")
    func esfuerzo69() {
        let h = suenoNecesario(referenciaHoras: 8, esfuerzoHoy: 69, enfermo: false)
        #expect(h == 8.25)
    }

    @Test("Esfuerzo 70: +30 min")
    func esfuerzo70() {
        let h = suenoNecesario(referenciaHoras: 8, esfuerzoHoy: 70, enfermo: false)
        #expect(h == 8.5)
    }

    @Test("Esfuerzo 100: +30 min")
    func esfuerzo100() {
        let h = suenoNecesario(referenciaHoras: 8, esfuerzoHoy: 100, enfermo: false)
        #expect(h == 8.5)
    }

    @Test("Enfermo: +30 min")
    func enfermo() {
        let h = suenoNecesario(referenciaHoras: 8, esfuerzoHoy: nil, enfermo: true)
        #expect(h == 8.5)
    }

    @Test("Esfuerzo 70 + enfermo: +60 min")
    func esfuerzo70YEnfermo() {
        let h = suenoNecesario(referenciaHoras: 8, esfuerzoHoy: 70, enfermo: true)
        #expect(h == 9.0)
    }

    @Test("Máximo 10 h")
    func maximo() {
        let h = suenoNecesario(referenciaHoras: 9.5, esfuerzoHoy: 70, enfermo: true)
        // 9,5 + 0,5 + 0,5 = 10,5 → 10
        #expect(h == 10)
    }

    @Test("Referencia alta sin bonuses no pasa de la referencia")
    func referenciaAlta() {
        let h = suenoNecesario(referenciaHoras: 9.5, esfuerzoHoy: nil, enfermo: false)
        #expect(h == 9.5)
    }
}
