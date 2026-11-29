import Foundation

/// Generador pseudoaleatorio determinista (SplitMix64). Toda la aleatoriedad del Watch falso pasa por aquí.
public struct Semilla: RandomNumberGenerator, Sendable {
    private var estado: UInt64

    public init(_ valor: UInt64) {
        self.estado = valor
    }

    public mutating func next() -> UInt64 {
        estado &+= 0x9E37_79B9_7F4A_7C15
        var z = estado
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

extension Semilla {
    /// Número con distribución normal (Box-Muller).
    public mutating func normal(media: Double, desviacion: Double) -> Double {
        // u1 en (0, 1] para que el logaritmo no sea infinito.
        let u1 = 1.0 - Double.random(in: 0..<1, using: &self)
        let u2 = Double.random(in: 0..<1, using: &self)
        let z = (-2.0 * log(u1)).squareRoot() * cos(2.0 * Double.pi * u2)
        return media + desviacion * z
    }
}
