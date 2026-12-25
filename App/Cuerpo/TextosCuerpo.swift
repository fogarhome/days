#if !TIENDA
import Foundation
import HealthScores

/// Traduce los tipos de HealthScores a textos para la interfaz (k4-c2.md, tarea 7).
/// Español de España, sin lenguaje médico ni presión. Palabras prohibidas: «mal», «peor», «bajo», «alerta», «objetivo», «meta».
enum TextosCuerpo {

    // MARK: - De dónde salen los datos (k5.md, tarea 4)

    static let misDatos = "Mis datos de Salud"
    static let leyendoSalud = "Leyendo tus datos de Salud…"
    static let preparandoPrueba = "Preparando los datos de prueba…"
    static let sinDatosTitulo = "No encuentro datos"
    static let sinDatosTexto = "Revisa los permisos en Salud."
    static let reintentar = "Reintentar"
    static let usarPrueba = "Usar datos de prueba"

    static func procedencia(_ procedencia: ProcedenciaCuerpo) -> String {
        switch procedencia {
        case .salud: "Tus datos de Salud"
        case .prueba(let escenario): "Datos de prueba: \(escenario.titulo)"
        }
    }

    // MARK: - Nivel de Recuperación

    static func palabraNivel(_ nivel: NivelRecuperacion) -> String {
        switch nivel {
        case .muyBien: "Muy bien"
        case .bien:    "Bien"
        case .justo:   "Justo"
        case .suave:   "Hoy, suave"
        }
    }

    // MARK: - Señales

    static func nombreSenal(_ senal: SenalRecuperacion) -> String {
        switch senal {
        case .vfc:          "VFC"
        case .pulsoReposo:  "Pulso en reposo"
        case .sueno:        "Sueño"
        case .respiracion:  "Respiración"
        case .temperatura:  "Temperatura"
        case .saturacion:   "Saturación"
        }
    }

    static func iconoSenal(_ senal: SenalRecuperacion) -> String {
        switch senal {
        case .vfc:          DesignSystem.Icono.vfc
        case .pulsoReposo:  DesignSystem.Icono.pulso
        case .sueno:        DesignSystem.Icono.sueno
        case .respiracion:  DesignSystem.Icono.respiracion
        case .temperatura:  DesignSystem.Icono.temperatura
        case .saturacion:   DesignSystem.Icono.saturacion
        }
    }

    // MARK: - Unidades y formato

    static func unidadMetrica(_ metrica: MetricaDiaria) -> String {
        switch metrica {
        case .rmssdSueno, .sdnnSueno:    "ms"
        case .pulsoReposoSueno:          "lpm"
        case .duracionSueno:             ""    // se formatea aparte
        case .respiracionSueno:          "rpm"
        case .temperaturaMuneca:         "°C"
        case .spo2Sueno:                 "%"
        case .rmssdDiurna:               "ms"
        case .pasos:                     ""
        }
    }

    /// Formatea un valor con su unidad. Duración: «6 h 40». Temperatura: «+0,1 °C».
    static func valorConUnidad(_ valor: Double, metrica: MetricaDiaria) -> String {
        switch metrica {
        case .duracionSueno:
            let minutos = Int((valor * 60).rounded())
            return "\(minutos / 60) h \(String(format: "%02d", minutos % 60))"
        case .temperaturaMuneca:
            let signo = valor >= 0 ? "+" : ""
            return "\(signo)\(formatearDecimal(valor, decimales: 1)) °C"
        case .spo2Sueno:
            return "\(Int(valor.rounded())) %"
        case .pulsoReposoSueno:
            return "\(Int(valor.rounded())) lpm"
        case .rmssdSueno, .sdnnSueno, .rmssdDiurna:
            return "\(Int(valor.rounded())) ms"
        case .respiracionSueno:
            return "\(formatearDecimal(valor, decimales: 1)) rpm"
        case .pasos:
            return "\(Int(valor.rounded()))"
        }
    }

    /// Formatea el rango de calibración: «52 a 58 lpm».
    static func rangoConUnidad(_ rango: ClosedRange<Double>, metrica: MetricaDiaria) -> String {
        let inf = valorConUnidad(rango.lowerBound, metrica: metrica)
        let sup = valorConUnidad(rango.upperBound, metrica: metrica)
        // Para unidades que se repiten (lpm, ms, rpm) solo la del segundo
        let unidad = unidadMetrica(metrica)
        if !unidad.isEmpty, inf.hasSuffix(unidad), sup.hasSuffix(unidad) {
            let infSinUnidad = String(inf.dropLast(unidad.count)).trimmingCharacters(in: .whitespaces)
            return "\(infSinUnidad) a \(sup)"
        }
        return "\(inf) a \(sup)"
    }

