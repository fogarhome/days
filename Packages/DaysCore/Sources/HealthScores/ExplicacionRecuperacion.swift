import Foundation

// MARK: - Tipos públicos

/// Efecto de una señal en la puntuación de Recuperación.
public enum EfectoNota: Sendable, Equatable {
    case sube, baja, neutro
}

/// Explicación de cómo una señal contribuye a la nota de Recuperación.
public struct ExplicacionSenal: Sendable, Equatable {
    public let senal: SenalRecuperacion
    public let efecto: EfectoNota
    public let contribucion: Double
}

// MARK: - Funciones públicas

/// Devuelve la explicación de cada señal que tiene aporte (lectura `.lista` y banda > 0).
/// Ordenadas por `|contribucion|` de mayor a menor; a igualdad, el orden de `SenalRecuperacion.allCases`.
public func explicacionRecuperacion(aportes: [AporteRecuperacion]) -> [ExplicacionSenal] {
    let indices = Dictionary(
        uniqueKeysWithValues: SenalRecuperacion.allCases.enumerated().map { ($0.element, $0.offset) }
    )

    var explicaciones: [ExplicacionSenal] = []
    for aporte in aportes {
        guard let a = aporte.aporte else { continue }
        let contribucion = aporte.senal.peso * a
        let efecto: EfectoNota
        if contribucion >= 0.05 {
            efecto = .sube
        } else if contribucion <= -0.05 {
            efecto = .baja
        } else {
            efecto = .neutro
        }
        explicaciones.append(ExplicacionSenal(
            senal: aporte.senal, efecto: efecto, contribucion: contribucion
        ))
    }

    explicaciones.sort { a, b in
        let absA = abs(a.contribucion)
        let absB = abs(b.contribucion)
        if absA != absB { return absA > absB }
        return (indices[a.senal] ?? 0) < (indices[b.senal] ?? 0)
    }

    return explicaciones
}

/// Señales que avisan en el Resumen: lectura `.lista`, fuera de banda y con aporte < 0.
/// En el orden de `SenalRecuperacion.allCases`.
public func senalesQueAvisan(aportes: [AporteRecuperacion]) -> [SenalRecuperacion] {
    SenalRecuperacion.allCases.filter { senal in
        guard let aporte = aportes.first(where: { $0.senal == senal }) else { return false }
        guard let a = aporte.aporte, a < 0 else { return false }
        guard case .lista(_, _, _, let estado, _) = aporte.lectura else { return false }
        return estado == .porEncima || estado == .porDebajo
    }
}
