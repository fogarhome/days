import Foundation
import AppCore

// MARK: - Tipos públicos

public struct PuntoEnergia: Sendable, Equatable {
    public let momento: Date
    public let valor: Double
}

public struct EnergiaDia: Sendable, Equatable {
    public let dia: Date
    public let inicio: Double
    public let ahora: Double
    public let gastado: Double
    public let recargado: Double
    public let puntos: [PuntoEnergia]
    public let provisional: Bool
}

// MARK: - Función pública

/// Energía del día: una reserva de 0 a 100 que empieza al despertar con la Recuperación
/// y baja con las horas despierto, el estrés y el esfuerzo.
/// `nil` si no hay ni muestras de pulso ni Recuperación.
// shortcut: constantes provisionales (0,5 / 0,3 / 0,25 / 60 / 07:00), para revisar con Sito
public func energiaDia(
    dia: Date,
    hasta: Date,
    fuente: any FuenteDeSalud,
    calendario: Calendar
) -> EnergiaDia? {
    let inicioDia = calendario.startOfDay(for: dia)
    guard let finDia = calendario.date(byAdding: .day, value: 1, to: inicioDia)
        .map({ calendario.startOfDay(for: $0) }) else { return nil }

    // Hora de despertar
    let noche = nocheSueno(dia: dia, fuente: fuente, calendario: calendario)
    let despertar: Date
    if let n = noche {
        despertar = n.despertar
    } else {
        despertar = calendario.date(bySettingHour: 7, minute: 0, second: 0, of: inicioDia)
            ?? inicioDia.addingTimeInterval(7 * 3600)
    }

    // Recuperación → energía inicial
    let hace60 = calendario.date(byAdding: .day, value: -60, to: inicioDia)!
    let resumenes = resumenesDiarios(fuente, desde: hace60, hasta: finDia, calendario: calendario)
    let rec = recuperacion(dia: dia, resumenes: resumenes, calendario: calendario)

    let valorInicio: Double
    var provisional: Bool
    let hayRecuperacion: Bool
    switch rec {
    case .lista(let puntuacion, _, _):
        valorInicio = Double(puntuacion)
        provisional = false
        hayRecuperacion = true
    default:
        valorInicio = 60
        provisional = true
        hayRecuperacion = false
    }

    // Comprobar si hay datos: al menos pulso O Recuperación
    let prevDia = calendario.date(byAdding: .day, value: -1, to: inicioDia)
        .map { calendario.startOfDay(for: $0) } ?? inicioDia.addingTimeInterval(-86400)
    let todosPulsos = fuente.muestras(.pulso, desde: prevDia, hasta: finDia)
        .filter { $0.inicio >= inicioDia && $0.inicio < finDia }

    guard !todosPulsos.isEmpty || hayRecuperacion else { return nil }

    // Tramos de sueño del día
    let todasSueno = fuente.muestras(.sueno, desde: prevDia, hasta: finDia)
    let tramosSueno: [(inicio: Date, fin: Date)] = todasSueno.compactMap { m in
        guard case .faseSueno(.enCama) = m.contenido,
              m.fin > inicioDia, m.fin <= finDia else { return nil }
        return (m.inicio, m.fin)
    }

    // Pulso fuera del sueño (incluye entrenos para la carga)
    let pulsosFuera = todosPulsos.filter { m in
        !tramosSueno.contains { m.inicio >= $0.inicio && m.inicio < $0.fin }
    }

    // Estrés del día (tramos de 15 min desde medianoche)
    let estresHoy = estresDia(dia: dia, fuente: fuente, calendario: calendario)

    // Pulso de referencia para carga de Banister
    let ref = pulsoReferencia(fuente, dia: dia, calendario: calendario)
    let guardia = ref.maximo - ref.reposo

    // Entrenos del día
    let intervalosEntreno: [(inicio: Date, fin: Date)] = fuente.muestras(.entreno, desde: inicioDia, hasta: finDia)
        .compactMap { m in
            guard case .entreno = m.contenido else { return nil }
            return (m.inicio, m.fin)
        }

    // Tramos de energía: 15 min desde despertar hasta 'hasta'
    let hastaEfectivo = min(hasta, finDia)
    guard hastaEfectivo > despertar else {
        return EnergiaDia(
            dia: inicioDia, inicio: valorInicio, ahora: valorInicio,
            gastado: 0, recargado: 0,
            puntos: [PuntoEnergia(momento: despertar, valor: valorInicio)],
            provisional: provisional
        )
    }

    let numTramos = Int((hastaEfectivo.timeIntervalSince(despertar) / 900).rounded(.down))
    guard numTramos > 0 else {
        return EnergiaDia(
            dia: inicioDia, inicio: valorInicio, ahora: valorInicio,
            gastado: 0, recargado: 0,
            puntos: [PuntoEnergia(momento: despertar, valor: valorInicio)],
            provisional: provisional
        )
    }

    var energia = valorInicio
    var puntos = [PuntoEnergia(momento: despertar, valor: energia)]
    var totalGastado = 0.0
    var totalRecargado = 0.0

    for i in 0..<numTramos {
        let inicioTramo = despertar.addingTimeInterval(Double(i) * 900)
        let finTramo = despertar.addingTimeInterval(Double(i + 1) * 900)

        // Estrés medio del tramo (desde los tramos de estrés alineados a medianoche)
        let estresMedio = estresDelTramo(
            inicioTramo: inicioTramo, finTramo: finTramo,
            inicioDia: inicioDia, estresHoy: estresHoy
        )

        // Carga de Banister del tramo (pulso fuera del sueño, incluye entrenos)
        var cargaTramo = 0.0
        for (j, muestra) in pulsosFuera.enumerated() {
            guard muestra.inicio >= inicioTramo, muestra.inicio < finTramo,
                  case .cantidad(let bpm, _) = muestra.contenido else { continue }
            let duracion: TimeInterval
            if j + 1 < pulsosFuera.count {
                duracion = min(pulsosFuera[j + 1].inicio.timeIntervalSince(muestra.inicio), 600)
            } else {
                duracion = 600
            }
            let reserva = guardia > 0 ? min(1, max(0, (bpm - ref.reposo) / guardia)) : 0
            cargaTramo += carga(minutos: duracion / 60.0, reserva: reserva)
        }

        // ¿Hay entreno en el tramo?
        let hayEntreno = intervalosEntreno.contains { e in
            e.inicio < finTramo && e.fin > inicioTramo
        }

        // Gasto: 0,5 + 0,5 × estrés medio + 0,3 × carga
        let gasto = 0.5 + 0.5 * (estresMedio ?? 0) + 0.3 * cargaTramo

        // Recarga: +0,25 si no hay entreno y estrés medio < 0,3
        let recarga: Double = (!hayEntreno && (estresMedio ?? 0) < 0.3) ? 0.25 : 0

        totalGastado += gasto
        totalRecargado += recarga
        energia = min(100, max(0, energia - gasto + recarga))
        puntos.append(PuntoEnergia(momento: finTramo, valor: energia))
    }

    return EnergiaDia(
        dia: inicioDia,
        inicio: valorInicio,
        ahora: energia,
        gastado: totalGastado,
        recargado: totalRecargado,
        puntos: puntos,
        provisional: provisional
    )
}

// MARK: - Interno

/// Estrés medio de un tramo de energía a partir de los tramos de estrés alineados a medianoche.
private func estresDelTramo(
    inicioTramo: Date, finTramo: Date,
    inicioDia: Date, estresHoy: EstresDia?
) -> Double? {
    guard let estresHoy, !estresHoy.tramos.isEmpty else { return nil }

    let idxInicio = Int(inicioTramo.timeIntervalSince(inicioDia) / 900)
    let idxFin = Int((finTramo.timeIntervalSince(inicioDia) - 1) / 900)

    var suma = 0.0
    var cuenta = 0
    let lo = max(0, idxInicio)
    let hi = min(estresHoy.tramos.count - 1, max(idxInicio, idxFin))
    guard lo <= hi else { return nil }

    for idx in lo...hi {
        if let e = estresHoy.tramos[idx] {
            suma += e
            cuenta += 1
        }
    }
    return cuenta > 0 ? suma / Double(cuenta) : nil
}
