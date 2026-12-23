import AppCore
import SwiftUI

@main
struct DaysApp: App {
    #if !TIENDA
    @State private var ajustesDictado: AjustesDictado
    @State private var servicioDictado: ServicioDictado
    @State private var mostrarDictado = false

    init() {
        let ajustes = AjustesDictado()
        _ajustesDictado = State(initialValue: ajustes)
        // Desde el arranque: la URL que abre la app puede llegar antes que la primera vista.
        _servicioDictado = State(initialValue: ServicioDictado(
            ajustes: ajustes,
            canal: CanalCompartido(),
            proveedor: {
                guard let config = ajustes.gateway,
                      let clave = Llavero.leer(cuenta: ajustes.tipo.rawValue) else { return nil }
                return ProveedorGateway(config: config, clave: clave)
            }
        ))
    }
    #endif

    var body: some Scene {
        WindowGroup {
            RootView(modules: .actual)
                .preferredColorScheme(.dark) // oscuro primero; el selector de tema llega con Ajustes
                #if !TIENDA
                .onOpenURL { url in
                    guard url.scheme == "days" else { return }
                    if url.host == "dictado" {
                        mostrarDictado = true
                    } else if url.host == "dictar" {
                        mostrarDictado = false
                        Task { await servicioDictado.abrir(url: url) }
                    }
                }
                .sheet(isPresented: $mostrarDictado) {
                    PantallaDictado(ajustes: ajustesDictado)
                }
                .sheet(item: vuelveBinding) { _ in
                    VuelveATuApp(estado: servicioDictado.estado) { servicioDictado.cerrarSesion() }
                }
                #endif
        }
    }

    #if !TIENDA
    private var vuelveBinding: Binding<VuelveID?> {
        Binding(
            get: { servicioDictado.mostrarVuelve ? VuelveID.sesion : nil },
            set: { nueva in
                if nueva == nil {
                    servicioDictado.cerrarSesion()
                }
            }
        )
    }
    #endif
}

#if !TIENDA
private enum VuelveID: Identifiable {
    case sesion
    var id: Int { 0 }
}
#endif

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
