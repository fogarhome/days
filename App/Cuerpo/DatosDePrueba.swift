#if !TIENDA
import AppCore
import Foundation
import HealthScores
import WatchFalso

/// Escenarios de prueba para la pantalla Cuerpo (k4-c2.md, tarea 7).
/// Cada uno genera 100 días normales seguidos del tramo elegido; `primerosDias` solo 5 días.
/// Semilla 1, perfil genérico: el mismo escenario enseña siempre lo mismo.
enum EscenarioDePrueba: String, CaseIterable {
    case semanaNormal, pocoSueno, enfermo, entrenoFuerte, vacaciones, relojOlvidado, primerosDias

    var titulo: String {
        switch self {
        case .semanaNormal:   "Semana normal"
        case .pocoSueno:      "Poco sueño"
        case .enfermo:        "Enfermo"
        case .entrenoFuerte:  "Entreno fuerte"
        case .vacaciones:     "Vacaciones"
        case .relojOlvidado:  "Reloj olvidado"
        case .primerosDias:   "Primeros días"
        }
    }

    /// Tramos del escenario. `hoy` es el último día.
    private func tramos(hoy: Date, calendario: Calendar) -> (inicio: Date, tramos: [Tramo]) {
        switch self {
        case .primerosDias:
            let inicio = calendario.date(byAdding: .day, value: -4, to: hoy)!
            return (inicio, [.normal(dias: 5)])
        default:
            let tramoFinal: Tramo
            let diasFinales: Int
            switch self {
            case .semanaNormal:  tramoFinal = .normal(dias: 7);         diasFinales = 7
            case .pocoSueno:     tramoFinal = .pocoSueno(dias: 5);      diasFinales = 5
            case .enfermo:       tramoFinal = .enfermo(dias: 4);        diasFinales = 4
            case .entrenoFuerte: tramoFinal = .entrenoFuerte(dias: 7);  diasFinales = 7
            case .vacaciones:    tramoFinal = .vacaciones(dias: 7);     diasFinales = 7
            case .relojOlvidado: tramoFinal = .sinReloj(dias: 3);       diasFinales = 3
            case .primerosDias:  fatalError()
            }
            let totalDias = 100 + diasFinales
            let inicio = calendario.date(byAdding: .day, value: -(totalDias - 1), to: hoy)!
            return (inicio, [.normal(dias: 100), tramoFinal])
        }
    }

    /// Crea el Watch falso con semilla 1 y perfil genérico.
    func fuente(hoy: Date, calendario: Calendar) -> WatchFalso {
        let (inicio, tramos) = self.tramos(hoy: hoy, calendario: calendario)
        return WatchFalso(
            perfil: .generico,
            escenario: Escenario(inicio: inicio, tramos: tramos),
            semilla: 1,
            calendario: calendario
        )
    }
}
#endif
