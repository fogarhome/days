#if !TIENDA
import AppCore
import Foundation
import HealthKitBridge
import HealthScores

/// De dónde salen los datos de Cuerpo (k5.md, tarea 4).
enum ProcedenciaCuerpo: Hashable {
    case prueba(EscenarioDePrueba)
    case salud
}

enum CargaCuerpo {
    case cargando
    case sinDatos
    case lista(ModeloCuerpo)
}

/// Lee de Salud en `[desde, hasta)`, sin normalizar. Los tests usan uno inventado.
typealias LectorSalud = @Sendable (_ desde: Date, _ hasta: Date) async -> [MuestraSalud]

/// Pide permiso y lee. iOS solo enseña la hoja de permisos la primera vez.
let lectorDeSalud: LectorSalud = { desde, hasta in
    let puente = HealthKitBridge()
    try? await puente.pedirPermiso()
    return await puente.leer(desde: desde, hasta: hasta)
}

/// El año de la gráfica y la noche con la que empieza.
private let diasDeHistoria = 365

/// Lee y calcula fuera del hilo principal: con un año de datos tarda.
@concurrent
func cargarCuerpo(
    _ procedencia: ProcedenciaCuerpo, hoy: Date, calendario: Calendar, leer: LectorSalud
) async -> CargaCuerpo {
    switch procedencia {
    case .prueba(let escenario):
        return .lista(ModeloCuerpo(
            fuente: escenario.fuente(hoy: hoy, calendario: calendario), hoy: hoy, calendario: calendario
        ))
    case .salud:
        let desde = calendario.date(byAdding: .day, value: -diasDeHistoria, to: calendario.startOfDay(for: hoy))!
        let muestras = await leer(desde, hoy)
        guard !muestras.isEmpty else { return .sinDatos }
        return .lista(ModeloCuerpo(
            fuente: FuenteEnMemoria(normalizar(muestras)), hoy: hoy, calendario: calendario
        ))
    }
}

/// Se vuelve a leer si han pasado 15 minutos o ha cambiado el día.
func tocaRecargar(cargado: Date, ahora: Date, calendario: Calendar) -> Bool {
    ahora.timeIntervalSince(cargado) >= 15 * 60 || !calendario.isDate(cargado, inSameDayAs: ahora)
}
#endif
