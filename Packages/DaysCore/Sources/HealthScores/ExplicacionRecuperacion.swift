import Foundation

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
