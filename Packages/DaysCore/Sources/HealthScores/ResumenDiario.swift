import Foundation
import AppCore

// MARK: - Tipos públicos

public enum MetricaDiaria: String, Sendable, CaseIterable {
    case pulsoReposoSueno, rmssdSueno, rmssdDiurna, sdnnSueno, respiracionSueno,
         spo2Sueno, temperaturaMuneca, duracionSueno, pasos
}

public struct ResumenDiario: Sendable, Equatable {
    public let dia: Date
    public let valores: [MetricaDiaria: Double]
    public let sinReloj: Bool

    public init(dia: Date, valores: [MetricaDiaria: Double], sinReloj: Bool) {
        self.dia = dia
        self.valores = valores
        self.sinReloj = sinReloj
    }
}

// MARK: - Función principal

/// Genera un `ResumenDiario` por cada día natural en `[desde, hasta)`.
///
/// El sueño principal es el tramo dormido más largo que termina en ese día.
/// Las siestas a menos de 15 min del sueño principal se funden con él;
/// las demás no cuentan en `duracionSueno`. La noche se apunta al día de despertar.
public func resumenesDiarios(
    _ fuente: FuenteDeSalud,
    desde: Date,
    hasta: Date,
    calendario: Calendar
) -> [ResumenDiario] {
    var resumenes: [ResumenDiario] = []
    var dia = calendario.startOfDay(for: desde)
    let fin = calendario.startOfDay(for: hasta)

    while dia < fin {
        guard let siguiente = calendario.date(byAdding: .day, value: 1, to: dia) else { break }
        let finDia = calendario.startOfDay(for: siguiente)
        resumenes.append(resumenDelDia(fuente: fuente, dia: dia, finDia: finDia, calendario: calendario))
        dia = finDia
    }

    return resumenes
}

// MARK: - Privado

/// Intervalo de sueño: inicio y fin de un tramo «en cama».
private struct TramoSueno {
    var inicio: Date
    var fin: Date
    var duracion: TimeInterval { fin.timeIntervalSince(inicio) }
}

private func resumenDelDia(
    fuente: FuenteDeSalud,
    dia: Date,
    finDia: Date,
    calendario: Calendar
) -> ResumenDiario {
    // Ventana amplia para capturar sueño que cruza medianoche
    let prevDia = calendario.date(byAdding: .day, value: -1, to: dia)
        .map { calendario.startOfDay(for: $0) } ?? dia.addingTimeInterval(-86400)

    // --- Tramos enCama que terminan en este día ---
    let todasSueno = fuente.muestras(.sueno, desde: prevDia, hasta: finDia)
    let tramosEnCama = todasSueno.compactMap { m -> TramoSueno? in
        guard case .faseSueno(.enCama) = m.contenido,
              m.fin > dia, m.fin <= finDia else { return nil }
        return TramoSueno(inicio: m.inicio, fin: m.fin)
    }

    // ¿Hay reloj? → al menos sueño o pulso en este día
    let todosPulsos = fuente.muestras(.pulso, desde: prevDia, hasta: finDia)
    let hayPulsoEnDia = todosPulsos.contains { $0.inicio >= dia && $0.inicio < finDia }
    let sinReloj = tramosEnCama.isEmpty && !hayPulsoEnDia

    var valores: [MetricaDiaria: Double] = [:]

    // --- Pasos ---
    let pasos = fuente.muestras(.pasos, desde: dia, hasta: finDia)
        .compactMap(extraerCantidad).reduce(0, +)
    if pasos > 0 { valores[.pasos] = pasos }

    guard !sinReloj else {
        return ResumenDiario(dia: dia, valores: valores, sinReloj: true)
    }

    // --- Sueño principal fusionado ---
    let sp = suenoFusionado(tramos: tramosEnCama)

    if let sp {
        valores[.duracionSueno] = sp.duracion / 3600.0

        // Pulso reposo sueño: media del pulso dentro del sueño principal
        let valoresPulso = todosPulsos
            .filter { dentro($0.inicio, de: sp) }
            .compactMap(extraerCantidad)
        if !valoresPulso.isEmpty {
            valores[.pulsoReposoSueno] = valoresPulso.reduce(0, +) / Double(valoresPulso.count)
        }

        // SDNN sueño: mediana
        let sdnn = fuente.muestras(.vfcSDNN, desde: prevDia, hasta: finDia)
            .filter { dentro($0.inicio, de: sp) }
            .compactMap(extraerCantidad)
        if let med = mediana(sdnn) { valores[.sdnnSueno] = med }

        // Respiración sueño: mediana
        let resp = fuente.muestras(.respiracion, desde: prevDia, hasta: finDia)
            .filter { dentro($0.inicio, de: sp) }
            .compactMap(extraerCantidad)
        if let med = mediana(resp) { valores[.respiracionSueno] = med }

        // SpO₂ sueño: mediana
        let spo2 = fuente.muestras(.spo2, desde: prevDia, hasta: finDia)
            .filter { dentro($0.inicio, de: sp) }
            .compactMap(extraerCantidad)
        if let med = mediana(spo2) { valores[.spo2Sueno] = med }

        // Temperatura muñeca: mediana (suele ser una lectura por noche)
        let temps = fuente.muestras(.temperaturaMuneca, desde: prevDia, hasta: finDia)
            .filter { dentro($0.inicio, de: sp) }
            .compactMap(extraerCantidad)
        if let med = mediana(temps) { valores[.temperaturaMuneca] = med }
    }

    // --- RMSSD sueño y diurna ---
    let todosLatidos = fuente.muestras(.latidos, desde: prevDia, hasta: finDia)

    var rmssdsSueno: [Double] = []
    var rmssdsDiurna: [Double] = []

    for m in todosLatidos {
        guard case .latidos(let rrs) = m.contenido,
              let valor = rmssd(rr: rrs) else { continue }
        if let sp, dentro(m.inicio, de: sp) {
            rmssdsSueno.append(valor)
        } else if m.inicio >= dia && m.inicio < finDia {
            rmssdsDiurna.append(valor)
        }
    }

    if let med = mediana(rmssdsSueno) { valores[.rmssdSueno] = med }
    if let med = mediana(rmssdsDiurna) { valores[.rmssdDiurna] = med }

    return ResumenDiario(dia: dia, valores: valores, sinReloj: false)
}

