import SwiftUI

/// Tendencias en palabras (k4-c2.md, tarea 5).
/// Recibe tramos como `[("7 d", "sin cambio claro"), ("30 d", "baja")]`.
public struct TextoTendencia: View {
    private let tramos: [(etiqueta: String, texto: String)]

    public init(tramos: [(etiqueta: String, texto: String)]) {
        self.tramos = tramos
    }

    public var body: some View {
        Text(
            tramos
                .map { "\($0.etiqueta): \($0.texto)" }
                .joined(separator: " \u{00B7} ")
        )
        .foregroundStyle(Color(DaysColor.tx2))
        .font(.footnote)
    }
}
