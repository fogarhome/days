import AppCore
import Foundation

/// Nombre de `fuente` que llevan las muestras del Apple Watch.
public let fuenteWatch = "Watch"

/// Una siesta a menos de esto de la noche cuenta como parte de ella. Provisional (k5.md).
private let huecoMaximo: TimeInterval = 60 * 60

/// Adapta lo que trae Salud a lo que esperan las fórmulas (k5.md, «Normalización»).
/// No inventa datos: lo que no se puede colocar, se omite.
public func normalizar(_ muestras: [MuestraSalud]) -> [MuestraSalud] {
    let porTipo = Dictionary(grouping: muestras, by: \.tipo)
    let sueno = normalizarSueno(porTipo[.sueno] ?? [])
    let noches = sueno.filter { $0.contenido == .faseSueno(.enCama) }
        .map { DateInterval(start: $0.inicio, end: $0.fin) }

    var resultado = sueno
    for (tipo, lista) in porTipo {
        switch tipo {
        case .sueno: break
        case .temperaturaMuneca: resultado += normalizarTemperatura(lista, noches: noches)
        case .spo2: resultado += lista.map { $0.conCantidad { $0 * 100 } }
        case .entreno: resultado += normalizarEntrenos(lista, pulsos: FuenteEnMemoria(porTipo[.pulso] ?? []))
        default: resultado += lista
        }
    }
    return resultado.sorted { $0.inicio < $1.inicio }
}

// MARK: - Sueño

/// Un solo `.enCama` por grupo de sueño, con las fases de una sola fuente.
/// Manda el Watch; sin él, la que dé fases y, entre iguales, la que más tiempo cubra.
private func normalizarSueno(_ muestras: [MuestraSalud]) -> [MuestraSalud] {
    let validas = muestras.filter { $0.fin > $0.inicio }
    var elegidos = agrupar(validas.filter { $0.fuente == fuenteWatch })

    let resto = validas.filter { $0.fuente != fuenteWatch }
    let otros = Dictionary(grouping: resto, by: \.fuente).values
        .flatMap(agrupar)
        .sorted {
            if $0.tieneFases != $1.tieneFases { return $0.tieneFases }
            return ($0.minutos, $0.fuente) > ($1.minutos, $1.fuente)
        }
    for grupo in otros where !elegidos.contains(where: { $0.solapa(grupo) }) {
        elegidos.append(grupo)
    }

    return elegidos.flatMap { grupo in
        [MuestraSalud(tipo: .sueno, inicio: grupo.inicio, fin: grupo.fin,
                      contenido: .faseSueno(.enCama), fuente: grupo.fuente)]
            + sinSolapes(grupo.muestras.filter { $0.contenido != .faseSueno(.enCama) })
    }
}

/// Dos relojes o dos apps pueden apuntar la misma noche: cada minuto cuenta una vez.
private func sinSolapes(_ fases: [MuestraSalud]) -> [MuestraSalud] {
    var hasta = Date.distantPast
    return fases.compactMap { fase in
        let inicio = max(fase.inicio, hasta)
        guard inicio < fase.fin else { return nil }
        hasta = fase.fin
        return MuestraSalud(tipo: fase.tipo, inicio: inicio, fin: fase.fin,
                            contenido: fase.contenido, fuente: fase.fuente)
    }
}

private struct GrupoSueno {
    var muestras: [MuestraSalud]
    var inicio: Date
    var fin: Date
    var fuente: String { muestras[0].fuente }
    var tieneFases: Bool {
        muestras.contains { ![.faseSueno(.enCama), .faseSueno(.despierto)].contains($0.contenido) }
    }
    var minutos: Double { fin.timeIntervalSince(inicio) / 60 }

    func solapa(_ otro: GrupoSueno) -> Bool { inicio < otro.fin && otro.inicio < fin }
}

/// Junta las muestras de una fuente separadas por menos de `huecoMaximo`.
private func agrupar(_ muestras: [MuestraSalud]) -> [GrupoSueno] {
    var grupos: [GrupoSueno] = []
    for muestra in muestras.sorted(by: { $0.inicio < $1.inicio }) {
        if let ultimo = grupos.last, muestra.inicio.timeIntervalSince(ultimo.fin) < huecoMaximo {
            grupos[grupos.count - 1].muestras.append(muestra)
            grupos[grupos.count - 1].fin = max(ultimo.fin, muestra.fin)
        } else {
            grupos.append(GrupoSueno(muestras: [muestra], inicio: muestra.inicio, fin: muestra.fin))
        }
    }
    return grupos
}

// MARK: - Temperatura y entrenos

/// De grados absolutos a diferencia con la mediana, colocada dentro de la noche con la que se solapa.
private func normalizarTemperatura(_ muestras: [MuestraSalud], noches: [DateInterval]) -> [MuestraSalud] {
    guard let normal = mediana(muestras.compactMap(\.cantidad)) else { return [] }
    return muestras.compactMap { muestra in
        guard let noche = noches.filter({ $0.start < muestra.fin && muestra.inicio < $0.end })
            .max(by: { $0.duration < $1.duration }) else { return nil }
        let centro = noche.start.addingTimeInterval(noche.duration / 2)
        return muestra.conCantidad(inicio: centro, fin: centro) { $0 - normal }
    }
}

/// Completa el pulso que falte con las muestras del entreno. Sin ninguna se omite:
/// un máximo de 0 rompería el pulso de referencia de Esfuerzo.
private func normalizarEntrenos(_ entrenos: [MuestraSalud], pulsos: FuenteEnMemoria) -> [MuestraSalud] {
    entrenos.compactMap { entreno in
        guard case .entreno(let tipo, let medio, let maximo) = entreno.contenido else { return nil }
        if medio > 0, maximo > 0 { return entreno }
        let valores = pulsos.muestras(.pulso, desde: entreno.inicio, hasta: entreno.fin).compactMap(\.cantidad)
        guard let mayor = valores.max() else { return nil }
        return MuestraSalud(
            tipo: .entreno, inicio: entreno.inicio, fin: entreno.fin,
            contenido: .entreno(
                tipo: tipo,
                pulsoMedio: medio > 0 ? medio : valores.reduce(0, +) / Double(valores.count),
                pulsoMaximo: maximo > 0 ? maximo : mayor
            ),
            fuente: entreno.fuente
        )
    }
}

private extension MuestraSalud {
    var cantidad: Double? {
        guard case .cantidad(let valor, _) = contenido else { return nil }
        return valor
    }

    func conCantidad(inicio: Date? = nil, fin: Date? = nil, _ cambio: (Double) -> Double) -> MuestraSalud {
        guard case .cantidad(let valor, let unidad) = contenido else { return self }
        return MuestraSalud(tipo: tipo, inicio: inicio ?? self.inicio, fin: fin ?? self.fin,
                            contenido: .cantidad(cambio(valor), unidad: unidad), fuente: fuente)
    }
}
