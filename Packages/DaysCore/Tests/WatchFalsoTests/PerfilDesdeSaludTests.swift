import Testing
import Foundation
@testable import WatchFalso

// El fixture no lleva DOCTYPE: el XMLParser de Linux se cae con un <!ATTLIST>. El export real sí lo lleva.
@Suite struct PerfilDesdeSaludTests {
    private static let calendario: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
        cal.locale = Locale(identifier: "es_ES")
        return cal
    }()

    private static let urlFixture = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("Fixtures")
        .appendingPathComponent("export-mini.xml")

    private static let cabecera = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<HealthData locale=\"es_ES\">"

    private func perfilDelFixture() throws -> PerfilFisiologico {
        try perfilDesdeSalud(xml: Self.urlFixture, calendario: Self.calendario)
    }

    /// Escribe el texto en un archivo temporal y saca su perfil.
    private func perfil(de texto: String) throws -> PerfilFisiologico {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("export-\(UUID().uuidString).xml")
        try Data(texto.utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        return try perfilDesdeSalud(xml: url, calendario: Self.calendario)
    }

    private func cerca(_ a: Double, _ b: Double, margen: Double = 0.01) -> Bool { abs(a - b) < margen }

    // MARK: - fixtureDaUnPerfilCoherente

    @Test func fixtureDaUnPerfilCoherente() throws {
        let perfil = try perfilDelFixture()

        // Pulso dentro del sueño, media por noche: (52, 50, 54, 56), (55, 57) y (51, 49, 53).
        #expect(cerca(perfil.pulsoReposoSueno.media, (53.0 + 56 + 51) / 3))
        #expect(perfil.pulsoReposoSueno.desviacion > 0)
        // Pulso fuera del sueño, media por día: (68, 74, 72), (70, 76) y (66, 71).
        #expect(cerca(perfil.pulsoDiurno.media, (214.0 / 3 + 73 + 68.5) / 3))
        // SDNN por noche: (62, 58), (55) y (66, 70).
        #expect(cerca(perfil.sdnnSueno.media, 61))
        #expect(perfil.lecturasSDNNPorNoche == 2)
        // Noches de 7,5 h, 5 h y 7,5 h, que empiezan a las 23:15, a las 00:30 y a las 23:00.
        #expect(cerca(perfil.duracionSueno.media, 20.0 / 3))
        #expect(cerca(perfil.horaAcostarse.media, (23.25 + 24.5 + 23) / 3))
        // Profundo: 1 h de 7,5; 1 h de 5; 1,5 h de 7,5. REM: 1,5 h; 1 h; 1,5 h.
        #expect(cerca(perfil.fraccionProfundo.media, (1 / 7.5 + 1 / 5.0 + 1.5 / 7.5) / 3))
        #expect(cerca(perfil.fraccionREM.media, (1.5 / 7.5 + 1 / 5.0 + 1.5 / 7.5) / 3))
        #expect(cerca(perfil.respiracionSueno.media, (14 + 15 + 13.5) / 3))
        // La saturación viene como fracción y sale como porcentaje.
        #expect(cerca(perfil.spo2Sueno.media, 96.5))
        #expect(cerca(perfil.pasosDia.media, (7500.0 + 6000 + 7000) / 3))
        // Tres noches seguidas: ninguna sin reloj.
        #expect(perfil.probNocheSinReloj == 0)
    }

    // MARK: - exportSucioNoSeCae

    @Test func exportSucioNoSeCae() throws {
        // El fixture lleva un tipo desconocido, pulso y pasos del iPhone, temperatura en degF,
        // energía en kJ y registros sin `value` o sin `unit`. No debe lanzar.
        let perfil = try perfilDelFixture()

        // La temperatura en degF del fixture (32,36 °F) son 0,2 °C; los 418,4 kJ, 100 kcal.
        #expect(cerca(enUnidadCanonica(32.36, unidad: "degF"), 0.2))
        #expect(cerca(enUnidadCanonica(418.4, unidad: "kJ"), 100))
        #expect(enUnidadCanonica(0.15, unidad: "degC") == 0.15)

        // El iPhone no entra: su pulso de 80 a las 10:00 subiría la media diurna, y sus 1000 pasos, la del día 12.
        // Tampoco los registros sin `value` ni el pulso de 72 sin `unit`.
        #expect(cerca(perfil.pulsoDiurno.media, (214.0 / 3 + 73 + 68.5) / 3))
        #expect(cerca(perfil.pasosDia.media, (7500.0 + 6000 + 7000) / 3))
    }

    @Test func elWatchGanaAunqueElIPhoneVayaAntes() throws {
        // Los mismos datos, con registros del iPhone al principio del archivo.
        let iPhone = """
         <Record type="HKQuantityTypeIdentifierHeartRate" sourceName="iPhone de Invento"
          startDate="2026-03-12 10:30:00 +0100" endDate="2026-03-12 10:30:05 +0100" value="120" unit="count/min"/>
         <Record type="HKQuantityTypeIdentifierStepCount" sourceName="iPhone de Invento"
          startDate="2026-03-12 08:00:00 +0100" endDate="2026-03-12 09:00:00 +0100" value="5000" unit="count"/>
        """
        let original = try String(contentsOf: Self.urlFixture, encoding: .utf8)
        let conIPhoneDelante = original.replacingOccurrences(of: "<HealthData locale=\"es_ES\">", with: "<HealthData locale=\"es_ES\">\n" + iPhone)
        #expect(conIPhoneDelante != original)
        #expect(try perfil(de: conIPhoneDelante) == perfilDelFixture())
    }

    @Test func sinWatchSeUsaLaFuenteConMasRegistros() throws {
        func pasos(_ fuente: String, dia: Int, _ valor: Int) -> String {
            "<Record type=\"HKQuantityTypeIdentifierStepCount\" sourceName=\"\(fuente)\" startDate=\"2026-03-\(dia) 08:00:00 +0100\" endDate=\"2026-03-\(dia) 09:00:00 +0100\" value=\"\(valor)\" unit=\"count\"/>"
        }
        let xml = Self.cabecera
            + pasos("Otra app", dia: 12, 9000)
            + pasos("iPhone de Invento", dia: 12, 1000) + pasos("iPhone de Invento", dia: 12, 2000)
            + pasos("iPhone de Invento", dia: 13, 5000)
            + "</HealthData>"
        // Solo el iPhone: 3000 y 5000. Sumar las dos fuentes contaría los pasos dos veces.
        #expect(cerca(try perfil(de: xml).pasosDia.media, 4000))
    }

    @Test func laNocheNoSePartePorTramosAntesDeMedianoche() throws {
        // El primer tramo de la noche 3 (23:00 a 00:00) partido en dos que acaban antes de las 00:00 o justo entonces.
        let tramo = """
        startDate="2026-03-13 23:00:00 +0100" endDate="2026-03-14 00:00:00 +0100"
          value="HKCategoryValueSleepAnalysisAsleepCore" device="Apple Watch"/>
        """
        let partido = """
        startDate="2026-03-13 23:00:00 +0100" endDate="2026-03-13 23:30:00 +0100"
          value="HKCategoryValueSleepAnalysisAsleepCore" device="Apple Watch"/>
         <Record type="HKCategoryTypeIdentifierSleepAnalysis" sourceName="Apple Watch de Invento"
          startDate="2026-03-13 23:30:00 +0100" endDate="2026-03-14 00:00:00 +0100"
          value="HKCategoryValueSleepAnalysisAsleepCore" device="Apple Watch"/>
        """
        let original = try String(contentsOf: Self.urlFixture, encoding: .utf8)
        let conTramoPartido = original.replacingOccurrences(of: tramo, with: partido)
        #expect(conTramoPartido != original)
        #expect(try perfil(de: conTramoPartido) == perfilDelFixture())
    }

    @Test func unaNocheSinFasesNoBajaLasFracciones() throws {
        // Una cuarta noche de 7 h como las de antes de watchOS 9: dormido, sin fases.
        let sinFases = """
         <Record type="HKCategoryTypeIdentifierSleepAnalysis" sourceName="Apple Watch de Invento"
          startDate="2026-03-14 23:30:00 +0100" endDate="2026-03-15 06:30:00 +0100" value="HKCategoryValueSleepAnalysisAsleep"/>
        </HealthData>
        """
        let original = try String(contentsOf: Self.urlFixture, encoding: .utf8)
        let conCuartaNoche = original.replacingOccurrences(of: "</HealthData>", with: sinFases)
        #expect(conCuartaNoche != original)
        let perfil = try perfil(de: conCuartaNoche)
        let delFixture = try perfilDelFixture()

        // Cuenta como sueño, pero no como una noche con 0 % de profundo y de REM.
        #expect(cerca(perfil.duracionSueno.media, 27.0 / 4))
        #expect(perfil.fraccionProfundo == delFixture.fraccionProfundo)
        #expect(perfil.fraccionREM == delFixture.fraccionREM)
    }

    // MARK: - Efectos

    @Test func pocosParesDejaEfectosGenericos() throws {
        // Con 3 noches no hay pares para una regresión.
        #expect(try perfilDelFixture().efectos == PerfilFisiologico.generico.efectos)
    }

    @Test func bastantesParesSacanLosEfectosDeLaRegresion() throws {
        // 8 noches inventadas: por cada hora perdida respecto a la media, el pulso sube 2 lpm y la VFC baja un 10 %.
        let horas = [8, 7, 6, 8, 5, 7, 8, 6]
        let mediaHoras = Double(horas.reduce(0, +)) / Double(horas.count)
        var xml = Self.cabecera
        for (i, h) in horas.enumerated() {
            let dia = "2026-03-0\(i + 2)"
            let perdidas = max(0, mediaHoras - Double(h))
            func registro(_ tipo: String, _ inicio: String, _ fin: String, _ valor: String, unidad: String? = nil) -> String {
                "<Record type=\"\(tipo)\" sourceName=\"Apple Watch de Invento\" startDate=\"\(dia) \(inicio) +0100\" endDate=\"\(dia) \(fin) +0100\" value=\"\(valor)\"\(unidad.map { " unit=\"\($0)\"" } ?? "")/>\n"
            }
            xml += registro("HKCategoryTypeIdentifierSleepAnalysis", "00:00:00", "0\(h):00:00", "HKCategoryValueSleepAnalysisAsleepCore")
            xml += registro("HKQuantityTypeIdentifierHeartRate", "01:00:00", "01:00:05", "\(50 + 2 * perdidas)", unidad: "count/min")
            xml += registro("HKQuantityTypeIdentifierHeartRateVariabilitySDNN", "03:00:00", "03:01:00", "\(60 * (1 - 0.1 * perdidas))", unidad: "ms")
        }
        xml += "</HealthData>"

        let efectos = try perfil(de: xml).efectos
        let gen = PerfilFisiologico.generico.efectos
        #expect(cerca(efectos.pulsoPorHoraDeSuenoPerdida, 2))
        #expect(cerca(efectos.vfcPorHoraDeSuenoPerdida, 0.1))
        #expect(efectos.pulsoPorHoraDeSuenoPerdida != gen.pulsoPorHoraDeSuenoPerdida)
        #expect(efectos.vfcPorHoraDeSuenoPerdida != gen.vfcPorHoraDeSuenoPerdida)
        // Lo que no sale de la exportación sigue como en el genérico.
        #expect(efectos.pulsoEnfermo == gen.pulsoEnfermo)
    }

    // MARK: - soloAgregados

    @Test func soloAgregados() throws {
        let codificador = JSONEncoder()
        codificador.outputFormatting = [.prettyPrinted, .sortedKeys]
        let json = String(data: try codificador.encode(try perfilDelFixture()), encoding: .utf8)!

        // Ninguna fecha: ni `20` seguido de 2 dígitos y un guion.
        #expect(json.firstMatch(of: try Regex("20\\d{2}-")) == nil, "El JSON del perfil parece llevar una fecha: \(json)")
    }

    // MARK: - Archivos raros

    @Test func unArchivoSinRegistrosLanza() {
        #expect(throws: ErrorPerfilSalud.self) { try perfil(de: "esto no es una exportación") }
        #expect(throws: ErrorPerfilSalud.self) { try perfil(de: Self.cabecera + "</HealthData>") }
    }

    #if !os(Linux)
    // El XMLParser de Linux se cae con este DOCTYPE; el de macOS, que es donde se usa la herramienta, no.
    @Test func elDoctypeDeUnExportRealNoCambiaNada() throws {
        let doctype = "<!DOCTYPE HealthData [\n<!ELEMENT HealthData (Record*)>\n<!ATTLIST Record type CDATA #REQUIRED>\n]>\n<HealthData locale=\"es_ES\">"
        let original = try String(contentsOf: Self.urlFixture, encoding: .utf8)
        let conDoctype = original.replacingOccurrences(of: "<HealthData locale=\"es_ES\">", with: doctype)
        #expect(conDoctype != original)
        #expect(try perfil(de: conDoctype) == perfilDelFixture())
    }
    #endif
}
