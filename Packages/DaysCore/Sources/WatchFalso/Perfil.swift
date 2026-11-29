import Foundation

/// Media y desviación de un parámetro fisiológico.
public struct Rango: Codable, Sendable, Equatable {
    public var media: Double
    public var desviacion: Double

    public init(media: Double, desviacion: Double) {
        self.media = media
        self.desviacion = desviacion
    }
}

/// Cómo cambian las señales según el estado del cuerpo simulado.
public struct Efectos: Codable, Sendable, Equatable {
    /// Fracción que baja la VFC por cada hora de sueño perdida.
    public var vfcPorHoraDeSuenoPerdida: Double
    /// Latidos por minuto que sube el pulso en reposo por cada hora de sueño perdida.
    public var pulsoPorHoraDeSuenoPerdida: Double
    /// Fracción que baja la VFC estando enfermo.
    public var vfcEnfermo: Double
    /// Latidos por minuto que sube el pulso en reposo estando enfermo.
    public var pulsoEnfermo: Double
    /// °C que sube la temperatura de muñeca estando enfermo.
    public var temperaturaEnfermo: Double
    /// Respiraciones por minuto que sube estando enfermo.
    public var respiracionEnfermo: Double
    /// Fracción que baja la VFC con la carga de entreno alta.
    public var vfcPorCargaAlta: Double

    public init(
        vfcPorHoraDeSuenoPerdida: Double,
        pulsoPorHoraDeSuenoPerdida: Double,
        vfcEnfermo: Double,
        pulsoEnfermo: Double,
        temperaturaEnfermo: Double,
        respiracionEnfermo: Double,
        vfcPorCargaAlta: Double
    ) {
        self.vfcPorHoraDeSuenoPerdida = vfcPorHoraDeSuenoPerdida
        self.pulsoPorHoraDeSuenoPerdida = pulsoPorHoraDeSuenoPerdida
        self.vfcEnfermo = vfcEnfermo
        self.pulsoEnfermo = pulsoEnfermo
        self.temperaturaEnfermo = temperaturaEnfermo
        self.respiracionEnfermo = respiracionEnfermo
        self.vfcPorCargaAlta = vfcPorCargaAlta
    }
}

/// Parámetros que mueven el Watch falso. El genérico va en el repo; el real del usuario se calcula en local y nunca se versiona.
public struct PerfilFisiologico: Codable, Sendable, Equatable {
    public var pulsoReposoSueno: Rango
    public var rmssdSueno: Rango
    public var sdnnSueno: Rango
    /// Horas desde las 00:00; admite más de 24 (25 = la 1:00 del día siguiente).
    public var horaAcostarse: Rango
    /// Horas.
    public var duracionSueno: Rango
    public var fraccionProfundo: Rango
    public var fraccionREM: Rango
    public var respiracionSueno: Rango
    public var spo2Sueno: Rango
    public var pasosDia: Rango
    public var pulsoDiurno: Rango
    public var lecturasSDNNPorNoche: Int
    public var seriesLatidosPorDia: Int
    public var probNocheSinReloj: Double
    public var probEntrenoDia: Double
    public var efectos: Efectos

    public init(
        pulsoReposoSueno: Rango,
        rmssdSueno: Rango,
        sdnnSueno: Rango,
        horaAcostarse: Rango,
        duracionSueno: Rango,
        fraccionProfundo: Rango,
        fraccionREM: Rango,
        respiracionSueno: Rango,
        spo2Sueno: Rango,
        pasosDia: Rango,
        pulsoDiurno: Rango,
        lecturasSDNNPorNoche: Int,
        seriesLatidosPorDia: Int,
        probNocheSinReloj: Double,
        probEntrenoDia: Double,
        efectos: Efectos
    ) {
        self.pulsoReposoSueno = pulsoReposoSueno
        self.rmssdSueno = rmssdSueno
        self.sdnnSueno = sdnnSueno
        self.horaAcostarse = horaAcostarse
        self.duracionSueno = duracionSueno
        self.fraccionProfundo = fraccionProfundo
        self.fraccionREM = fraccionREM
        self.respiracionSueno = respiracionSueno
        self.spo2Sueno = spo2Sueno
        self.pasosDia = pasosDia
        self.pulsoDiurno = pulsoDiurno
        self.lecturasSDNNPorNoche = lecturasSDNNPorNoche
        self.seriesLatidosPorDia = seriesLatidosPorDia
        self.probNocheSinReloj = probNocheSinReloj
        self.probEntrenoDia = probEntrenoDia
        self.efectos = efectos
    }

    /// Adulto sano genérico, con valores típicos de la literatura. No es de nadie.
    public static let generico = PerfilFisiologico(
        pulsoReposoSueno: Rango(media: 55, desviacion: 4),
        rmssdSueno: Rango(media: 50, desviacion: 12),
        sdnnSueno: Rango(media: 65, desviacion: 15),
        horaAcostarse: Rango(media: 23.5, desviacion: 0.75),
        duracionSueno: Rango(media: 7.3, desviacion: 0.7),
        fraccionProfundo: Rango(media: 0.15, desviacion: 0.03),
        fraccionREM: Rango(media: 0.22, desviacion: 0.03),
        respiracionSueno: Rango(media: 14.5, desviacion: 1),
        spo2Sueno: Rango(media: 96.5, desviacion: 1),
        pasosDia: Rango(media: 8000, desviacion: 2500),
        pulsoDiurno: Rango(media: 72, desviacion: 6),
        lecturasSDNNPorNoche: 6,
        seriesLatidosPorDia: 4,
        probNocheSinReloj: 0.05,
        probEntrenoDia: 0.35,
        efectos: Efectos(
            vfcPorHoraDeSuenoPerdida: 0.05,
            pulsoPorHoraDeSuenoPerdida: 1.0,
            vfcEnfermo: 0.25,
            pulsoEnfermo: 7.5,
            temperaturaEnfermo: 0.55,
            respiracionEnfermo: 1.5,
            vfcPorCargaAlta: 0.1
        )
    )
}
