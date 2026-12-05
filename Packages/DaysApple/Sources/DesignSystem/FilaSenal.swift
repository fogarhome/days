import SwiftUI

/// Fila de una señal de Recuperación (k4-c2.md, tarea 5).
/// El valor va alineado a la derecha y el estado en `tx2`;
/// si no caben en una línea, el estado baja a una segunda línea.
public struct FilaSenal: View {
    private let icono: String
    private let nombre: String
    private let valor: String
    private let estado: String

    public init(icono: String, nombre: String, valor: String, estado: String) {
        self.icono = icono
        self.nombre = nombre
        self.valor = valor
        self.estado = estado
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: icono)
                .foregroundStyle(Color(DaysColor.cuerpo))
            Text(nombre)
                .foregroundStyle(Color(DaysColor.tx))
            Spacer(minLength: 4)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    Text(valor).foregroundStyle(Color(DaysColor.tx))
                    Text(estado).foregroundStyle(Color(DaysColor.tx2))
                }
                VStack(alignment: .trailing, spacing: 2) {
                    Text(valor).foregroundStyle(Color(DaysColor.tx))
                    Text(estado).foregroundStyle(Color(DaysColor.tx2))
                }
            }
        }
        .frame(minHeight: Espacio.toqueMinimo)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(nombre), \(valor), \(estado)")
    }
}
