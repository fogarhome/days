import Foundation

/// Estado interno del cuerpo simulado en un día. Mueve todas las señales de salud.
public struct EstadoCuerpo: Sendable, Equatable {
    /// Nivel de cansancio acumulado (0 = descansado, 1 = muy cansado).
    public var cansancio: Double
    /// Media móvil exponencial de la carga de entreno (~7 días).
    public var cargaAguda: Double
    /// Media móvil exponencial de la carga de entreno (~42 días).
    public var cargaCronica: Double
    /// Indica si el cuerpo está enfermo este día.
    public var enfermo: Bool
    /// Nivel de estrés puntual del día (0 = sin estrés, 1 = máximo).
    public var estresDia: Double

    public init(
        cansancio: Double,
        cargaAguda: Double,
        cargaCronica: Double,
        enfermo: Bool,
        estresDia: Double
    ) {
        self.cansancio = cansancio
        self.cargaAguda = cargaAguda
        self.cargaCronica = cargaCronica
        self.enfermo = enfermo
        self.estresDia = estresDia
    }
}

/// Un día completo del cuerpo simulado: su fecha, estado y lo que ocurrió.
public struct DiaSimulado: Sendable {
    /// Inicio del día natural (startOfDay en el calendario dado).
    public let fecha: Date
    /// Estado interno del cuerpo este día.
    public let estado: EstadoCuerpo
    /// Horas de sueño de la noche que termina en este día; nil si no lleva reloj.
    public let suenoHoras: Double?
    /// Momento en que se acostó (noche anterior); nil si no lleva reloj.
    public let acostarse: Date?
    /// Si hubo un entreno durante el día.
    public let entreno: Bool
    /// Si lleva el reloj puesto.
    public let conReloj: Bool

    public init(
        fecha: Date,
        estado: EstadoCuerpo,
        suenoHoras: Double?,
        acostarse: Date?,
        entreno: Bool,
        conReloj: Bool
    ) {
        self.fecha = fecha
        self.estado = estado
        self.suenoHoras = suenoHoras
        self.acostarse = acostarse
        self.entreno = entreno
        self.conReloj = conReloj
    }
}

/// Simula un cuerpo día a día a partir de un perfil, una semilla y un escenario.
/// Determinista: la misma semilla produce los mismos días.
public struct CuerpoSimulado {
    private var perfil: PerfilFisiologico
    private var semilla: Semilla
    private let calendario: Calendar

    public init(perfil: PerfilFisiologico, semilla: UInt64, calendario: Calendar) {
        self.perfil = perfil
        self.semilla = Semilla(semilla)
        self.calendario = calendario
    }

    // MARK: - Simulación

    /// Genera un `DiaSimulado` por cada día natural del escenario.
    public mutating func simular(_ escenario: Escenario) -> [DiaSimulado] {
        // Expandir tramos a instrucciones por día
        let instrucciones = expandirTramos(escenario.tramos)

        var cargaAguda = 0.0
        var cargaCronica = 0.0
        var cansancio = 0.1
        var diasDesdeFinEnfermo = 100 // suficientemente grande para que no haya recuperación inicial

        var dias: [DiaSimulado] = []
        dias.reserveCapacity(instrucciones.count)
        var fechaActual = calendario.startOfDay(for: escenario.inicio)

        for tipo in instrucciones {
            let conReloj = !esTramoSinReloj(tipo)
            let esEnfermo = esTramoEnfermo(tipo)

            // Sueño
            let suenoHoras: Double?
            let acostarse: Date?
            if conReloj {
                let (horas, fechaCama) = generarSueno(tipo: tipo, diaDespertar: fechaActual)
                suenoHoras = horas
                acostarse = fechaCama
            } else {
                suenoHoras = nil
                acostarse = nil
            }

            // Entreno y carga
            let entreno = decidirEntreno(tipo: tipo)
            let cargaDia = cargaDelDia(tipo: tipo, entreno: entreno)

            // Actualizar EMAs
            let alphaAguda = 2.0 / 8.0
            let alphaCronica = 2.0 / 43.0
            cargaAguda = cargaAguda * (1 - alphaAguda) + cargaDia * alphaAguda
            cargaCronica = cargaCronica * (1 - alphaCronica) + cargaDia * alphaCronica

            // Cansancio
            let deficitSueno: Double
            if let horas = suenoHoras {
                deficitSueno = max(0, perfil.duracionSueno.media - horas) / perfil.duracionSueno.media
            } else {
                deficitSueno = 0
            }

            // Solo contar exceso de carga cuando hay historial suficiente
            let excesoCarga: Double
            if cargaCronica > 0.05 {
                excesoCarga = max(0, cargaAguda / cargaCronica - 1) * 0.15
            } else {
                excesoCarga = 0
            }

            var bumpEnfermedad = 0.0
            if esEnfermo {
                bumpEnfermedad = 0.3
                diasDesdeFinEnfermo = 0
            } else {
                if diasDesdeFinEnfermo < 2 {
                    // Recuperación gradual: 2 días tras la enfermedad
                    bumpEnfermedad = 0.15 * Double(2 - diasDesdeFinEnfermo) / 2.0
                }
                diasDesdeFinEnfermo += 1
            }

            // El cansancio decae un 20 % al día y se le suma lo nuevo
            cansancio = cansancio * 0.8 + excesoCarga + deficitSueno * 0.1 + bumpEnfermedad
            cansancio = min(1, max(0, cansancio))

            // Estrés del día
            let estres = generarEstres(tipo: tipo)

            let estado = EstadoCuerpo(
                cansancio: cansancio,
                cargaAguda: cargaAguda,
                cargaCronica: cargaCronica,
                enfermo: esEnfermo,
                estresDia: estres
            )

            dias.append(DiaSimulado(
                fecha: fechaActual,
                estado: estado,
                suenoHoras: suenoHoras,
                acostarse: acostarse,
                entreno: entreno,
                conReloj: conReloj
            ))

            // Avanzar al día siguiente con el calendario (respeta cambios de hora)
            guard let siguiente = calendario.date(byAdding: .day, value: 1, to: fechaActual) else { break }
            fechaActual = calendario.startOfDay(for: siguiente)
        }

        return dias
    }

