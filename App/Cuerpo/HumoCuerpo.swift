#if !TIENDA
import Combine
import DesignSystem
import SwiftUI

/// Humo suave detrás de Cuerpo, con el color de cada dato: cuanto más bajo el dato, menos humo (DESIGN.md §9).
/// Solo se mueve el de la flor; el que queda detrás de lo que se lee está quieto.
struct HumoCuerpo: View {
    let petalos: [FlorCuerpo.Petalo]
    let elegido: DatoCuerpo?
    /// En el detalle de un dato, todo el humo es suyo.
    var solo: DatoCuerpo?
    @Environment(\.cuerpoEnMovimiento) private var enMovimiento
    @Environment(\.accessibilityReduceMotion) private var reducir
    @Environment(\.accessibilityReduceTransparency) private var opaco
    @Environment(\.colorSchemeContrast) private var contraste
    @Environment(\.colorScheme) private var esquema
    @State private var ahorro = ProcessInfo.processInfo.isLowPowerModeEnabled

    private struct Sitio {
        let dato: DatoCuerpo
        /// `x` en puntos; `y` en puntos junto a la flor y en fracción del alto en el resto.
        let x: CGFloat, y: CGFloat, lado: CGFloat, giro: Double, fuerza: Double
    }

    private static let flor = [
        Sitio(dato: .recuperacion, x: 200, y: 130, lado: 400, giro: 20, fuerza: 0.53),
        Sitio(dato: .sueno, x: 345, y: 200, lado: 390, giro: 60, fuerza: 0.53),
        Sitio(dato: .energia, x: 300, y: 370, lado: 380, giro: 170, fuerza: 0.53),
        Sitio(dato: .estres, x: 75, y: 370, lado: 390, giro: 200, fuerza: 0.53),
        Sitio(dato: .esfuerzo, x: 35, y: 200, lado: 340, giro: 280, fuerza: 0.53),
    ]

    private static let resto = [
        Sitio(dato: .energia, x: 330, y: 0.36, lado: 460, giro: 40, fuerza: 0.34),
        Sitio(dato: .estres, x: 50, y: 0.44, lado: 460, giro: 150, fuerza: 0.32),
        Sitio(dato: .sueno, x: 340, y: 0.58, lado: 520, giro: 60, fuerza: 0.34),
        Sitio(dato: .sueno, x: 40, y: 0.66, lado: 420, giro: 200, fuerza: 0.28),
        Sitio(dato: .esfuerzo, x: 330, y: 0.77, lado: 440, giro: 120, fuerza: 0.32),
        Sitio(dato: .recuperacion, x: 60, y: 0.88, lado: 460, giro: 20, fuerza: 0.30),
    ]

    // Con un solo color las nubes se suman: van menos, y no detrás de las cifras.
    private static let florSolo = [flor[1], flor[4]]
    private static let restoSolo = [resto[2], resto[3], resto[4]]

    var body: some View {
        if !opaco && contraste != .increased {
            let quieto = !enMovimiento || reducir || ahorro
            GeometryReader { geo in
                let escala = geo.size.width / 402
                ZStack {
                    nubes(solo == nil ? Self.flor : Self.florSolo, quieto: quieto) { CGPoint(x: $0.x * escala, y: $0.y) }
                    nubes(solo == nil ? Self.resto : Self.restoSolo, quieto: true) { CGPoint(x: $0.x * escala, y: $0.y * geo.size.height) }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onReceive(
                NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: RunLoop.main)
            ) { _ in ahorro = ProcessInfo.processInfo.isLowPowerModeEnabled }
        }
    }

    private func nubes(_ sitios: [Sitio], quieto: Bool, en punto: @escaping (Sitio) -> CGPoint) -> some View {
        ForEach(Array(sitios.enumerated()), id: \.offset) { i, sitio in
            let dato = solo ?? sitio.dato
            if let petalo = petalos.first(where: { $0.dato == dato }), let valor = petalo.valor {
                let potencia = dato.potencia(valor, zona: petalo.zona)
                Nube(imagen: "humo\(i % 2 + 1)", paso: i % 3, quieta: quieto)
                    .foregroundStyle(Color(dato.tono(potencia)))
                    .rotationEffect(.degrees(sitio.giro))
                    .frame(width: sitio.lado, height: sitio.lado)
                    .opacity((0.08 + 0.92 * potencia) * sitio.fuerza * (esquema == .dark ? 1 : 0.88))
                    .opacity(elegido == nil || elegido == dato ? 1 : 0.2)
                    .animation(Movimiento.estandar, value: elegido)
                    .position(punto(sitio))
            }
        }
    }
}

/// Una nube que deriva muy despacio. La mueve Core Animation: no recalcula vistas.
private struct Nube: View {
    let imagen: String
    let paso: Int
    let quieta: Bool
    @State private var alLlegar = false

    private static let pasos: [(segundos: Double, giro: Double, escala: CGFloat, dx: CGFloat, dy: CGFloat)] = [
        (19, 16, 1.14, 24, -14), (24, -16, 0.96, -24, -14), (29, 17, 1.16, 18, 18),
    ]

    var body: some View {
        let p = Self.pasos[paso]
        Image(imagen)
            .resizable()
            .rotationEffect(.degrees(alLlegar ? p.giro : -p.giro))
            .scaleEffect(alLlegar ? p.escala : 1)
            .offset(x: alLlegar ? p.dx : -p.dx, y: alLlegar ? p.dy : -p.dy)
            .animation(quieta ? nil : .easeInOut(duration: p.segundos).repeatForever(autoreverses: true), value: alLlegar)
            .onChange(of: quieta, initial: true) { alLlegar = !quieta }
    }
}
#endif
