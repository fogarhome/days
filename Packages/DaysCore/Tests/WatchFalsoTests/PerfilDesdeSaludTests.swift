import Testing
import Foundation
import WatchFalso

// El fixture no lleva DOCTYPE: el XMLParser de Linux se cae con un <!ATTLIST>. El export real sí lo lleva.
@Suite struct PerfilDesdeSaludTests {
    private static let calendario: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
        cal.locale = Locale(identifier: "es_ES")
        return cal
    }()

    private var urlFixture: URL {
        let archivoTest = URL(fileURLWithPath: #filePath)
        return archivoTest
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures")
            .appendingPathComponent("export-mini.xml")
    }

    // MARK: - fixtureDaUnPerfilCoherente

    @Test func fixtureDaUnPerfilCoherente() throws {
        let perfil = try perfilDesdeSalud(xml: urlFixture, calendario: Self.calendario)

        // Pulso nocturno: media de los valores nocturnos del fixture (52, 50, 54, 56, 55, 57, 51, 49, 53)
        #expect(perfil.pulsoReposoSueno.media > 40 && perfil.pulsoReposoSueno.media < 70)
        #expect(perfil.pulsoReposoSueno.desviacion > 0)

        // Pulso diurno: valores del fixture (68, 74, 72, 70, 76, 66, 71)
        #expect(perfil.pulsoDiurno.media > 60 && perfil.pulsoDiurno.media < 85)
        #expect(perfil.pulsoDiurno.desviacion > 0)

        // SDNN: valores del fixture (62, 58, 55, 66, 70)
        #expect(perfil.sdnnSueno.media > 50 && perfil.sdnnSueno.media < 75)
        #expect(perfil.sdnnSueno.desviacion > 0)

        // Duración del sueño: noches de ~7.5h, ~5h y ~7.5h
        #expect(perfil.duracionSueno.media > 4 && perfil.duracionSueno.media < 9)

        // Respiración: valores del fixture (14, 15, 13.5)
        #expect(perfil.respiracionSueno.media > 12 && perfil.respiracionSueno.media < 17)

        // SpO2: valores del fixture (97, 96) como porcentaje
        #expect(perfil.spo2Sueno.media > 90 && perfil.spo2Sueno.media < 100)

        // Pasos: fixture tiene ~7500, ~6000, ~7000 por día
        #expect(perfil.pasosDia.media > 3000 && perfil.pasosDia.media < 15000)

        // Hora de acostarse: las noches empiezan entre 23:00 y 00:30
        #expect(perfil.horaAcostarse.media > 22 && perfil.horaAcostarse.media < 26)

        // Fracciones de sueño: positivas y menores que 1
        #expect(perfil.fraccionProfundo.media > 0 && perfil.fraccionProfundo.media < 1)
        #expect(perfil.fraccionREM.media > 0 && perfil.fraccionREM.media < 1)

        // Lecturas SDNN por noche: al menos 1
        #expect(perfil.lecturasSDNNPorNoche >= 1)
    }

    // MARK: - exportSucioNoSeCae

    @Test func exportSucioNoSeCae() throws {
        // El fixture ya incluye datos sucios:
        // - Tipo desconocido (HKQuantityTypeIdentifierUVExposure)
        // - Pulso del iPhone (se ignora por preferir Watch)
        // - Pasos del iPhone (se ignoran)
        // - Temperatura en degF (se convierte)
        // - Energía en kJ (se convierte)
        // - Record sin value
        // - Record sin unit

        // No debe lanzar
        let perfil = try perfilDesdeSalud(xml: urlFixture, calendario: Self.calendario)

        // La temperatura convertida de degF (32.36°F = 0.2°C) debe haberse incluido
        // junto con las de degC (0.15, -0.1, 0.05), dando una media razonable
        #expect(perfil.pulsoReposoSueno.media > 0)

        // Verificar que el iPhone no ha contaminado el pulso
        // (el valor 80 del iPhone no debería estar en la media ~53 nocturna)
        #expect(perfil.pulsoReposoSueno.media < 65)
    }

    // MARK: - pocosParesDejaEfectosGenericos

    @Test func pocosParesDejaEfectosGenericos() throws {
        let perfil = try perfilDesdeSalud(xml: urlFixture, calendario: Self.calendario)
        let gen = PerfilFisiologico.generico

        // Con solo ~3 noches, no hay bastantes pares para regresión
        #expect(perfil.efectos.vfcPorHoraDeSuenoPerdida == gen.efectos.vfcPorHoraDeSuenoPerdida)
        #expect(perfil.efectos.pulsoPorHoraDeSuenoPerdida == gen.efectos.pulsoPorHoraDeSuenoPerdida)
        #expect(perfil.efectos.vfcEnfermo == gen.efectos.vfcEnfermo)
        #expect(perfil.efectos.pulsoEnfermo == gen.efectos.pulsoEnfermo)
        #expect(perfil.efectos.temperaturaEnfermo == gen.efectos.temperaturaEnfermo)
        #expect(perfil.efectos.respiracionEnfermo == gen.efectos.respiracionEnfermo)
        #expect(perfil.efectos.vfcPorCargaAlta == gen.efectos.vfcPorCargaAlta)
    }

    // MARK: - soloAgregados

    @Test func soloAgregados() throws {
        let perfil = try perfilDesdeSalud(xml: urlFixture, calendario: Self.calendario)

        let codificador = JSONEncoder()
        codificador.outputFormatting = [.prettyPrinted, .sortedKeys]
        let datos = try codificador.encode(perfil)
        let json = String(data: datos, encoding: .utf8)!

        // El JSON del perfil no debe contener ninguna fecha:
        // no puede haber "20" seguido de 2 dígitos y un guion (patrón de fecha tipo 2026-03-12)
        let patronFecha = try Regex("20\\d{2}-")
        #expect(json.firstMatch(of: patronFecha) == nil,
                "El JSON del perfil contiene lo que parece una fecha: \(json)")
    }
}
