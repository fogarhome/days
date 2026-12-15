import SwiftUI

/// Dato de un anillo en la fila de hoy (c4-c0.md, tarea 4).
public struct AnilloHoy: Equatable, Sendable {
    public let nombre: String
    public let puntuacion: Int?
    public let encendidas: Int
    public let palabra: String

    public init(nombre: String, puntuacion: Int?, encendidas: Int, palabra: String) {
        self.nombre = nombre
        self.puntuacion = puntuacion
        self.encendidas = encendidas
        self.palabra = palabra
    }
}

/// Tres anillos pequeños en fila: Recuperación, Sueño y Esfuerzo (DESIGN.md §4, Cuerpo › Resumen).
/// Cada anillo es un botón con su nombre debajo; en tamaños de accesibilidad se apilan.
public struct AnillosHoy: View {
    private let anillos: [AnilloHoy]
    private let alTocar: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var tamano
    @ScaledMetric(relativeTo: .body) private var ladoEscalado: CGFloat = Espacio.anilloPequeno

    public init(anillos: [AnilloHoy], alTocar: @escaping (Int) -> Void) {
        self.anillos = anillos
        self.alTocar = alTocar
    }

    public var body: some View {
        if tamano.isAccessibilitySize {
            VStack(spacing: Espacio.grupo) {
                contenido
            }
        } else {
            HStack(spacing: 0) {
                contenido
            }
        }
    }

    @ViewBuilder
    private var contenido: some View {
        ForEach(Array(anillos.enumerated()), id: \.offset) { indice, anillo in
            boton(anillo, indice: indice)
                .frame(maxWidth: .infinity)
        }
    }

    private func boton(_ anillo: AnilloHoy, indice: Int) -> some View {
        Button { alTocar(indice) } label: {
            VStack(spacing: 4) {
                AnilloMarcas(
                    encendidas: anillo.encendidas,
                    tamano: .pequeno,
                    contenido: contenidoAnillo(anillo),
                    etiquetaAccesible: ""
                )
                .frame(
                    width: tamano.isAccessibilitySize ? ladoEscalado : Espacio.anilloPequeno,
                    height: tamano.isAccessibilitySize ? ladoEscalado : Espacio.anilloPequeno
                )
                Text(anillo.nombre)
                    .font(.caption)
                    .foregroundStyle(Color(DaysColor.tx2))
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(etiquetaAccesible(anillo))
        .accessibilityAddTraits(.isButton)
    }

    private func contenidoAnillo(_ anillo: AnilloHoy) -> AnilloMarcas.Contenido {
        if let p = anillo.puntuacion {
            .cifra(p, palabra: anillo.palabra, pie: nil)
        } else {
            .mensaje("—")
        }
    }

    private func etiquetaAccesible(_ anillo: AnilloHoy) -> String {
        if let p = anillo.puntuacion {
            "\(anillo.nombre), \(p), \(anillo.palabra)"
        } else {
            "\(anillo.nombre), sin dato"
        }
    }
}

#Preview("Anillos Hoy") {
    AnillosHoy(anillos: [
        AnilloHoy(nombre: "Recuperación", puntuacion: 74, encendidas: 22, palabra: "Bien"),
        AnilloHoy(nombre: "Sueño", puntuacion: 68, encendidas: 20, palabra: "Justo"),
        AnilloHoy(nombre: "Esfuerzo", puntuacion: 54, encendidas: 16, palabra: "Moderado"),
    ], alTocar: { _ in })
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}
