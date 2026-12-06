import AppCore
import DesignSystem
import SwiftUI

struct RootView: View {
    let modules: Modules

    var body: some View {
        TabView {
            ForEach(modules.tabs, id: \.self) { tab in
                SwiftUI.Tab(tab.titulo, systemImage: tab.icono) {
                    vistaDeTab(tab)
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
    }

    @ViewBuilder
    private func vistaDeTab(_ tab: AppCore.Tab) -> some View {
        switch tab {
        #if !TIENDA
        case .cuerpo:
            CuerpoTab(hoy: Date(), calendario: .autoupdatingCurrent)
        #endif
        default:
            PantallaVacia(tab: tab)
        }
    }
}

/// Esqueleto de cada pestaña hasta que su fase la rellene.
struct PantallaVacia: View {
    let tab: AppCore.Tab

    var body: some View {
        NavigationStack {
            Color(DaysColor.bg)
                .ignoresSafeArea()
                .navigationTitle(tab.titulo)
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
