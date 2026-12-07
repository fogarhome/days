import SwiftUI

/// Barras horizontales de minutos por zona de esfuerzo (c4-c0.md, tarea 4).
/// Cinco barras de Zona 1 a Zona 5, con intensidad creciente de `cuerpo`.
/// Todo el componente es un único elemento de accesibilidad.
public struct BarrasZonas: View {
    private let minutos: [Int]
    private let resumenAccesible: String

    /// Opacidades de `cuerpo` para cada zona (cuerpoLuz sin el primer nivel).
    private static let opacidades: [Double] = Array(DaysColor.cuerpoLuz.suffix(5))
    private static let altoBarra: CGFloat = 8

    public init(minutos: [Int], resumenAccesible: String) {
        self.minutos = minutos
        self.resumenAccesible = resumenAccesible
    }

    public var body: some View {
        VStack(spacing: Espacio.elementoEnGrupo) {
            ForEach(0..<5, id: \.self) { zona in
                fila(zona: zona)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(resumenAccesible)
    }

    private func fila(zona: Int) -> some View {
        let valor = zona < minutos.count ? minutos[zona] : 0
        let maximo = max(minutos.max() ?? 0, 1)
        let proporcion = CGFloat(valor) / CGFloat(maximo)

        return HStack(spacing: 8) {
            Text("Zona \(zona + 1)")
                .font(.caption)
                .foregroundStyle(Color(DaysColor.tx2))
                .fixedSize()

            GeometryReader { geo in
                let ancho = valor > 0 ? max(proporcion * geo.size.width, 4) : 0
                Capsule()
                    .fill(Color(DaysColor.cuerpo).opacity(Self.opacidades[zona]))
                    .frame(width: ancho, height: geo.size.height)
            }
            .frame(height: Self.altoBarra)

            Text("\(valor) min")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(Color(DaysColor.tx))
                .fixedSize()
                .frame(minWidth: 44, alignment: .trailing)
        }
    }
}

#Preview("Barras Zonas") {
    BarrasZonas(
        minutos: [2, 15, 25, 10, 5],
        resumenAccesible: "Zonas: 2 min en zona 1, 15 en zona 2, 25 en zona 3, 10 en zona 4, 5 en zona 5"
    )
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}
