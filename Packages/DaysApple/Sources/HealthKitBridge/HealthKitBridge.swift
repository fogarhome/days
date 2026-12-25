import AppCore
import Foundation
import HealthKit
import HealthScores

/// Puente con HealthKit: solo lectura, y nada sale de la memoria (k5.md).
/// Solo se usa en la build interna; la de la tienda sale sin Cuerpo.
public struct HealthKitBridge: Sendable {
    private let salud = HKHealthStore()

    public init() {}

    /// Pide leer lo que usa Cuerpo. iOS no dice si se ha concedido: sin permiso, no hay muestras.
    public func pedirPermiso() async throws {
        let tipos: [HKObjectType] = (Self.porMuestra + Self.porHoras).map { HKQuantityType($0.id) }
            + [HKCategoryType(.sleepAnalysis), HKWorkoutType.workoutType()]
        try await salud.requestAuthorization(toShare: [], read: Set(tipos))
    }

    /// Lo que hay en Salud de `tipos` en `[desde, hasta)`, sin normalizar. Si falla un tipo, los demás siguen.
    public func leer(_ tipos: Set<TipoSalud>, desde: Date, hasta: Date) async -> [MuestraSalud] {
        await withTaskGroup(of: [MuestraSalud].self) { grupo in
            for medida in Self.porMuestra where tipos.contains(medida.tipo) {
                grupo.addTask { (try? await muestras(medida, desde: desde, hasta: hasta)) ?? [] }
            }
            for medida in Self.porHoras where tipos.contains(medida.tipo) {
                grupo.addTask { (try? await sumas(medida, desde: desde, hasta: hasta)) ?? [] }
            }
            if tipos.contains(.sueno) {
                grupo.addTask { (try? await sueno(desde: desde, hasta: hasta)) ?? [] }
            }
            if tipos.contains(.entreno) {
                grupo.addTask { (try? await entrenos(desde: desde, hasta: hasta)) ?? [] }
            }
            return await grupo.reduce(into: []) { $0 += $1 }
        }
    }

    // MARK: - Qué se lee

    struct Medida: Sendable {
        let tipo: TipoSalud
        let id: HKQuantityTypeIdentifier
        let unidad: String
    }

    static let porMuestra = [
        Medida(tipo: .pulso, id: .heartRate, unidad: "count/min"),
        Medida(tipo: .vfcSDNN, id: .heartRateVariabilitySDNN, unidad: "ms"),
        Medida(tipo: .respiracion, id: .respiratoryRate, unidad: "count/min"),
        Medida(tipo: .spo2, id: .oxygenSaturation, unidad: "%"),
        Medida(tipo: .temperaturaMuneca, id: .appleSleepingWristTemperature, unidad: "degC"),
    ]

    /// Los apuntan a la vez el iPhone y el Watch: Salud quita lo repetido al sumarlos.
    static let porHoras = [
        Medida(tipo: .pasos, id: .stepCount, unidad: "count"),
        Medida(tipo: .energiaActiva, id: .activeEnergyBurned, unidad: "kcal"),
    ]

    // MARK: - Consultas

