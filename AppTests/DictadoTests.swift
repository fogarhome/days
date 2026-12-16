#if !TIENDA
import DesignSystem
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Days

/// Capturas de PantallaDictado (tarea 2).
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

    // MARK: - Helpers

    private func ajustesConfigurados() -> AjustesDictado {
        let ajustes = AjustesDictado()
        _ = ajustes.guardarGateway(direccion: "https://fogar.example", clave: "clave-de-prueba")
        // El Llavero del simulador no siempre funciona en tests;
        // forzamos el estado para que la captura muestre la vista configurada.
        ajustes._configuradoOverride = true
        return ajustes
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
#endif
