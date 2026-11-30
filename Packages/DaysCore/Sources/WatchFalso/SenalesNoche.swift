import Foundation
import AppCore

/// Genera las muestras de salud nocturnas de un día simulado.
///
/// Incluye fases del sueño (en cama, despierto, básico, profundo, REM),
/// pulso nocturno cada 5 min, lecturas de SDNN, una desviación de temperatura,
/// respiración, SpO₂ y pulso en reposo de Apple. Devuelve `[]` si el día no lleva reloj.
public func muestrasDeNoche(
    _ dia: DiaSimulado,
    perfil: PerfilFisiologico,
    semilla: inout Semilla
) -> [MuestraSalud] {
    guard dia.conReloj,
          let suenoHoras = dia.suenoHoras,
          let acostarse = dia.acostarse else {
        return []
    }

    let fuente = "WatchFalso"
    var muestras: [MuestraSalud] = []
    let despertar = acostarse.addingTimeInterval(suenoHoras * 3600)

    // --- Modificadores del estado ---
    let horasPerdidas = max(0, perfil.duracionSueno.media - suenoHoras)
    var deltaPulso = horasPerdidas * perfil.efectos.pulsoPorHoraDeSuenoPerdida
    var fraccionBajaVFC = horasPerdidas * perfil.efectos.vfcPorHoraDeSuenoPerdida
    var deltaTemp = 0.0
    var deltaResp = 0.0

    if dia.estado.enfermo {
        deltaPulso += perfil.efectos.pulsoEnfermo
        fraccionBajaVFC += perfil.efectos.vfcEnfermo
        deltaTemp += perfil.efectos.temperaturaEnfermo
        deltaResp += perfil.efectos.respiracionEnfermo
    }

    if dia.estado.cargaCronica > 0.05, dia.estado.cargaAguda > dia.estado.cargaCronica {
        fraccionBajaVFC += perfil.efectos.vfcPorCargaAlta
    }

    let pulsoBase = perfil.pulsoReposoSueno.media + deltaPulso
    let sdnnBase = perfil.sdnnSueno.media * max(0.2, 1.0 - fraccionBajaVFC)
    let respBase = perfil.respiracionSueno.media + deltaResp

    // === Fases del sueño ===

    // «En cama» cubre toda la noche
    muestras.append(MuestraSalud(
        tipo: .sueno, inicio: acostarse, fin: despertar,
        contenido: .faseSueno(.enCama), fuente: fuente))

    // Ciclos de ~90 min con fases básico → profundo → REM
    let numeroCiclos = max(1, Int(round(suenoHoras / 1.5)))
    let duracionCiclo = suenoHoras * 3600 / Double(numeroCiclos)
    var t = acostarse

    for i in 0..<numeroCiclos {
        let progreso = numeroCiclos > 1
            ? Double(i) / Double(numeroCiclos - 1)
            : 0.5

        let finCiclo: Date
        if i == numeroCiclos - 1 {
            finCiclo = despertar
        } else {
            finCiclo = acostarse.addingTimeInterval(Double(i + 1) * duracionCiclo)
        }

        var inicioCiclo = t

        // Despertares breves entre ciclos (no en el primero)
        if i > 0, Double.random(in: 0..<1, using: &semilla) < 0.3 {
            let durDespierto = max(30, min(300, semilla.normal(media: 120, desviacion: 60)))
            let finDespierto = min(inicioCiclo.addingTimeInterval(durDespierto), finCiclo)
            if finDespierto > inicioCiclo {
                muestras.append(MuestraSalud(
                    tipo: .sueno, inicio: inicioCiclo, fin: finDespierto,
                    contenido: .faseSueno(.despierto), fuente: fuente))
                inicioCiclo = finDespierto
            }
        }

        // Profundo disminuye a lo largo de la noche; REM aumenta
        let fracP = perfil.fraccionProfundo.media * max(0, 2.0 * (1 - progreso))
        let fracR = perfil.fraccionREM.media * (0.3 + 1.7 * progreso)
        let fracB = max(0.1, 1.0 - fracP - fracR)
        let totalFrac = fracP + fracR + fracB

        let durUtil = finCiclo.timeIntervalSince(inicioCiclo)
        let durBasico = durUtil * fracB / totalFrac
        let durProfundo = durUtil * fracP / totalFrac

        let finBasico = inicioCiclo.addingTimeInterval(durBasico)
        let finProfundo = finBasico.addingTimeInterval(durProfundo)

        // Básico
        if finBasico > inicioCiclo {
            muestras.append(MuestraSalud(
                tipo: .sueno, inicio: inicioCiclo, fin: finBasico,
                contenido: .faseSueno(.basico), fuente: fuente))
        }

        // Profundo (puede desaparecer en los últimos ciclos)
        if finProfundo > finBasico {
            muestras.append(MuestraSalud(
                tipo: .sueno, inicio: finBasico, fin: finProfundo,
                contenido: .faseSueno(.profundo), fuente: fuente))
        }

        // REM toma lo que queda hasta el fin del ciclo
        if finCiclo > finProfundo {
            muestras.append(MuestraSalud(
                tipo: .sueno, inicio: finProfundo, fin: finCiclo,
                contenido: .faseSueno(.rem), fuente: fuente))
        }

        t = finCiclo
    }

    // === Pulso nocturno cada 5 min ===
    var tPulso = acostarse
    while tPulso < despertar {
        let finMuestra = min(tPulso.addingTimeInterval(300), despertar)
        let valor = max(35, semilla.normal(media: pulsoBase, desviacion: perfil.pulsoReposoSueno.desviacion))
        muestras.append(MuestraSalud(
            tipo: .pulso, inicio: tPulso, fin: finMuestra,
            contenido: .cantidad(valor, unidad: "count/min"),
            fuente: fuente))
        tPulso = tPulso.addingTimeInterval(300)
    }

    // === VFC SDNN ===
    for j in 0..<perfil.lecturasSDNNPorNoche {
        let fraccion = Double(j + 1) / Double(perfil.lecturasSDNNPorNoche + 1)
        let momento = acostarse.addingTimeInterval(suenoHoras * 3600 * fraccion)
        let valor = max(10, semilla.normal(media: sdnnBase, desviacion: perfil.sdnnSueno.desviacion))
        muestras.append(MuestraSalud(
            tipo: .vfcSDNN, inicio: momento, fin: momento,
            contenido: .cantidad(valor, unidad: "ms"),
            fuente: fuente))
    }

    // === Temperatura de muñeca ===
    // Una desviación por noche respecto a la base personal (0 °C = normal)
    let desviacionTemp = semilla.normal(media: 0, desviacion: 0.3) + deltaTemp
    let momentoTemp = acostarse.addingTimeInterval(suenoHoras * 3600 * 0.5)
    muestras.append(MuestraSalud(
        tipo: .temperaturaMuneca, inicio: momentoTemp, fin: momentoTemp,
        contenido: .cantidad(desviacionTemp, unidad: "degC"),
        fuente: fuente))

    // === Respiración durante el sueño ===
    var tResp = acostarse
    let intervaloResp = 1800.0
    while tResp < despertar {
        let finResp = min(tResp.addingTimeInterval(intervaloResp), despertar)
        let valor = max(8, semilla.normal(media: respBase, desviacion: perfil.respiracionSueno.desviacion))
        muestras.append(MuestraSalud(
            tipo: .respiracion, inicio: tResp, fin: finResp,
            contenido: .cantidad(valor, unidad: "count/min"),
            fuente: fuente))
        tResp = tResp.addingTimeInterval(intervaloResp)
    }

    // === SpO₂ ===
    let numSpo2 = min(6, max(1, Int(semilla.normal(media: 3, desviacion: 1))))
    for j in 0..<numSpo2 {
        let fraccion = Double(j + 1) / Double(numSpo2 + 1)
        let momento = acostarse.addingTimeInterval(suenoHoras * 3600 * fraccion)
        let valor = min(100, max(85, semilla.normal(
            media: perfil.spo2Sueno.media, desviacion: perfil.spo2Sueno.desviacion)))
        muestras.append(MuestraSalud(
            tipo: .spo2, inicio: momento, fin: momento,
            contenido: .cantidad(valor, unidad: "%"),
            fuente: fuente))
    }

    // === Pulso en reposo de Apple ===
    let pulsoReposoAppleValor = max(35, semilla.normal(media: pulsoBase, desviacion: 2))
    muestras.append(MuestraSalud(
        tipo: .pulsoReposoApple, inicio: dia.fecha, fin: dia.fecha,
        contenido: .cantidad(pulsoReposoAppleValor, unidad: "count/min"),
        fuente: fuente))

    return muestras.sorted { $0.inicio < $1.inicio }
}
