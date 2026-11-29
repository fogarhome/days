import Foundation
import Testing
@testable import WatchFalso

@Suite struct CuerpoTests {

    /// Calendario fijo para los tests: Europe/Madrid (con cambio de hora).
    private static let calendario: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return cal
    }()

    /// Genera una fecha con el calendario de los tests.
    private func fecha(_ anio: Int, _ mes: Int, _ dia: Int) -> Date {
        Self.calendario.date(from: DateComponents(year: anio, month: mes, day: dia))!
    }

    // MARK: - Tests requeridos

    @Test func mismaSemillaMismosDias() {
        let cal = Self.calendario
        let escenario = Escenario(inicio: fecha(2026, 6, 1), tramos: [
            .normal(dias: 7), .pocoSueno(dias: 3), .entrenoFuerte(dias: 4)
        ])

        var cuerpo1 = CuerpoSimulado(perfil: .generico, semilla: 42, calendario: cal)
        var cuerpo2 = CuerpoSimulado(perfil: .generico, semilla: 42, calendario: cal)
        let dias1 = cuerpo1.simular(escenario)
        let dias2 = cuerpo2.simular(escenario)

        #expect(dias1.count == dias2.count)
        for (a, b) in zip(dias1, dias2) {
            #expect(a.fecha == b.fecha)
            #expect(a.estado == b.estado)
            #expect(a.suenoHoras == b.suenoHoras)
            #expect(a.acostarse == b.acostarse)
            #expect(a.entreno == b.entreno)
            #expect(a.conReloj == b.conReloj)
        }
    }

    @Test func enfermoSubeElCansancio() {
        let cal = Self.calendario
        let escenarioNormal = Escenario(inicio: fecha(2026, 3, 1), tramos: [.normal(dias: 10)])
        let escenarioEnfermo = Escenario(inicio: fecha(2026, 3, 1), tramos: [
            .normal(dias: 5), .enfermo(dias: 5)
        ])

        var cuerpoN = CuerpoSimulado(perfil: .generico, semilla: 99, calendario: cal)
        var cuerpoE = CuerpoSimulado(perfil: .generico, semilla: 99, calendario: cal)
        let diasN = cuerpoN.simular(escenarioNormal)
        let diasE = cuerpoE.simular(escenarioEnfermo)

        // El cansancio de los últimos 5 días (enfermo) debe ser mayor que los normales
        let cansancioNormalFinal = diasN.suffix(5).map(\.estado.cansancio).reduce(0.0, +) / 5.0
        let cansancioEnfermoFinal = diasE.suffix(5).map(\.estado.cansancio).reduce(0.0, +) / 5.0
        #expect(cansancioEnfermoFinal > cansancioNormalFinal,
                "El cansancio estando enfermo (\(cansancioEnfermoFinal)) debe superar al normal (\(cansancioNormalFinal))")
    }

    @Test func pocoSuenoAcortaLasNoches() {
        let cal = Self.calendario
        let escenario = Escenario(inicio: fecha(2026, 4, 1), tramos: [
            .normal(dias: 7), .pocoSueno(dias: 7)
        ])

        var cuerpo = CuerpoSimulado(perfil: .generico, semilla: 55, calendario: cal)
        let dias = cuerpo.simular(escenario)

        let suenoNormal = dias.prefix(7).compactMap(\.suenoHoras)
        let suenoCorto = dias.suffix(7).compactMap(\.suenoHoras)

        #expect(!suenoNormal.isEmpty && !suenoCorto.isEmpty)
        let mediaNormal = suenoNormal.reduce(0.0, +) / Double(suenoNormal.count)
        let mediaCorta = suenoCorto.reduce(0.0, +) / Double(suenoCorto.count)
        #expect(mediaCorta < mediaNormal,
                "El sueño con poco sueño (\(mediaCorta) h) debe ser menor que el normal (\(mediaNormal) h)")
    }

    @Test func entrenoFuerteSubeLaCargaAguda() {
        let cal = Self.calendario
        let escenarioSuave = Escenario(inicio: fecha(2026, 5, 1), tramos: [.normal(dias: 14)])
        let escenarioFuerte = Escenario(inicio: fecha(2026, 5, 1), tramos: [
            .normal(dias: 7), .entrenoFuerte(dias: 7)
        ])

        var cuerpoS = CuerpoSimulado(perfil: .generico, semilla: 77, calendario: cal)
        var cuerpoF = CuerpoSimulado(perfil: .generico, semilla: 77, calendario: cal)
        let diasS = cuerpoS.simular(escenarioSuave)
        let diasF = cuerpoF.simular(escenarioFuerte)

        #expect(!diasS.isEmpty && !diasF.isEmpty)
        let cargaSuave = diasS[diasS.count - 1].estado.cargaAguda
        let cargaFuerte = diasF[diasF.count - 1].estado.cargaAguda
        #expect(cargaFuerte > cargaSuave,
                "Carga aguda con entreno fuerte (\(cargaFuerte)) debe superar a la normal (\(cargaSuave))")
    }

    @Test func sinRelojMarcaConRelojFalse() {
        let cal = Self.calendario
        let escenario = Escenario(inicio: fecha(2026, 7, 1), tramos: [
            .normal(dias: 3), .sinReloj(dias: 3), .normal(dias: 3)
        ])

        var cuerpo = CuerpoSimulado(perfil: .generico, semilla: 10, calendario: cal)
        let dias = cuerpo.simular(escenario)

        #expect(dias.count == 9)
        for i in 0..<3 { #expect(dias[i].conReloj) }
        for i in 3..<6 {
            #expect(!dias[i].conReloj)
            #expect(dias[i].suenoHoras == nil)
            #expect(dias[i].acostarse == nil)
            #expect(!dias[i].entreno)
        }
        for i in 6..<9 { #expect(dias[i].conReloj) }
    }

    @Test func cambioDeHoraNoDuplicaDias() {
        let cal = Self.calendario
        // El cambio de hora en Europe/Madrid otoño 2026 es el 25 de octubre.
        // 14 días desde el 19 de octubre cubren el cambio de hora.
        let escenario = Escenario(inicio: fecha(2026, 10, 19), tramos: [.normal(dias: 14)])

        var cuerpo = CuerpoSimulado(perfil: .generico, semilla: 1, calendario: cal)
        let dias = cuerpo.simular(escenario)

        #expect(dias.count == 14, "Debe haber exactamente 14 días simulados")

        // Todas las fechas deben ser distintas
        let fechas = dias.map(\.fecha)
        let unicas = Set(fechas)
        #expect(unicas.count == 14, "Todas las fechas deben ser distintas")

        // Cada fecha debe ser exactamente un día después de la anterior
        for i in 1..<dias.count {
            let componentes = cal.dateComponents([.day], from: dias[i - 1].fecha, to: dias[i].fecha)
            #expect(componentes.day == 1,
                    "El día \(i) debe ser exactamente 1 día después del anterior")
        }
    }
}
