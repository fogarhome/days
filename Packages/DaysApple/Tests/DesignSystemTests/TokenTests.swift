import Testing
@testable import DesignSystem

@Test func variantesDelToken() {
    let t = DaysColor.glassBorde
    #expect(t.valor(oscuro: true, altoContraste: false) == 0xFFFFFF1F)
    #expect(t.valor(oscuro: false, altoContraste: true) == 0x00000059)
}

@Test func acPorDefinirCaeAlNormal() {
    #expect(DaysColor.panel.acOscuro == DaysColor.panel.oscuro)
}
