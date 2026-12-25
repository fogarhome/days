#if !TIENDA
import AppCore
import DesignSystem
import Foundation
import HealthScores

/// Un dato y tu zona normal para ese dato.
struct DatoConZona: Equatable {
    let valor: Double?
    let zona: ClosedRange<Double>?

    var posicion: PosicionRango? {
        guard let valor, let zona else { return nil }
        return valor < zona.lowerBound ? .porDebajo : valor > zona.upperBound ? .porEncima : .dentro
    }

    static let vacio = DatoConZona(valor: nil, zona: nil)
}

/// Lo que enseña Cuerpo, con cada dato comparado contigo (DESIGN.md §9).
struct DatosResumen {
    let recuperacion, sueno, energia, estres: DatoConZona
    private(set) var esfuerzo: DatoConZona
    private(set) var comparaEsfuerzo = true

    let curvaEnergia, curvaEstres: [PuntoHora]
    let franjaEnergia, franjaEstres: [FranjaHora]

    let pasos, ejercicio, activa: DatoConZona

    /// Los últimos 14 días, el de hoy al final. `nil` es un día sin dato.
    private(set) var dosSemanas: [(dato: DatoCuerpo, valores: [Double?], zona: ClosedRange<Double>?)]

    subscript(dato: DatoCuerpo) -> DatoConZona {
        switch dato {
        case .recuperacion: recuperacion
        case .sueno: sueno
        case .energia: energia
        case .estres: estres
        case .esfuerzo: esfuerzo
        }
    }

    func puntos14(_ dato: DatoCuerpo) -> [Double?] {
        dosSemanas.first { $0.dato == dato }?.valores ?? []
    }

    /// Enfermo, lesionado o descansando, el esfuerzo se enseña sin compararlo.
    func sinCompararEsfuerzo() -> DatosResumen {
        var d = self
        d.comparaEsfuerzo = false
        d.esfuerzo = DatoConZona(valor: esfuerzo.valor, zona: nil)
        for i in d.dosSemanas.indices where d.dosSemanas[i].dato == .esfuerzo { d.dosSemanas[i].zona = nil }
        return d
    }

    /// Hora de 0 a 24 que marca el reloj, también los días de cambio de hora.
    static func hora(_ momento: Date, delDia dia: Date, calendario: Calendar) -> Double {
        guard calendario.isDate(momento, inSameDayAs: dia) else { return momento < dia ? 0 : 24 }
        let c = calendario.dateComponents([.hour, .minute], from: momento)
        return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
    }

    /// El estrés se calcula de 0 a 3 y se enseña de 0 a 100, como los demás datos.
    static func estres100(_ estres: Double) -> Double { estres / 3 * 100 }
}

extension DatosResumen {
    /// Días con los que se compara la curva de hoy.
    private static let diasDeCurva = 14
    /// Días con los que se comparan los totales del día.
    private static let diasDeZona = 30

