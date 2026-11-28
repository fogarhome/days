import Foundation
import HealthScores
#if canImport(HealthKit)
import HealthKit
#endif

/// Puente con HealthKit. Solo existe en la build interna (la de la tienda sale sin HealthKit).
/// Lo rellena la Fase 4 (Cuerpo).
public struct HealthKitBridge: Sendable {
    public init() {}

    public var disponible: Bool {
        #if canImport(HealthKit)
        HKHealthStore.isHealthDataAvailable()
        #else
        false
        #endif
    }
}
