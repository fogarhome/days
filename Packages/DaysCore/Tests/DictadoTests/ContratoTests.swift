import Testing
import Foundation
@testable import Dictado

@Suite("Contrato")
struct ContratoTests {

    // MARK: - PeticionDictado.valida

    @Test("valida: mismo id a los 29 s sí")
    func validaMismoId29s() {
        let ahora = Date()
        let peticion = PeticionDictado(id: UUID(), hora: ahora)
        let futuro = ahora.addingTimeInterval(29)
        #expect(peticion.valida(id: peticion.id, ahora: futuro) == true)
    }

    @Test("valida: mismo id a los 31 s no")
    func validaMismoId31s() {
        let ahora = Date()
        let peticion = PeticionDictado(id: UUID(), hora: ahora)
        let futuro = ahora.addingTimeInterval(31)
        #expect(peticion.valida(id: peticion.id, ahora: futuro) == false)
    }

    @Test("valida: otro id no")
    func validaOtroId() {
        let ahora = Date()
        let peticion = PeticionDictado(id: UUID(), hora: ahora)
        #expect(peticion.valida(id: UUID(), ahora: ahora) == false)
    }

    // MARK: - Id de la toma

    @Test("parar repite el id de la última orden, aunque haya una petición anterior")
    func pararRepiteLaOrden() {
        let peticion = PeticionDictado(id: UUID(), hora: Date())
        let empezar = OrdenDictado(tipo: .empezar, id: UUID())
        let parar = OrdenDictado.paraTomaActual(.parar, orden: empezar, peticion: peticion)
        #expect(parar == OrdenDictado(tipo: .parar, id: empezar.id))
        #expect(OrdenDictado.paraTomaActual(.parar, orden: nil, peticion: peticion).id == peticion.id)
    }

    @Test("el resultado de la toma se escribe tras parar, una sola vez")
    func resultadoPendiente() {
        let ahora = Date()
        let peticion = PeticionDictado(id: UUID(), hora: ahora)
        for id in [peticion.id, UUID()] { // toma abierta desde days y toma con la sesión ya abierta
            let orden = id == peticion.id ? nil : OrdenDictado(tipo: .empezar, id: id)
            let parar = OrdenDictado.paraTomaActual(.parar, orden: orden, peticion: peticion)
            let resultado = ResultadoDictado(id: id, texto: "Hola", completo: true, hora: ahora)
            #expect(resultado.pendiente(peticion: peticion, orden: parar, usado: nil, ahora: ahora))
            #expect(!resultado.pendiente(peticion: peticion, orden: parar, usado: id.uuidString, ahora: ahora))
        }
        let ajeno = ResultadoDictado(id: UUID(), texto: "Hola", completo: true, hora: ahora)
        #expect(!ajeno.pendiente(peticion: peticion, orden: nil, usado: nil, ahora: ahora))
    }

    // MARK: - ResultadoDictado.vigente

    @Test("vigente: a los 119 s sí")
    func vigente119s() {
        let ahora = Date()
        let resultado = ResultadoDictado(id: UUID(), texto: "", completo: true, hora: ahora)
        #expect(resultado.vigente(ahora: ahora.addingTimeInterval(119)) == true)
    }

    @Test("vigente: a los 121 s no")
    func vigente121s() {
        let ahora = Date()
        let resultado = ResultadoDictado(id: UUID(), texto: "", completo: true, hora: ahora)
        #expect(resultado.vigente(ahora: ahora.addingTimeInterval(121)) == false)
    }

    // MARK: - Codable ida y vuelta

    @Test("PeticionDictado sobrevive a JSONEncoder/JSONDecoder")
    func peticionCodable() throws {
        let original = PeticionDictado(id: UUID(), hora: Date())
        let datos = try JSONEncoder().encode(original)
        let copia = try JSONDecoder().decode(PeticionDictado.self, from: datos)
        #expect(copia == original)
    }

    @Test("OrdenDictado sobrevive a JSONEncoder/JSONDecoder")
    func ordenCodable() throws {
        let original = OrdenDictado(tipo: .empezar, id: UUID())
        let datos = try JSONEncoder().encode(original)
        let copia = try JSONDecoder().decode(OrdenDictado.self, from: datos)
        #expect(copia == original)
    }

    @Test("ResultadoDictado sobrevive a JSONEncoder/JSONDecoder")
    func resultadoCodable() throws {
        let original = ResultadoDictado(id: UUID(), texto: "Hola", completo: true, hora: Date())
        let datos = try JSONEncoder().encode(original)
        let copia = try JSONDecoder().decode(ResultadoDictado.self, from: datos)
        #expect(copia == original)
    }

    @Test("EstadoDictado sobrevive a JSONEncoder/JSONDecoder")
    func estadoCodable() throws {
        for estado in [EstadoDictado.sinConfigurar, .sinSesion, .listo, .escuchando, .transcribiendo, .noDisponible, .sinPermisoMicro] {
            let datos = try JSONEncoder().encode(estado)
            let copia = try JSONDecoder().decode(EstadoDictado.self, from: datos)
            #expect(copia == estado)
        }
    }
}
