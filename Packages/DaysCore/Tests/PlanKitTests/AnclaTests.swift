import Testing
@testable import PlanKit

@Test func elAgenteNoMueveAnclasFijas() {
    #expect(!Ancla.fija.laPuedeMoverElAgente)
    #expect(Ancla.suave.laPuedeMoverElAgente)
}
