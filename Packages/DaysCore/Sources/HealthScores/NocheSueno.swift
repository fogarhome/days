import Foundation
import AppCore

// MARK: - Tipos públicos

public struct TramoFase: Sendable, Equatable {
    public let fase: FaseSueno
    public let inicio: Date
    public let fin: Date
}

public struct NocheSueno: Sendable, Equatable {
    public let dia: Date                     // inicio del día en que terminas
    public let enCama: DateInterval
    public let tramos: [TramoFase]           // ordenados; sin .enCama
    public let minutosDormido: Double
    public let minutosProfundo: Double?      // nil sin fases
    public let minutosREM: Double?
    public let despertares: Int
    public let pulsoDormido: Double?
    public let pulsoVigilia: Double?
    public let acostarse: Date
    public let despertar: Date

    public var tieneFases: Bool {
        tramos.contains { $0.fase == .basico || $0.fase == .profundo || $0.fase == .rem }
    }
}

// MARK: - Funciones públicas

/// Extrae la noche principal que termina en `dia`. `nil` si no hay tramos `enCama` ese día.
public func nocheSueno(
    dia: Date,
    fuente: any FuenteDeSalud,
    calendario: Calendar
) -> NocheSueno? {
    let inicioDia = calendario.startOfDay(for: dia)
    guard let siguiente = calendario.date(byAdding: .day, value: 1, to: inicioDia) else { return nil }
    let finDia = calendario.startOfDay(for: siguiente)

    let prevDia = calendario.date(byAdding: .day, value: -1, to: inicioDia)
        .map { calendario.startOfDay(for: $0) } ?? inicioDia.addingTimeInterval(-86400)

    let todasSueno = fuente.muestras(.sueno, desde: prevDia, hasta: finDia)

    // enCama que termina en este día
    let tramosEnCama = todasSueno.compactMap { m -> TramoSueno? in
        guard case .faseSueno(.enCama) = m.contenido,
              m.fin > inicioDia, m.fin <= finDia else { return nil }
        return TramoSueno(inicio: m.inicio, fin: m.fin)
    }

    guard let fusionado = suenoFusionado(tramos: tramosEnCama) else { return nil }

    let enCama = DateInterval(start: fusionado.inicio, end: fusionado.fin)

    // Tramos de fase dentro de la noche fusionada (sin enCama)
    let tramosFase: [TramoFase] = todasSueno.compactMap { m in
        guard case .faseSueno(let fase) = m.contenido,
              fase != .enCama,
              m.inicio >= fusionado.inicio, m.inicio < fusionado.fin else { return nil }
        return TramoFase(fase: fase, inicio: m.inicio, fin: m.fin)
    }.sorted { $0.inicio < $1.inicio }

    let fasesSueno = tramosFase.filter { $0.fase == .basico || $0.fase == .profundo || $0.fase == .rem }
    let tieneFases = !fasesSueno.isEmpty

    // Lo despierto, recortado a la cama y sin solapes (dos fuentes pueden repetirlo).
    let despiertoEnCama = unirTramos(tramosFase.filter { $0.fase == .despierto }.compactMap { t -> DateInterval? in
        let inicio = max(t.inicio, enCama.start), fin = min(t.fin, enCama.end)
        return inicio < fin ? DateInterval(start: inicio, end: fin) : nil
    })

    // Minutos
    let minutosDormido: Double
    let minutosProfundo: Double?
    let minutosREM: Double?

    if tieneFases {
        minutosDormido = fasesSueno.reduce(0.0) { $0 + $1.fin.timeIntervalSince($1.inicio) } / 60
        minutosProfundo = tramosFase.filter { $0.fase == .profundo }
            .reduce(0.0) { $0 + $1.fin.timeIntervalSince($1.inicio) } / 60
        minutosREM = tramosFase.filter { $0.fase == .rem }
            .reduce(0.0) { $0 + $1.fin.timeIntervalSince($1.inicio) } / 60
    } else {
        let minutosDespierto = despiertoEnCama.reduce(0.0) { $0 + $1.duration } / 60
        minutosDormido = max(0, enCama.duration / 60 - minutosDespierto)
        minutosProfundo = nil
        minutosREM = nil
    }

    // Acostarse y despertar
    let acostarse: Date
    let despertar: Date
    if tieneFases {
        acostarse = fasesSueno.first!.inicio
        despertar = fasesSueno.map(\.fin).max()!
    } else {
        // Sin fases, el sueño empieza al acabar lo despierto que toca el inicio de la cama
        // y termina donde empieza lo despierto que toca el final.
        var inicio = enCama.start
        var fin = enCama.end
        if let primero = despiertoEnCama.first, primero.start <= inicio { inicio = primero.end }
        if let ultimo = despiertoEnCama.last, ultimo.end >= fin { fin = ultimo.start }
        acostarse = inicio
        despertar = max(inicio, fin)
    }

    // Despertares: despierto ≥ 5 min entre el primer y último sueño
    let cincoMin: TimeInterval = 5 * 60
    let despertares = tramosFase.filter { tramo in
        tramo.fase == .despierto &&
        tramo.inicio >= acostarse && tramo.fin <= despertar &&
        tramo.fin.timeIntervalSince(tramo.inicio) >= cincoMin
    }.count

    // Pulso dormido: media del pulso con inicio dentro de tramos de sueño
    let todosPulsos = fuente.muestras(.pulso, desde: prevDia, hasta: finDia)
    let pulsoDormido: Double? = {
        let valoresPulso: [Double]
        if tieneFases {
            valoresPulso = todosPulsos
                .filter { p in fasesSueno.contains { p.inicio >= $0.inicio && p.inicio < $0.fin } }
                .compactMap(extraerCantidad)
        } else {
            let tramosDespierto = tramosFase.filter { $0.fase == .despierto }
            valoresPulso = todosPulsos
                .filter { p in
                    p.inicio >= enCama.start && p.inicio < enCama.end &&
                    !tramosDespierto.contains { p.inicio >= $0.inicio && p.inicio < $0.fin }
                }
                .compactMap(extraerCantidad)
        }
        guard !valoresPulso.isEmpty else { return nil }
        return valoresPulso.reduce(0, +) / Double(valoresPulso.count)
    }()

    // Pulso vigilia: P10 del pulso del día anterior, 9:00-21:00
    let pulsoVigilia: Double? = {
        guard let diaAnterior = calendario.date(byAdding: .day, value: -1, to: inicioDia) else { return nil }
        let inicioAnterior = calendario.startOfDay(for: diaAnterior)
        guard let nueve = calendario.date(bySettingHour: 9, minute: 0, second: 0, of: inicioAnterior),
              let veintiuna = calendario.date(bySettingHour: 21, minute: 0, second: 0, of: inicioAnterior)
        else { return nil }

        let valores = fuente.muestras(.pulso, desde: nueve, hasta: veintiuna)
            .compactMap(extraerCantidad)
        guard !valores.isEmpty else { return nil }
        let ordenados = valores.sorted()
        let idx = max(0, Int(ceil(Double(ordenados.count) * 0.1)) - 1)
        return ordenados[idx]
    }()

    return NocheSueno(
        dia: inicioDia,
        enCama: enCama,
        tramos: tramosFase,
        minutosDormido: minutosDormido,
        minutosProfundo: minutosProfundo,
        minutosREM: minutosREM,
        despertares: despertares,
        pulsoDormido: pulsoDormido,
        pulsoVigilia: pulsoVigilia,
        acostarse: acostarse,
        despertar: despertar
    )
}

/// Noches de sueño de cada día en `[desde, hasta)`.
public func nochesSueno(
    _ fuente: any FuenteDeSalud,
    desde: Date,
    hasta: Date,
    calendario: Calendar
) -> [NocheSueno] {
    var noches: [NocheSueno] = []
    var dia = calendario.startOfDay(for: desde)
    let fin = calendario.startOfDay(for: hasta)

    while dia < fin {
        if let noche = nocheSueno(dia: dia, fuente: fuente, calendario: calendario) {
            noches.append(noche)
        }
        guard let siguiente = calendario.date(byAdding: .day, value: 1, to: dia) else { break }
        dia = calendario.startOfDay(for: siguiente)
    }

    return noches
}

/// Une tramos que se solapan o se tocan; devuelve tramos ordenados y disjuntos.
func unirTramos(_ tramos: [DateInterval]) -> [DateInterval] {
    var unidos: [DateInterval] = []
    for t in tramos.sorted(by: { $0.start < $1.start }) where t.duration > 0 {
        if let ultimo = unidos.last, t.start <= ultimo.end {
            unidos[unidos.count - 1] = DateInterval(start: ultimo.start, end: max(ultimo.end, t.end))
        } else {
            unidos.append(t)
        }
    }
    return unidos
}
