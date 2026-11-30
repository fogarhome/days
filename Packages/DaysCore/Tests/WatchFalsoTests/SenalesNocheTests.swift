import Foundation
import Testing
import AppCore
@testable import WatchFalso

@Suite struct SenalesNocheTests {

    private static let calendario: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return cal
    }()

    private func fecha(_ anio: Int, _ mes: Int, _ dia: Int) -> Date {
        Self.calendario.date(from: DateComponents(year: anio, month: mes, day: dia))!
    }

    /// Un día simulado normal para los tests.
    private func diaNormal(enfermo: Bool = false) -> DiaSimulado {
        let cal = Self.calendario
        let f = fecha(2026, 6, 15)
        let diaAnterior = cal.date(from: DateComponents(year: 2026, month: 6, day: 14))!
        let acostarse = cal.date(byAdding: DateComponents(hour: 23, minute: 30), to: diaAnterior)!
        return DiaSimulado(
            fecha: f,
            estado: EstadoCuerpo(
                cansancio: 0.2,
                cargaAguda: 0.2,
                cargaCronica: 0.25,
                enfermo: enfermo,
                estresDia: 0.2
            ),
            suenoHoras: 7.5,
            acostarse: acostarse,
            entreno: false,
            conReloj: true
        )
    }

    // MARK: - Tests requeridos

    @Test func fasesCubrenLaNocheSinSolaparse() {
        let dia = diaNormal()
        var semilla = Semilla(42)
        let muestras = muestrasDeNoche(dia, perfil: .generico, semilla: &semilla)

        let fasesSueno = muestras.filter { $0.tipo == .sueno }

        // Debe haber exactamente una fase «enCama»
        let enCama = fasesSueno.filter {
            if case .faseSueno(.enCama) = $0.contenido { return true }
            return false
        }
        #expect(enCama.count == 1)

        let enCamaInicio = enCama[0].inicio
        let enCamaFin = enCama[0].fin

        // Las subfases (no enCama) deben cubrir [enCamaInicio, enCamaFin] sin solaparse
        let subfases = fasesSueno
            .filter {
                if case .faseSueno(.enCama) = $0.contenido { return false }
                return true
            }
            .sorted { $0.inicio < $1.inicio }

        #expect(!subfases.isEmpty, "Debe haber subfases de sueño")

        // La primera subfase empieza donde enCama
        #expect(subfases[0].inicio == enCamaInicio,
                "La primera subfase debe empezar donde enCama")

        // La última subfase acaba donde enCama
        #expect(subfases[subfases.count - 1].fin == enCamaFin,
                "La última subfase debe acabar donde enCama")

        // Sin huecos ni solapamientos entre subfases consecutivas
        for i in 1..<subfases.count {
            #expect(subfases[i].inicio == subfases[i - 1].fin,
                    "Subfase \(i) debe empezar donde acaba la \(i - 1)")
        }
    }

    @Test func nocheSinRelojNoGeneraNada() {
        let dia = DiaSimulado(
            fecha: fecha(2026, 6, 15),
            estado: EstadoCuerpo(
                cansancio: 0.1, cargaAguda: 0, cargaCronica: 0,
                enfermo: false, estresDia: 0.1),
            suenoHoras: nil,
            acostarse: nil,
            entreno: false,
            conReloj: false
        )
        var semilla = Semilla(42)
        let muestras = muestrasDeNoche(dia, perfil: .generico, semilla: &semilla)
        #expect(muestras.isEmpty, "Sin reloj no debe generar muestras")
    }

    @Test func enfermoSubeTemperaturaYPulso() {
        let diaSano = diaNormal(enfermo: false)
        let diaEnfermo = diaNormal(enfermo: true)

        var sumaTempSano = 0.0
        var sumaTempEnfermo = 0.0
        var sumaPulsoSano = 0.0
        var sumaPulsoEnfermo = 0.0
        var contPulsoSano = 0
        var contPulsoEnfermo = 0

        for i: UInt64 in 0..<50 {
            var semillaSano = Semilla(i * 2)
            var semillaEnfermo = Semilla(i * 2 + 1)

            let muestrasSano = muestrasDeNoche(diaSano, perfil: .generico, semilla: &semillaSano)
            let muestrasEnfermo = muestrasDeNoche(diaEnfermo, perfil: .generico, semilla: &semillaEnfermo)

            for m in muestrasSano where m.tipo == .temperaturaMuneca {
                if case .cantidad(let v, _) = m.contenido { sumaTempSano += v }
            }
            for m in muestrasEnfermo where m.tipo == .temperaturaMuneca {
                if case .cantidad(let v, _) = m.contenido { sumaTempEnfermo += v }
            }

            for m in muestrasSano where m.tipo == .pulso {
                if case .cantidad(let v, _) = m.contenido {
                    sumaPulsoSano += v; contPulsoSano += 1
                }
            }
            for m in muestrasEnfermo where m.tipo == .pulso {
                if case .cantidad(let v, _) = m.contenido {
                    sumaPulsoEnfermo += v; contPulsoEnfermo += 1
                }
            }
        }

        let mediaTempSano = sumaTempSano / 50.0
        let mediaTempEnfermo = sumaTempEnfermo / 50.0
        let mediaPulsoSano = sumaPulsoSano / Double(contPulsoSano)
        let mediaPulsoEnfermo = sumaPulsoEnfermo / Double(contPulsoEnfermo)

        #expect(mediaTempEnfermo > mediaTempSano,
                "Temperatura enferma (\(mediaTempEnfermo)) debe superar a la sana (\(mediaTempSano))")
        #expect(mediaPulsoEnfermo > mediaPulsoSano,
                "Pulso enfermo (\(mediaPulsoEnfermo)) debe superar al sano (\(mediaPulsoSano))")
    }

    @Test func unidadesDeHealthKit() {
        let dia = diaNormal()
        var semilla = Semilla(42)
        let muestras = muestrasDeNoche(dia, perfil: .generico, semilla: &semilla)

        #expect(!muestras.isEmpty, "Debe generar muestras")

        for m in muestras {
            if case .cantidad(_, let unidad) = m.contenido {
                switch m.tipo {
                case .pulso, .pulsoReposoApple, .respiracion:
                    #expect(unidad == "count/min",
                            "Unidad de \(m.tipo) debe ser count/min, es \(unidad)")
                case .vfcSDNN:
                    #expect(unidad == "ms",
                            "Unidad de SDNN debe ser ms, es \(unidad)")
                case .spo2:
                    #expect(unidad == "%",
                            "Unidad de SpO₂ debe ser %, es \(unidad)")
                case .temperaturaMuneca:
                    #expect(unidad == "degC",
                            "Unidad de temperatura debe ser degC, es \(unidad)")
                default:
                    break
                }
            }
        }
    }
}
