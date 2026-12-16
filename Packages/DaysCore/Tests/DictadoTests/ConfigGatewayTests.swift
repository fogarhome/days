import Testing
import Foundation
@testable import Dictado

@Suite("ConfigGateway")
struct ConfigGatewayTests {

    @Test("host solo → https con puerto 8004")
    func hostSolo() throws {
        let url = try #require(ConfigGateway.base(desde: "host"))
        #expect(url.absoluteString == "https://host:8004")
    }

    @Test("https con barra y espacios → sin barra")
    func httpsConBarraYEspacios() throws {
        let url = try #require(ConfigGateway.base(desde: " https://host.example/ "))
        #expect(url.absoluteString == "https://host.example:8004")
    }

    @Test("host con puerto → usa ese puerto")
    func hostConPuerto() throws {
        let url = try #require(ConfigGateway.base(desde: "host:9000"))
        #expect(url.absoluteString == "https://host:9000")
    }

    @Test("http rechazado")
    func httpRechazado() {
        #expect(ConfigGateway.base(desde: "http://host") == nil)
    }

    @Test("ruta distinta de / rechazada")
    func rutaRechazada() {
        #expect(ConfigGateway.base(desde: "https://host/x") == nil)
    }

    @Test("urlDictado cambia https por wss y añade /speech/dictation")
    func urlDictado() throws {
        let base = try #require(ConfigGateway.base(desde: "https://fogar.example:8004"))
        let config = ConfigGateway(base: base)
        #expect(config.urlDictado.absoluteString == "wss://fogar.example:8004/speech/dictation")
    }
}
