import AppCore
import SwiftUI

@main
struct DaysApp: App {
    #if !TIENDA
    @State private var ajustesDictado = AjustesDictado()
    @State private var mostrarDictado = false
    #endif

    var body: some Scene {
        WindowGroup {
            RootView(modules: .actual)
                .preferredColorScheme(.dark) // oscuro primero; el selector de tema llega con Ajustes
                #if !TIENDA
                .onOpenURL { url in
                    guard url.scheme == "days", url.host == "dictado" else { return }
                    mostrarDictado = true
                }
                .sheet(isPresented: $mostrarDictado) {
                    PantallaDictado(ajustes: ajustesDictado)
                }
                #endif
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