    private func muestras(_ medida: Medida, desde: Date, hasta: Date) async throws -> [MuestraSalud] {
        let unidad = HKUnit(from: medida.unidad)
        let leidas = try await HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(medida.id), predicate: ventana(desde, hasta))],
            sortDescriptors: []
        ).result(for: salud)
        let condensadas = leidas.filter { $0.count > 1 }
        return leidas.filter { $0.count == 1 }.map { m in
            MuestraSalud(
                tipo: medida.tipo, inicio: m.startDate, fin: m.endDate,
                contenido: .cantidad(m.quantity.doubleValue(for: unidad), unidad: medida.unidad),
                fuente: fuente(m)
            )
        } + ((try? await desplegar(condensadas, medida, unidad)) ?? []) // si falla, el resto del pulso sigue
    }

    /// Salud junta en una muestra el pulso de entrenos antiguos: aquí se recuperan los valores sueltos.
    private func desplegar(_ condensadas: [HKQuantitySample], _ medida: Medida, _ unidad: HKUnit) async throws -> [MuestraSalud] {
        guard !condensadas.isEmpty else { return [] }
        let consulta = HKQuantitySeriesSampleQueryDescriptor(
            predicate: .quantitySample(
                type: HKQuantityType(medida.id),
                predicate: HKQuery.predicateForObjects(with: Set(condensadas.map(\.uuid)))
            ),
            options: .includeSample
        )
        var sueltas: [MuestraSalud] = []
        for try await valor in consulta.results(for: salud) {
            sueltas.append(MuestraSalud(
                tipo: medida.tipo, inicio: valor.dateInterval.start, fin: valor.dateInterval.end,
                contenido: .cantidad(valor.quantity.doubleValue(for: unidad), unidad: medida.unidad),
                fuente: valor.sample.map(fuente) ?? "Salud"
            ))
        }
        return sueltas
    }

    private func sumas(_ medida: Medida, desde: Date, hasta: Date) async throws -> [MuestraSalud] {
        let unidad = HKUnit(from: medida.unidad)
        return try await HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(medida.id), predicate: ventana(desde, hasta)),
            options: .cumulativeSum,
            anchorDate: desde,
            intervalComponents: DateComponents(hour: 1)
        ).result(for: salud).statistics().compactMap { hora in
            guard let suma = hora.sumQuantity()?.doubleValue(for: unidad), suma > 0 else { return nil }
            return MuestraSalud(
                tipo: medida.tipo, inicio: hora.startDate, fin: hora.endDate,
                contenido: .cantidad(suma, unidad: medida.unidad), fuente: "Salud"
            )
        }
    }

    private func sueno(desde: Date, hasta: Date) async throws -> [MuestraSalud] {
        try await HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: ventana(desde, hasta))],
            sortDescriptors: []
        ).result(for: salud).compactMap { m in
            guard let fase = faseSueno(m.value) else { return nil }
            return MuestraSalud(
                tipo: .sueno, inicio: m.startDate, fin: m.endDate, contenido: .faseSueno(fase), fuente: fuente(m)
            )
        }
    }

    private func entrenos(desde: Date, hasta: Date) async throws -> [MuestraSalud] {
        let pulso = HKQuantityType(.heartRate)
        let lpm = HKUnit(from: "count/min")
        return try await HKSampleQueryDescriptor(
            predicates: [.workout(ventana(desde, hasta))], sortDescriptors: []
        ).result(for: salud).map { m in
            let cifras = m.statistics(for: pulso)
            return MuestraSalud(
                tipo: .entreno, inicio: m.startDate, fin: m.endDate,
                // Sin pulso va a 0: `normalizar` lo calcula con las muestras o lo omite.
                contenido: .entreno(
                    tipo: nombreEntreno(m.workoutActivityType),
                    pulsoMedio: cifras?.averageQuantity()?.doubleValue(for: lpm) ?? 0,
                    pulsoMaximo: cifras?.maximumQuantity()?.doubleValue(for: lpm) ?? 0
                ),
                fuente: fuente(m)
            )
        }
    }

    private func ventana(_ desde: Date, _ hasta: Date) -> NSPredicate {
        HKQuery.predicateForSamples(withStart: desde, end: hasta, options: .strictStartDate)
    }
}

// MARK: - Conversión

private func fuente(_ muestra: HKSample) -> String {
    nombreFuente(producto: muestra.sourceRevision.productType, app: muestra.sourceRevision.source.name)
}

func nombreFuente(producto: String?, app: String) -> String {
    producto?.hasPrefix("Watch") == true ? fuenteWatch : app
}

/// «Dormido, sin especificar» cuenta como en cama: no se inventa una fase.
func faseSueno(_ valor: Int) -> FaseSueno? {
    switch HKCategoryValueSleepAnalysis(rawValue: valor) {
    case .inBed, .asleepUnspecified: .enCama
    case .awake: .despierto
    case .asleepCore: .basico
    case .asleepDeep: .profundo
    case .asleepREM: .rem
    default: nil
    }
}

func nombreEntreno(_ actividad: HKWorkoutActivityType) -> String {
    switch actividad {
    case .walking: "Caminar"
    case .running: "Correr"
    case .cycling: "Bici"
    case .swimming: "Nadar"
    case .hiking: "Senderismo"
    case .traditionalStrengthTraining, .functionalStrengthTraining: "Fuerza"
    case .highIntensityIntervalTraining: "Intervalos"
    case .yoga: "Yoga"
    case .pilates: "Pilates"
    case .rowing: "Remo"
    case .elliptical: "Elíptica"
    case .tennis: "Tenis"
    case .soccer: "Fútbol"
    case .basketball: "Baloncesto"
    default: "Entreno"
    }
}
