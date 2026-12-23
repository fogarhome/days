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

/// Acceso a Salud. Los tests usan uno inventado.
struct AccesoSalud: Sendable {
    var pedirPermiso: @Sendable () async -> Void
    /// Lee en `[desde, hasta)`, sin normalizar.
    var leer: @Sendable (_ desde: Date, _ hasta: Date) async -> [MuestraSalud]

    static let real = AccesoSalud(
        pedirPermiso: { try? await HealthKitBridge().pedirPermiso() },
        leer: { desde, hasta in await HealthKitBridge().leer(desde: desde, hasta: hasta) }
    )
}

/// Lleva la carga de Cuerpo. La procedencia y lo que se ve cambian siempre a la vez.
@MainActor @Observable final class CargadorCuerpo {
    private(set) var procedencia: ProcedenciaCuerpo
    private(set) var carga: CargaCuerpo = .cargando

    private let calendario: Calendar
    private let salud: AccesoSalud
    private var cargado: Date?
    private(set) var tarea: Task<Void, Never>?

    init(procedencia: ProcedenciaCuerpo, calendario: Calendar, salud: AccesoSalud = .real) {
        self.procedencia = procedencia
        self.calendario = calendario
        self.salud = salud
    }

    /// Al entrar en Cuerpo o volver a la app. Nunca pide permiso.
    func ponerAlDia(ahora: Date = Date()) {
        guard tarea == nil else { return }
        if let cargado, !tocaRecargar(cargado: cargado, ahora: ahora, calendario: calendario) { return }
        cargar(ahora: ahora, conPermiso: false)
    }

    /// Al tocar una opción o «Reintentar»: solo aquí se pide permiso.
    func elegir(_ nueva: ProcedenciaCuerpo, ahora: Date = Date()) {
        procedencia = nueva
        carga = .cargando
        cargado = nil
        cargar(ahora: ahora, conPermiso: nueva == .salud)
    }

    private func cargar(ahora: Date, conPermiso: Bool) {
        tarea?.cancel()
        tarea = Task { [procedencia, calendario, salud] in
            if conPermiso { await salud.pedirPermiso() }
            guard !Task.isCancelled else { return }
            let nueva = await cargarCuerpo(procedencia, hoy: ahora, calendario: calendario, leer: salud.leer)
            guard !Task.isCancelled else { return }
            tarea = nil
            // Con el iPhone bloqueado Salud no contesta: se conserva lo que había y se probará otra vez.
            if case .sinDatos = nueva, case .lista = carga { return }
            carga = nueva
            if case .lista = nueva { cargado = ahora }
        }
    }
}

/// El año de la gráfica y la noche con la que empieza.
private let diasDeHistoria = 365

/// Lee y calcula fuera del hilo principal: con un año de datos tarda.
@concurrent
func cargarCuerpo(
    _ procedencia: ProcedenciaCuerpo, hoy: Date, calendario: Calendar,
    leer: @Sendable (Date, Date) async -> [MuestraSalud]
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