    // MARK: - Estado

    /// «normal», «por encima», «por debajo», con coletilla de sentido cuando es favorable.
    static func textoEstado(_ estado: EstadoLectura, metrica: MetricaDiaria) -> String {
        let sentido = metrica.sentido
        switch estado {
        case .normal:
            return "normal"
        case .porEncima:
            switch sentido {
            case .masEsMejor:   return "por encima \u{00B7} suele ser buena señal"
            case .menosEsMejor: return "por encima"
            case .neutro:       return "por encima"
            }
        case .porDebajo:
            switch sentido {
            case .masEsMejor:   return "por debajo"
            case .menosEsMejor: return "por debajo \u{00B7} suele ser buena señal"
            case .neutro:       return "por debajo"
            }
        }
    }

    // MARK: - Confianza

    static func textoConfianza(_ confianza: Confianza, noches: Int) -> String {
        let nombre: String
        switch confianza {
        case .baja:  nombre = "baja"
        case .media: nombre = "media"
        case .alta:  nombre = "alta"
        }
        return "Confianza \(nombre) \u{00B7} \(noches) noches"
    }

    // MARK: - Tendencia

    static func textoDireccion(_ direccion: Direccion?) -> String {
        guard let direccion else { return "\u{2014}" }
        switch direccion {
        case .sube:          return "sube"
        case .baja:          return "baja"
        case .sinCambioClaro: return "sin cambio claro"
        }
    }

    // MARK: - Motivo sin dato

    static func textoMotivo(_ motivo: MotivoSinDato) -> String {
        switch motivo {
        case .sinReloj:
            return "Esa noche no llevabas el reloj"
        case .calibrando(let faltan):
            return "Faltan \(faltan) noches para tener tu normal"
        case .sinLecturas:
            return "El reloj no tomó esta medida"
        }
    }

    // MARK: - Sueño (DESIGN.md §9)

    /// «7 h 32», o «55 min» por debajo de una hora.
    static func duracion(minutos: Double) -> String {
        minutos.rounded() < 60 ? "\(Int(minutos.rounded())) min" : valorConUnidad(minutos / 60, metrica: .duracionSueno)
    }

    /// «23:41», a partir de los minutos desde la medianoche; negativos, los de la noche anterior.
    static func horaReloj(_ minutos: Double) -> String {
        let m = (Int(minutos.rounded()) % 1440 + 1440) % 1440
        return "\(m / 60):\(String(format: "%02d", m % 60))"
    }

    static func nombreFase(_ fase: CarrilHipnograma) -> String {
        switch fase {
        case .despierto: "Despierto"
        case .rem:       "REM"
        case .basico:    "Ligero"
        case .profundo:  "Profundo"
        }
    }

    /// Resumen accesible para el hipnograma.
    static func resumenAccesibleHipnograma(_ noche: NocheSueno) -> String {
        let despertares = noche.despertares == 1 ? "un despertar" : "\(noche.despertares) despertares"
        return "Tu noche\(noche.tieneFases ? "" : ", sin fases"): \(duracion(minutos: noche.minutosDormido)) dormido, \(despertares)"
    }

    /// «Hoy, 15 mar» y, siempre, si lo que se ve es real o de prueba.
    static func subtitulo(hoy: Date, calendario: Calendar, _ origen: ProcedenciaCuerpo?) -> String {
        var formato = Date.FormatStyle(locale: Locale(identifier: "es_ES"), calendar: calendario)
            .day().month(.abbreviated)
        formato.timeZone = calendario.timeZone
        let fecha = "Hoy, " + hoy.formatted(formato)
        return origen.map { "\(fecha) \u{00B7} \(procedencia($0))" } ?? fecha
    }

    // MARK: - Esfuerzo (c4-c0.md, tarea 5)

    /// Motivo de «sin dato» para una métrica del día (no de la noche).
    static func textoMotivoDia(_ motivo: MotivoSinDato) -> String {
        switch motivo {
        case .sinReloj: "Hoy no llevabas el reloj"
        case .calibrando, .sinLecturas: "Hoy no hay pulso fuera del sueño"
        }
    }

