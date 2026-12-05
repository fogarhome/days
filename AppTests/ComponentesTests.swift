import DesignSystem
import SnapshotTesting
import SwiftUI
import XCTest

/// Capturas de los componentes de DesignSystem (k4-c2.md, tarea 4).
/// Configuración de referencia: .iPhone13Pro, perceptualPrecision 0.98 (k4-c2.md restricciones globales).
@MainActor
final class ComponentesTests: XCTestCase {

    // MARK: - Anillo grande (50 marcas)

    func testAnillo74() {
        captura(
            anillo(encendidas: 37, contenido: .cifra(74, palabra: "Bien", pie: "7 d: sin cambio claro")),
            nombre: "anillo-74"
        )
    }

    func testAnillo100() {
        captura(
            anillo(encendidas: 50, contenido: .cifra(100, palabra: "Muy bien", pie: nil)),
            nombre: "anillo-100"
        )
    }

    func testAnillo1() {
        // Puntuación 1 → 0 marcas encendidas (1 * 50 / 100 = 0).
        captura(
            anillo(encendidas: 0, contenido: .cifra(1, palabra: "Hoy, suave", pie: nil)),
            nombre: "anillo-1"
        )
    }

    func testAnilloMensaje() {
        captura(
            anillo(encendidas: 0, contenido: .mensaje("Conociendo tu normal\nFaltan 9 noches")),
            nombre: "anillo-mensaje"
        )
    }

    // MARK: - Anillo pequeño (30 marcas)

    func testAnilloPequeno74() {
        captura(
            anillo(encendidas: 22, tamano: .pequeno, contenido: .cifra(74, palabra: "Bien", pie: nil)),
            nombre: "anillo-pequeno-74",
            lado: 120
        )
    }

    // MARK: - Variantes de apariencia

    func testAnillo74Claro() {
        captura(
            anillo(encendidas: 37, contenido: .cifra(74, palabra: "Bien", pie: "7 d: sin cambio claro")),
            nombre: "anillo-74-claro",
            esquema: .light
        )
    }

    func testAnillo74AX5() {
        captura(
            anillo(encendidas: 37, contenido: .cifra(74, palabra: "Bien", pie: "7 d: sin cambio claro")),
            nombre: "anillo-74-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    // MARK: - Helpers

    private func anillo(
        encendidas: Int,
        tamano: AnilloMarcas.Tamano = .grande,
        contenido: AnilloMarcas.Contenido
    ) -> some View {
        AnilloMarcas(
            encendidas: encendidas,
            tamano: tamano,
            contenido: contenido,
            etiquetaAccesible: "Test"
        )
    }

    private func captura(
        _ vista: some View,
        nombre: String,
        lado: CGFloat = 240,
        esquema: ColorScheme = .dark,
        sizeCategory: ContentSizeCategory = .large
    ) {
        let host = UIHostingController(
            rootView: vista
                .frame(width: lado, height: lado)
                .padding()
                .background(Color(DaysColor.bg))
                .preferredColorScheme(esquema)
                .environment(\.sizeCategory, sizeCategory)
        )
        host.overrideUserInterfaceStyle = esquema == .dark ? .dark : .light
        assertSnapshot(
            of: host,
            as: .image(on: .iPhone13Pro, perceptualPrecision: 0.98),
            named: nombre,
            testName: "componentes"
        )
    }
}
