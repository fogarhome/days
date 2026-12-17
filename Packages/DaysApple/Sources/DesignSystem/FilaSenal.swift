import SwiftUI

/// Fila de una señal de Recuperación (k4-c2.md, tarea 5).
/// El valor va alineado a la derecha y el estado en `tx2`;
/// si no caben en una línea, el estado baja a una segunda línea.
/// En tamaños de accesibilidad la fila entera se apila para no cortar nada.
public struct FilaSenal: View {
    private let icono: String
    private let nombre: String
    private let valor: String
    private let estado: String
    @Environment(\.dynamicTypeSize) private var tamano

    public init(icono: String, nombre: String, valor: String, estado: String = "") {
        self.icono = icono
        self.nombre = nombre
        self.valor = valor
        self.estado = estado
    }

    private var tieneEstado: Bool { !estado.isEmpty }

    public var body: some View {
        Group {
            if tamano.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    cabecera
                    Text(valor).foregroundStyle(Color(DaysColor.tx))
                    if tieneEstado {
                        Text(estado).foregroundStyle(Color(DaysColor.tx2))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    cabecera
                    Spacer(minLength: 4)
                    if tieneEstado {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 6) {
                                Text(valor).foregroundStyle(Color(DaysColor.tx))
                                Text(estado).foregroundStyle(Color(DaysColor.tx2))
                            }
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(valor).foregroundStyle(Color(DaysColor.tx))
                                Text(estado).foregroundStyle(Color(DaysColor.tx2))
                                    .multilineTextAlignment(.trailing)
                            }
                        }
                    } else {
                        Text(valor).foregroundStyle(Color(DaysColor.tx))
                    }
                }
            }
        }
        .frame(minHeight: Espacio.toqueMinimo)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(etiquetaAccesible)
    }

    private var etiquetaAccesible: String {
        if tieneEstado {
            "\(nombre), \(valor), \(estado.replacingOccurrences(of: " · ", with: ", "))"
        } else {
            "\(nombre), \(valor)"
        }
    }

    private var cabecera: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: icono)
                .foregroundStyle(Color(DaysColor.cuerpo))
            Text(nombre)
                .foregroundStyle(Color(DaysColor.tx))
        }
    }
}
