import SwiftUI

/// Anillo de marcas de progreso (DESIGN.md §4, Cuerpo › Resumen).
/// Grande (50 marcas) para Recuperación; pequeño (30) para Sueño y Esfuerzo.
public struct AnilloMarcas: View {
    public enum Tamano: Sendable { case grande, pequeno }

    public enum Contenido: Equatable, Sendable {
        /// Cifra con palabra debajo y, opcionalmente, un pie (tendencia de 7 d).
        case cifra(Int, palabra: String, pie: String?)
        /// Mensaje libre (calibrando o sin dato).
        case mensaje(String)
    }

    private let encendidas: Int
    private let tamano: Tamano
    private let contenido: Contenido
    private let etiquetaAccesible: String

    public init(
        encendidas: Int,
        tamano: Tamano = .grande,
        contenido: Contenido,
        etiquetaAccesible: String
    ) {
        self.encendidas = encendidas
        self.tamano = tamano
        self.contenido = contenido
        self.etiquetaAccesible = etiquetaAccesible
    }

    private var totalMarcas: Int { tamano == .grande ? 50 : 30 }

    public var body: some View {
        GeometryReader { geo in
            let lado = min(geo.size.width, geo.size.height)
            ZStack {
                marcasCanvas(lado: lado, en: geo.size)
                contenidoCentral
                    .frame(maxWidth: lado * 0.55, maxHeight: lado * 0.55)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(etiquetaAccesible)
    }

    // MARK: - Marcas

    private func marcasCanvas(lado: CGFloat, en size: CGSize) -> some View {
        let radio = lado / 2
        let total = totalMarcas
        let largoNormal = lado * 0.09
        let largoLarga = lado * 0.14
        let grosor = lado * 0.028
        let hueco = 2 * .pi / Double(total)

        return Canvas { ctx, _ in
            let centro = CGPoint(x: size.width / 2, y: size.height / 2)
            for i in 0..<total {
                let encendida = i < encendidas
                let esUltimaEncendida = encendida && i == encendidas - 1 && encendidas > 0
                let largo = esUltimaEncendida ? largoLarga : largoNormal
                let angulo = -(.pi / 2) + hueco * Double(i)

                let rExt = radio - grosor / 2
                let rInt = rExt - largo

                let pExt = CGPoint(
                    x: centro.x + rExt * cos(angulo),
                    y: centro.y + rExt * sin(angulo)
                )
                let pInt = CGPoint(
                    x: centro.x + rInt * cos(angulo),
                    y: centro.y + rInt * sin(angulo)
                )

                var path = Path()
                path.move(to: pExt)
                path.addLine(to: pInt)

                let color: Color
                if encendida {
                    color = colorMarca(indice: i, total: encendidas)
                } else {
                    color = Color(DaysColor.progPista)
                }

                ctx.stroke(
                    path,
                    with: .color(color),
                    style: StrokeStyle(lineWidth: grosor, lineCap: .round)
                )
            }
        }
    }

    /// Color de la marca encendida en el índice dado.
    /// Grande: degradado de 6 niveles de `cuerpoLuz`; pequeño: sin degradado.
    private func colorMarca(indice: Int, total: Int) -> Color {
        guard tamano == .grande, total > 0 else {
            return Color(DaysColor.cuerpo)
        }
        let alfas = DaysColor.cuerpoLuz
        // Repartir las encendidas en 6 bandas.
        let banda = indice * alfas.count / total
        let alfa = alfas[min(banda, alfas.count - 1)]
        return Color(DaysColor.cuerpo).opacity(alfa)
    }

    // MARK: - Contenido central

    @ViewBuilder
    private var contenidoCentral: some View {
        switch contenido {
        case .cifra(let valor, let palabra, let pie):
            VStack(spacing: 2) {
                Text("\(valor)")
                    .font(.system(.title, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.4)
                    .lineLimit(1)
                Text(palabra)
                    .font(.subheadline)
                    .foregroundStyle(Color(DaysColor.tx2))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                if let pie {
                    Text(pie)
                        .font(.caption2)
                        .foregroundStyle(Color(DaysColor.tx2))
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                }
            }
            .multilineTextAlignment(.center)
        case .mensaje(let texto):
            Text(texto)
                .font(.footnote)
                .foregroundStyle(Color(DaysColor.tx2))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.5)
        }
    }
}

// MARK: - Preview

#Preview("Anillo 74") {
    AnilloMarcas(
        encendidas: 37,
        contenido: .cifra(74, palabra: "Bien", pie: "7 d: sin cambio claro"),
        etiquetaAccesible: "Recuperación, 74 de 100, bien. En 7 días, sin cambio claro"
    )
    .frame(width: 220, height: 220)
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}

#Preview("Anillo 100") {
    AnilloMarcas(
        encendidas: 50,
        contenido: .cifra(100, palabra: "Muy bien", pie: nil),
        etiquetaAccesible: "Recuperación, 100 de 100, muy bien"
    )
    .frame(width: 220, height: 220)
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}

#Preview("Anillo mensaje") {
    AnilloMarcas(
        encendidas: 0,
        contenido: .mensaje("Sin datos de esta noche"),
        etiquetaAccesible: "Recuperación, sin datos de esta noche"
    )
    .frame(width: 220, height: 220)
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}

#Preview("Pequeño 74") {
    AnilloMarcas(
        encendidas: 22,
        tamano: .pequeno,
        contenido: .cifra(74, palabra: "Bien", pie: nil),
        etiquetaAccesible: "74 de 100"
    )
    .frame(width: 100, height: 100)
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}
