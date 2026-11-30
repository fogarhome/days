import Foundation
import AppCore

/// Genera las muestras de salud diurnas de un día simulado.
///
/// Incluye pulso diurno cada 5 min con curva diaria y episodios de estrés,
/// series RR coherentes con el pulso, pasos y energía por horas, entreno,
/// un hueco de carga del reloj, VO₂ máx. esporádico y luz diurna.
/// Devuelve `[]` si el día no lleva reloj.
public func muestrasDeDia(
    _ dia: DiaSimulado,
    perfil: PerfilFisiologico,
    semilla: inout Semilla
) -> [MuestraSalud] {
    guard dia.conReloj else { return [] }

    let fuente = "WatchFalso"
    let cal = Calendar(identifier: .gregorian)
    var muestras: [MuestraSalud] = []

    // Límites del día diurno: desde que se despierta (o las 7:00) hasta que se acuesta (o las 23:00)
    let inicioDia: Date
    if let acostarse = dia.acostarse, let suenoH = dia.suenoHoras {
        inicioDia = acostarse.addingTimeInterval(suenoH * 3600)
    } else {
        inicioDia = cal.date(byAdding: DateComponents(hour: 7), to: dia.fecha) ?? dia.fecha
    }

    let finDia: Date = cal.date(byAdding: DateComponents(hour: 23), to: dia.fecha)
        ?? dia.fecha.addingTimeInterval(23 * 3600)

    guard finDia > inicioDia else { return [] }

    let duracionDia = finDia.timeIntervalSince(inicioDia)

    // --- Hueco de carga: 1-2 h sin datos ---
    let duracionHueco = semilla.normal(media: 5400, desviacion: 900) // 1,5 h ± 15 min
    let huecoFraccion = Double.random(in: 0.2..<0.5, using: &semilla)
    let huecoInicio = inicioDia.addingTimeInterval(duracionDia * huecoFraccion)
    let huecoFin = min(huecoInicio.addingTimeInterval(max(3600, min(7200, duracionHueco))), finDia)

    // --- Entreno: bloque de 30-60 min ---
    let entrenoInicio: Date?
    let entrenoFin: Date?
    if dia.entreno {
        let durMinutos = semilla.normal(media: 45, desviacion: 10)
        let durSeg = max(1800, min(3600, durMinutos * 60))
        // Colocar el entreno en la segunda mitad de la mañana o por la tarde
        let fracEntreno = Double.random(in: 0.3..<0.7, using: &semilla)
        let eInicio = inicioDia.addingTimeInterval(duracionDia * fracEntreno)
        // Evitar que caiga en el hueco de carga
        let eInicioAjustado: Date
        if eInicio >= huecoInicio && eInicio < huecoFin {
            eInicioAjustado = huecoFin
        } else {
            eInicioAjustado = eInicio
        }
        let eFin = min(eInicioAjustado.addingTimeInterval(durSeg), finDia)
        entrenoInicio = eInicioAjustado
        entrenoFin = eFin

        // Muestra de entreno
        let pulsoMedio = max(100, semilla.normal(media: 150, desviacion: 10))
        let pulsoMax = pulsoMedio + semilla.normal(media: 20, desviacion: 5)
        muestras.append(MuestraSalud(
            tipo: .entreno,
            inicio: eInicioAjustado, fin: eFin,
            contenido: .entreno(tipo: "correr", pulsoMedio: pulsoMedio, pulsoMaximo: max(pulsoMedio, pulsoMax)),
            fuente: fuente))
    } else {
        entrenoInicio = nil
        entrenoFin = nil
    }

    // --- Episodios de estrés (pulso alto sin pasos) ---
    // Generamos la lista de episodios para marcarlos luego
    let numEpisodiosEstres = dia.estado.estresDia > 0.3
        ? max(1, Int(semilla.normal(media: dia.estado.estresDia * 4, desviacion: 1)))
        : 0
    var episodiosEstres: [(inicio: Date, fin: Date)] = []
    for _ in 0..<numEpisodiosEstres {
        let fraccion = Double.random(in: 0.1..<0.9, using: &semilla)
        let eInicio = inicioDia.addingTimeInterval(duracionDia * fraccion)
        let duracion = semilla.normal(media: 600, desviacion: 180) // ~10 min
        let eFin = eInicio.addingTimeInterval(max(300, min(1200, duracion)))
        // No poner estrés durante el entreno ni el hueco
        let enHueco = eInicio < huecoFin && eFin > huecoInicio
        let enEntreno: Bool
        if let ei = entrenoInicio, let ef = entrenoFin {
            enEntreno = eInicio < ef && eFin > ei
        } else {
            enEntreno = false
        }
        if !enHueco && !enEntreno {
            episodiosEstres.append((inicio: eInicio, fin: eFin))
        }
    }

    // Función auxiliar: ¿el momento cae en un episodio de estrés?
    func enEstres(_ t: Date) -> Bool {
        episodiosEstres.contains { t >= $0.inicio && t < $0.fin }
    }

    // Función auxiliar: ¿el momento cae en el hueco de carga?
    func enHuecoDeCarga(_ t: Date) -> Bool {
        t >= huecoInicio && t < huecoFin
    }

    // Función auxiliar: ¿el momento cae en el entreno?
    func enEntreno(_ t: Date) -> Bool {
        guard let ei = entrenoInicio, let ef = entrenoFin else { return false }
        return t >= ei && t < ef
    }

    // Curva diaria base del pulso: más bajo por la mañana, pico a mediodía, baja al atardecer
    func curvaDiaria(_ t: Date) -> Double {
        let segs = t.timeIntervalSince(inicioDia)
        let fraccion = segs / duracionDia
        // Forma de campana centrada a las ~14:00 (fracción ~0.45)
        let x = (fraccion - 0.45) * 2
        return -3.0 * x * x + 3.0 // pico de +3 lpm al mediodía, -algo en extremos
    }

    let pulsoBase = perfil.pulsoDiurno.media
    let deltaPulsoEstres = 15.0 + dia.estado.estresDia * 10.0

    // === Pulso diurno cada 5 min (cada 5 s durante entreno) ===
    var tPulso = inicioDia
    while tPulso < finDia {
        if enHuecoDeCarga(tPulso) {
            tPulso = huecoFin
            continue
        }

        let esEntreno = enEntreno(tPulso)
        let intervalo: TimeInterval = esEntreno ? 5 : 300
        let finMuestra = min(tPulso.addingTimeInterval(intervalo), finDia)

        let pulsoMomento: Double
        if esEntreno {
            pulsoMomento = max(80, semilla.normal(media: 150, desviacion: 12))
        } else if enEstres(tPulso) {
            pulsoMomento = max(50, semilla.normal(
                media: pulsoBase + deltaPulsoEstres + curvaDiaria(tPulso),
                desviacion: perfil.pulsoDiurno.desviacion))
        } else {
            pulsoMomento = max(45, semilla.normal(
                media: pulsoBase + curvaDiaria(tPulso),
                desviacion: perfil.pulsoDiurno.desviacion))
        }

        muestras.append(MuestraSalud(
            tipo: .pulso, inicio: tPulso, fin: finMuestra,
            contenido: .cantidad(pulsoMomento, unidad: "count/min"),
            fuente: fuente))

        tPulso = tPulso.addingTimeInterval(intervalo)
    }

    // === Series de latidos (RR) ===
    // Usar los pulsos ya generados para que las series sean coherentes
    let pulsosGenerados = muestras
        .filter { $0.tipo == .pulso }
        .sorted { $0.inicio < $1.inicio }

    for j in 0..<perfil.seriesLatidosPorDia {
        let fraccion = Double(j + 1) / Double(perfil.seriesLatidosPorDia + 1)
        let momento = inicioDia.addingTimeInterval(duracionDia * fraccion)
        if enHuecoDeCarga(momento) { continue }

        // Buscar el pulso más cercano ya generado
        let pulsoRef: Double
        if let cercano = pulsosGenerados
            .min(by: { abs($0.inicio.timeIntervalSince(momento))
                     < abs($1.inicio.timeIntervalSince(momento)) }),
           case .cantidad(let v, _) = cercano.contenido {
            pulsoRef = v
        } else {
            pulsoRef = perfil.pulsoDiurno.media
        }

        // ~60 s de latidos: generar intervalos RR coherentes con el pulso
        let rrMedio = 60_000.0 / max(40, pulsoRef) // ms
        var rrs: [Double] = []
        var acumulado = 0.0
        while acumulado < 60_000 { // 60 s en ms
            let rr = max(300, semilla.normal(media: rrMedio, desviacion: rrMedio * 0.05))
            rrs.append(rr)
            acumulado += rr
        }

        let duracionSerie = acumulado / 1000.0 // segundos
        muestras.append(MuestraSalud(
            tipo: .latidos,
            inicio: momento,
            fin: momento.addingTimeInterval(duracionSerie),
            contenido: .latidos(rr: rrs),
            fuente: fuente))
    }

    // === Pasos y energía por horas ===
    let pasosTotal = max(0, semilla.normal(media: perfil.pasosDia.media, desviacion: perfil.pasosDia.desviacion))
    let horasDia = max(1, duracionDia / 3600)
    var tHora = inicioDia
    var hora = 0
    let totalHoras = Int(ceil(horasDia))
    // Repartir pasos con más peso en la mañana y la tarde
    var pesosHora: [Double] = []
    for h in 0..<totalHoras {
        let frac = Double(h) / Double(max(1, totalHoras - 1))
        // Más actividad a media mañana y a media tarde
        let peso = 1.0 + 0.5 * sin(frac * Double.pi * 2)
        pesosHora.append(max(0.3, peso))
    }
    let sumaPesos = pesosHora.reduce(0, +)

    while tHora < finDia && hora < totalHoras {
        let finHora = min(tHora.addingTimeInterval(3600), finDia)

        if !enHuecoDeCarga(tHora) {
            let pesoNorm = pesosHora[hora] / sumaPesos
            let pasosHora = max(0, pasosTotal * pesoNorm + semilla.normal(media: 0, desviacion: 50))

            // Pasos extras si hay entreno en esta hora
            let pasosExtra: Double
            if let ei = entrenoInicio, let ef = entrenoFin,
               tHora < ef && finHora > ei {
                pasosExtra = semilla.normal(media: 2000, desviacion: 500)
            } else {
                pasosExtra = 0
            }

            muestras.append(MuestraSalud(
                tipo: .pasos, inicio: tHora, fin: finHora,
                contenido: .cantidad(max(0, pasosHora + pasosExtra), unidad: "count"),
                fuente: fuente))

            // Energía activa: ~0,04 kcal por paso
            let energiaActiva = (pasosHora + pasosExtra) * 0.04
            muestras.append(MuestraSalud(
                tipo: .energiaActiva, inicio: tHora, fin: finHora,
                contenido: .cantidad(max(0, energiaActiva), unidad: "kcal"),
                fuente: fuente))

            // Energía en reposo: ~1,1 kcal/min base
            let energiaReposo = semilla.normal(media: 66, desviacion: 3) // ~66 kcal/h
            muestras.append(MuestraSalud(
                tipo: .energiaReposo, inicio: tHora, fin: finHora,
                contenido: .cantidad(max(0, energiaReposo), unidad: "kcal"),
                fuente: fuente))
        }

        tHora = tHora.addingTimeInterval(3600)
        hora += 1
    }

    // === VO₂ máx. (esporádico: ~1 de cada 7 días con entreno) ===
    if dia.entreno && Double.random(in: 0..<1, using: &semilla) < 0.15 {
        let vo2 = max(20, semilla.normal(media: 45, desviacion: 5))
        let momento = entrenoFin ?? finDia
        muestras.append(MuestraSalud(
            tipo: .vo2max, inicio: momento, fin: momento,
            contenido: .cantidad(vo2, unidad: "mL/(kg·min)"),
            fuente: fuente))
    }

    // === Luz diurna ===
    // Entre 0 y ~90 min al día, más en vacaciones
    let minutosLuz = max(0, semilla.normal(media: 40, desviacion: 20))
    let momentoLuz = inicioDia.addingTimeInterval(duracionDia * 0.4)
    muestras.append(MuestraSalud(
        tipo: .luzDiurna, inicio: momentoLuz, fin: momentoLuz,
        contenido: .cantidad(minutosLuz, unidad: "min"),
        fuente: fuente))

    return muestras.sorted { $0.inicio < $1.inicio }
}
