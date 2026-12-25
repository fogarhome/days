import Foundation

/// Tu zona normal: entre qué valores sueles moverte (percentiles 15 a 85 de los días anteriores).
/// `nil` con menos de 7 valores. `anchoMinimo` evita una zona sin grosor si siempre sale casi lo mismo.
public func zonaNormal(_ valores: [Double], anchoMinimo: Double = 0) -> ClosedRange<Double>? {
    guard valores.count >= 7 else { return nil }
    let orden = valores.sorted()
    let bajo = percentil(orden, p: 0.15), alto = percentil(orden, p: 0.85)
    let falta = max(0, anchoMinimo - (alto - bajo)) / 2
    return (bajo - falta)...(alto + falta)
}

/// Un punto de una curva del día. `hora` va de 0 a 24.
public struct PuntoHora: Sendable, Equatable {
    public let hora: Double
    public let valor: Double

    public init(hora: Double, valor: Double) {
        self.hora = hora
        self.valor = valor
    }
}

/// Entre qué valores sueles estar a esa hora.
public struct FranjaHora: Sendable, Equatable {
    public let hora: Double
    public let zona: ClosedRange<Double>
}

/// Media de cada hora con dato, colocada en su mitad.
public func mediasPorHora(_ puntos: [PuntoHora]) -> [PuntoHora] {
    let horas: [Int: [PuntoHora]] = Dictionary(grouping: puntos) { min(23, max(0, Int($0.hora))) }
    return horas.map { hora, grupo -> PuntoHora in
        let suma: Double = grupo.map(\.valor).reduce(0, +)
        return PuntoHora(hora: Double(hora) + 0.5, valor: suma / Double(grupo.count))
    }
    .sorted { $0.hora < $1.hora }
}

/// Zona normal de cada hora a partir de las curvas de los días anteriores.
/// Las horas con menos de 7 días no salen: mejor un hueco que una zona inventada.
public func franjaPorHora(dias: [[PuntoHora]], anchoMinimo: Double = 0) -> [FranjaHora] {
    let horas: [Double: [PuntoHora]] = Dictionary(grouping: dias.flatMap(mediasPorHora), by: \.hora)
    return horas.compactMap { hora, grupo -> FranjaHora? in
        zonaNormal(grupo.map(\.valor), anchoMinimo: anchoMinimo).map { FranjaHora(hora: hora, zona: $0) }
    }
    .sorted { $0.hora < $1.hora }
}
