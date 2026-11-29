import Foundation
import Testing
@testable import AppCore

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

private func latidos(_ rr: [Double], en minuto: Double = 0) -> MuestraSalud {
    let inicio = t0.addingTimeInterval(minuto * 60)
    return MuestraSalud(tipo: .latidos, inicio: inicio, fin: inicio.addingTimeInterval(60),
                        contenido: .latidos(rr: rr), fuente: "prueba")
}

private func pulso(_ lpm: Double, en minuto: Double) -> MuestraSalud {
    let inicio = t0.addingTimeInterval(minuto * 60)
    return MuestraSalud(tipo: .pulso, inicio: inicio, fin: inicio,
                        contenido: .cantidad(lpm, unidad: "count/min"), fuente: "prueba")
}

/// Fuente en memoria solo para el test: el contrato dice qué devuelve, no cómo.
private struct FuenteEnMemoria: FuenteDeSalud {
    let todas: [MuestraSalud]
    func muestras(_ tipo: TipoSalud, desde: Date, hasta: Date) -> [MuestraSalud] {
        todas.filter { $0.tipo == tipo && $0.inicio >= desde && $0.inicio < hasta }
            .sorted { $0.inicio < $1.inicio }
    }
}

@Test func muestraSeCompara() {
    #expect(latidos([800, 810]) == latidos([800, 810]))
    #expect(latidos([800, 810]) != latidos([800, 820]))
}

@Test func fuenteDeMemoriaFiltraPorTipoEIntervalo() {
    let fuente = FuenteEnMemoria(todas: [
        pulso(62, en: 30), latidos([800, 810], en: 10), pulso(60, en: 10),
        pulso(70, en: 60), // justo en `hasta`: fuera
        pulso(58, en: -1), // antes de `desde`: fuera
    ])
    let r = fuente.muestras(.pulso, desde: t0, hasta: t0.addingTimeInterval(3600))
    #expect(r == [pulso(60, en: 10), pulso(62, en: 30)])
}

@Test func tiposYFasesSonCodable() throws {
    let datos = try JSONEncoder().encode([TipoSalud.vfcSDNN, .luzDiurna])
    #expect(try JSONDecoder().decode([TipoSalud].self, from: datos) == [.vfcSDNN, .luzDiurna])
    #expect(FaseSueno(rawValue: "rem") == .rem)
    #expect(TipoSalud.allCases.count == 14)
}
