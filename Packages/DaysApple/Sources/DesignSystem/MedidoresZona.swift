import SwiftUI

/// Dónde cae un valor respecto a tu zona, en una escala de 0 a 1 con la zona siempre entre 0,3 y 0,7.
func posicionEnZona(_ valor: Double, _ zona: ClosedRange<Double>) -> Double {
    let ancho = zona.upperBound - zona.lowerBound
    guard ancho > 0 else { return valor == zona.lowerBound ? 0.5 : (valor < zona.lowerBound ? 0.12 : 0.88) }
    return min(1, max(0, 0.3 + 0.4 * (valor - zona.lowerBound) / ancho))
}

/// Hilo vertical para lo que se mide una vez por noche: tu zona y dónde has caído.
public struct HiloZona: View {
    private let valor: Double?
    private let zona: ClosedRange<Double>?
    private let visible: Bool
    @Environment(\.accessibilityReduceMotion) private var reducir

    /// Con `visible` a `false` la bolita espera en el centro de la zona.
    public init(valor: Double?, zona: ClosedRange<Double>?, visible: Bool = true) {
        self.valor = valor
        self.zona = zona
        self.visible = visible
    }

    private static let alto: CGFloat = 88
    private static func y(_ p: Double) -> CGFloat { alto - 9.5 - p * (alto - 19) }

    public var body: some View {
        let arriba = Self.y(0.7) - 3.5, abajo = Self.y(0.3) + 3.5
        ZStack(alignment: .top) {
            tramo(ancho: 3, desde: 4, hasta: arriba - 2.5, DaysColor.carril)
            tramo(ancho: 3, desde: abajo + 2.5, hasta: Self.alto - 4, DaysColor.carril)
            if let valor, let zona {
                let p = posicionEnZona(valor, zona)
                tramo(ancho: 6, desde: arriba, hasta: abajo,
                      visible && zona.contains(valor) ? DaysColor.trazoSueno : DaysColor.zona)
                    .animation(Movimiento.estandar.delay(reducir ? 0 : 0.15), value: visible)
                bolita(p)
            } else {
                tramo(ancho: 6, desde: arriba, hasta: abajo, DaysColor.carril)
            }
        }
        .frame(width: 15, height: Self.alto, alignment: .top)
        .compositingGroup()
        .accessibilityHidden(true)
    }

    private func bolita(_ p: Double) -> some View {
        ZStack {
            Circle().frame(width: 15, height: 15).blendMode(.destinationOut) // hueco alrededor
            Circle().fill(Color(DaysColor.tinta)).frame(width: 11, height: 11)
        }
        .offset(y: Self.y(visible || reducir ? p : 0.5) - 7.5)
        .animation(reducir ? nil : Movimiento.colocar, value: visible)
        .animation(reducir ? nil : Movimiento.colocar, value: p)
    }

    private func tramo(ancho: CGFloat, desde: CGFloat, hasta: CGFloat, _ color: Token) -> some View {
        Capsule().fill(Color(color)).frame(width: ancho, height: max(0, hasta - desde)).offset(y: desde)
    }
}

/// Carril horizontal para lo que se va sumando.
public struct CarrilZona: View {
    private let valor: Double
    private let zona: ClosedRange<Double>?
    private let color: Token?
    private let hasta: Double?
    private let visible: Bool
    @Environment(\.accessibilityReduceMotion) private var reducir

    /// Sin `color` lleva el de Esfuerzo, más apagado fuera de tu zona. `hasta` fija dónde acaba el carril.
    public init(
        valor: Double, zona: ClosedRange<Double>?, color: Token? = nil, hasta: Double? = nil, visible: Bool = true
    ) {
        self.valor = valor
        self.zona = zona
        self.color = color
        self.hasta = hasta
        self.visible = visible
    }

    public var body: some View {
        // El carril empieza en 0, y tu zona acaba siempre en el mismo sitio salvo que te la saltes.
        let tope = max(hasta ?? (zona?.upperBound ?? valor) * 1.5, valor * 1.05, 1)
        let dentro = zona?.contains(valor) ?? true
        GeometryReader { geo in
            let util = geo.size.width - 16
            let x = { (v: Double) -> CGFloat in 8 + util * CGFloat(v / tope) }
            let hasta = visible || reducir ? x(valor) : 8
            ZStack(alignment: .leading) {
                Capsule().fill(Color(DaysColor.carril))
                if let zona {
                    RoundedRectangle(cornerRadius: Radio.asa)
                        .fill(Color(DaysColor.zona))
                        .frame(width: max(6, x(zona.upperBound) - x(zona.lowerBound)))
                        .offset(x: x(zona.lowerBound))
                }
                Capsule().fill(Color(DaysColor.carril)).frame(width: hasta + 4, height: 12).offset(x: 2)
                if valor > 0 {
                    Capsule().fill(Color(color ?? DatoCuerpo.esfuerzo.tonoTrazo(dentro ? 1 : 0.45)))
                        .frame(width: hasta + 1, height: 9).offset(x: 3.5)
                }
                Circle().fill(.white)
                    .frame(width: 6, height: 6).offset(x: hasta - 3)
            }
            .animation(reducir ? nil : Movimiento.colocar, value: visible)
            .animation(reducir ? nil : Movimiento.colocar, value: valor)
        }
        .frame(height: 16)
        .accessibilityHidden(true)
    }
}

/// Lo que suma o resta una señal: a la derecha del centro suma, a la izquierda resta.
public struct BalanzaPuntos: View {
    private let puntos: Int
    private let tope: Int
    private let visible: Bool
    @Environment(\.accessibilityReduceMotion) private var reducir

    /// `tope`: los puntos que llenan medio carril.
    public init(puntos: Int, tope: Int, visible: Bool = true) {
        self.puntos = puntos
        self.tope = tope
        self.visible = visible
    }

    public var body: some View {
        GeometryReader { geo in
            let medio = geo.size.width / 2
            let parte = CGFloat(min(abs(puntos), tope)) / CGFloat(max(1, tope))
            let ancho = visible || reducir ? parte * medio : 0
            ZStack(alignment: .leading) {
                Capsule().fill(Color(DaysColor.carril)).frame(height: 8)
                Capsule()
                    .fill(Color(puntos > 0 ? DaysColor.trazoRecuperacion : DaysColor.apagadoTrazo))
                    .frame(width: puntos == 0 ? 0 : max(8, ancho), height: 8)
                    .offset(x: puntos > 0 ? medio : medio - max(8, ancho))
                Capsule().fill(Color(DaysColor.tinta)).frame(width: 2, height: 16).offset(x: medio - 1)
            }
            .animation(reducir ? nil : Movimiento.colocar, value: visible)
        }
        .frame(height: 16)
        .accessibilityHidden(true) // la fila dice los puntos
    }
}

#Preview("Medidores") {
    VStack(spacing: 30) {
        HStack(spacing: 30) {
            HiloZona(valor: 54, zona: 50...58)
            HiloZona(valor: 90, zona: 50...80)
            HiloZona(valor: nil, zona: nil)
        }
        CarrilZona(valor: 5240, zona: 4200...7000)
        CarrilZona(valor: 0, zona: 20...40)
        BalanzaPuntos(puntos: 6, tope: 15)
        BalanzaPuntos(puntos: -12, tope: 15)
    }
    .padding()
    .background(Color(DaysColor.fondoCuerpo))
    .preferredColorScheme(.dark)
}
