import Charts
import SwiftUI

/// Número de tramo de cada punto: cambia cuando el siguiente queda a más de una unidad.
func tramosSinHueco(_ xs: [Double]) -> [Int] {
    var tramo = 0
    return xs.indices.map { i in
        if i > 0, xs[i] - xs[i - 1] > 1.01 { tramo += 1 }
        return tramo
    }
}

/// Una curva sobre tu zona normal: el día (por horas) o las últimas semanas (por días).
public struct CurvaSobreZona: View {
    public struct Punto: Equatable, Sendable {
        public let x: Double
        /// `nil` corta la línea: ese día no hay dato. También la corta un hueco de más de una unidad en `x`.
        public let y: Double?

        public init(x: Double, y: Double?) {
            self.x = x
            self.y = y
        }
    }

    public struct Franja: Equatable, Sendable {
        public let x: Double
        public let zona: ClosedRange<Double>

        public init(x: Double, zona: ClosedRange<Double>) {
            self.x = x
            self.zona = zona
        }
    }

    private struct Marca: Identifiable {
        let id: Int
        let x: Double
        let y: Double
        let tramo: Int
    }

    private let marcas: [Marca]
    private let franja: [(franja: Franja, tramo: Int)]
    private let dato: DatoCuerpo
    private let x: ClosedRange<Double>
    private let y: ClosedRange<Double>
    private let grosor: CGFloat
    private let liso: Bool
    private let visible: Bool
    @Environment(\.accessibilityReduceMotion) private var reducir

    /// `liso` pinta toda la línea con el color del dato, para escalas que no van de 0 a 100.
    public init(
        puntos: [Punto], franja: [Franja], dato: DatoCuerpo,
        x: ClosedRange<Double>, y: ClosedRange<Double> = 0...100, grosor: CGFloat = 6, liso: Bool = false, visible: Bool = true
    ) {
        let conDato = puntos.enumerated().filter { $0.element.y != nil }
        let tramos = tramosSinHueco(conDato.map(\.element.x))
        marcas = zip(conDato, tramos).map { p, tramo in Marca(id: p.offset, x: p.element.x, y: p.element.y ?? 0, tramo: tramo) }
        self.franja = Array(zip(franja, tramosSinHueco(franja.map(\.x)))).map { (franja: $0.0, tramo: $0.1) }
        self.dato = dato
        self.x = x
        self.y = y
        self.grosor = grosor
        self.liso = liso
        self.visible = visible
    }

    public var body: some View {
        ZStack {
            Chart(franja, id: \.franja.x) { f in
                AreaMark(
                    x: .value("x", f.franja.x),
                    yStart: .value("bajo", f.franja.zona.lowerBound), yEnd: .value("alto", f.franja.zona.upperBound),
                    series: .value("tramo", f.tramo)
                )
                    .foregroundStyle(Color(DaysColor.zona).opacity(0.34))
                    .interpolationMethod(.monotone)
            }
            .escalas(x: x, y: y)
            // El trazo se dibuja de izquierda a derecha, como ha ido pasando.
            lineas
                .mask(alignment: .leading) {
                    Rectangle().padding(-10).scaleEffect(x: visible || reducir ? 1 : 0, anchor: .leading)
                }
                .animation(reducir ? nil : Movimiento.trazar, value: visible)
            punta
                .opacity(visible ? 1 : 0)
                .animation(Movimiento.reducido.delay(reducir ? 0 : 0.4), value: visible)
        }
        .accessibilityHidden(true) // quien la usa dice el resumen
    }

    private var lineas: some View {
        Chart(marcas) { m in
            LineMark(x: .value("x", m.x), y: .value("y", m.y), series: .value("tramo", m.tramo))
                .foregroundStyle(color)
                .lineStyle(StrokeStyle(lineWidth: grosor, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.monotone)
                .alignsMarkStylesWithPlotArea()
            // Un día suelto entre dos huecos no tiene línea que lo pinte.
            if marcas.count(where: { $0.tramo == m.tramo }) == 1 {
                PointMark(x: .value("x", m.x), y: .value("y", m.y))
                    .foregroundStyle(color)
                    .symbolSize(grosor * grosor * 2)
            }
        }
        .escalas(x: x, y: y)
    }

    private var punta: some View {
        Chart(marcas.suffix(1)) { m in
            PointMark(x: .value("x", m.x), y: .value("y", m.y))
                .symbol {
                    Circle().fill(Color(DaysColor.tinta))
                        .strokeBorder(Color(DaysColor.tarjeta.opaco), lineWidth: 2.5)
                        .frame(width: grosor + 10, height: grosor + 10)
                }
        }
        .escalas(x: x, y: y)
    }

    /// El color se apaga donde el valor baja, igual que en la flor.
    private var color: LinearGradient {
        let paso = (y.upperBound - y.lowerBound) / 6
        return LinearGradient(
            colors: (0...6).map { i in
                Color(dato.tonoTrazo(liso || dato == .esfuerzo ? 1 : dato.potencia(y.lowerBound + paso * Double(i), zona: nil)))
            },
            startPoint: .bottom, endPoint: .top
        )
    }
}

extension View {
    fileprivate func escalas(x: ClosedRange<Double>, y: ClosedRange<Double>) -> some View {
        chartXScale(domain: x)
            .chartYScale(domain: y)
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartLegend(.hidden)
    }
}

#Preview("Curva") {
    let franja = stride(from: 0.5, to: 24, by: 1).map { CurvaSobreZona.Franja(x: $0, zona: (60 - $0)...(80 - $0)) }
    let puntos: [(Double, Double?)] = [(0, 60), (3, 70), (6, nil), (9, 66), (14, 40)]
    CurvaSobreZona(
        puntos: puntos.map { .init(x: $0.0, y: $0.1) },
        franja: franja, dato: .energia, x: 0...24
    )
    .frame(height: 92)
    .padding()
    .background(Color(DaysColor.fondoCuerpo))
    .preferredColorScheme(.dark)
}
