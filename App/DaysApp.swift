import AppCore
import SwiftUI

@main
struct DaysApp: App {
    #if !TIENDA
    @State private var ajustesDictado = AjustesDictado()
    @State private var mostrarDictado = false
    @State private var servicioDictado: ServicioDictado?
    private let canalCompartido = CanalCompartido()
    #endif

    var body: some Scene {
        WindowGroup {
            RootView(modules: .actual)
                .preferredColorScheme(.dark) // oscuro primero; el selector de tema llega con Ajustes
                #if !TIENDA
                .onAppear {
                    if servicioDictado == nil {
                        let ajustes = ajustesDictado
                        servicioDictado = ServicioDictado(
                            ajustes: ajustes,
                            canal: canalCompartido,
                            proveedor: {
                                guard let config = ajustes.gateway,
                                      let clave = Llavero.leer(cuenta: ajustes.tipo.rawValue) else {
                                    return nil
                                }
                                return ProveedorGateway(config: config, clave: clave)
                            }
                        )
                    }
                }
                .onOpenURL { url in
                    guard url.scheme == "days" else { return }
                    if url.host == "dictado" {
                        mostrarDictado = true
                    } else if url.host == "dictar" {
                        Task {
                            await servicioDictado?.abrir(url: url)
                        }
                    }
                }
                .sheet(isPresented: $mostrarDictado) {
                    PantallaDictado(ajustes: ajustesDictado)
                }
                .sheet(item: vuelveBinding) { _ in
                    if let servicio = servicioDictado {
                        VuelveATuApp(estado: servicio.estado) {
                            servicio.cerrarSesion()
                        }
                    }
                }
                #endif
        }
    }

    #if !TIENDA
    private var vuelveBinding: Binding<VuelveID?> {
        Binding(
            get: { servicioDictado?.mostrarVuelve == true ? VuelveID.sesion : nil },
            set: { nueva in
                if nueva == nil {
                    servicioDictado?.cerrarSesion()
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
