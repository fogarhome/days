#if !TIENDA
import AppCore
import Foundation
import HealthKitBridge
import HealthScores
import UIKit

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
    /// Lee esos tipos en `[desde, hasta)`, sin normalizar.
    var leer: @Sendable (_ tipos: Set<TipoSalud>, _ desde: Date, _ hasta: Date) async -> [MuestraSalud]
    /// Con el iPhone bloqueado, Salud no contesta.
    var bloqueado: @MainActor @Sendable () -> Bool = { false }

    static let real = AccesoSalud(
        pedirPermiso: { try? await HealthKitBridge().pedirPermiso() },
        leer: { tipos, desde, hasta in await HealthKitBridge().leer(tipos, desde: desde, hasta: hasta) },
        bloqueado: { !UIApplication.shared.isProtectedDataAvailable }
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

    /// Al abrir la app, entrar en Cuerpo o volver. Nunca pide permiso.
    func ponerAlDia(ahora: Date = Date()) {
        guard tarea == nil else { return }
        if let cargado, !tocaRecargar(cargado: cargado, ahora: ahora, calendario: calendario) { return }
        cargar(ahora: ahora, conPermiso: false)
    }

    /// Al tocar una opción o «Reintentar»: solo aquí se pide permiso.
    /// La opción que ya está puesta no se vuelve a leer, salvo que no hubiera datos.
    func elegir(_ nueva: ProcedenciaCuerpo, ahora: Date = Date()) {
        if nueva == procedencia {
            guard case .sinDatos = carga else { return }
        }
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
            let nueva = await cargarCuerpo(
                procedencia, hoy: ahora, calendario: calendario, leer: salud.leer, primero: { self.adelantar($0) }
            )
            guard !Task.isCancelled else { return }
            tarea = nil
            // Bloqueado se conserva lo que había y se probará otra vez. Si no, es que ya no hay datos o permiso.
            if case .sinDatos = nueva, case .lista = carga, salud.bloqueado() { return }
            carga = nueva
            if case .lista = nueva { cargado = ahora }
        }
    }

    /// Cuerpo sin el pulso antiguo. Si ya se ve uno completo, se espera al siguiente completo.
    private func adelantar(_ modelo: ModeloCuerpo) {
        guard !Task.isCancelled else { return }
        if case .lista = carga { return }
        carga = .lista(modelo)
    }
}

/// El año de la gráfica y la noche con la que empieza.
private let diasDeHistoria = 365
/// El pulso es casi todo lo que hay en Salud y lo que más tarda en leerse. Con estos días sale todo menos
/// la parte antigua de la gráfica de un año: 90 de esfuerzo, sus 90 anteriores de referencia y margen.
private let diasDePulso = 182

/// Lee y calcula fuera del hilo principal: con un año de datos tarda.
@concurrent
func cargarCuerpo(
    _ procedencia: ProcedenciaCuerpo, hoy: Date, calendario: Calendar,
    leer: @Sendable (Set<TipoSalud>, Date, Date) async -> [MuestraSalud],
    primero: @MainActor @Sendable (ModeloCuerpo) -> Void = { _ in }
) async -> CargaCuerpo {
    switch procedencia {
    case .prueba(let escenario):
        return .lista(ModeloCuerpo(
            fuente: escenario.fuente(hoy: hoy, calendario: calendario), hoy: hoy, calendario: calendario
        ))
    case .salud:
        let dia = calendario.startOfDay(for: hoy)
        let desde = calendario.date(byAdding: .day, value: -diasDeHistoria, to: dia)!
        let desdePulso = calendario.date(byAdding: .day, value: -diasDePulso, to: dia)!
        func modelo(_ muestras: [MuestraSalud]) -> ModeloCuerpo {
            ModeloCuerpo(fuente: FuenteEnMemoria(normalizar(muestras)), hoy: hoy, calendario: calendario)
        }

        async let resto = leer(Set(TipoSalud.allCases).subtracting([.pulso]), desde, hoy)
        async let pulso = leer([.pulso], desdePulso, hoy)
        let recientes = await resto + pulso
        guard !Task.isCancelled else { return .sinDatos }
        let adelanto = recientes.isEmpty ? nil : modelo(recientes)
        if let adelanto { await primero(adelanto) }

        let antiguo = await leer([.pulso], desde, desdePulso)
        guard !Task.isCancelled else { return .sinDatos }
        if antiguo.isEmpty { return adelanto.map(CargaCuerpo.lista) ?? .sinDatos }
        return .lista(modelo(recientes + antiguo))
    }
}

/// Se vuelve a leer si han pasado 15 minutos o ha cambiado el día.
func tocaRecargar(cargado: Date, ahora: Date, calendario: Calendar) -> Bool {
    ahora.timeIntervalSince(cargado) >= 15 * 60 || !calendario.isDate(cargado, inSameDayAs: ahora)
}
#endif
