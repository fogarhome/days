import DesignSystem
import HealthScores
import SnapshotTesting
import SwiftUI
import WatchFalso
import XCTest
@testable import Days

/// Capturas de Cuerpo › Resumen (k4-c2.md, tarea 7).
/// Configuración: .iPhone13Pro, perceptualPrecision 0.98, fecha 2026-03-15, semilla 1, Europe/Madrid.
@MainActor
final class CuerpoTests: XCTestCase {

    // MARK: - Fecha y calendario fijos (restricciones globales)

    private var calendario: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
        cal.locale = Locale(identifier: "es_ES")
        return cal
    }

    private var hoy: Date {
        calendario.date(from: DateComponents(year: 2026, month: 3, day: 15))!
    }

    // MARK: - Capturas del Resumen

    func testResumenNormal() {
        capturaResumen(.semanaNormal, nombre: "resumen-normal")
    }

    func testResumenEnfermo() {
        capturaResumen(.enfermo, nombre: "resumen-enfermo")
    }

    func testResumenCalibrando() {
        capturaResumen(.primerosDias, nombre: "resumen-calibrando")
    }

    func testResumenSinReloj() {
        capturaResumen(.relojOlvidado, nombre: "resumen-sin-reloj")
    }

    func testResumenNormalClaro() {
        capturaResumen(.semanaNormal, nombre: "resumen-normal-claro", esquema: .light)
    }

    func testResumenNormalAX5() {
        capturaResumen(
            .semanaNormal, nombre: "resumen-normal-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    // MARK: - Arranque Tienda sin Cuerpo

    func testTiendaSigueSinCuerpo() {
        let vc = UIHostingController(rootView: RootView(modules: .tienda))
        vc.loadViewIfNeeded()
        XCTAssertNotNil(vc.view)
    }

    // MARK: - Helpers

    private func capturaResumen(
        _ escenario: EscenarioDePrueba,
        nombre: String,
        esquema: ColorScheme = .dark,
        sizeCategory: ContentSizeCategory = .large
    ) {
        let cal = calendario
        let h = hoy
        let fuente = escenario.fuente(hoy: h, calendario: cal)
        let modelo = ModeloCuerpo(fuente: fuente, hoy: h, calendario: cal)
        let vista = NavigationStack {
            ResumenCuerpo(modelo: modelo)
        }
        let host = UIHostingController(
            rootView: vista
                .preferredColorScheme(esquema)
                .environment(\.sizeCategory, sizeCategory)
        )
        host.overrideUserInterfaceStyle = esquema == .dark ? .dark : .light
        assertSnapshot(
            of: host,
            as: .image(on: .iPhone13Pro, perceptualPrecision: 0.98),
            named: nombre,
            testName: "cuerpo"
        )
    }
}
