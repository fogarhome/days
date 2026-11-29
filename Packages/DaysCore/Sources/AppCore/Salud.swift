import Foundation

/// Tipos de muestra de salud que usa days. Tienen la forma de los de HealthKit, sin depender de él.
public enum TipoSalud: String, Sendable, CaseIterable, Codable {
    case pulso, vfcSDNN, latidos, pulsoReposoApple, sueno, respiracion, spo2,
         temperaturaMuneca, pasos, energiaActiva, energiaReposo, entreno, vo2max, luzDiurna
}

public enum FaseSueno: String, Sendable, Codable {
    case enCama, despierto, basico, profundo, rem
}

public enum ContenidoSalud: Sendable, Equatable {
    /// La unidad va con la cadena de HealthKit: `count/min`, `ms`, `%`, `degC`, `kcal`…
    case cantidad(Double, unidad: String)
    case faseSueno(FaseSueno)
    case entreno(tipo: String, pulsoMedio: Double, pulsoMaximo: Double)
    /// Intervalos entre latidos (RR), en ms.
    case latidos(rr: [Double])
}

public struct MuestraSalud: Sendable, Equatable {
    public let tipo: TipoSalud
    public let inicio: Date
    public let fin: Date
    public let contenido: ContenidoSalud
    public let fuente: String

    public init(tipo: TipoSalud, inicio: Date, fin: Date, contenido: ContenidoSalud, fuente: String) {
        self.tipo = tipo
        self.inicio = inicio
        self.fin = fin
        self.contenido = contenido
        self.fuente = fuente
    }
}

/// De dónde salen los datos de salud: el Watch falso en pruebas, HealthKit en el iPhone.
public protocol FuenteDeSalud: Sendable {
    /// Muestras de `tipo` cuyo `inicio` cae en `[desde, hasta)`, ordenadas por `inicio`.
    func muestras(_ tipo: TipoSalud, desde: Date, hasta: Date) -> [MuestraSalud]
}