    /// Palabra del esfuerzo: «suave», «moderado», «alto» o «muy alto».
    static func palabraEsfuerzo(_ esfuerzo: Int) -> String {
        switch esfuerzo {
        case ..<30:  "suave"
        case ..<55:  "moderado"
        case ..<75:  "alto"
        default:     "muy alto"
        }
    }

    /// «Esfuerzo, 54 de 100, moderado»
    static func etiquetaAccesibleEsfuerzo(esfuerzo: Int) -> String {
        "Esfuerzo, \(esfuerzo) de 100, \(palabraEsfuerzo(esfuerzo))"
    }

    /// «activo 42 · pasivo 18»
    static func activoPasivo(activo: Int, pasivo: Int) -> String {
        "activo \(activo) \u{00B7} pasivo \(pasivo)"
    }

    /// «hoy te sienta bien entre 40 y 60 · estás dentro»
    static func textoRango(bajo: Int, alto: Int, posicion: PosicionRango) -> String {
        let pos: String
        switch posicion {
        case .dentro:    pos = "estás dentro"
        case .porDebajo: pos = "estás por debajo"
        case .porEncima: pos = "estás por encima"
        }
        return "hoy te sienta bien entre \(bajo) y \(alto) \u{00B7} \(pos)"
    }

    /// Resumen accesible de las zonas: «Zonas: 2 min en zona 1, 15 en zona 2…»
    static func resumenAccesibleZonas(_ minutos: [Int]) -> String {
        let partes = minutos.enumerated().map { "\($0.element) min en zona \($0.offset + 1)" }
        return "Zonas: " + partes.joined(separator: ", ")
    }

    /// Formatea la duración de un entreno: «45 min» o «1 h 15».
    static func duracionEntreno(inicio: Date, fin: Date) -> String {
        let minutos = Int(fin.timeIntervalSince(inicio) / 60)
        if minutos >= 60 {
            return "\(minutos / 60) h \(String(format: "%02d", minutos % 60))"
        }
        return "\(minutos) min"
    }

    /// Formatea el pulso medio: «142 lpm».
    static func pulsoMedio(_ bpm: Double) -> String {
        "\(Int(bpm.rounded())) lpm"
    }

    // MARK: - Tu zona (DESIGN.md §9)

    /// «dentro de tu zona», para detrás de «Sueño: 81 de 100,».
    static func enZona(_ posicion: PosicionRango?) -> String {
        switch posicion {
        case .dentro:    "dentro de tu zona"
        case .porDebajo: "por debajo de tu zona"
        case .porEncima: "por encima de tu zona"
        case nil:        "sin zona todavía"
        }
    }

    /// Versión corta para fichas y filas.
    static func enZonaCorto(_ posicion: PosicionRango?) -> String {
        switch posicion {
        case .dentro:    "En tu zona"
        case .porDebajo: "Por debajo"
        case .porEncima: "Por encima"
        case nil:        "Conociendo tu zona"
        }
    }

    /// Nombre corto de cada señal en su ficha.
    static func nombreFicha(_ senal: SenalRecuperacion) -> String {
        switch senal {
        case .vfc:          "Variabilidad"
        case .pulsoReposo:  "Pulso"
        case .sueno:        "En la cama" // la métrica cuenta el tramo entero, también lo despierto
        case .respiracion:  "Respiración"
        case .temperatura:  "Temperatura"
        case .saturacion:   "Oxígeno"
        }
    }

    // MARK: - Estado (c4-c0.md, tarea 6)

    /// Texto de la píldora de estado: «Activo», «Enfermo hasta mañana», etc.
    static func textoEstadoPildora(_ estado: EstadoCuerpo, hasta: Date?, ahora: Date, calendario: Calendar) -> String {
        let nombre = nombreEstado(estado)
        guard let hasta else { return nombre }
        if ahora >= hasta { return nombreEstado(.activo) }
        return "\(nombre) \(textoHasta(hasta, ahora: ahora, calendario: calendario))"
    }

    /// «hasta mañana» o «hasta el 22 mar»: fecha de fin, nunca una cuenta atrás (DESIGN.md §1.2).
    static func textoHasta(_ hasta: Date, ahora: Date, calendario: Calendar) -> String {
        let dias = calendario.dateComponents([.day], from: calendario.startOfDay(for: ahora), to: hasta).day ?? 0
        return dias <= 1 ? "hasta mañana" : "hasta el \(diaCorto(hasta, calendario: calendario))"
    }

