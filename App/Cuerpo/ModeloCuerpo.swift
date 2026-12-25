#if !TIENDA
import AppCore
import Foundation
import HealthScores

/// Modelo de datos de Cuerpo › Resumen (k4-c2.md, tarea 7).
/// Carga los resúmenes del último año y calcula la Recuperación de hoy.
/// Inmutable: se construye fuera del hilo principal (k5.md, tarea 4).
final class ModeloCuerpo: Sendable {
    let hoy: Date
    let calendario: Calendar
    let resumenes: [ResumenDiario]
    let recuperacionHoy: Recuperacion
    let tendencia7: Direccion?
    let senales: [AporteRecuperacion]

    // Sueño (c1.md, tareas 5-6)
    let nocheSuenoHoy: NocheSueno?
    let puntuacionSuenoHoy: PuntuacionSueno?
    let semanaSuenoHoy: SemanaSueno?
    let regularidadHoy: Regularidad?

    // Esfuerzo (c4-c0.md, tarea 5)
    let esfuerzos90: [EsfuerzoDia]
    let esfuerzoHoy: EsfuerzoDia?
    let rangoHoy: RangoEsfuerzo?
    let bandaHoy: ClosedRange<Double>?
    let pasosHoy: Int?
    let energiaActivaHoy: Int?  // kcal

    // Estrés y energía (c3.md, tarea 4)
    let estresHoy: EstresDia?
    let energiaHoy: EnergiaDia?
    let estresSemana: [EstresDia]

    // Sueño necesario (c4-c0.md, tarea 7)
    let referenciaHorasSueno: Double

    // Resumen (c4-c0.md, tarea 6)
    let hayAvisoEnfermedad: Bool
    let resumen: DatosResumen