// MARK: - Fusión de sueño

/// Fusiona el sueño principal (el más largo) con siestas a menos de 15 min.
private func suenoFusionado(tramos: [TramoSueno]) -> TramoSueno? {
    guard !tramos.isEmpty else { return nil }

    let ordenados = tramos.sorted { $0.duracion > $1.duracion }
    var resultado = ordenados[0]
    guard ordenados.count > 1 else { return resultado }

    let quinceMin: TimeInterval = 15 * 60
    var pendientes = Array(ordenados.dropFirst())
    var huboFusion = true

    while huboFusion {
        huboFusion = false
        var restantes: [TramoSueno] = []
        for tramo in pendientes {
            if cercanos(resultado, tramo, margen: quinceMin) {
                resultado = TramoSueno(
                    inicio: min(resultado.inicio, tramo.inicio),
                    fin: max(resultado.fin, tramo.fin))
                huboFusion = true
            } else {
                restantes.append(tramo)
            }
        }
        pendientes = restantes
    }

    return resultado
}

/// Dos tramos se fusionan si se solapan o el hueco entre ellos es ≤ margen.
private func cercanos(_ a: TramoSueno, _ b: TramoSueno, margen: TimeInterval) -> Bool {
    if a.inicio <= b.fin && b.inicio <= a.fin { return true }
    let hueco: TimeInterval
    if a.fin <= b.inicio {
        hueco = b.inicio.timeIntervalSince(a.fin)
    } else {
        hueco = a.inicio.timeIntervalSince(b.fin)
    }
    return hueco <= margen
}

// MARK: - Utilidades

private func extraerCantidad(_ muestra: MuestraSalud) -> Double? {
    if case .cantidad(let valor, _) = muestra.contenido { return valor }
    return nil
}

private func dentro(_ fecha: Date, de sueno: TramoSueno) -> Bool {
    fecha >= sueno.inicio && fecha < sueno.fin
}

private func mediana(_ valores: [Double]) -> Double? {
    guard !valores.isEmpty else { return nil }
    let ordenados = valores.sorted()
    let n = ordenados.count
    if n % 2 == 0 {
        return (ordenados[n / 2 - 1] + ordenados[n / 2]) / 2.0
    }
    return ordenados[n / 2]
}