    /// «22 mar»
    static func diaCorto(_ fecha: Date, calendario: Calendar) -> String {
        let c = calendario.dateComponents([.day, .month], from: fecha)
        let meses = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sept", "oct", "nov", "dic"]
        return "\(c.day ?? 1)\u{00A0}\(meses[(c.month ?? 1) - 1])"
    }

    /// Nombre legible del estado (primera mayúscula).
    static func nombreEstado(_ estado: EstadoCuerpo) -> String {
        switch estado {
        case .activo:      "Activo"
        case .enfermo:     "Enfermo"
        case .lesionado:   "Lesionado"
        case .descansando: "Descansando"
        }
    }

    static func iconoEstado(_ estado: EstadoCuerpo) -> String {
        switch estado {
        case .activo:      Icono.activo
        case .enfermo:     Icono.enfermo
        case .lesionado:   Icono.lesionado
        case .descansando: Icono.descansando
        }
    }

    /// Nombre de la duración, detrás de «Hasta».
    static func nombreDuracion(_ duracion: DuracionEstado) -> String {
        switch duracion {
        case .hastaManana: "Mañana"
        case .sieteDias:   "7 días"
        case .catorceDias: "14 días"
        case .indefinido:  "Sin fecha"
        }
    }

    // MARK: - Accesibilidad

    /// «Recuperación, 74 de 100, bien. En 7 días, sin cambio claro»
    static func etiquetaAccesibleAnillo(puntuacion: Int, nivel: NivelRecuperacion, tendencia7: Direccion?) -> String {
        var texto = "Recuperación, \(puntuacion) de 100, \(palabraNivel(nivel))"
        if let t = tendencia7 {
            texto += ". En 7 días, \(textoDireccion(t))"
        }
        return texto
    }

    // MARK: - Estrés y energía (c3.md, tarea 4)

    static let tituloEnergia = "Energía"
    static let de100 = "de 100"
    static let tituloEstresDia = "Estrés del día"
    static let tituloEstaSemana = "Esta semana"
    static let inicioProvisional = "sin Recuperación, inicio provisional"
    static let referenciaProvisional = "referencia provisional"
    static let sinDatosEstresEnergia = "Sin datos de estrés y energía"

    /// «tranquilo», «algo de estrés», «bastante estrés».
    static func palabraEstres(_ estres: Double) -> String {
        if estres < 1 { return "tranquilo" }
        if estres < 2 { return "algo de estrés" }
        return "bastante estrés"
    }

    /// «Has gastado 48 · has recargado 12 · empezaste en 72»
    static func resumenEnergia(gastado: Double, recargado: Double, inicio: Double) -> String {
        "Has gastado \(Int(gastado.rounded())) \u{00B7} has recargado \(Int(recargado.rounded())) \u{00B7} empezaste en \(Int(inicio.rounded()))"
    }

    /// «180 min tranquilo, 90 min medio, 20 min alto»
    static func resumenBandas(_ minutos: [Int]) -> String {
        guard minutos.count >= 3 else { return "" }
        return "\(minutos[0]) min tranquilo, \(minutos[1]) min medio, \(minutos[2]) min alto"
    }

    /// «Estrés y energía, energía 42, estrés 40, algo de estrés»
    static func etiquetaAccesibleEstresEnergia(energia: Int?, estres: Double?) -> String {
        var partes: [String] = ["Estrés y energía"]
        if let e = energia { partes.append("energía \(e)") }
        if let s = estres { partes.append("estrés \(Int(DatosResumen.estres100(s).rounded())), \(palabraEstres(s))") }
        return partes.joined(separator: ", ")
    }

    // MARK: - Explicación de Recuperación (c4-c0.md, tarea 8)

    /// «sube la nota», «baja la nota» o «apenas cuenta».
    static func palabraEfecto(_ efecto: EfectoNota) -> String {
        switch efecto {
        case .sube:   "sube la nota"
        case .baja:   "baja la nota"
        case .neutro: "apenas cuenta"
        }
    }

    /// «Hoy ninguna señal mueve la nota»
    static let todasNeutras = "Hoy ninguna señal mueve la nota"

    /// «No cuentan hoy: Saturación, Temperatura»
    static func noContribuyenHoy(_ senales: [SenalRecuperacion]) -> String {
        "No cuentan hoy: " + senales.map { nombreSenal($0) }.joined(separator: ", ")
    }

    // MARK: - Privado

    private static func formatearDecimal(_ valor: Double, decimales: Int) -> String {
        String(format: "%.\(decimales)f", valor).replacingOccurrences(of: ".", with: ",")
    }
}

import DesignSystem
#endif
