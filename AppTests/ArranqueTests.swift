import AppCore
import SnapshotTesting
import SwiftUI
import XCTest
@testable import Days

/// Arranque por combinación de módulos y capturas de referencia.
/// Para regrabar: borra `__Snapshots__` y pasa los tests una vez.
@MainActor
final class ArranqueTests: XCTestCase {
    func testArrancaConCadaCombinacion() {
        for m in Modules.todas {
            let vc = UIHostingController(rootView: RootView(modules: m))
            vc.loadViewIfNeeded()
            XCTAssertNotNil(vc.view, "No arranca con \(m)")
        }
    }

    func testCapturaInterna() {
        captura(.interna, nombre: "interna")
    }

    func testCapturaTienda() {
        captura(.tienda, nombre: "tienda")
    }

    private func captura(_ m: Modules, nombre: String) {
        let vc = UIHostingController(rootView: RootView(modules: m).preferredColorScheme(.dark))
        assertSnapshot(of: vc, as: .image(on: .iPhone13Pro, perceptualPrecision: 0.98), named: nombre, testName: "raiz")
    }
}
