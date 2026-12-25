import SwiftUI

/// Los cinco datos de la flor de Cuerpo, en el orden en que se dibujan (DESIGN.md §9).
public enum DatoCuerpo: String, CaseIterable, Identifiable, Sendable {
    case recuperacion, sueno, energia, estres, esfuerzo

    public var id: String { rawValue }

    public var nombre: String {
        switch self {
        case .recuperacion: "Recuperación"
        case .sueno: "Sueño"
        case .energia: "Energía"
        case .estres: "Estrés"
        case .esfuerzo: "Esfuerzo"
        }
    }

    public var icono: String {
        switch self {
        case .recuperacion: Icono.recuperacion
        case .sueno: Icono.dormir
        case .energia: Icono.energiaDia
        case .estres: Icono.estres
        case .esfuerzo: Icono.energia
        }
    }

    /// Color vivo: pétalos y humo.
    public var luz: Token {
        switch self {
        case .recuperacion: DaysColor.luzRecuperacion
        case .sueno: DaysColor.luzSueno
        case .energia: DaysColor.luzEnergia
        case .estres: DaysColor.luzEstres
        case .esfuerzo: DaysColor.luzEsfuerzo
        }
    }

    /// Color con contraste para trazos, iconos y texto.
    public var trazo: Token {
        switch self {
        case .recuperacion: DaysColor.trazoRecuperacion
        case .sueno: DaysColor.trazoSueno
        case .energia: DaysColor.trazoEnergia
        case .estres: DaysColor.trazoEstres
        case .esfuerzo: DaysColor.trazoEsfuerzo
        }
    }

    /// Cuánto color lleva un valor, de 0 a 1. Los datos bajos se van a gris, nunca a rojo.
    /// En Esfuerzo más no es mejor: manda lo cerca que está de tu zona. En Estrés, menos es mejor.
    public func potencia(_ valor: Double, zona: ClosedRange<Double>?) -> Double {
        var v = valor
        if self == .esfuerzo {
            let fuera = zona.map { max($0.lowerBound - valor, valor - $0.upperBound, 0) } ?? 0
            v = 78 - 3 * fuera
        } else if self == .estres {
            v = 100 - valor
        }
        return pow(min(1, max(0, (v - 12) / 66)), 1.15)
    }

    /// Color de pétalos y humo para esa potencia.
    public func tono(_ potencia: Double) -> Token {
        DaysColor.apagadoLuz.mezcla(con: luz, 0.26 + 0.74 * potencia)
    }

    /// Color de los trazos sobre un carril: nunca baja de 3:1.
    public func tonoTrazo(_ potencia: Double) -> Token {
        DaysColor.apagadoTrazo.mezcla(con: trazo, 0.2 + 0.8 * potencia)
    }
}

extension Token {
    /// Mezcla en cada variante; `peso` 1 es todo `otro`. Conserva la opacidad de `self`.
    func mezcla(con otro: Token, _ peso: Double) -> Token {
        func m(_ a: UInt32, _ b: UInt32) -> UInt32 {
            var total = a & 0xFF
            for bits: UInt32 in [24, 16, 8] {
                let x = Double((a >> bits) & 0xFF), y = Double((b >> bits) & 0xFF)
                let canal: Double = x + (y - x) * min(1, max(0, peso))
                total |= UInt32(canal.rounded()) << bits
            }
            return total
        }
        return Token(m(oscuro, otro.oscuro), m(claro, otro.claro),
                     ac: m(acOscuro, otro.acOscuro), m(acClaro, otro.acClaro))
    }
}

// MARK: - Movimiento de Cuerpo

extension EnvironmentValues {
    /// Las capturas lo apagan: sin humo en marcha ni aperturas, todo en su sitio final.
    @Entry public var cuerpoEnMovimiento = true
}

/// Avisa una vez cuando su contenido entra en pantalla, para que el dato se coloque a la vista.
public struct AlVerse<Contenido: View>: View {
    private let contenido: (Bool) -> Contenido
    @State private var visto = false
    @Environment(\.cuerpoEnMovimiento) private var enMovimiento

    public init(@ViewBuilder contenido: @escaping (Bool) -> Contenido) {
        self.contenido = contenido
    }

    public var body: some View {
        contenido(visto || !enMovimiento)
            .onScrollVisibilityChange(threshold: 0.35) { if $0 { visto = true } }
    }
}

/// Botón que se hunde un poco al pulsar (DESIGN.md §5).
public struct EstiloPulsable: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reducir

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reducir ? Movimiento.pulsado : 1)
            .opacity(configuration.isPressed && reducir ? 0.7 : 1)
            .animation(Movimiento.pulsar, value: configuration.isPressed)
    }
}

// MARK: - Tarjeta de cristal

private struct TarjetaCristal: ViewModifier {
    let radio: CGFloat
    let relleno: Token
    @Environment(\.accessibilityReduceTransparency) private var opaca
    @Environment(\.colorScheme) private var esquema

    func body(content: Content) -> some View {
        let forma = RoundedRectangle(cornerRadius: radio, style: .continuous)
        content
            .background {
                forma.fill(Color(opaca ? relleno.opaco : relleno))
                    .shadow(color: .black.opacity(esquema == .dark ? 0.35 : 0.08), radius: 14, y: 10)
            }
            .overlay {
                forma.strokeBorder(
                    LinearGradient(
                        colors: [Color(DaysColor.filoLuz), Color(DaysColor.filo)],
                        startPoint: .top, endPoint: .center
                    ),
                    lineWidth: Trazo.fino
                )
                .allowsHitTesting(false)
            }
            .contentShape(forma)
    }
}

extension Token {
    /// El mismo color sin transparencia.
    var opaco: Token {
        Token(oscuro | 0xFF, claro | 0xFF, ac: acOscuro | 0xFF, acClaro | 0xFF)
    }
}

extension View {
    /// Contenido sobre una tarjeta translúcida con filo de luz. El Liquid Glass de verdad queda para la navegación.
    public func tarjetaCristal(radio: CGFloat = Radio.panel, relleno: Token = DaysColor.tarjeta) -> some View {
        modifier(TarjetaCristal(radio: radio, relleno: relleno))
    }
}
