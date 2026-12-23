#if !TIENDA
import AVFoundation
import DesignSystem
import Dictado
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Days

/// Capturas de PantallaDictado (tarea 2) y VuelveATuApp + tests funcionales (tarea 3).
/// Configuración: .iPhone13Pro, perceptualPrecision 0.98, oscuro.
@MainActor
final class DictadoTests: XCTestCase {

    // MARK: - PantallaDictado sin configurar

    func testPantallaSinConfigurar() {
        let ajustes = AjustesDictado()
        ajustes.olvidar() // asegura estado limpio
        captura(
            PantallaDictado(ajustes: ajustes),
            nombre: "sin-configurar"
        )
    }

    // MARK: - PantallaDictado configurada

    func testPantallaConfigurada() {
        let ajustes = ajustesConfigurados()
        captura(
            PantallaDictado(ajustes: ajustes),
            nombre: "configurada"
        )
    }

    // MARK: - PantallaDictado con dirección no válida

    func testPantallaDireccionNoValida() {
        let ajustes = AjustesDictado()
        ajustes.olvidar()
        captura(
            PantallaDictado(ajustes: ajustes, direccionNoValida: true),
            nombre: "direccion-no-valida"
        )
    }

    // MARK: - PantallaDictado en AX5

    func testPantallaAX5() {
        let ajustes = AjustesDictado()
        ajustes.olvidar()
        captura(
            PantallaDictado(ajustes: ajustes),
            nombre: "ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    // MARK: - VuelveATuApp

    func testVuelveATuApp() {
        captura(
            VuelveATuApp(estado: .escuchando, cerrarSesion: {}),
            nombre: "vuelve"
        )
    }

    func testVuelveATuAppAX5() {
        captura(
            VuelveATuApp(estado: .escuchando, cerrarSesion: {}),
            nombre: "vuelve-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    func testVuelveATuAppSinConexion() {
        captura(
            VuelveATuApp(estado: .noDisponible, cerrarSesion: {}),
            nombre: "vuelve-sin-conexion"
        )
    }

    // MARK: - ServicioDictado con proveedor falso

    func testAbrirConIdQueNoCoincidenNoCambiaEstado() async {
        let (servicio, canal, _) = crearServicio()
        let estadoInicial = servicio.estado

        // Escribir una petición con un id distinto al de la URL
        let idPeticion = UUID()
        let peticion = PeticionDictado(id: idPeticion, hora: Date())
        canal.escribir(peticion, clave: Compartido.clavePeticion)

        let otroId = UUID()
        let url = URL(string: "days://dictar?id=\(otroId.uuidString)")!
        await servicio.abrir(url: url)

        XCTAssertEqual(servicio.estado, estadoInicial)
    }

    func testTomaCompletaDejaResultadoConIdDeOrden() async {
        let idOrden = UUID()
        let (servicio, canal, _) = crearServicio()

        // Preparar sesión: escribir una petición válida y abrir
        let idPeticion = UUID()
        let peticion = PeticionDictado(id: idPeticion, hora: Date())
        canal.escribir(peticion, clave: Compartido.clavePeticion)

        // Simular abrir con una URL que coincide con la petición
        // (no pasa por micrófono real: empezar toma directamente)
        // Escribir una orden de empezar
        let orden = OrdenDictado(tipo: .empezar, id: idOrden)
        canal.escribir(orden, clave: Compartido.claveOrden)

        servicio.empezarToma(id: orden.id)
        await servicio.pararToma()

        let resultado: ResultadoDictado? = canal.leer(ResultadoDictado.self, clave: Compartido.claveResultado)
        XCTAssertNotNil(resultado)
        XCTAssertEqual(resultado?.id, idOrden)
        XCTAssertTrue(resultado?.completo ?? false)
    }

    func testCredencialDejaSinConfigurar() async {
        let (servicio, canal, _) = crearServicio(
            cierre: CierreToma(texto: "", completo: false, motivo: .credencial)
        )

        let orden = OrdenDictado(tipo: .empezar, id: UUID())
        canal.escribir(orden, clave: Compartido.claveOrden)

        servicio.empezarToma(id: orden.id)
        await servicio.pararToma()

        XCTAssertEqual(servicio.estado, .sinConfigurar)
    }

    func testCancelarNoDejaResultado() async {
        let (servicio, canal, _) = crearServicio()
        servicio.empezarToma(id: UUID())
        XCTAssertEqual(servicio.estado, .escuchando)
        servicio.cancelarToma()
        await servicio.pararToma()
        XCTAssertNil(canal.leer(ResultadoDictado.self, clave: Compartido.claveResultado))
        XCTAssertEqual(servicio.estado, .sinSesion)
    }

    func testSinConexionLoDiceSinEsperarAParar() async {
        let (servicio, _, _) = crearServicio(proveedor: ProveedorCaido())
        servicio.empezarToma(id: UUID())
        for _ in 0..<100 where servicio.estado == .escuchando { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(servicio.estado, .noDisponible)
    }

    func testCancelarCortaLaConexion() async {
        let toma = TomaFalsa(cierre: CierreToma(texto: "x", completo: true, motivo: .terminado), colgada: true)
        let (servicio, canal, _) = crearServicio(proveedor: ProveedorDeToma(toma: toma))
        servicio.empezarToma(id: UUID())
        try? await Task.sleep(for: .milliseconds(50))
        servicio.cancelarToma()
        for _ in 0..<100 where !toma.cancelada { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(toma.cancelada)
        XCTAssertNil(canal.leer(ResultadoDictado.self, clave: Compartido.claveResultado))
    }

    func testSiElServidorCortaSeEntregaLoLlegado() async {
        let toma = TomaFalsa(cierre: CierreToma(texto: "Hola", completo: false, motivo: .noDisponible), cortada: true)
        let (servicio, canal, _) = crearServicio(proveedor: ProveedorDeToma(toma: toma))
        servicio.empezarToma(id: UUID())
        servicio.recibir([0.1])
        for _ in 0..<100 where servicio.estado != .noDisponible { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(servicio.estado, .noDisponible)
        XCTAssertEqual(canal.leer(ResultadoDictado.self, clave: Compartido.claveResultado)?.texto, "Hola")
    }

    func testConversorNoRepiteNiPierdeAudio() throws {
        let entrada = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1))
        let conversor = try XCTUnwrap(Conversor16k(desde: entrada))
        var total = 0
        for _ in 0..<50 {
            let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: entrada, frameCapacity: 4096))
            buffer.frameLength = 4096
            total += conversor.convertir(buffer).count
        }
        // 50 × 4096 muestras a 48 kHz son 68 266 a 16 kHz (menos lo que retiene el filtro).
        XCTAssertEqual(Double(total), 50 * 4096 / 3, accuracy: 200)
    }

    func testNivel() {
        XCTAssertEqual(ServicioDictado.nivel([]), 0)
        XCTAssertEqual(ServicioDictado.nivel([0, 0]), 0)
        XCTAssertEqual(ServicioDictado.nivel([1, -1]), 1)
        XCTAssertEqual(ServicioDictado.nivel([0.0316, -0.0316]), 0.5, accuracy: 0.01)
    }

    // MARK: - Helpers

    private func ajustesConfigurados() -> AjustesDictado {
        let ajustes = AjustesDictado()
        _ = ajustes.guardarGateway(direccion: "https://fogar.example", clave: "clave-de-prueba")
        // El Llavero del simulador no siempre funciona en tests;
        // forzamos el estado para que la captura muestre la vista configurada.
        ajustes._configuradoOverride = true
        return ajustes
    }

    private func crearServicio(
        cierre: CierreToma = CierreToma(texto: "Texto de prueba", completo: true, motivo: .terminado),
        proveedor: (any ProveedorDictado)? = nil
    ) -> (ServicioDictado, CanalCompartido, AjustesDictado) {
        let suite = "com.fogarhome.days.tests.\(UUID().uuidString)"
        let canal = CanalCompartido(suiteName: suite)
        let ajustes = AjustesDictado()
        ajustes._configuradoOverride = true
        _ = ajustes.guardarGateway(direccion: "https://fogar.example", clave: "clave-de-prueba")

        let proveedorFalso = proveedor ?? ProveedorFalso(cierre: cierre)
        let servicio = ServicioDictado(
            ajustes: ajustes,
            canal: canal,
            proveedor: { proveedorFalso }
        )
        return (servicio, canal, ajustes)
    }

    private func captura(
        _ vista: some View,
        nombre: String,
        sizeCategory: ContentSizeCategory = .large
    ) {
        let host = UIHostingController(
            rootView: vista
                .preferredColorScheme(.dark)
                .environment(\.sizeCategory, sizeCategory)
        )
        host.overrideUserInterfaceStyle = .dark
        assertSnapshot(
            of: host,
            as: .image(on: .iPhone13Pro, perceptualPrecision: 0.98),
            named: nombre,
            testName: "dictado"
        )
    }
}

// MARK: - Proveedor y toma falsos

private final class ProveedorFalso: ProveedorDictado, @unchecked Sendable {
    private let cierre: CierreToma

    init(cierre: CierreToma) {
        self.cierre = cierre
    }

    func empezarToma() async throws -> any TomaDictado {
        TomaFalsa(cierre: cierre)
    }
}

private struct ProveedorDeToma: ProveedorDictado {
    let toma: TomaFalsa
    func empezarToma() async throws -> any TomaDictado { toma }
}

private struct ProveedorCaido: ProveedorDictado {
    func empezarToma() async throws -> any TomaDictado { throw URLError(.cannotConnectToHost) }
}

private final class TomaFalsa: TomaDictado, @unchecked Sendable {
    private let cierre: CierreToma
    private let cortada: Bool
    private let colgada: Bool
    private(set) var cancelada = false

    init(cierre: CierreToma, cortada: Bool = false, colgada: Bool = false) {
        self.cierre = cierre
        self.cortada = cortada
        self.colgada = colgada
    }

    func enviar(_ muestras: [Float]) async -> Bool { !cortada }

    func terminar() async -> CierreToma {
        // Como la de verdad: sin respuesta, solo vuelve si la cancelan.
        while colgada, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(5)) }
        cancelada = Task.isCancelled
        return cierre
    }
}
#endif
