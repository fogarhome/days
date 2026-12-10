import SwiftUI

/// Barra de estrés de 24 h (c3.md, tarea 3).
/// 96 celdas de 15 minutos con 4 luminancias según el nivel (0–1, 1–2, 2–3, máximo)
/// y huecos neutros si no hay dato. Debajo van las horas 0, 6, 12, 18 y 24.
public struct BarraEstres24h: View {
    private let tramos: [Double?]
    private let resumenAccesible: String

    @Environment(\.dynamicTypeSize) private var tamano

    /// Opacidades de `cuerpo` para cada banda de estrés (4 luminancias).
    private static let opacidades: [Double] = [
        DaysColor.cuerpoLuz[0],  // 0.35 — tranquilo (0–1)
        DaysColor.cuerpoLuz[2],  // 0.61 — medio (1–2)
        DaysColor.cuerpoLuz[4],  // 0.87 — alto (2–3)
        DaysColor.cuerpoLuz[5],  // 1.0  — máximo (3)
    ]

    private static let horas = [0, 6, 12, 18, 24]
    private static let altoBarra: CGFloat = 20

    public init(tramos: [Double?], resumenAccesible: String) {
        self.tramos = tramos
        self.resumenAccesible = resumenAccesible
    }

    public var body: some View {
        VStack(spacing: 4) {
            barra
            etiquetasHoras
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(resumenAccesible)
    }

    // MARK: - Barra

    private var barra: some View {
        GeometryReader { geo in
            let anchoCelda = geo.size.width / CGFloat(max(tramos.count, 1))
            HStack(spacing: 0) {
                ForEach(tramos.indices, id: \.self) { i in
                    Rectangle()
                        .fill(colorCelda(tramos[i]))
                        .frame(width: anchoCelda, height: geo.size.height)
                }
            }
        }
        .frame(height: Self.altoBarra)
        .clipShape(RoundedRectangle(cornerRadius: 3))
    }

    private func colorCelda(_ nivel: Double?) -> Color {
        guard let nivel else {
            return Color(DaysColor.eje).opacity(0.3)
        }
        let idx: Int
        switch nivel {
        case ..<1: idx = 0
        case 1..<2: idx = 1
        case 2..<3: idx = 2
        default: idx = 3
        }
        return Color(DaysColor.cuerpo).opacity(Self.opacidades[idx])
    }

    // MARK: - Etiquetas

    /// En AX5 muestra solo 0, 12 y 24 para que las cifras no se solapen.
    private var horasVisibles: [Int] {
        tamano.isAccessibilitySize ? [0, 12, 24] : Self.horas
    }

    private var etiquetasHoras: some View {
        HStack {
            ForEach(Array(horasVisibles.enumerated()), id: \.element) { idx, hora in
                if idx > 0 { Spacer(minLength: 0) }
                Text("\(hora)")
                    .font(.caption2)
                    .foregroundStyle(Color(DaysColor.tx2))
            }
        }
    }
}

// MARK: - Preview

private func _tramosPreview() -> [Double?] {
    (0..<96).map { i -> Double? in
        if i < 28 || i > 88 { return nil }
        return max(0, min(3, sin(Double(i) * 0.08) * 1.5 + 0.8))
    }
}

private func _tramosHuecosPreview() -> [Double?] {
    (0..<96).map { i -> Double? in
        switch i {
        case 32..<48: 0.5
        case 52..<64: 1.5
        default: nil
        }
    }
}

#Preview("Normal") {
    BarraEstres24h(
        tramos: _tramosPreview(),
        resumenAccesible: "Estrés: 180 min tranquilo, 90 min medio, 20 min alto"
    )
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}

#Preview("Con huecos") {
    BarraEstres24h(
        tramos: _tramosHuecosPreview(),
        resumenAccesible: "Estrés: con huecos"
    )
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}