    init(fuente: any FuenteDeSalud, hoy: Date, calendario: Calendar) {
        self.hoy = hoy
        self.calendario = calendario

        let diaHoy = calendario.startOfDay(for: hoy)
        // 365 días que acaban hoy (el rango de 1 A de la gráfica).
        let desde = calendario.date(byAdding: .day, value: -364, to: diaHoy)!
        let res = resumenesDiarios(fuente, desde: desde, hasta: calendario.date(byAdding: .day, value: 1, to: diaHoy)!, calendario: calendario)
        self.resumenes = res

        let rec = recuperacion(dia: diaHoy, resumenes: res, calendario: calendario)
        self.recuperacionHoy = rec

        // Las seis señales, también en calibración y sin dato.
        let senalesHoy: [AporteRecuperacion]
        switch rec {
        case .lista(_, _, let aportes):
            senalesHoy = aportes
        case .calibrando, .sinDato:
            senalesHoy = ModeloCuerpo.lecturasSinPuntuacion(res: res, dia: diaHoy, calendario: calendario)
        }
        self.senales = senalesHoy
        self.hayAvisoEnfermedad = avisoPosibleEnfermedad(senales: senalesHoy)

        // Tendencia de 7 días del anillo: de la propia puntuación.
        let desde67 = calendario.date(byAdding: .day, value: -66, to: diaHoy)!
        let puntuaciones = puntuacionesDeRecuperacion(resumenes: res, desde: desde67, hasta: diaHoy, calendario: calendario)
        let excluidos = diasExcluidos(resumenes: res, calendario: calendario)
        self.tendencia7 = tendencia(puntuaciones, hasta: diaHoy, dias: 7, excluidos: excluidos, calendario: calendario)

        // Noches de los últimos 90 días, puntuación, semana y regularidad (c1.md, tareas 5-6).
        let desde90 = calendario.date(byAdding: .day, value: -89, to: diaHoy)!
        let manana = calendario.date(byAdding: .day, value: 1, to: diaHoy)!
        let noches = nochesSueno(fuente, desde: desde90, hasta: manana, calendario: calendario)
        let nocheHoy = noches.last { calendario.startOfDay(for: $0.dia) == diaHoy }
        self.nocheSuenoHoy = nocheHoy
        let ref = referenciaSueno(noches: noches, dia: diaHoy, calendario: calendario)
        self.referenciaHorasSueno = ref.horas
        if let nocheHoy {
            self.puntuacionSuenoHoy = puntuacionSueno(nocheHoy, referenciaHoras: ref.horas, referenciaProvisional: ref.provisional)
        } else {
            self.puntuacionSuenoHoy = nil
        }
        self.semanaSuenoHoy = semanaSueno(noches: noches, dia: diaHoy, referenciaHoras: ref.horas, calendario: calendario)
        self.regularidadHoy = regularidad(noches: noches, dia: diaHoy, calendario: calendario)

        // Esfuerzo: 90 días (c4-c0.md, tarea 5)
        let esfs = esfuerzosDia(fuente, desde: desde90, hasta: manana, calendario: calendario)
        self.esfuerzos90 = esfs
        self.esfuerzoHoy = esfs.last { calendario.startOfDay(for: $0.dia) == diaHoy }

        let nivelRec: NivelRecuperacion? = {
            if case .lista(let p, _, _) = rec { return nivel(puntuacion: p) }
            return nil
        }()
        self.rangoHoy = rangoEsfuerzo(esfuerzos: esfs, dia: diaHoy, nivelRecuperacion: nivelRec, calendario: calendario)
        self.bandaHoy = bandaEsfuerzo(esfuerzos: esfs, dia: diaHoy, calendario: calendario)

        // Estrés y energía (c3.md, tarea 4)
        self.estresHoy = estresDia(dia: diaHoy, fuente: fuente, calendario: calendario)
        self.energiaHoy = energiaDia(dia: diaHoy, hasta: hoy, fuente: fuente, calendario: calendario)
        let hace7 = calendario.date(byAdding: .day, value: -6, to: diaHoy)!
        self.estresSemana = estresesDia(desde: hace7, hasta: manana, fuente: fuente, calendario: calendario)

        // Pasos y energía activa de hoy
        if let p = res.last(where: { calendario.startOfDay(for: $0.dia) == diaHoy })?.valores[.pasos] {
            self.pasosHoy = Int(p.rounded())
        } else {
            self.pasosHoy = nil
        }
        let finDia = manana
        let kcal = fuente.muestras(.energiaActiva, desde: diaHoy, hasta: finDia)
            .compactMap { m -> Double? in
                guard case .cantidad(let v, _) = m.contenido else { return nil }
                return v
            }
            .reduce(0, +)
        self.energiaActivaHoy = kcal > 0 ? Int(kcal.rounded()) : nil

        self.resumen = DatosResumen(
            fuente: fuente, hoy: hoy, calendario: calendario, resumenes: res,
            recuperacionHoy: rec, recuperaciones: puntuaciones, noches: noches, referenciaSueno: ref,
            esfuerzos: esfs, rangoEsfuerzo: rangoHoy,
            estresHoy: estresHoy, energiaHoy: energiaHoy
        )
    }

    private static func lecturasSinPuntuacion(res: [ResumenDiario], dia: Date, calendario: Calendar) -> [AporteRecuperacion] {
        SenalRecuperacion.allCases.map { senal in
            let metrica = metricaParaSenal(senal, resumenes: res, dia: dia, calendario: calendario)
            let serie = serieDeMetrica(metrica, resumenes: res, calendario: calendario)
            let excl = diasExcluidos(resumenes: res, calendario: calendario)
            let lect = lectura(metrica, dia: dia, serie: serie, excluidos: excl, calendario: calendario)
            return AporteRecuperacion(senal: senal, metrica: metrica, lectura: lect, aporte: nil)
        }
    }

    /// Motivo por el que no hay Recuperación hoy (para «¿Por qué?» en sinDato).
    var motivoSinDatoHoy: MotivoSinDato? {
        guard case .sinDato = recuperacionHoy else { return nil }
        let diaHoy = calendario.startOfDay(for: hoy)
        // Usar la VFC como referencia
        return motivoSinDato(.sdnnSueno, dia: diaHoy, resumenes: resumenes, calendario: calendario)
    }

