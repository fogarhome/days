import Foundation
import AppCore

/// Fuente de salud simulada: genera todas las muestras al crearse y filtra por tipo e intervalo.
public struct WatchFalso: FuenteDeSalud {
    private let todasLasMuestras: [MuestraSalud]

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

        self.todasLasMuestras = muestras.sorted { $0.inicio < $1.inicio }
    }

    // MARK: - FuenteDeSalud

    /// Muestras de `tipo` cuyo `inicio` cae en `[desde, hasta)`, ordenadas por `inicio`.
    public func muestras(_ tipo: TipoSalud, desde: Date, hasta: Date) -> [MuestraSalud] {
        todasLasMuestras.filter { m in
            m.tipo == tipo && m.inicio >= desde && m.inicio < hasta
        }
    }
}
