import Charts
import SwiftUI

/// Un valor diario para la gráfica (k4-c2.md, tarea 6).
public struct PuntoGrafica: Equatable, Sendable {
    public let dia: Date
    public let valor: Double
    public init(dia: Date, valor: Double) {
        self.dia = dia
        self.valor = valor
    }
}

/// Gráfica de línea con banda de normalidad (k4-c2.md, tarea 6).
/// Swift Charts. Los huecos (días sin dato) rompen la línea.
/// Selector de rango: 7 d, 30 d, 90 d y 1 A, contados hacia atrás desde `hasta`; empieza en 30 d.
public struct GraficaConBanda: View {
    private let puntos: [PuntoGrafica]
    private let hasta: Date
    private let banda: ClosedRange<Double>?
    private let unidad: String
    private let calendario: Calendar
    private let resumenAccesible: String

    @State private var rangoElegido: Rango = .treinta

    public init(
        puntos: [PuntoGrafica],
        hasta: Date,
        banda: ClosedRange<Double>?,
        unidad: String,
        calendario: Calendar,
        resumenAccesible: String
    ) {
        self.puntos = puntos
        self.hasta = hasta
        self.banda = banda
        self.unidad = unidad
        self.calendario = calendario
        self.resumenAccesible = resumenAccesible
    }

    public var body: some View {
        VStack(spacing: 8) {
            selector
            // Solo la gráfica es un elemento; el selector sigue accesible botón a botón.
            contenido
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(puntosVisibles.isEmpty ? "Sin datos en este periodo" : resumenAccesible)
        }
    }

    // MARK: - Selector de rango

    private enum Rango: String, CaseIterable {
        case siete = "7 d"
        case treinta = "30 d"
        case noventa = "90 d"
        case anual = "1 A"

        var nombreAccesible: String {
            switch self {
            case .siete: "7 días"
            case .treinta: "30 días"
            case .noventa: "90 días"
            case .anual: "1 año"
            }
        }

        var dias: Int {
            switch self {
            case .siete: 7
            case .treinta: 30
            case .noventa: 90
            case .anual: 365
            }
        }
    }

