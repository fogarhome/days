import Testing
@testable import PlanKit

@Test(arguments: [
    (32, "32 min"),
    (60, "1 h"),
    (80, "1 h 20"),
    (170, "2 h 50"),
    (120, "2 h"),
    (59, "59 min"),
    (0, "0 min"),
    (-5, "0 min"),
])
func textoDeUnaDuracion(minutos: Int, esperado: String) {
    #expect(textoDuracion(minutos: minutos) == esperado)
}
