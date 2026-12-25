import Testing
@testable import HealthScores

@Suite("Zona normal")
struct ZonaNormalTests {
    @Test func conPocosDiasNoHayZona() {
        #expect(zonaNormal([1, 2, 3, 4, 5, 6]) == nil)
        #expect(zonaNormal([]) == nil)
    }

    @Test func dejaFueraLosDiasRaros() throws {
        let zona = try #require(zonaNormal(Array(stride(from: 0.0, through: 100, by: 5))))
        #expect(zona == 15...85)
    }

    @Test func anchoMinimoSeReparteALosDosLados() {
        #expect(zonaNormal(Array(repeating: 70, count: 10)) == 70...70)
        #expect(zonaNormal(Array(repeating: 70, count: 10), anchoMinimo: 10) == 65...75)
    }

    @Test func mediasPorHoraJuntaLosCuartos() {
        let puntos = [(9.0, 60.0), (9.25, 62), (9.75, 64), (8.5, 50), (24, 10)].map(PuntoHora.init)
        #expect(mediasPorHora(puntos) == [
            PuntoHora(hora: 8.5, valor: 50), PuntoHora(hora: 9.5, valor: 62), PuntoHora(hora: 23.5, valor: 10),
        ])
    }

    @Test func laFranjaNoInventaHorasConPocosDias() {
        let dias = (0..<8).map { d in
            [PuntoHora(hora: 10, valor: Double(50 + d))] + (d < 3 ? [PuntoHora(hora: 22, valor: 20)] : [])
        }
        let franja = franjaPorHora(dias: dias)
        #expect(franja.map(\.hora) == [10.5])
    }
}
