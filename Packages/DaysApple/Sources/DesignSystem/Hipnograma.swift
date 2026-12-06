import Charts
import SwiftUI

/// Carril del hipnograma, de arriba (despierto) a abajo (profundo).
public enum CarrilHipnograma: Int, Sendable, CaseIterable {
    case despierto, rem, basico, profundo
}

/// Un tramo del hipnograma. `carril == nil` significa dormido sin fase conocida.
public struct TramoHipnograma: Equatable, Sendable {
    public let carril: CarrilHipnograma?
    public let inicio: Date
    public let fin: Date

    public init(carril: CarrilHipnograma?, inicio: Date, fin: Date) {
        self.carril = carril
        self.inicio = inicio
        self.fin = fin
    }
}

/// Hipnograma de una noche, con Swift Charts (c1.md, tarea 4).
/// Cuatro carriles de arriba abajo: despierto, REM, básico, profundo.
/// Las barras usan `DaysColor.cuerpo` con luminancias de `cuerpoLuz` distintas por carril.
public struct Hipnograma: View {
    private let tramos: [TramoHipnograma]
    private let calendario: Calendar
    private let resumenAccesible: String

    @Environment(\.dynamicTypeSize) private var tamano

    public init(tramos: [TramoHipnograma], calendario: Calendar, resumenAccesible: String) {
        self.tramos = tramos
        self.calendario = calendario
        self.resumenAccesible = resumenAccesible
    }

    public var body: some View {
        chart
            .frame(height: tamano.isAccessibilitySize ? Espacio.hipnograma * 1.5 : Espacio.hipnograma)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(resumenAccesible)
    }

    private var marcasX: Int { tamano.isAccessibilitySize ? 2 : 4 }

    // MARK: - Datos

    /// Si no hay fases reales (todo nil o despierto), se pinta una sola barra «dormido».
    private var sinFases: Bool {
        tramos.allSatisfy { $0.carril == nil || $0.carril == .despierto }
    }

    // MARK: - Nombres de cada carril

    private static let nombreCarril: [CarrilHipnograma: String] = [
        .despierto: "Despierto",
        .rem: "REM",
        .basico: "Básico",
        .profundo: "Profundo",
    ]

    /// Alfa de `cuerpoLuz` por carril: más intensa cuanto más profundo.
    private static let alfaCarril: [CarrilHipnograma: Double] = [
        .despierto: DaysColor.cuerpoLuz[0],  // 0.35
        .rem: DaysColor.cuerpoLuz[2],         // 0.61
        .basico: DaysColor.cuerpoLuz[4],      // 0.87
        .profundo: DaysColor.cuerpoLuz[5],    // 1.0
    ]

    // MARK: - Eje Y

    /// Valor numérico del carril: invertido para que despierto quede arriba (más alto).
    private func valorY(_ carril: CarrilHipnograma) -> Int {
        CarrilHipnograma.allCases.count - 1 - carril.rawValue
    }

    // MARK: - Chart

    @ViewBuilder
    private var chart: some View {
        if sinFases {
            chartSinFases
        } else {
            chartConFases
        }
    }

