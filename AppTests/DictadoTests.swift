#if !TIENDA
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
            VuelveATuApp(estado: .listo, cerrarSesion: {}),
            nombre: "vuelve"
        )
    }

    func testVuelveATuAppAX5() {
        captura(
            VuelveATuApp(estado: .listo, cerrarSesion: {}),
            nombre: "vuelve-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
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

        await servicio.empezarToma()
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

        await servicio.empezarToma()
        await servicio.pararToma()

        XCTAssertEqual(servicio.estado, .sinConfigurar)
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
        cierre: CierreToma = CierreToma(texto: "Texto de prueba", completo: true, motivo: .terminado)
    ) -> (ServicioDictado, CanalCompartido, AjustesDictado) {
        let suite = "com.fogarhome.days.tests.\(UUID().uuidString)"
        let canal = CanalCompartido(suiteName: suite)
        let ajustes = AjustesDictado()
        ajustes._configuradoOverride = true
        _ = ajustes.guardarGateway(direccion: "https://fogar.example", clave: "clave-de-prueba")

        let proveedorFalso = ProveedorFalso(cierre: cierre)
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

private final class TomaFalsa: TomaDictado {
    private let cierre: CierreToma

    init(cierre: CierreToma) {
        self.cierre = cierre
    }

    func enviar(_ muestras: [Float]) async {}

    func terminar() async -> CierreToma {
        cierre
    }
}
#endif
