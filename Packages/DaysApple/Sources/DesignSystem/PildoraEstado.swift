import SwiftUI

/// Píldora de estado junto al título de Cuerpo (c4-c0.md, tarea 4).
/// Cápsula con borde y toque mínimo de 44 pt; al tocarla abre la hoja de cambio de estado.
public struct PildoraEstado: View {
    private let texto: String
    private let alTocar: () -> Void

    public init(texto: String, alTocar: @escaping () -> Void) {
        self.texto = texto
        self.alTocar = alTocar
    }

    public var body: some View {
        Button(action: alTocar) {
            Text(texto)
                .font(.caption)
                .foregroundStyle(Color(DaysColor.tx2))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .stroke(Color(DaysColor.eje), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .frame(minHeight: Espacio.toqueMinimo)
        .contentShape(Capsule())
    }
}

#Preview("Píldora estado") {
    HStack {
        PildoraEstado(texto: "Activo", alTocar: {})
        PildoraEstado(texto: "Enfermo hasta mañana", alTocar: {})
    }
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}
