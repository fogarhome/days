import Testing
@testable import HealthScores

@Suite("ExplicacionRecuperacion")
struct ExplicacionRecuperacionTests {

    // MARK: - Helpers

    /// Crea un AporteRecuperacion con lectura `.lista` y un aporte dado.
    private func aporte(
        _ senal: SenalRecuperacion,
        aporte: Double?,
        estado: EstadoLectura = .normal
    ) -> AporteRecuperacion {
        let lectura: Lectura
        if let _ = aporte {
            lectura = .lista(valor: 50, lineaBase: 50, banda: 40...60, estado: estado, confianza: .alta)
        } else {
            lectura = .sinDato
        }
        return AporteRecuperacion(
            senal: senal,
            metrica: senal == .vfc ? .rmssdSueno : senal == .pulsoReposo ? .pulsoReposoSueno
                : senal == .sueno ? .duracionSueno : senal == .respiracion ? .respiracionSueno
                : senal == .temperatura ? .temperaturaMuneca : .spo2Sueno,
            lectura: lectura,
            aporte: aporte
        )
    }

    // MARK: - puntosPorSenal

    /// Lo que se enseña tiene que cuadrar: 70 más los puntos de cada señal es la puntuación.
    @Test("Los puntos suman la puntuación, falten señales o se pase del tope")
    func losPuntosCuadran() {
        let valores: [Double?] = [nil, -3, -1.37, -0.21, 0, 0.48, 1.9, 3]
        for vfc in valores {
            for pulso in valores {
                for resto in [nil, -2.6, -0.33, 0] as [Double?] {
                    for oxigeno in [nil, -0.7, 0] as [Double?] {
                        let aportes = [
                            aporte(.vfc, aporte: vfc), aporte(.pulsoReposo, aporte: pulso),
                            aporte(.sueno, aporte: resto), aporte(.respiracion, aporte: resto),
                            aporte(.temperatura, aporte: 0), aporte(.saturacion, aporte: oxigeno),
                        ]
                        let puntos = puntosPorSenal(aportes: aportes)
                        #expect(partidaRecuperacion + puntos.values.reduce(0, +) == puntuacion(aportes: aportes))
                        for a in aportes {
                            #expect((puntos[a.senal] == nil) == (a.aporte == nil))
                            // El redondeo nunca cambia de lado.
                            #expect(Double(puntos[a.senal] ?? 0) * (a.aporte ?? 0) >= 0)
                        }
                    }
                }
            }
        }
    }

    @Test("Con todo en su sitio sale la de partida, y con todo por las nubes se topa en 100")
    func partidaYTope() {
        #expect(puntuacion(aportes: SenalRecuperacion.allCases.map { aporte($0, aporte: 0) }) == 70)
        let tope = [aporte(.vfc, aporte: 3), aporte(.pulsoReposo, aporte: 3)]
        #expect(puntuacion(aportes: tope) == 100)
        #expect(puntosPorSenal(aportes: tope).values.reduce(0, +) == 30)
    }

    // MARK: - senalesQueAvisan

    @Test("VFC por debajo avisa; VFC por encima no (aporte positivo); respiracion por debajo no (aporte 0); lectura no lista no")
    func senalesQueAvisanFiltros() {
        let aportes = [
            // VFC por debajo, aporte negativo → avisa
            aporte(.vfc, aporte: -1.0, estado: .porDebajo),
            // pulsoReposo por encima, aporte negativo → avisa
            aporte(.pulsoReposo, aporte: -0.5, estado: .porEncima),
            // sueno normal, aporte 0 → no avisa (no fuera de banda)
            aporte(.sueno, aporte: 0, estado: .normal),
            // respiracion por debajo, aporte 0 → no avisa (aporte no < 0)
            aporte(.respiracion, aporte: 0, estado: .porDebajo),
            // temperatura por encima, aporte negativo → avisa
            aporte(.temperatura, aporte: -0.5, estado: .porEncima),
            // saturacion sin dato → no avisa
            aporte(.saturacion, aporte: nil),
        ]

        let resultado = senalesQueAvisan(aportes: aportes)
        // Orden de allCases: vfc, pulsoReposo, temperatura
        #expect(resultado == [.vfc, .pulsoReposo, .temperatura])
    }

    @Test("VFC por encima con aporte positivo no avisa")
    func vfcPorEncimaNoAvisa() {
        let aportes = [
            aporte(.vfc, aporte: 1.0, estado: .porEncima),
        ]
        let resultado = senalesQueAvisan(aportes: aportes)
        #expect(resultado.isEmpty)
    }

    @Test("Lectura no lista no avisa aunque tenga aporte negativo conceptualmente")
    func lecturaNoListaNoAvisa() {
        let ap = AporteRecuperacion(
            senal: .vfc,
            metrica: .rmssdSueno,
            lectura: .calibrando(rango: 30...60, dias: 5),
            aporte: nil
        )
        let resultado = senalesQueAvisan(aportes: [ap])
        #expect(resultado.isEmpty)
    }
}
