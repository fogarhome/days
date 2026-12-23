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
            let horas = Int(valor)
            let minutos = Int((valor - Double(horas)) * 60)
            return "\(horas) h \(String(format: "%02d", minutos))"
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

    // MARK: - Sueño (c1.md, tareas 5-6)

    /// «7 h 10 dormido» para la tarjeta de Sueño en Resumen.
    static func horasDormido(_ minutos: Double) -> String {
        valorConUnidad(minutos / 60, metrica: .duracionSueno) + " dormido"
    }

    /// «Sueño, 76 de 100, bien. 7 h 10 dormido»
    static func etiquetaAccesibleSueno(puntuacion: Int, nivel: NivelRecuperacion, minutosDormido: Double) -> String {
        "Sueño, \(puntuacion) de 100, \(palabraNivel(nivel)). \(horasDormido(minutosDormido))"
    }

    // MARK: - Contribuyentes de Sueño (c1.md, tarea 6)

    static func nombreContribuyente(_ c: ContribuyenteSueno) -> String {
        switch c {
        case .tiempo:       "Tiempo dormido"
        case .profundo:     "Profundo"
        case .rem:          "REM"
        case .eficiencia:   "Eficiencia"
        case .continuidad:  "Continuidad"
        case .caidaPulso:   "Caída de pulso"
        }
    }

    static func iconoContribuyente(_ c: ContribuyenteSueno) -> String {
        switch c {
        case .tiempo:       Icono.sueno
        case .profundo:     Icono.profundo
        case .rem:          Icono.rem
        case .eficiencia:   Icono.eficiencia
        case .continuidad:  Icono.continuidad
        case .caidaPulso:   Icono.pulso
        }
    }

    /// Valor formateado: «7 h 10», «1 h 05 · 15 %», «93 %», «2 despertares», «12 %».
    /// `nil` si no hay dato (profundo/rem sin fases, caidaPulso sin pulso).
    static func valorContribuyente(_ c: ContribuyenteSueno, noche: NocheSueno) -> String? {
        switch c {
        case .tiempo:
            return valorConUnidad(noche.minutosDormido / 60, metrica: .duracionSueno)
        case .profundo:
            guard let min = noche.minutosProfundo else { return nil }
            let pct = noche.minutosDormido > 0 ? Int((min / noche.minutosDormido * 100).rounded()) : 0
            return "\(valorConUnidad(min / 60, metrica: .duracionSueno)) \u{00B7} \(pct) %"
        case .rem:
            guard let min = noche.minutosREM else { return nil }
            let pct = noche.minutosDormido > 0 ? Int((min / noche.minutosDormido * 100).rounded()) : 0
            return "\(valorConUnidad(min / 60, metrica: .duracionSueno)) \u{00B7} \(pct) %"
        case .eficiencia:
            let enCamaMin = noche.enCama.duration / 60
            let ef = enCamaMin > 0 ? noche.minutosDormido / enCamaMin * 100 : 0
            return "\(Int(ef.rounded())) %"
        case .continuidad:
            return noche.despertares == 1 ? "1 despertar" : "\(noche.despertares) despertares"
        case .caidaPulso:
            guard let pd = noche.pulsoDormido, let pv = noche.pulsoVigilia, pv > 0 else { return nil }
            let caida = (pv - pd) / pv * 100
            return "\(Int(caida.rounded())) %"
        }
    }

    /// «bien», «algo justo» o «corto» según la puntuación del contribuyente (0…100).
    static func estadoContribuyente(_ valor: Int) -> String {
        if valor >= 85 { return "bien" }
        if valor >= 60 { return "algo justo" }
        return "corto"
    }

    /// Texto para un contribuyente sin dato.
    static func sinDatoContribuyente(_ c: ContribuyenteSueno) -> String {
        switch c {
        case .profundo, .rem: "el reloj no da fases"
        case .caidaPulso:     "sin pulso esta noche"
        default:              "sin dato"
        }
    }

    // MARK: - Semana y horarios (c1.md, tarea 6)

    /// «entre 6 h 20 y 7 h 40 · parecido a tu referencia»
    static func textoSemana(_ semana: SemanaSueno) -> String {
        let min = valorConUnidad(semana.minimoHoras, metrica: .duracionSueno)
        let max = valorConUnidad(semana.maximoHoras, metrica: .duracionSueno)
        let comp: String
        switch semana.frente {
        case .parecido: comp = "parecido a tu referencia"
        case .menos:    comp = "menos que tu referencia"
        case .mas:      comp = "más que tu referencia"
        }
        return "entre \(min) y \(max) \u{00B7} \(comp)"
    }

    /// «muy regular · te acuestas hacia las 23:40»
    static func textoHorarios(_ reg: Regularidad, acostarse: Date, calendario: Calendar) -> String {
        let regTexto: String
        switch reg {
        case .muyRegular: regTexto = "muy regular"
        case .regular:    regTexto = "regular"
        case .variable:   regTexto = "variable"
        }
        let c = calendario.dateComponents([.hour, .minute], from: acostarse)
        let hora = "\(c.hour ?? 0):\(String(format: "%02d", c.minute ?? 0))"
        return "\(regTexto) \u{00B7} te acuestas hacia las \(hora)"
    }

    /// Resumen accesible para el hipnograma.
    static func resumenAccesibleHipnograma(_ noche: NocheSueno) -> String {
        let horas = valorConUnidad(noche.minutosDormido / 60, metrica: .duracionSueno)
        if noche.tieneFases {
            return "Hipnograma de la noche, \(horas) dormido, \(noche.despertares) despertares"
        }
        return "Hipnograma de la noche sin fases, \(horas) dormido"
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

    // MARK: - Sueño necesario (c4-c0.md, tarea 7)

    /// «Esta noche te vendría bien dormir unas 8 h 15»
    static func textoSuenoNecesario(_ horas: Double) -> String {
        "Esta noche te vendría bien dormir unas \(valorConUnidad(horas, metrica: .duracionSueno))"
    }

    // MARK: - Frase de hoy (c4-c0.md, tarea 6)

    /// Frase que encabeza el Resumen según la Recuperación, el Sueño y el estado.
    /// Determinista: mismos datos → misma frase.
    static func fraseHoy(nivel: NivelRecuperacion?, suenoCorto: Bool, estado: EstadoCuerpo) -> String {
        switch estado {
        case .enfermo:
            return suenoCorto ? "Cuídate, descansa y duerme más si puedes" : "Cuídate y descansa"
        case .lesionado:
            return suenoCorto ? "Recupérate a tu ritmo; dormir más ayuda" : "Recupérate a tu ritmo"
        case .descansando:
            return suenoCorto ? "Día de descanso, pero has dormido poco" : "Día de descanso"
        case .activo:
            break
        }
        guard let nivel else {
            return suenoCorto ? "Sin datos de Recuperación; has dormido poco" : "Sin datos de Recuperación todavía"
        }
        switch (nivel, suenoCorto) {
        case (.muyBien, false): return "Tu cuerpo responde muy bien"
        case (.muyBien, true):  return "Tu cuerpo responde muy bien, aunque has dormido poco"
        case (.bien, false):    return "Día normal, todo en orden"
        case (.bien, true):     return "Todo en orden, pero has dormido poco"
        case (.justo, false):   return "Hoy conviene tomárselo con calma"
        case (.justo, true):    return "Hoy conviene tomárselo con calma; has dormido poco"
        case (.suave, false):   return "Tu cuerpo pide un poco de calma hoy"
        case (.suave, true):    return "Tu cuerpo pide calma; has dormido poco"
        }
    }

    // MARK: - Estado (c4-c0.md, tarea 6)

    /// Texto de la píldora de estado: «Activo», «Enfermo hasta mañana», etc.
    static func textoEstadoPildora(_ estado: EstadoCuerpo, hasta: Date?, ahora: Date, calendario: Calendar) -> String {
        let nombre = nombreEstado(estado)
        guard let hasta else { return nombre }
        if ahora >= hasta { return nombreEstado(.activo) }
        let dias = calendario.dateComponents([.day], from: calendario.startOfDay(for: ahora), to: hasta).day ?? 0
        if dias <= 1 { return "\(nombre) hasta mañana" }
        // Fecha de fin, nunca una cuenta atrás (DESIGN.md §1.2).
        let c = calendario.dateComponents([.day, .month], from: hasta)
        let meses = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sept", "oct", "nov", "dic"]
        return "\(nombre) hasta el \(c.day ?? 1) \(meses[(c.month ?? 1) - 1])"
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

    /// Nombre legible de la duración.
    static func nombreDuracion(_ duracion: DuracionEstado) -> String {
        switch duracion {
        case .hastaManana: "Hasta mañana"
        case .sieteDias:   "7 días"
        case .catorceDias: "14 días"
        case .indefinido:  "Hasta que lo cambie"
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

    /// «Estrés y energía, energía 42, estrés 1,2 algo de estrés»
    static func etiquetaAccesibleEstresEnergia(energia: Int?, estres: Double?) -> String {
        var partes: [String] = ["Estrés y energía"]
        if let e = energia { partes.append("energía \(e)") }
        if let s = estres { partes.append("estrés \(formatearDecimal(s, decimales: 1)), \(palabraEstres(s))") }
        return partes.joined(separator: ", ")
    }

    // MARK: - Tarjetas de Resumen (c3.md, tarea 5)

    /// «Energía, 42 de 100»
    static func etiquetaAccesibleEnergiaTarjeta(ahora: Int) -> String {
        "Energía, \(ahora) de 100"
    }

    /// «Estrés, 1,2 algo de estrés. 180 min tranquilo, 90 min medio, 20 min alto»
    static func etiquetaAccesibleEstresTarjeta(estres: Double, minutosPorBanda: [Int]) -> String {
        "Estrés, \(formatearDecimal(estres, decimales: 1)), \(palabraEstres(estres)). \(resumenBandas(minutosPorBanda))"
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

    /// «Todo en orden» para la tarjeta Monitor de salud sin avisos.
    static let todoEnOrden = "Todo en orden"

    /// «Calibrando: VFC, Saturación»
    static func textoCalibrando(_ senales: [SenalRecuperacion]) -> String {
        "Calibrando: " + senales.map { nombreSenal($0) }.joined(separator: ", ")
    }

    /// «Sin dato hoy: Temperatura»
    static func textoSinDatoSenal(_ senales: [SenalRecuperacion]) -> String {
        "Sin dato hoy: " + senales.map { nombreSenal($0) }.joined(separator: ", ")
    }

    // MARK: - Privado

    private static func formatearDecimal(_ valor: Double, decimales: Int) -> String {
        String(format: "%.\(decimales)f", valor).replacingOccurrences(of: ".", with: ",")
    }
}

import DesignSystem
#endif
