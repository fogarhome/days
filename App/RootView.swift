import AppCore
import DesignSystem
import SwiftUI

struct RootView: View {
    let modules: Modules
    #if !TIENDA
    @State private var cargadorCuerpo = CargadorCuerpo(calendario: .autoupdatingCurrent)
    #endif

    var body: some View {
        TabView {
            ForEach(modules.tabs, id: \.self) { tab in
                SwiftUI.Tab(tab.titulo, systemImage: tab.icono) {
                    vistaDeTab(tab)
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        #if !TIENDA
        // Desde que se abre la app: así Cuerpo ya está listo, o casi, al entrar. No pide permiso.
        .task { if modules.tabs.contains(.cuerpo) { cargadorCuerpo.ponerAlDia() } }
        #endif
    }

    @ViewBuilder
    private func vistaDeTab(_ tab: AppCore.Tab) -> some View {
        switch tab {
        #if !TIENDA
        case .cuerpo:
            CuerpoTab(cargador: cargadorCuerpo)
        #endif
        default:
            PantallaVacia(tab: tab, conDictado: modules.fogar && tab == .hoy)
        }
    }
}

/// Esqueleto de cada pestaña hasta que su fase la rellene.
struct PantallaVacia: View {
    let tab: AppCore.Tab
    /// Acceso a la pantalla Dictado, hasta que exista Ajustes (K7).
    var conDictado = false
    @Environment(\.openURL) private var abrir

    var body: some View {
        NavigationStack {
            Color(DaysColor.bg)
                .ignoresSafeArea()
                .navigationTitle(tab.titulo)
                #if !TIENDA
                .toolbar {
                    if conDictado {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button { abrir(URL(string: "days://dictado")!) } label: {
                                Label(TextosDictado.titulo, systemImage: Icono.dictado)
                            }
                        }
                    }
                }
                #endif
        }
    }
}

extension AppCore.Tab {
    var icono: String {
        switch self {
        case .hoy: Icono.hoy
        case .plan: Icono.plan
        case .ambitos: Icono.ambitos
        case .cuerpo: Icono.cuerpo
        case .comida: Icono.comida
        }
    }
}

#Preview("Interna") { RootView(modules: .interna).preferredColorScheme(.dark) }
#Preview("Tienda") { RootView(modules: .tienda).preferredColorScheme(.dark) }
