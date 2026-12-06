#if !TIENDA
import HealthScores

/// Traduce los tipos de HealthScores a textos para la interfaz (k4-c2.md, tarea 7).
/// Español de España, sin lenguaje médico ni presión. Palabras prohibidas: «mal», «peor», «bajo», «alerta», «objetivo», «meta».
enum TextosCuerpo {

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

    // MARK: - Sueño (c1.md, tarea 5)

    /// «7 h 10 dormido» para la tarjeta de Sueño en Resumen.
    static func horasDormido(_ minutos: Double) -> String {
        valorConUnidad(minutos / 60, metrica: .duracionSueno) + " dormido"
    }

    /// «Sueño, 76 de 100, bien. 7 h 10 dormido»
    static func etiquetaAccesibleSueno(puntuacion: Int, nivel: NivelRecuperacion, minutosDormido: Double) -> String {
        "Sueño, \(puntuacion) de 100, \(palabraNivel(nivel)). \(horasDormido(minutosDormido))"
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

    // MARK: - Privado

    private static func formatearDecimal(_ valor: Double, decimales: Int) -> String {
        String(format: "%.\(decimales)f", valor).replacingOccurrences(of: ".", with: ",")
    }
}

import DesignSystem
#endif
