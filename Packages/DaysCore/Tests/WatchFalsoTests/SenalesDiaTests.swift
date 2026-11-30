import Foundation
import Testing
import AppCore
@testable import WatchFalso

@Suite struct SenalesDiaTests {

    private static let calendario: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return cal
    }()

    private func fecha(_ anio: Int, _ mes: Int, _ dia: Int) -> Date {
        Self.calendario.date(from: DateComponents(year: anio, month: mes, day: dia))!
    }

    /// Día normal con estrés moderado, sin entreno.
    private func diaNormal(
        entreno: Bool = false,
        estresDia: Double = 0.2
    ) -> DiaSimulado {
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
                enfermo: false,
                estresDia: estresDia
            ),
            suenoHoras: 7.5,
            acostarse: acostarse,
            entreno: entreno,
            conReloj: true
        )
    }

    // MARK: - Tests requeridos

    @Test func estresSubePulsoSinPasos() {
        // Con 50 semillas: la media del pulso en episodios de estrés debe ser mayor
        // que la media del pulso normal. Comparamos día con estrés alto vs bajo.
        let diaBajo = diaNormal(estresDia: 0.1)
        let diaAlto = diaNormal(estresDia: 0.8)

        var sumaPulsoBajo = 0.0
        var contBajo = 0
        var sumaPulsoAlto = 0.0
        var contAlto = 0

        for i: UInt64 in 0..<50 {
            var semillaBajo = Semilla(i * 2)
            var semillaAlto = Semilla(i * 2 + 1)

            let mBajo = muestrasDeDia(diaBajo, perfil: .generico, semilla: &semillaBajo)
            let mAlto = muestrasDeDia(diaAlto, perfil: .generico, semilla: &semillaAlto)

            for m in mBajo where m.tipo == .pulso {
                if case .cantidad(let v, _) = m.contenido {
                    sumaPulsoBajo += v; contBajo += 1
                }
            }
            for m in mAlto where m.tipo == .pulso {
                if case .cantidad(let v, _) = m.contenido {
                    sumaPulsoAlto += v; contAlto += 1
                }
            }
        }

        let mediaBajo = sumaPulsoBajo / Double(contBajo)
        let mediaAlto = sumaPulsoAlto / Double(contAlto)

        #expect(mediaAlto > mediaBajo,
                "El pulso con estrés alto (\(mediaAlto)) debe superar al bajo (\(mediaBajo))")
    }

    @Test func hayHuecoDeCarga() {
        let dia = diaNormal()
        var semilla = Semilla(42)
        let muestras = muestrasDeDia(dia, perfil: .generico, semilla: &semilla)

        // Buscar el pulso diurno y comprobar que hay un hueco de al menos 1 h sin muestras
        let pulsos = muestras
            .filter { $0.tipo == .pulso }
            .sorted { $0.inicio < $1.inicio }

        #expect(pulsos.count >= 2, "Debe haber muestras de pulso")

        var huecoMaximo: TimeInterval = 0
        for i in 1..<pulsos.count {
            let hueco = pulsos[i].inicio.timeIntervalSince(pulsos[i - 1].fin)
            if hueco > huecoMaximo { huecoMaximo = hueco }
        }

        #expect(huecoMaximo >= 3600,
                "Debe haber un hueco de al menos 1 h (hay \(Int(huecoMaximo))s)")
    }

    @Test func latidosCoherentesConElPulso() {
        let dia = diaNormal()
        var semilla = Semilla(42)
        let muestras = muestrasDeDia(dia, perfil: .generico, semilla: &semilla)

        let series = muestras.filter { $0.tipo == .latidos }
        #expect(!series.isEmpty, "Debe haber series de latidos")

        // Para cada serie RR, comprobar que 60.000 / media(RR) ≈ pulso del momento (±10 %)
        let pulsos = muestras
            .filter { $0.tipo == .pulso }
            .sorted { $0.inicio < $1.inicio }

        for serie in series {
            guard case .latidos(let rrs) = serie.contenido, !rrs.isEmpty else {
                Issue.record("Serie de latidos sin contenido")
                continue
            }

            let mediaRR = rrs.reduce(0, +) / Double(rrs.count)
            let pulsoDeRR = 60_000.0 / mediaRR

            // Buscar el pulso más cercano en el tiempo
            let pulsoCercano = pulsos
                .min(by: { abs($0.inicio.timeIntervalSince(serie.inicio))
                         < abs($1.inicio.timeIntervalSince(serie.inicio)) })

            if let p = pulsoCercano, case .cantidad(let vPulso, _) = p.contenido {
                let diferencia = abs(pulsoDeRR - vPulso) / vPulso
                #expect(diferencia < 0.10,
                        "60000/mediaRR (\(pulsoDeRR)) debe estar a ±10% del pulso (\(vPulso)), dif=\(diferencia)")
            }
        }
    }

    @Test func entrenoDensificaElPulso() {
        let diaSin = diaNormal(entreno: false)
        let diaCon = diaNormal(entreno: true)
        var semillaSin = Semilla(42)
        var semillaCon = Semilla(42)

        let muestrasSin = muestrasDeDia(diaSin, perfil: .generico, semilla: &semillaSin)
        let muestrasCon = muestrasDeDia(diaCon, perfil: .generico, semilla: &semillaCon)

        let pulsosSin = muestrasSin.filter { $0.tipo == .pulso }.count
        let pulsosCon = muestrasCon.filter { $0.tipo == .pulso }.count

        #expect(pulsosCon > pulsosSin,
                "El entreno debe densificar el pulso (con: \(pulsosCon), sin: \(pulsosSin))")
    }
}
