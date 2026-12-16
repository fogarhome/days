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

    // MARK: - explicacionRecuperacion

    @Test("Orden por |contribucion| y desempate por allCases")
    func ordenPorContribucionYDesempate() {
        // VFC (peso 0.35) con aporte 1.0 → contribucion 0.35
        // pulsoReposo (peso 0.25) con aporte -2.0 → contribucion -0.50 → |0.50|
        // sueno (peso 0.20) con aporte 1.0 → contribucion 0.20
        // respiracion (peso 0.10) con aporte 0 → contribucion 0 (neutro)
        // temperatura (peso 0.05) con aporte 0 → contribucion 0 (neutro)
        // saturacion (peso 0.05) con aporte nil → no sale
        let aportes = [
            aporte(.vfc, aporte: 1.0),
            aporte(.pulsoReposo, aporte: -2.0),
            aporte(.sueno, aporte: 1.0),
            aporte(.respiracion, aporte: 0),
            aporte(.temperatura, aporte: 0),
            aporte(.saturacion, aporte: nil),
        ]

        let resultado = explicacionRecuperacion(aportes: aportes)

        // No sale saturacion (aporte nil)
        #expect(resultado.count == 5)
        // |0.50| > |0.35| > |0.20| > |0| = |0|
        #expect(resultado[0].senal == .pulsoReposo)
        #expect(resultado[1].senal == .vfc)
        #expect(resultado[2].senal == .sueno)
        // respiracion y temperatura empatan en 0: desempate por allCases
        #expect(resultado[3].senal == .respiracion)
        #expect(resultado[4].senal == .temperatura)
    }

    @Test("Efectos en los bordes: 0.05 y -0.05")
    func efectosEnLosBordes() {
        // VFC con contribucion exactamente 0.05: peso 0.35, aporte = 0.05/0.35 ≈ 0.1429
        let aporteSube = aporte(.vfc, aporte: 0.05 / 0.35)
        let res1 = explicacionRecuperacion(aportes: [aporteSube])
        #expect(res1[0].efecto == .sube)
        #expect(abs(res1[0].contribucion - 0.05) < 1e-10)

        // pulsoReposo con contribucion exactamente -0.05: peso 0.25, aporte = -0.05/0.25 = -0.2
        let aporteBaja = aporte(.pulsoReposo, aporte: -0.05 / 0.25)
        let res2 = explicacionRecuperacion(aportes: [aporteBaja])
        #expect(res2[0].efecto == .baja)
        #expect(abs(res2[0].contribucion - (-0.05)) < 1e-10)

        // sueno con contribucion justo dentro de neutro: peso 0.20, aporte = 0.049/0.20
        let aporteNeutro = aporte(.sueno, aporte: 0.049 / 0.20)
        let res3 = explicacionRecuperacion(aportes: [aporteNeutro])
        #expect(res3[0].efecto == .neutro)
    }

    @Test("Señal con aporte 0 sale como neutro; con aporte nil no sale")
    func aporteCeroYNil() {
        let aportes = [
            aporte(.vfc, aporte: 0),
            aporte(.pulsoReposo, aporte: nil),
        ]
        let resultado = explicacionRecuperacion(aportes: aportes)
        #expect(resultado.count == 1)
        #expect(resultado[0].senal == .vfc)
        #expect(resultado[0].efecto == .neutro)
        #expect(resultado[0].contribucion == 0)
    }

    @Test("Varias señales con contribucion 0 se desempatan por allCases")
    func desempatePorAllCases() {
        let aportes = [
            aporte(.saturacion, aporte: 0),
            aporte(.temperatura, aporte: 0),
            aporte(.respiracion, aporte: 0),
        ]
        let resultado = explicacionRecuperacion(aportes: aportes)
        #expect(resultado.count == 3)
        #expect(resultado[0].senal == .respiracion)
        #expect(resultado[1].senal == .temperatura)
        #expect(resultado[2].senal == .saturacion)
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