    /// Motivo por el que no hay datos de esfuerzo hoy (c4-c0.md, tarea 5).
    var motivoSinDatoEsfuerzo: MotivoSinDato? {
        guard esfuerzoHoy == nil else { return nil }
        let diaHoy = calendario.startOfDay(for: hoy)
        // Siempre hay motivo: el esfuerzo es del día (no de la noche) y no calibra.
        let resumenHoy = resumenes.first { calendario.startOfDay(for: $0.dia) == diaHoy }
        return (resumenHoy?.sinReloj ?? true) ? .sinReloj : .sinLecturas
    }

    /// Motivo por el que no hay datos de estrés y energía hoy (c3.md, tarea 4).
    var motivoSinDatoEstres: MotivoSinDato? {
        guard estresHoy == nil, energiaHoy == nil else { return nil }
        let diaHoy = calendario.startOfDay(for: hoy)
        let resumenHoy = resumenes.first { calendario.startOfDay(for: $0.dia) == diaHoy }
        return (resumenHoy?.sinReloj ?? true) ? .sinReloj : .sinLecturas
    }

    /// Motivo por el que no hay datos de sueño hoy (c1.md, tarea 6).
    var motivoSinDatoSueno: MotivoSinDato? {
        guard nocheSuenoHoy == nil else { return nil }
        let diaHoy = calendario.startOfDay(for: hoy)
        return motivoSinDato(.duracionSueno, dia: diaHoy, resumenes: resumenes, calendario: calendario)
    }

    /// Noches con dato de la señal que más tenga (para la línea de confianza).
    var nochesConDato: Int {
        let diaHoy = calendario.startOfDay(for: hoy)
        let excl = diasExcluidos(resumenes: resumenes, calendario: calendario)
        var maxDias = 0
        for metrica in [MetricaDiaria.rmssdSueno, .sdnnSueno, .pulsoReposoSueno] {
            let serie = serieDeMetrica(metrica, resumenes: resumenes, calendario: calendario)
            var cuenta = 0
            for offset in 1...60 {
                guard let fecha = calendario.date(byAdding: .day, value: -offset, to: diaHoy) else { continue }
                let inicio = calendario.startOfDay(for: fecha)
                if excl.contains(inicio) { continue }
                if serie[inicio] != nil { cuenta += 1 }
            }
            maxDias = max(maxDias, cuenta)
        }
        return maxDias
    }
}

// MARK: - Utilidades

func metricaParaSenal(_ senal: SenalRecuperacion, resumenes: [ResumenDiario], dia: Date, calendario: Calendar) -> MetricaDiaria {
    if senal == .vfc {
        // Preferir RMSSD si tiene lectura lista
        let serieRMSSD = serieDeMetrica(.rmssdSueno, resumenes: resumenes, calendario: calendario)
        let excl = diasExcluidos(resumenes: resumenes, calendario: calendario)
        let lectRMSSD = lectura(.rmssdSueno, dia: dia, serie: serieRMSSD, excluidos: excl, calendario: calendario)
        if case .lista = lectRMSSD { return .rmssdSueno }
        return .sdnnSueno
    }
    switch senal {
    case .vfc:          return .rmssdSueno
    case .pulsoReposo:  return .pulsoReposoSueno
    case .sueno:        return .duracionSueno
    case .respiracion:  return .respiracionSueno
    case .temperatura:  return .temperaturaMuneca
    case .saturacion:   return .spo2Sueno
    }
}

func serieDeMetrica(_ metrica: MetricaDiaria, resumenes: [ResumenDiario], calendario: Calendar) -> [Date: Double] {
    var serie: [Date: Double] = [:]
    for r in resumenes {
        if let v = r.valores[metrica] {
            serie[calendario.startOfDay(for: r.dia)] = v
        }
    }
    return serie
}

func diasExcluidos(resumenes: [ResumenDiario], calendario: Calendar) -> Set<Date> {
    var excl: Set<Date> = []
    for r in resumenes where r.sinReloj {
        excl.insert(calendario.startOfDay(for: r.dia))
    }
    return excl
}
#endif
