import SwiftUI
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

@Test func laMezclaVaDeUnColorAlOtro() {
    let gris = Token(0x000000FF, 0x102030C7), color = Token(0xFFFFFFFF, 0x305070FF)
    #expect(gris.mezcla(con: color, 0) == gris)
    #expect(gris.mezcla(con: color, 1).oscuro == 0xFFFFFFFF)
    #expect(gris.mezcla(con: color, 0.5).claro == 0x203850C7) // conserva la opacidad
}

@Test func enEsfuerzoMandaTuZona() {
    let zona = 40.0...60.0
    #expect(DatoCuerpo.esfuerzo.potencia(50, zona: zona) == 1)
    #expect(DatoCuerpo.esfuerzo.potencia(95, zona: zona) < DatoCuerpo.esfuerzo.potencia(65, zona: zona))
    #expect(DatoCuerpo.sueno.potencia(95, zona: zona) == 1)
}

@Test func enEstresMenosEsMejor() {
    #expect(DatoCuerpo.estres.potencia(10, zona: nil) == 1)
    #expect(DatoCuerpo.estres.potencia(80, zona: nil) < DatoCuerpo.estres.potencia(40, zona: nil))
}

@Test func tocarLaFlorEligeSuPetalo() {
    let c = Flor.lado / 2
    #expect(Flor.indice(en: CGPoint(x: c, y: 10)) == 0)
    #expect(Flor.indice(en: CGPoint(x: c + 90, y: c - 20)) == 1)
    #expect(Flor.indice(en: CGPoint(x: c - 90, y: c - 20)) == 4)
    #expect(Flor.indice(en: .zero) == nil)
}

@Test func unHuecoCortaLaCurva() {
    #expect(tramosSinHueco([0, 0.25, 1, 2, 10, 11, 20]) == [0, 0, 0, 0, 1, 1, 2])
    #expect(tramosSinHueco([]) == [])
}
