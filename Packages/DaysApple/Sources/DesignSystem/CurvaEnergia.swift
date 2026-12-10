import Charts
import SwiftUI

/// Curva de energía del día (c3.md, tarea 3).
/// Gráfica de área de 0 a 100 con Swift Charts. El relleno es un degradado
/// de luminancia de `cuerpo` a `cuerpoLuz` y lleva una marca en `ahora`.
public struct CurvaEnergia: View {
    private let puntos: [(fecha: Date, valor: Double)]
    private let ahora: Date?
    private let pequena: Bool

    @Environment(\.dynamicTypeSize) private var tamano

    public init(puntos: [(Date, Double)], ahora: Date?, pequena: Bool = false) {
        self.puntos = puntos.map { (fecha: $0.0, valor: $0.1) }
        self.ahora = ahora
        self.pequena = pequena
    }

    public var body: some View {
        chart
            .frame(height: pequena ? 60 : 140)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(etiquetaAccesible)
    }

    private var esAX: Bool { tamano.isAccessibilitySize }

    // MARK: - Accesibilidad

    private var etiquetaAccesible: String {
        guard let primero = puntos.first, let ultimo = puntos.last else {
            return "Energía: sin datos"
        }
        return "Energía: empezó en \(Int(primero.valor)), ahora \(Int(ultimo.valor))"
    }

    // MARK: - Degradado

    private var degradado: LinearGradient {
        LinearGradient(
            colors: [
                Color(DaysColor.cuerpo).opacity(DaysColor.cuerpoLuz[3]),
                Color(DaysColor.cuerpo).opacity(DaysColor.cuerpoLuz[0] * 0.3),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    // MARK: - Chart

    private var chart: some View {
        Chart {
            ForEach(puntos.indices, id: \.self) { i in
                AreaMark(
                    x: .value("Hora", puntos[i].fecha),
                    y: .value("Energía", puntos[i].valor)
                )
                .foregroundStyle(degradado)
                .interpolationMethod(.catmullRom)

                LineMark(
                    x: .value("Hora", puntos[i].fecha),
                    y: .value("Energía", puntos[i].valor)
                )
                .foregroundStyle(Color(DaysColor.cuerpo))
                .lineStyle(StrokeStyle(lineWidth: pequena ? 1.5 : 2, lineCap: .round))
                .interpolationMethod(.catmullRom)
            }

            if let ahora, let valor = valorEn(ahora) {
                PointMark(
                    x: .value("Ahora", ahora),
                    y: .value("Energía", valor)
                )
                .foregroundStyle(Color(DaysColor.cuerpo))
                .symbolSize(pequena ? 20 : 36)
            }
        }
        .chartYScale(domain: 0...100)
        .chartXAxis(pequena ? .hidden : .automatic)
        .chartYAxis(pequena ? .hidden : .automatic)
        .modifier(EjesConEstilo(pequena: pequena, esAX: esAX))
    }

    /// Busca el valor más cercano a la fecha dada.
    private func valorEn(_ fecha: Date) -> Double? {
        puntos.min(by: {
            abs($0.fecha.timeIntervalSince(fecha)) < abs($1.fecha.timeIntervalSince(fecha))
        })?.valor
    }
}

/// Aplica el estilo de ejes solo cuando no es la variante pequeña.
/// En AX5 reduce las marcas para que no se solapen las cifras.
private struct EjesConEstilo: ViewModifier {
    let pequena: Bool
    let esAX: Bool

    @Environment(\.calendar) private var calendario
    @Environment(\.timeZone) private var zona
    @Environment(\.locale) private var idioma

    /// Horas en el idioma y la zona del entorno: un `.dateTime` suelto usa los de la máquina
    /// (12 h y Madrid en un Mac, 24 h y UTC en la CI) y las capturas no casaban.
    private var formatoHora: Date.FormatStyle {
        Date.FormatStyle(locale: idioma, calendar: calendario, timeZone: zona)
            .hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
    }

    func body(content: Content) -> some View {
        if pequena {
            content
        } else {
            content
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: esAX ? 2 : 4)) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(Color(DaysColor.rejilla))
                        AxisValueLabel(format: formatoHora)
                            .foregroundStyle(Color(DaysColor.tx2))
                    }
                }
                .chartYAxis {
                    AxisMarks(values: esAX ? [0, 50, 100] : [0, 25, 50, 75, 100]) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(Color(DaysColor.rejilla))
                        AxisValueLabel()
                            .foregroundStyle(Color(DaysColor.tx2))
                    }
                }
        }
    }
}

// MARK: - Preview

#Preview("Normal") {
    let cal = Calendar(identifier: .gregorian)
    let base = cal.date(from: DateComponents(year: 2026, month: 3, day: 15, hour: 7))!
    let puntos: [(Date, Double)] = (0..<40).map { i in
        let fecha = base.addingTimeInterval(Double(i) * 15 * 60)
        let valor = 72.0 - Double(i) * 0.8 + (i % 5 == 0 ? 2 : 0)
        return (fecha, max(0, min(100, valor)))
    }
    let ahora = puntos.last!.0
    CurvaEnergia(puntos: puntos, ahora: ahora)
        .padding()
        .background(Color(DaysColor.bg))
        .preferredColorScheme(.dark)
}

#Preview("Pequeña") {
    let cal = Calendar(identifier: .gregorian)
    let base = cal.date(from: DateComponents(year: 2026, month: 3, day: 15, hour: 7))!
    let puntos: [(Date, Double)] = (0..<40).map { i in
        let fecha = base.addingTimeInterval(Double(i) * 15 * 60)
        let valor = 72.0 - Double(i) * 0.8
        return (fecha, max(0, min(100, valor)))
    }
    CurvaEnergia(puntos: puntos, ahora: puntos.last!.0, pequena: true)
        .frame(width: 160)
        .padding()
        .background(Color(DaysColor.bg))
        .preferredColorScheme(.dark)
}
