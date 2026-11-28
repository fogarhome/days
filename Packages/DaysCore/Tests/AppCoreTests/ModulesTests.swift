import Testing
@testable import AppCore

@Test func internaTieneCincoPestanas() {
    #expect(Modules.interna.tabs == [.hoy, .plan, .ambitos, .cuerpo, .comida])
}

@Test func tiendaSoloElNucleo() {
    #expect(Modules.tienda.tabs == [.hoy, .plan, .ambitos])
}

@Test func sinComidaQuedaCuerpo() {
    #expect(Modules(cuerpo: true, comida: false, fogar: false).tabs.count == 4)
}

@Test func comidaSinCuerpoNoAparece() {
    #expect(!Modules(cuerpo: false, comida: true, fogar: true).tabs.contains(.comida))
}

@Test func ochoCombinaciones() {
    #expect(Set(Modules.todas).count == 8)
    #expect(Modules.todas.allSatisfy { $0.tabs.prefix(3) == [.hoy, .plan, .ambitos] })
}
