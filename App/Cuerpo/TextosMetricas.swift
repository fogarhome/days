#if !TIENDA
import HealthScores

/// Textos fijos de «Qué es» para cada métrica (k4-c2.md, tarea 8).
/// Dos o tres frases, español de España, sin lenguaje médico ni consejos.
enum TextosMetricas {

    static func descripcion(_ metrica: MetricaDiaria) -> String {
        switch metrica {
        case .rmssdSueno:
            return "Es una medida de la variabilidad de tu frecuencia cardíaca mientras duermes, calculada a partir de los intervalos entre latidos. Una variabilidad más alta suele indicar que tu cuerpo se está recuperando bien."
        case .sdnnSueno:
            return "Es otra forma de medir la variabilidad de tu frecuencia cardíaca durante el sueño, basada en la dispersión de los intervalos entre latidos. Una variabilidad más alta suele indicar una buena recuperación."
        case .pulsoReposoSueno:
            return "Es la media de tu pulso mientras duermes. Suele ser más estable que el pulso de día, y un valor más cercano a tu normal indica que tu cuerpo descansa bien."
        case .duracionSueno:
            return "Es el tiempo total que has dormido esa noche. Dormir por debajo de tu normal habitual puede afectar a cómo te recuperas."
        case .respiracionSueno:
            return "Es el número de respiraciones por minuto mientras duermes. Suele mantenerse estable de una noche a otra; cambios notables pueden reflejar cómo está tu cuerpo ese día."
        case .temperaturaMuneca:
            return "Es la variación de la temperatura de tu muñeca respecto a tu normal. Pequeños cambios son habituales; desviaciones mayores pueden reflejar que algo ha cambiado en tu cuerpo."
        case .spo2Sueno:
            return "Es el porcentaje de oxígeno en sangre mientras duermes. Suele mantenerse estable por encima del 95 %. Variaciones pequeñas son normales."
        case .rmssdDiurna, .pasos:
            return ""
        }
    }

    /// Nombre largo de la métrica para el título del detalle.
    static func titulo(_ metrica: MetricaDiaria) -> String {
        switch metrica {
        case .rmssdSueno:          return "VFC (RMSSD)"
        case .sdnnSueno:           return "VFC (SDNN)"
        case .pulsoReposoSueno:    return "Pulso en reposo"
        case .duracionSueno:       return "Sueño"
        case .respiracionSueno:    return "Respiración"
        case .temperaturaMuneca:   return "Temperatura"
        case .spo2Sueno:           return "Saturación"
        case .rmssdDiurna:         return "VFC diurna"
        case .pasos:               return "Pasos"
        }
    }
}
#endif