    // MARK: - Expansión de tramos

    /// Tipo de día interno para la simulación.
    private enum TipoDia {
        case normal, pocoSueno, enfermo, entrenoFuerte, vacaciones, sinReloj
    }

    private func expandirTramos(_ tramos: [Tramo]) -> [TipoDia] {
        var resultado: [TipoDia] = []
        for tramo in tramos {
            let (tipo, dias) = tipoYDias(tramo)
            for _ in 0..<dias {
                resultado.append(tipo)
            }
        }
        return resultado
    }

    private func tipoYDias(_ tramo: Tramo) -> (TipoDia, Int) {
        switch tramo {
        case .normal(let d): (.normal, d)
        case .pocoSueno(let d): (.pocoSueno, d)
        case .enfermo(let d): (.enfermo, d)
        case .entrenoFuerte(let d): (.entrenoFuerte, d)
        case .vacaciones(let d): (.vacaciones, d)
        case .sinReloj(let d): (.sinReloj, d)
        }
    }

    private func esTramoSinReloj(_ tipo: TipoDia) -> Bool { tipo == .sinReloj }
    private func esTramoEnfermo(_ tipo: TipoDia) -> Bool { tipo == .enfermo }

    // MARK: - Generación de sueño

    private mutating func generarSueno(tipo: TipoDia, diaDespertar: Date) -> (horas: Double, acostarse: Date) {
        let mediaHoras: Double
        let mediaHoraAcostarse: Double

        switch tipo {
        case .pocoSueno:
            mediaHoras = perfil.duracionSueno.media - 2.5
            mediaHoraAcostarse = perfil.horaAcostarse.media + 2
        case .enfermo:
            mediaHoras = perfil.duracionSueno.media + 1
            mediaHoraAcostarse = perfil.horaAcostarse.media - 1
        case .vacaciones:
            mediaHoras = perfil.duracionSueno.media + 1
            mediaHoraAcostarse = perfil.horaAcostarse.media + 0.5
        default:
            mediaHoras = perfil.duracionSueno.media
            mediaHoraAcostarse = perfil.horaAcostarse.media
        }

        let horas = max(3, semilla.normal(media: mediaHoras, desviacion: perfil.duracionSueno.desviacion * 0.5))
        let hora = semilla.normal(media: mediaHoraAcostarse, desviacion: perfil.horaAcostarse.desviacion)
        let fechaCama = fechaAcostarse(diaDespertar: diaDespertar, horaAcostarse: hora)

        return (horas, fechaCama)
    }

    /// Calcula la fecha de acostarse. `horaAcostarse` son horas desde las 00:00 del día anterior al de despertar.
    private func fechaAcostarse(diaDespertar: Date, horaAcostarse: Double) -> Date {
        guard let diaAnterior = calendario.date(byAdding: .day, value: -1, to: diaDespertar) else {
            return diaDespertar
        }
        let inicio = calendario.startOfDay(for: diaAnterior)
        let horas = Int(horaAcostarse)
        let minutos = Int((horaAcostarse - Double(horas)) * 60)
        let componentes = DateComponents(hour: horas, minute: minutos)
        return calendario.date(byAdding: componentes, to: inicio) ?? diaDespertar
    }

    // MARK: - Entreno y carga

    private mutating func decidirEntreno(tipo: TipoDia) -> Bool {
        let prob: Double
        switch tipo {
        case .enfermo, .sinReloj: return false
        case .entrenoFuerte: prob = 0.85
        case .vacaciones: prob = 0.15
        case .pocoSueno: prob = perfil.probEntrenoDia * 0.5
        case .normal: prob = perfil.probEntrenoDia
        }
        return Double.random(in: 0..<1, using: &semilla) < prob
    }

    private mutating func cargaDelDia(tipo: TipoDia, entreno: Bool) -> Double {
        switch tipo {
        case .enfermo, .sinReloj:
            return 0
        case .entrenoFuerte:
            return entreno ? max(0.1, semilla.normal(media: 0.8, desviacion: 0.1)) : 0.1
        case .vacaciones:
            return entreno ? max(0, semilla.normal(media: 0.3, desviacion: 0.1)) : 0.05
        case .pocoSueno:
            return entreno ? max(0, semilla.normal(media: 0.5, desviacion: 0.1)) : 0
        case .normal:
            return entreno ? max(0, semilla.normal(media: 0.5, desviacion: 0.15)) : 0.05
        }
    }

    // MARK: - Estrés

    private mutating func generarEstres(tipo: TipoDia) -> Double {
        let base: Double
        switch tipo {
        case .vacaciones: base = 0.1
        case .enfermo: base = 0.15
        case .pocoSueno: base = 0.4
        case .entrenoFuerte: base = 0.25
        case .sinReloj: base = 0.2
        case .normal: base = 0.2
        }
        let ruido = Double.random(in: 0..<1, using: &semilla) * 0.2
        return min(1, max(0, base + ruido))
    }
}
