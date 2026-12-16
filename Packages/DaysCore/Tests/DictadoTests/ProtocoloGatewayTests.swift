import Testing
import Foundation
@testable import Dictado

@Suite("ProtocoloGateway")
struct ProtocoloGatewayTests {

    // MARK: - Saludo y fin

    @Test("saludo produce JSON con protocol 5 y token")
    func saludo() throws {
        let json = ProtocoloGateway.saludo(clave: "clave-de-prueba")
        let datos = try #require(json.data(using: .utf8))
        let obj = try #require(try JSONSerialization.jsonObject(with: datos) as? [String: Any])
        #expect(obj["protocol"] as? Int == 5)
        #expect(obj["token"] as? String == "clave-de-prueba")
    }

    @Test("fin produce JSON con type end")
    func fin() throws {
        let json = ProtocoloGateway.fin
        let datos = try #require(json.data(using: .utf8))
        let obj = try #require(try JSONSerialization.jsonObject(with: datos) as? [String: Any])
        #expect(obj["type"] as? String == "end")
    }

    // MARK: - Empaquetar

    @Test("empaquetar produce float32 little-endian")
    func empaquetar() {
        let data = ProtocoloGateway.empaquetar([1.0, -0.5])
        #expect(data.count == 8)
        let bytes = Array(data)
        // 1.0 en float32 LE: 00 00 80 3F
        #expect(bytes[0] == 0x00)
        #expect(bytes[1] == 0x00)
        #expect(bytes[2] == 0x80)
        #expect(bytes[3] == 0x3F)
        // -0.5 en float32 LE: 00 00 00 BF
        #expect(bytes[4] == 0x00)
        #expect(bytes[5] == 0x00)
        #expect(bytes[6] == 0x00)
        #expect(bytes[7] == 0xBF)
    }

    // MARK: - Recibir transcripciones

    @Test("dos transcription se unen con espacio")
    func dosTranscripciones() {
        var proto = ProtocoloGateway()
        proto.recibir(#"{"type":"transcription","text":"Hola."}"#)
        proto.recibir(#"{"type":"transcription","text":" qué tal "}"#)
        #expect(proto.texto == "Hola. qué tal")
    }

    @Test("1000 sin mensajes: texto vacío, completo")
    func cierreSinMensajes() {
        let proto = ProtocoloGateway()
        let cierre = proto.cerrar(codigo: 1000)
        #expect(cierre.texto == "")
        #expect(cierre.completo == true)
        #expect(cierre.motivo == .terminado)
    }

    @Test("4901 con final y parcial posterior: ambos textos, incompleto")
    func cierreConParcialPosterior() {
        var proto = ProtocoloGateway()
        proto.recibir(#"{"type":"transcription","text":"Hola."}"#)
        proto.recibir(#"{"type":"transcription_partial","text":"qué tal"}"#)
        let cierre = proto.cerrar(codigo: 4901)
        #expect(cierre.texto == "Hola. qué tal")
        #expect(cierre.completo == false)
        #expect(cierre.motivo == .noDisponible)
    }

    @Test("parcial anterior a la última final no se añade")
    func parcialAnteriorAFinal() {
        var proto = ProtocoloGateway()
        proto.recibir(#"{"type":"transcription_partial","text":"parcial viejo"}"#)
        proto.recibir(#"{"type":"transcription","text":"final"}"#)
        let cierre = proto.cerrar(codigo: 4901)
        // El parcial se borró al llegar la final
        #expect(cierre.texto == "final")
    }

    // MARK: - Códigos de cierre

    @Test("cada código da su motivo", arguments: [
        (1000, MotivoCierre.terminado),
        (4010, MotivoCierre.credencial),
        (4200, MotivoCierre.credencial),
        (4011, MotivoCierre.credencial),
        (4901, MotivoCierre.noDisponible),
        (1011, MotivoCierre.noDisponible),
        (1006, MotivoCierre.noDisponible),
        (9999, MotivoCierre.noDisponible),
    ])
    func motivosCierre(codigo: Int, esperado: MotivoCierre) {
        let proto = ProtocoloGateway()
        let cierre = proto.cerrar(codigo: codigo)
        #expect(cierre.motivo == esperado)
    }

    // MARK: - Robustez

    @Test("JSON basura se ignora")
    func basura() {
        var proto = ProtocoloGateway()
        proto.recibir("esto no es json")
        proto.recibir("{}")
        proto.recibir(#"{"type":"transcription"}"#) // sin text
        #expect(proto.texto == "")
    }

    @Test("tipo desconocido se ignora")
    func tipoDesconocido() {
        var proto = ProtocoloGateway()
        proto.recibir(#"{"type":"heartbeat","interval":30}"#)
        proto.recibir(#"{"type":"transcription","text":"ok"}"#)
        #expect(proto.texto == "ok")
    }
}
