import AppCore
import HealthKit
import HealthScores
import SnapshotTesting
import SwiftUI
import XCTest
@testable import Days
@testable import HealthKitBridge

/// Datos reales de Salud (k5.md, tareas 3 y 4), siempre con muestras inventadas.
@MainActor
final class CargaCuerpoTests: XCTestCase {
    private var calendario: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return c
    }

    private var hoy: Date { calendario.date(from: DateComponents(year: 2026, month: 3, day: 15, hour: 21))! }

    private func hora(_ h: Double) -> Date { calendario.startOfDay(for: hoy).addingTimeInterval(h * 3600) }

    private func modelo(_ carga: CargaCuerpo) -> ModeloCuerpo? {
        if case .lista(let modelo) = carga { modelo } else { nil }
    }

    // MARK: - Carga

    func testSinMuestrasNoHayDatos() async {
        let carga = await cargarCuerpo(.salud, hoy: hoy, calendario: calendario) { _, _ in [] }
        guard case .sinDatos = carga else { return XCTFail("Debía ser sinDatos") }
    }

    func testSaludSeNormalizaAntesDeCalcular() async {
        let noche = MuestraSalud(tipo: .sueno, inicio: hora(-1), fin: hora(7),
                                 contenido: .faseSueno(.basico), fuente: fuenteWatch)
        let carga = await cargarCuerpo(.salud, hoy: hoy, calendario: calendario) { _, _ in [noche] }
        XCTAssertEqual(modelo(carga)?.nocheSuenoHoy?.minutosDormido, 480)
        XCTAssertNil(modelo(carga)?.esfuerzoHoy, "Sin pulso no hay esfuerzo: no se rellena")
    }

    func testLosDatosDePruebaNoLeenSalud() async {
        let carga = await cargarCuerpo(.prueba(.primerosDias), hoy: hoy, calendario: calendario) { _, _ in
            XCTFail("No debía leer Salud")
            return []
        }
        XCTAssertNotNil(modelo(carga))
    }

    func testRecargaALosQuinceMinutosOConElDia() {
        XCTAssertFalse(tocaRecargar(cargado: hoy, ahora: hoy.addingTimeInterval(14 * 60), calendario: calendario))
        XCTAssertTrue(tocaRecargar(cargado: hoy, ahora: hoy.addingTimeInterval(15 * 60), calendario: calendario))
        XCTAssertTrue(tocaRecargar(cargado: hora(23.95), ahora: hora(24.01), calendario: calendario))
    }

    // MARK: - Conversión de HealthKit

    func testConversion() {
        XCTAssertEqual(faseSueno(HKCategoryValueSleepAnalysis.asleepDeep.rawValue), .profundo)
        XCTAssertEqual(faseSueno(HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue), .enCama)
        XCTAssertNil(faseSueno(999))
        XCTAssertEqual(nombreFuente(producto: "Watch7,1", app: "Reloj de prueba"), fuenteWatch)
        XCTAssertEqual(nombreFuente(producto: "iPhone18,1", app: "Una app"), "Una app")
        XCTAssertEqual(nombreFuente(producto: nil, app: "Una app"), "Una app")
        for medida in HealthKitBridge.porMuestra + HealthKitBridge.porHoras {
            XCTAssertTrue(HKQuantityType(medida.id).is(compatibleWith: HKUnit(from: medida.unidad)), medida.unidad)
        }
    }

    // MARK: - Capturas

    func testEstados() async {
        captura(.cargando, .salud, "cargando")
        captura(.sinDatos, .salud, "sin-datos")
        captura(.sinDatos, .salud, "sin-datos-ax5", .accessibility5)
        let fuente = EscenarioDePrueba.semanaNormal.fuente(hoy: hoy, calendario: calendario)
        let lista = CargaCuerpo.lista(ModeloCuerpo(fuente: fuente, hoy: hoy, calendario: calendario))
        captura(lista, .prueba(.semanaNormal), "lista-prueba")
        captura(lista, .salud, "lista-salud")
        captura(lista, .salud, "lista-salud-ax5", .accessibility5)
    }

    private func captura(
        _ carga: CargaCuerpo, _ procedencia: ProcedenciaCuerpo, _ nombre: String, _ letra: DynamicTypeSize = .large
    ) {
        let host = UIHostingController(rootView: ContenidoCuerpo(
            carga: carga, procedencia: procedencia, elegir: { _ in }, reintentar: {}
        ).dynamicTypeSize(letra))
        host.overrideUserInterfaceStyle = .dark
        assertSnapshot(
            of: host, as: .image(on: .iPhone13Pro, perceptualPrecision: 0.98), named: nombre, testName: "carga-cuerpo"
        )
    }
}
