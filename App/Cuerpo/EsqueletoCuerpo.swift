#if !TIENDA
import DesignSystem
import SwiftUI

/// Cuerpo mientras llegan los datos: las mismas piezas en su sitio, con barras donde irán los números (DESIGN.md §9).
struct EsqueletoCuerpo: View {
    /// «Leyendo tus datos de Salud…»
    let texto: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Espacio.seccion) {
                VStack(spacing: Espacio.pastillaH) {
                    FlorCuerpo(
                        petalos: DatoCuerpo.allCases.map { .init(dato: $0, valor: nil, zona: nil, estado: "cargando") },
                        elegido: .constant(nil)
                    )
                    LeyendaZona(texto: "Tu zona normal").unredacted()
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: Espacio.toqueMinimo)
                }
                TarjetaFogar(subtitulo: texto, parrafos: [[.init(texto: String(repeating: "Cargando ", count: 11))]])
                VStack(alignment: .leading, spacing: Espacio.pastillaH) {
                    Text("Energía y estrés").font(.title3.weight(.bold))
                    Color.clear.frame(height: 2 * Espacio.curvaDia).tarjetaCristal()
                }
            }
            .padding(.horizontal, Espacio.margen)
            .padding(.vertical, Espacio.grupo)
            .redacted(reason: .placeholder)
            .modifier(SombraDeCarga())
        }
        .scrollDisabled(true)
        .allowsHitTesting(false)
        .foregroundStyle(Color(DaysColor.tinta))
        .background(Color(DaysColor.fondoCuerpo))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(texto)
    }
}

/// Una sombra suave que cruza de lado a lado. Con Reducir movimiento, nada se mueve.
private struct SombraDeCarga: ViewModifier {
    @State private var alFinal = false
    @Environment(\.cuerpoEnMovimiento) private var enMovimiento
    @Environment(\.accessibilityReduceMotion) private var reducir

    func body(content: Content) -> some View {
        if enMovimiento, !reducir {
            content
                .mask {
                    LinearGradient(
                        colors: [.black, .black.opacity(0.45), .black],
                        startPoint: UnitPoint(x: alFinal ? 1 : -1, y: 0.4), endPoint: UnitPoint(x: alFinal ? 2 : 0, y: 0.6)
                    )
                    .animation(Movimiento.sombraDeCarga, value: alFinal)
                }
                .onAppear { alFinal = true }
        } else {
            content
        }
    }
}
#endif
