import Foundation
import Testing
@testable import WatchFalso

@Suite struct PerfilTests {
    @Test func semillaEsDeterminista() {
        var a = Semilla(42), b = Semilla(42), c = Semilla(43)
        let xs = (0..<100).map { _ in a.next() }
        let ys = (0..<100).map { _ in b.next() }
        let zs = (0..<100).map { _ in c.next() }
        #expect(xs == ys)
        #expect(xs != zs)
    }

    @Test func normalTieneSuMedia() {
        var s = Semilla(7)
        let n = 10_000
        let media = (0..<n).map { _ in s.normal(media: 60, desviacion: 5) }.reduce(0, +) / Double(n)
        #expect(media > 59.8 && media < 60.2)
    }

    @Test func perfilGenericoIdaYVuelta() throws {
        let datos = try JSONEncoder().encode(PerfilFisiologico.generico)
        let vuelta = try JSONDecoder().decode(PerfilFisiologico.self, from: datos)
        #expect(vuelta == .generico)
    }

    @Test func efectosGenericosDentroDeLaSpec() {
        let e = PerfilFisiologico.generico.efectos
        #expect((5.0...10.0).contains(e.pulsoEnfermo))
        #expect((0.2...0.3).contains(e.vfcEnfermo))
        #expect((0.3...0.8).contains(e.temperaturaEnfermo))
        #expect((1.0...2.0).contains(e.respiracionEnfermo))
        #expect(e.vfcPorHoraDeSuenoPerdida > 0 && e.pulsoPorHoraDeSuenoPerdida > 0 && e.vfcPorCargaAlta > 0)
    }
}
