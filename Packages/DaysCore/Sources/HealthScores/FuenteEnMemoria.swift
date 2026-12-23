import AppCore
import Foundation

/// Fuente con todas las muestras ya cargadas: sirve cada ventana sin volver a leer.
public struct FuenteEnMemoria: FuenteDeSalud {
    private let porTipo: [TipoSalud: [MuestraSalud]]

    public init(_ muestras: [MuestraSalud]) {
        porTipo = Dictionary(grouping: muestras, by: \.tipo)
            .mapValues { $0.sorted { $0.inicio < $1.inicio } }
    }

    public func muestras(_ tipo: TipoSalud, desde: Date, hasta: Date) -> [MuestraSalud] {
        guard desde < hasta, let todas = porTipo[tipo] else { return [] }
        return Array(todas[primera(todas, desde: desde)..<primera(todas, desde: hasta)])
    }

    /// Índice de la primera muestra que empieza en `fecha` o después (búsqueda binaria).
    private func primera(_ todas: [MuestraSalud], desde fecha: Date) -> Int {
        var bajo = 0, alto = todas.count
        while bajo < alto {
            let medio = (bajo + alto) / 2
            if todas[medio].inicio < fecha { bajo = medio + 1 } else { alto = medio }
        }
        return bajo
    }
}