    private var chartConFases: some View {
        Chart {
            ForEach(Array(tramos.enumerated()), id: \.offset) { _, tramo in
                if let carril = tramo.carril {
                    BarMark(
                        xStart: .value("Inicio", tramo.inicio),
                        xEnd: .value("Fin", tramo.fin),
                        y: .value("Fase", valorY(carril))
                    )
                    .foregroundStyle(
                        Color(DaysColor.cuerpo).opacity(Self.alfaCarril[carril] ?? 1)
                    )
                }
            }
        }
        .chartXScale(domain: dominio)
        .chartYScale(domain: -1...CarrilHipnograma.allCases.count)
        .chartYAxis {
            AxisMarks(values: (0..<CarrilHipnograma.allCases.count).map { $0 }) { valor in
                AxisValueLabel {
                    if let idx = valor.as(Int.self) {
                        let carril = CarrilHipnograma.allCases.first { c in
                            CarrilHipnograma.allCases.count - 1 - c.rawValue == idx
                        }
                        Text(carril.flatMap { Self.nombreCarril[$0] } ?? "")
                            .font(.system(size: 10))
                            .foregroundStyle(Color(DaysColor.tx2))
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: marcasX)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(Color(DaysColor.rejilla))
                AxisValueLabel(format: formatoHora)
                    .font(.system(size: 10))
                    .foregroundStyle(Color(DaysColor.tx2))
            }
        }
        .environment(\.calendar, calendario)
        .environment(\.timeZone, calendario.timeZone)
        .environment(\.locale, calendario.locale ?? .current)
    }

    /// Sin fases: una sola barra «dormido» con los despertares como huecos.
    private var chartSinFases: some View {
        let dormidos = tramos.filter { $0.carril != .despierto }
        return Chart {
            ForEach(Array(dormidos.enumerated()), id: \.offset) { _, tramo in
                BarMark(
                    xStart: .value("Inicio", tramo.inicio),
                    xEnd: .value("Fin", tramo.fin),
                    y: .value("Fase", 1)
                )
                .foregroundStyle(
                    Color(DaysColor.cuerpo).opacity(DaysColor.cuerpoLuz[3])
                )
            }
            // Despertares como marcas
            ForEach(
                Array(tramos.filter { $0.carril == .despierto }.enumerated()),
                id: \.offset
            ) { _, tramo in
                BarMark(
                    xStart: .value("Inicio", tramo.inicio),
                    xEnd: .value("Fin", tramo.fin),
                    y: .value("Fase", 2)
                )
                .foregroundStyle(
                    Color(DaysColor.cuerpo).opacity(DaysColor.cuerpoLuz[0])
                )
            }
        }
        .chartXScale(domain: dominio)
        .chartYScale(domain: 0...3)
        .chartYAxis {
            AxisMarks(values: [1, 2]) { valor in
                AxisValueLabel {
                    if let idx = valor.as(Int.self) {
                        Text(idx == 2 ? "Despierto" : "Dormido")
                            .font(.system(size: 10))
                            .foregroundStyle(Color(DaysColor.tx2))
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: marcasX)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(Color(DaysColor.rejilla))
                AxisValueLabel(format: formatoHora)
                    .font(.system(size: 10))
                    .foregroundStyle(Color(DaysColor.tx2))
            }
        }
        .environment(\.calendar, calendario)
        .environment(\.timeZone, calendario.timeZone)
        .environment(\.locale, calendario.locale ?? .current)
    }

    // MARK: - Dominio y formato

    private var dominio: ClosedRange<Date> {
        guard let primero = tramos.map(\.inicio).min(),
              let ultimo = tramos.map(\.fin).max() else {
            let ahora = Date()
            return ahora...ahora
        }
        return primero...ultimo
    }

    private var formatoHora: Date.FormatStyle {
        Date.FormatStyle(
            locale: calendario.locale ?? .current,
            calendar: calendario,
            timeZone: calendario.timeZone
        )
        .hour(.defaultDigits(amPM: .omitted))
        .minute(.twoDigits)
    }
}

// MARK: - Preview

private func _calPreview() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
    cal.locale = Locale(identifier: "es_ES")
    return cal
}

private func _basePreview() -> Date {
    _calPreview().date(from: DateComponents(year: 2026, month: 3, day: 14, hour: 23, minute: 30))!
}

private func _d(_ minutos: Int) -> Date {
    _basePreview().addingTimeInterval(Double(minutos) * 60)
}

#Preview("Normal") {
    Hipnograma(
        tramos: [
            TramoHipnograma(carril: .basico, inicio: _d(0), fin: _d(30)),
            TramoHipnograma(carril: .profundo, inicio: _d(30), fin: _d(90)),
            TramoHipnograma(carril: .basico, inicio: _d(90), fin: _d(120)),
            TramoHipnograma(carril: .rem, inicio: _d(120), fin: _d(150)),
            TramoHipnograma(carril: .despierto, inicio: _d(150), fin: _d(160)),
            TramoHipnograma(carril: .basico, inicio: _d(160), fin: _d(210)),
            TramoHipnograma(carril: .profundo, inicio: _d(210), fin: _d(260)),
            TramoHipnograma(carril: .rem, inicio: _d(260), fin: _d(300)),
            TramoHipnograma(carril: .basico, inicio: _d(300), fin: _d(360)),
            TramoHipnograma(carril: .rem, inicio: _d(360), fin: _d(420)),
            TramoHipnograma(carril: .basico, inicio: _d(420), fin: _d(450)),
        ],
        calendario: _calPreview(),
        resumenAccesible: "Hipnograma de la noche"
    )
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}

#Preview("Sin fases") {
    Hipnograma(
        tramos: [
            TramoHipnograma(carril: nil, inicio: _d(0), fin: _d(120)),
            TramoHipnograma(carril: .despierto, inicio: _d(120), fin: _d(130)),
            TramoHipnograma(carril: nil, inicio: _d(130), fin: _d(420)),
        ],
        calendario: _calPreview(),
        resumenAccesible: "Hipnograma sin fases"
    )
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}
