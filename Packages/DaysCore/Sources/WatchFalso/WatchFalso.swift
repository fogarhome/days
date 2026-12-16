import Foundation
import AppCore

/// Fuente de salud simulada: genera todas las muestras al crearse y filtra por tipo e intervalo.
public struct WatchFalso: FuenteDeSalud {
    /// Por tipo y ordenadas por `inicio`: un año entero filtrado en cada consulta hacía que cada
    /// captura de la app tardara unos 27 s (2026-12-16).
    private let muestrasPorTipo: [TipoSalud: [MuestraSalud]]

    /// Crea el Watch falso generando todas las muestras del escenario de golpe.
    /// Determinista: la misma semilla produce los mismos datos.
    public init(
        perfil: PerfilFisiologico = .generico,
        escenario: Escenario,
        semilla: UInt64,
        calendario: Calendar
    ) {
        var cuerpo = CuerpoSimulado(perfil: perfil, semilla: semilla, calendario: calendario)
        let dias = cuerpo.simular(escenario)

        // Semilla aparte para las señales, derivada de la original para no interferir con el cuerpo.
        var semillaSenal = Semilla(semilla &+ 0xCAFE)

        var muestras: [MuestraSalud] = []
        for dia in dias {
            muestras.append(contentsOf: muestrasDeNoche(dia, perfil: perfil, semilla: &semillaSenal))
            muestras.append(contentsOf: muestrasDeDia(dia, perfil: perfil, semilla: &semillaSenal))
        }

        self.muestrasPorTipo = Dictionary(grouping: muestras, by: \.tipo)
            .mapValues { $0.sorted { $0.inicio < $1.inicio } }
    }

    // MARK: - FuenteDeSalud

    /// Muestras de `tipo` cuyo `inicio` cae en `[desde, hasta)`, ordenadas por `inicio`.
    public func muestras(_ tipo: TipoSalud, desde: Date, hasta: Date) -> [MuestraSalud] {
        guard let lista = muestrasPorTipo[tipo], desde < hasta else { return [] }
        return Array(lista[primeraDesde(desde, en: lista)..<primeraDesde(hasta, en: lista)])
    }

    /// Índice de la primera muestra con `inicio >= fecha` (búsqueda binaria).
    private func primeraDesde(_ fecha: Date, en lista: [MuestraSalud]) -> Int {
        var bajo = 0, alto = lista.count
        while bajo < alto {
            let medio = (bajo + alto) / 2
            if lista[medio].inicio < fecha { bajo = medio + 1 } else { alto = medio }
        }
        return bajo
    }
}
