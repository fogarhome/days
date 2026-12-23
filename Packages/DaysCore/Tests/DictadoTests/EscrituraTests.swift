import Testing
@testable import Dictado

@Suite("Escritura")
struct EscrituraTests {
    @Test("empieza frase", arguments: [nil, "", "Hola. ", "¿Qué? ", "línea\n", "Hola. ¿", "¡", "  "] as [String?])
    func empieza(_ antes: String?) { #expect(Escritura.empiezaFrase(antes: antes)) }

    @Test("sigue la frase", arguments: ["Hola", "Hola ", "Hola.", "3.", "dime ¿"])
    func sigue(_ antes: String) { #expect(!Escritura.empiezaFrase(antes: antes)) }

    @Test("doble espacio")
    func dobleEspacio() {
        #expect(Escritura.dobleEspacioEsPunto(antes: "Hola "))
        for antes in [nil, "", " ", "Hola", "Hola. ", "Hola  "] as [String?] {
            #expect(!Escritura.dobleEspacioEsPunto(antes: antes))
        }
    }

    @Test("lo dictado se separa de la palabra anterior")
    func separado() {
        #expect(Escritura.separado("x", antes: "Hola") == " x")
        for antes in [nil, "", "Hola ", "Hola\n", "¿", "("] as [String?] {
            #expect(Escritura.separado("x", antes: antes) == "x")
        }
    }
}
