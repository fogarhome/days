import Testing
@testable import HealthScores

@Test(arguments: [(74, 37), (75, 37), (0, 0), (100, 50), (-5, 0), (130, 50)])
func redondeaHaciaAbajo(puntuacion: Int, esperado: Int) {
    #expect(marcasEncendidas(puntuacion: puntuacion) == esperado)
}

@Test func anilloPequenoDe30() {
    #expect(marcasEncendidas(puntuacion: 74, marcas: 30) == 22)
}
