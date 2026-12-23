import AppCore
import Foundation
import Testing
@testable import HealthScores

/// Hora 0 = medianoche de un día inventado; las negativas son de la tarde anterior.
private func hora(_ h: Double) -> Date { Date(timeIntervalSince1970: 1_700_006_400 + h * 3600) }

private func fase(_ f: FaseSueno, _ de: Double, _ a: Double, _ fuente: String = fuenteWatch) -> MuestraSalud {
    MuestraSalud(tipo: .sueno, inicio: hora(de), fin: hora(a), contenido: .faseSueno(f), fuente: fuente)
}

private func cantidad(_ tipo: TipoSalud, _ valor: Double, _ de: Double, _ a: Double) -> MuestraSalud {
    MuestraSalud(tipo: tipo, inicio: hora(de), fin: hora(a), contenido: .cantidad(valor, unidad: "u"), fuente: fuenteWatch)
}

private func entreno(_ medio: Double, _ maximo: Double, _ de: Double, _ a: Double) -> MuestraSalud {
    MuestraSalud(tipo: .entreno, inicio: hora(de), fin: hora(a),
                 contenido: .entreno(tipo: "correr", pulsoMedio: medio, pulsoMaximo: maximo), fuente: fuenteWatch)
}

private func enCama(_ muestras: [MuestraSalud]) -> [MuestraSalud] {
    muestras.filter { $0.contenido == .faseSueno(.enCama) }
}

private func valores(_ tipo: TipoSalud, _ muestras: [MuestraSalud]) -> [Double] {
    muestras.filter { $0.tipo == tipo }.compactMap {
        guard case .cantidad(let v, _) = $0.contenido else { return nil }
        return v
    }
}

@Suite("Normalizar Salud")
struct NormalizarSaludTests {
    @Test("Las fases del Watch forman un solo tramo en cama; la siesta, otro")
    func nocheYSiesta() {
        let noche = [fase(.basico, -1, 2), fase(.profundo, 2, 3), fase(.despierto, 3, 3.5), fase(.rem, 3.5, 7)]
        let r = normalizar(noche + [fase(.basico, 15, 15.5)])
        #expect(enCama(r) == [fase(.enCama, -1, 7), fase(.enCama, 15, 15.5)])
        #expect(r.count == 7)
    }

    @Test("Un hueco de una hora separa; uno menor, no")
    func hueco() {
        #expect(enCama(normalizar([fase(.basico, 0, 3), fase(.basico, 4, 6)])).count == 2)
        #expect(enCama(normalizar([fase(.basico, 0, 3), fase(.basico, 3.9, 6)])).count == 1)
    }

    @Test("Con Watch, lo del iPhone que se solapa se descarta")
    func watchManda() {
        let r = normalizar([fase(.basico, 0, 7), fase(.enCama, -2, 9, "iPhone"), fase(.enCama, 24, 31, "iPhone")])
        #expect(enCama(r) == [fase(.enCama, 0, 7), fase(.enCama, 24, 31, "iPhone")])
    }

    @Test("Sin Watch mandan las fases; entre iguales, la fuente que más cubre")
    func sinWatch() {
        let r = normalizar([fase(.basico, 1, 6, "App"), fase(.enCama, 0, 8, "iPhone")])
        #expect(r == [fase(.enCama, 1, 6, "App"), fase(.basico, 1, 6, "App")])
        #expect(normalizar([fase(.enCama, 1, 6, "App"), fase(.enCama, 0, 8, "iPhone")]) == [fase(.enCama, 0, 8, "iPhone")])
    }

    @Test("Dos apps del Watch con la misma noche no la cuentan dos veces")
    func solapes() {
        let r = normalizar([fase(.basico, 0, 4), fase(.rem, 4, 8), fase(.basico, 0.1, 4.2), fase(.profundo, 4.2, 7.9)])
        let minutos = r.filter { $0.contenido != .faseSueno(.enCama) }
            .reduce(0) { $0 + $1.fin.timeIntervalSince($1.inicio) / 60 }
        #expect(abs(minutos - 480) < 0.01)
    }

    @Test("Dormido sin fase alarga la noche sin inventar una fase")
    func dormidoSinFase() {
        let r = normalizar([fase(.enCama, 0, 1), fase(.basico, 1, 7)])
        #expect(r == [fase(.enCama, 0, 7), fase(.basico, 1, 7)])
    }

    @Test("La temperatura se compara con la mediana y cae dentro de la noche")
    func temperatura() {
        let r = normalizar([
            fase(.basico, 0, 8), fase(.basico, 24, 32), fase(.basico, 48, 56),
            cantidad(.temperaturaMuneca, 35, -1, 8), cantidad(.temperaturaMuneca, 36, 23, 32),
            cantidad(.temperaturaMuneca, 35.5, 47, 56), cantidad(.temperaturaMuneca, 38, 70, 71), cantidad(.temperaturaMuneca, 30, 80, 81),
        ])
        #expect(valores(.temperaturaMuneca, r) == [-0.5, 0.5, 0])
        #expect(r.filter { $0.tipo == .temperaturaMuneca }.map(\.inicio) == [hora(4), hora(28), hora(52)])
    }

    @Test("La saturación pasa a tanto por ciento")
    func saturacion() {
        #expect(valores(.spo2, normalizar([cantidad(.spo2, 0.5, 1, 1)])) == [50])
    }

    @Test("El entreno sin pulso lo toma de sus muestras; sin ellas, se omite")
    func entrenos() {
        let r = normalizar([
            entreno(0, 0, 10, 11), entreno(0, 0, 12, 13), entreno(120, 150, 14, 15),
            cantidad(.pulso, 100, 10.2, 10.2), cantidad(.pulso, 140, 10.5, 10.5), cantidad(.pulso, 60, 11.5, 11.5),
        ])
        #expect(r.filter { $0.tipo == .entreno } == [entreno(120, 140, 10, 11), entreno(120, 150, 14, 15)])
    }

    @Test("Una noche del Watch sin tramo en cama ya da Sueño y temperatura")
    func deExtremoAExtremo() {
        var calendario = Calendar(identifier: .gregorian)
        calendario.timeZone = .gmt
        let datos = [fase(.basico, -1, 3), fase(.profundo, 3, 4), fase(.rem, 4, 7), cantidad(.temperaturaMuneca, 35, -2, 7)]
        #expect(nocheSueno(dia: hora(0), fuente: FuenteEnMemoria(datos), calendario: calendario) == nil)

        let fuente = FuenteEnMemoria(normalizar(datos))
        #expect(nocheSueno(dia: hora(0), fuente: fuente, calendario: calendario)?.minutosDormido == 480)
        let resumen = resumenesDiarios(fuente, desde: hora(0), hasta: hora(24), calendario: calendario).first
        #expect(resumen?.valores[.temperaturaMuneca] == 0)
    }

    @Test("La fuente en memoria incluye el inicio de la ventana y excluye el final")
    func ventana() {
        let fuente = FuenteEnMemoria([3, 1, 2].map { cantidad(.pulso, $0, $0, $0) })
        #expect(valores(.pulso, fuente.muestras(.pulso, desde: hora(1), hasta: hora(3))) == [1, 2])
        #expect(fuente.muestras(.pulso, desde: hora(3), hasta: hora(1)).isEmpty)
    }
}
