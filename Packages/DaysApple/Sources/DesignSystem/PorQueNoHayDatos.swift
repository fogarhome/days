import SwiftUI

/// Explica por qué no hay datos de una métrica (k4-c2.md, tarea 5).
public struct PorQueNoHayDatos: View {
    private let motivo: String

    public init(motivo: String) {
        self.motivo = motivo
    }

    public var body: some View {
        Label {
            Text(motivo)
        } icon: {
            Image(systemName: Icono.porQue)
        }
        .foregroundStyle(Color(DaysColor.tx2))
        .font(.footnote)
    }
}
