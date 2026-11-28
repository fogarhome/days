import AppCore
import SwiftUI

@main
struct DaysApp: App {
    var body: some Scene {
        WindowGroup {
            RootView(modules: .actual)
                .preferredColorScheme(.dark) // oscuro primero; el selector de tema llega con Ajustes
        }
    }
}

extension Modules {
    /// La configuración de compilación decide los módulos: Tienda (sin HealthKit) o Interna.
    static var actual: Modules {
        #if TIENDA
        .tienda
        #else
        .interna
        #endif
    }
}
