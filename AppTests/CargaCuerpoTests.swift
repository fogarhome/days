import AppCore
import DesignSystem
import HealthKit
import HealthScores
import SnapshotTesting
import SwiftUI
import WatchFalso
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
        let carga = await cargarCuerpo(.salud, hoy: hoy, calendario: calendario) { _, _, _ in [] }
        guard case .sinDatos = carga else { return XCTFail("Debía ser sinDatos") }
    }

    func testSaludSeNormalizaAntesDeCalcular() async {
        let noche = MuestraSalud(tipo: .sueno, inicio: hora(-1), fin: hora(7),
                                 contenido: .faseSueno(.basico), fuente: fuenteWatch)
        let carga = await cargarCuerpo(.salud, hoy: hoy, calendario: calendario) { _, _, _ in [noche] }
        XCTAssertEqual(modelo(carga)?.nocheSuenoHoy?.minutosDormido, 480)
        XCTAssertNil(modelo(carga)?.esfuerzoHoy, "Sin pulso no hay esfuerzo: no se rellena")
    }

    func testLosDatosDePruebaNoLeenSalud() async {
        let carga = await cargarCuerpo(.prueba(.primerosDias), hoy: hoy, calendario: calendario) { _, _, _ in
            XCTFail("No debía leer Salud")
            return []
        }
        XCTAssertNotNil(modelo(carga))
    }

    /// Cuerpo se enseña sin esperar al pulso antiguo, y lo que enseña ya no cambia al llegar.
    func testSeAdelantaSinElPulsoAntiguo() async throws {
        let inicio = calendario.date(byAdding: .day, value: -364, to: calendario.startOfDay(for: hoy))!
        let reloj = WatchFalso(
            perfil: .generico, escenario: Escenario(inicio: inicio, tramos: [.normal(dias: 361), .enfermo(dias: 4)]),
            semilla: 1, calendario: calendario
        )
        let adelantos = Adelantos()
        let carga = await cargarCuerpo(.salud, hoy: hoy, calendario: calendario, leer: { tipos, desde, hasta in
            tipos.subtracting([.latidos]).sorted { $0.rawValue < $1.rawValue }
                .flatMap { reloj.muestras($0, desde: desde, hasta: hasta) }
        }, primero: { adelantos.modelos.append($0) })

        XCTAssertEqual(adelantos.modelos.count, 1)
        let antes = try XCTUnwrap(adelantos.modelos.first), final = try XCTUnwrap(modelo(carga))
        XCTAssertEqual(antes.recuperacionHoy, final.recuperacionHoy)
        XCTAssertEqual(antes.tendencia7, final.tendencia7)
        XCTAssertEqual(antes.senales, final.senales)
        XCTAssertEqual(antes.nocheSuenoHoy, final.nocheSuenoHoy)
        XCTAssertEqual(antes.esfuerzos90, final.esfuerzos90)
        XCTAssertEqual(antes.rangoHoy, final.rangoHoy)
        XCTAssertEqual(antes.estresSemana, final.estresSemana)
        XCTAssertEqual(antes.energiaHoy, final.energiaHoy)
        for dato in DatoCuerpo.allCases { XCTAssertEqual(antes.resumen[dato], final.resumen[dato], dato.nombre) }
        XCTAssertEqual(antes.resumenes.suffix(181), final.resumenes.suffix(181))
        // Lo único que faltaba: el pulso en reposo antiguo de la gráfica de un año.
        XCTAssertNil(antes.resumenes[30].valores[.pulsoReposoSueno])
        XCTAssertNotNil(final.resumenes[30].valores[.pulsoReposoSueno])
    }

    func testRecargaALosQuinceMinutosOConElDia() {
        XCTAssertFalse(tocaRecargar(cargado: hoy, ahora: hoy.addingTimeInterval(14 * 60), calendario: calendario))
        XCTAssertTrue(tocaRecargar(cargado: hoy, ahora: hoy.addingTimeInterval(15 * 60), calendario: calendario))
        XCTAssertTrue(tocaRecargar(cargado: hora(23.95), ahora: hora(24.01), calendario: calendario))
    }

    // MARK: - Cargador

    private func cargador(_ procedencia: ProcedenciaCuerpo, _ salud: AccesoSalud) -> CargadorCuerpo {
        CargadorCuerpo(procedencia: procedencia, calendario: calendario, salud: salud)
    }

    func testVolverALaOpcionAnteriorSinTerminarNoSeQuedaCargando() async {
        let prueba = ProcedenciaCuerpo.prueba(.primerosDias)
        let c = cargador(prueba, AccesoSalud(pedirPermiso: {}, leer: { _, _, _ in
            try? await Task.sleep(for: .seconds(60))
            return []
        }))
        c.ponerAlDia(ahora: hoy)
        await c.tarea?.value
        c.elegir(.salud, ahora: hoy)
        guard case .cargando = c.carga else { return XCTFail("Lo de prueba no puede verse como real") }
        c.elegir(prueba, ahora: hoy)
        await c.tarea?.value
        XCTAssertNotNil(modelo(c.carga))
        XCTAssertEqual(c.procedencia, prueba)
    }

    func testPermisoSoloAlTocarYLecturasSinDatos() async {
        let falso = SaludFalsa(MuestraSalud(tipo: .sueno, inicio: hora(-1), fin: hora(7),
                                            contenido: .faseSueno(.basico), fuente: fuenteWatch))
        var bloqueado = true
        let c = cargador(.salud, AccesoSalud(
            pedirPermiso: { await falso.pedir() }, leer: { _, _, _ in await falso.leer() }, bloqueado: { bloqueado }
        ))
        c.ponerAlDia(ahora: hoy)
        await c.tarea?.value
        var permisos = await falso.permisos
        XCTAssertEqual(permisos, 0)
        XCTAssertNotNil(modelo(c.carga))

        await falso.vaciar()
        c.ponerAlDia(ahora: hoy.addingTimeInterval(16 * 60))
        await c.tarea?.value
        XCTAssertNotNil(modelo(c.carga), "Con el iPhone bloqueado no se borra lo que se veía")

        c.elegir(.salud, ahora: hoy)
        permisos = await falso.permisos
        XCTAssertEqual(permisos, 0, "Tocar la opción ya puesta no vuelve a empezar")
        XCTAssertNotNil(modelo(c.carga))

        bloqueado = false
        c.ponerAlDia(ahora: hoy.addingTimeInterval(17 * 60))
        await c.tarea?.value
        XCTAssertNil(modelo(c.carga), "Sin permiso no se sigue enseñando lo de antes")

        c.elegir(.salud, ahora: hoy)
        await c.tarea?.value
        permisos = await falso.permisos
        XCTAssertEqual(permisos, 1)
        XCTAssertNil(modelo(c.carga))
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
            carga: carga, procedencia: procedencia, elegir: { _ in }
        ).dynamicTypeSize(letra).environment(\.cuerpoEnMovimiento, false))
        host.overrideUserInterfaceStyle = .dark
        assertSnapshot(
            of: host, as: .image(on: .iPhone13Pro, perceptualPrecision: 0.98), named: nombre, testName: "carga-cuerpo"
        )
    }
}

private actor SaludFalsa {
    private var muestras: [MuestraSalud]
    private(set) var permisos = 0

    init(_ muestra: MuestraSalud) { muestras = [muestra] }

    func pedir() { permisos += 1 }
    func leer() -> [MuestraSalud] { muestras }
    func vaciar() { muestras = [] }
}

@MainActor private final class Adelantos { var modelos: [ModeloCuerpo] = [] }