    init(
        fuente: any FuenteDeSalud, hoy: Date, calendario: Calendar, resumenes: [ResumenDiario],
        recuperacionHoy: Recuperacion, recuperaciones: [Date: Double], noches: [NocheSueno],
        referenciaSueno ref: (horas: Double, provisional: Bool),
        esfuerzos: [EsfuerzoDia], rangoEsfuerzo: RangoEsfuerzo?,
        estreses: [EstresDia], energiaHoy energia: EnergiaDia?
    ) {
        let diaHoy = calendario.startOfDay(for: hoy)
        let estresPorDia = Dictionary(uniqueKeysWithValues: estreses.map { ($0.dia, $0) })
        let estresHoy = estresPorDia[diaHoy]
        func dia(_ hace: Int) -> Date { calendario.date(byAdding: .day, value: -hace, to: diaHoy)! }
        func anteriores(_ serie: [Date: Double]) -> [Double] { (1...Self.diasDeZona).compactMap { serie[dia($0)] } }
        func zona100(_ valores: [Double]) -> ClosedRange<Double>? {
            zonaNormal(valores, anchoMinimo: 10)?.clamped(to: 0...100)
        }
        func hora(_ momento: Date, _ inicio: Date) -> Double {
            Self.hora(momento, delDia: inicio, calendario: calendario)
        }

        // Recuperación y Sueño
        var recs = recuperaciones
        if case .lista(let p, _, _) = recuperacionHoy { recs[diaHoy] = Double(p) } else { recs[diaHoy] = nil }
        recuperacion = DatoConZona(valor: recs[diaHoy], zona: zona100(anteriores(recs)))

        var suenos: [Date: Double] = [:]
        for noche in noches {
            suenos[calendario.startOfDay(for: noche.dia)] = Double(
                puntuacionSueno(noche, referenciaHoras: ref.horas, referenciaProvisional: ref.provisional).puntuacion
            )
        }
        sueno = DatoConZona(valor: suenos[diaHoy], zona: zona100(anteriores(suenos)))

        // Sin Recuperación la energía sale de un inicio inventado: aquí no se enseña. Y antes de despertar aún no hay.
        let energiaHoy = energia.flatMap { $0.provisional || ($0.puntos.first?.momento ?? hoy) > hoy ? nil : $0 }

        // Energía y estrés: la curva de hoy y la de los días anteriores
        var diasEnergia: [[PuntoHora]] = [], diasEstres: [[PuntoHora]] = [], niveles: [Double] = []
        func curva(_ e: EnergiaDia) -> [PuntoHora] {
            e.puntos.map { PuntoHora(hora: hora($0.momento, e.dia), valor: $0.valor) }
        }
        func curva(_ e: EstresDia) -> [PuntoHora] {
            e.tramos.enumerated().compactMap { i, nivel in
                nivel.map {
                    PuntoHora(hora: hora(e.dia.addingTimeInterval(Double(i) * 900), e.dia), valor: Self.estres100($0))
                }
            }
        }
        for hace in 1...Self.diasDeCurva {
            let d = dia(hace), desde = calendario.date(byAdding: .day, value: -60, to: d)!
            let previos = resumenes.filter { $0.dia >= desde && $0.dia <= d }
            if let e = energiaDia(dia: d, hasta: dia(hace - 1), fuente: fuente, resumenes: previos,
                                  estres: estresPorDia[d], calendario: calendario),
               !e.provisional {
                diasEnergia.append(curva(e))
            }
            if let e = estresPorDia[d] {
                diasEstres.append(curva(e))
                niveles.append(Self.estres100(e.estres))
            }
        }
        let ahora = hora(hoy, diaHoy)
        curvaEnergia = energiaHoy.map(curva) ?? []
        // Los datos de prueba traen el día entero: la curva se para en este momento.
        curvaEstres = estresHoy.map { mediasPorHora(curva($0).filter { $0.hora <= ahora }) } ?? []
        franjaEnergia = franjaPorHora(dias: diasEnergia, anchoMinimo: 10)
        franjaEstres = franjaPorHora(dias: diasEstres, anchoMinimo: 10)

        // La energía baja a lo largo del día: se compara con la de esta misma hora.
        let cercana = franjaEnergia.min { abs($0.hora - ahora) < abs($1.hora - ahora) }
        self.energia = DatoConZona(
            valor: energiaHoy?.ahora,
            zona: cercana.flatMap { abs($0.hora - ahora) <= 1 ? $0.zona : nil }
        )
        estres = DatoConZona(
            valor: estresHoy.map { Self.estres100($0.estres) }, zona: zona100(niveles)
        )

        // Esfuerzo y movimiento
        var porDia: [Date: Double] = [:], minutos: [Date: Double] = [:]
        for e in esfuerzos {
            let d = calendario.startOfDay(for: e.dia)
            porDia[d] = Double(e.esfuerzo)
            minutos[d] = e.entrenos.map { $0.fin.timeIntervalSince($0.inicio) / 60 }.reduce(0, +)
        }
        esfuerzo = DatoConZona(
            valor: porDia[diaHoy], zona: rangoEsfuerzo.map { Double($0.bajo)...Double($0.alto) }
        )
        ejercicio = DatoConZona(valor: minutos[diaHoy], zona: zonaNormal(anteriores(minutos)))
        let serie = serieDeMetrica(.pasos, resumenes: resumenes, calendario: calendario)
        pasos = DatoConZona(valor: serie[diaHoy], zona: zonaNormal(anteriores(serie)))
        var kcal: [Date: Double] = [:]
        for m in fuente.muestras(.energiaActiva, desde: dia(Self.diasDeZona), hasta: dia(-1)) {
            guard case .cantidad(let v, _) = m.contenido else { continue }
            kcal[calendario.startOfDay(for: m.inicio), default: 0] += v
        }
        activa = DatoConZona(valor: kcal[diaHoy], zona: zonaNormal(anteriores(kcal)))

        // Últimas dos semanas
        func dosSemanas(_ serie: [Date: Double]) -> [Double?] { (0..<14).reversed().map { serie[dia($0)] } }
        let series: [(dato: DatoCuerpo, valores: [Double?], zona: ClosedRange<Double>?)] = [
            (.recuperacion, dosSemanas(recs), recuperacion.zona),
            (.sueno, dosSemanas(suenos), sueno.zona),
            (.esfuerzo, dosSemanas(porDia), esfuerzo.zona),
        ]
        self.dosSemanas = series.filter { serie in serie.valores.contains { $0 != nil } }
    }
}
#endif
