import Foundation

/// Calcula la RMSSD (raíz de la media de los cuadrados de las diferencias sucesivas)
/// a partir de una serie de intervalos RR en milisegundos.
///
/// Descarta intervalos fuera de 300…2000 ms y los que cambian más de un 20 %
/// respecto al anterior aceptado. Devuelve nil si quedan menos de 10 intervalos.
public func rmssd(rr: [Double]) -> Double? {
    var aceptados: [Double] = []
    for valor in rr {
        guard valor >= 300, valor <= 2000 else { continue }
        if let anterior = aceptados.last {
            let cambio = abs(valor - anterior) / anterior
            if cambio > 0.20 { continue }
        }
        aceptados.append(valor)
    }

    guard aceptados.count >= 10 else { return nil }

    var sumaCuadrados = 0.0
    for i in 1..<aceptados.count {
        let diff = aceptados[i] - aceptados[i - 1]
        sumaCuadrados += diff * diff
    }

    return (sumaCuadrados / Double(aceptados.count - 1)).squareRoot()
}