    private var selector: some View {
        HStack(spacing: 0) {
            ForEach(Rango.allCases, id: \.self) { rango in
                Button {
                    rangoElegido = rango
                } label: {
                    Text(rango.rawValue)
                        .font(.caption)
                        .fontWeight(rangoElegido == rango ? .semibold : .regular)
                        .foregroundStyle(
                            rangoElegido == rango
                                ? Color(DaysColor.tx)
                                : Color(DaysColor.tx2)
                        )
                        .padding(.vertical, 6)
                        .padding(.horizontal, 10)
                        .background(
                            rangoElegido == rango
                                ? Color(DaysColor.sel)
                                : Color.clear
                        )
                        .clipShape(Capsule())
                        .frame(minHeight: Espacio.toqueMinimo)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(rango.nombreAccesible)
                .accessibilityAddTraits(rangoElegido == rango ? .isSelected : [])
            }
        }
    }

    // MARK: - Contenido

    private var desde: Date {
        calendario.date(byAdding: .day, value: -(rangoElegido.dias - 1), to: hasta) ?? hasta
    }

    private var puntosVisibles: [PuntoGrafica] {
        puntos
            .filter { $0.dia >= desde && $0.dia <= hasta }
            .sorted { $0.dia < $1.dia }
    }

    @ViewBuilder
    private var contenido: some View {
        let visibles = puntosVisibles
        if visibles.isEmpty {
            Text("Sin datos en este periodo")
                .font(.footnote)
                .foregroundStyle(Color(DaysColor.tx2))
                .frame(maxWidth: .infinity, minHeight: 120)
        } else {
            chart(visibles)
                .frame(height: 160)
        }
    }

    // MARK: - Chart

    /// Agrupa puntos en segmentos de días consecutivos para romper la línea en los huecos.
    private func segmentos(_ puntos: [PuntoGrafica]) -> [[PuntoGrafica]] {
        guard !puntos.isEmpty else { return [] }
        var resultado: [[PuntoGrafica]] = [[puntos[0]]]
        for i in 1..<puntos.count {
            let anterior = puntos[i - 1].dia
            let actual = puntos[i].dia
            let diferencia = calendario.dateComponents([.day], from: anterior, to: actual).day ?? 0
            if diferencia == 1 {
                resultado[resultado.count - 1].append(puntos[i])
            } else {
                resultado.append([puntos[i]])
            }
        }
        return resultado
    }

    private func chart(_ visibles: [PuntoGrafica]) -> some View {
        let segs = segmentos(visibles)

        return Chart {
            // Banda de normalidad
            if let banda {
                RectangleMark(
                    xStart: .value("Desde", desde),
                    xEnd: .value("Hasta", hasta),
                    yStart: .value("Inferior", banda.lowerBound),
                    yEnd: .value("Superior", banda.upperBound)
                )
                .foregroundStyle(Color(DaysColor.bandaNormal))
                .annotation(position: .overlay, alignment: .topLeading) {
                    Text("tu normal")
                        .font(.caption2)
                        .foregroundStyle(Color(DaysColor.tx2))
                        .padding(.leading, 4)
                        .padding(.top, 2)
                }
            }

            // Línea: un segmento por grupo de días consecutivos
            ForEach(Array(segs.enumerated()), id: \.offset) { idx, segmento in
                ForEach(Array(segmento.enumerated()), id: \.offset) { _, punto in
                    LineMark(
                        x: .value("Día", punto.dia),
                        y: .value(unidad, punto.valor),
                        series: .value("Segmento", idx)
                    )
                    .foregroundStyle(Color(DaysColor.cuerpo))
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                }
            }

            // Puntos visibles
            ForEach(Array(visibles.enumerated()), id: \.offset) { _, punto in
                PointMark(
                    x: .value("Día", punto.dia),
                    y: .value(unidad, punto.valor)
                )
                .foregroundStyle(Color(DaysColor.cuerpo))
                .symbolSize(visibles.count == 1 ? 30 : 12)
            }
        }
        .chartXScale(domain: desde...hasta)
        // Marcas y etiquetas del eje en la zona e idioma del calendario, no en los de la máquina.
        .environment(\.calendar, calendario)
        .environment(\.timeZone, calendario.timeZone)
        .environment(\.locale, calendario.locale ?? .current)
        .chartYScale(domain: dominioY(visibles))
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: strideParaRango)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(Color(DaysColor.rejilla))
                AxisValueLabel(format: formatoEjeX)
                    .foregroundStyle(Color(DaysColor.tx2))
            }
        }
        .chartYAxis {
            AxisMarks { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(Color(DaysColor.rejilla))
                AxisValueLabel()
                    .foregroundStyle(Color(DaysColor.tx2))
            }
        }
    }

    /// Sin el cero, para que la banda se vea; con un margen mínimo del 5 % del valor
    /// para que una variación pequeña (96 → 95 % de saturación) no parezca un salto.
    private func dominioY(_ visibles: [PuntoGrafica]) -> ClosedRange<Double> {
        var valores = visibles.map(\.valor)
        if let banda { valores += [banda.lowerBound, banda.upperBound] }
        let bajo = valores.min() ?? 0, alto = valores.max() ?? 1
        let margen = max((alto - bajo) * 0.15, abs(bajo + alto) / 2 * 0.05, 0.1)
        return (bajo - margen)...(alto + margen)
    }

    private var strideParaRango: Int {
        switch rangoElegido {
        case .siete: 1
        case .treinta: 7
        case .noventa: 14
        case .anual: 60
        }
    }

    private var formatoEjeX: Date.FormatStyle {
        var formato = Date.FormatStyle(
            locale: calendario.locale ?? .current, calendar: calendario, timeZone: calendario.timeZone
        )
        formato = rangoElegido == .anual ? formato.month(.abbreviated) : formato.day().month(.abbreviated)
        return formato
    }

}

// MARK: - Preview

#Preview("30 días") {
    let cal = Calendar(identifier: .gregorian)
    let hoy = cal.date(from: DateComponents(year: 2026, month: 3, day: 15))!
    let puntos = (0..<30).compactMap { i -> PuntoGrafica? in
        guard let dia = cal.date(byAdding: .day, value: -i, to: hoy) else { return nil }
        return PuntoGrafica(dia: dia, valor: 50 + Double(i % 7) * 2)
    }
    GraficaConBanda(
        puntos: puntos,
        hasta: hoy,
        banda: 52...58,
        unidad: "lpm",
        calendario: cal,
        resumenAccesible: "Pulso en reposo, últimos 30 días"
    )
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}

#Preview("Con huecos") {
    let cal = Calendar(identifier: .gregorian)
    let hoy = cal.date(from: DateComponents(year: 2026, month: 3, day: 15))!
    // Días 0-4, luego hueco, luego 8-12
    let indices = Array(0...4) + Array(8...12)
    let puntos = indices.compactMap { i -> PuntoGrafica? in
        guard let dia = cal.date(byAdding: .day, value: -i, to: hoy) else { return nil }
        return PuntoGrafica(dia: dia, valor: 50 + Double(i % 5) * 3)
    }
    GraficaConBanda(
        puntos: puntos,
        hasta: hoy,
        banda: 52...58,
        unidad: "lpm",
        calendario: cal,
        resumenAccesible: "Pulso en reposo con huecos"
    )
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}

#Preview("Vacía") {
    let cal = Calendar(identifier: .gregorian)
    let hoy = cal.date(from: DateComponents(year: 2026, month: 3, day: 15))!
    GraficaConBanda(
        puntos: [],
        hasta: hoy,
        banda: 52...58,
        unidad: "lpm",
        calendario: cal,
        resumenAccesible: "Sin datos"
    )
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}
