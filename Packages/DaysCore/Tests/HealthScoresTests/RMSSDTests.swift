import Testing
@testable import HealthScores

@Test func rmssdConocido() {
    let rr: [Double] = [800, 810, 790, 805, 795, 800, 810, 790, 800, 805, 795]
    let resultado = rmssd(rr: rr)!

    // Diferencias sucesivas: 10, -20, 15, -10, 5, 10, -20, 10, 5, -10
    // Cuadrados: 100, 400, 225, 100, 25, 100, 400, 100, 25, 100 → suma 1575
    // Media = 1575 / 10 = 157,5 → RMSSD = √157,5
    let esperado = (1575.0 / 10.0).squareRoot()
    #expect(abs(resultado - esperado) < 0.001)
}

@Test func rmssdDescartaLatidoPerdido() {
    // Un RR de 1600 en medio (latido perdido que dobla el intervalo) no cambia el resultado.
    let rrLimpio: [Double] = [800, 810, 790, 805, 795, 800, 810, 790, 800, 805, 795]
    let rrConArtefacto: [Double] = [800, 810, 790, 805, 795, 1600, 800, 810, 790, 800, 805, 795]

    let limpio = rmssd(rr: rrLimpio)!
    let conArtefacto = rmssd(rr: rrConArtefacto)!

    #expect(abs(limpio - conArtefacto) < 0.001)
}

@Test func rmssdNilConPocosIntervalos() {
    // 9 intervalos: menos del mínimo de 10
    let rr: [Double] = [800, 810, 790, 805, 795, 800, 810, 790, 800]
    #expect(rmssd(rr: rr) == nil)
}
