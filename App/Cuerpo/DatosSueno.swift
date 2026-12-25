#if !TIENDA
import Foundation
import HealthScores

/// Tu última noche y las dos semanas anteriores, comparadas contigo (DESIGN.md §9).
/// Las horas del reloj van en minutos desde la medianoche del día en que te levantas: 23:41 es -19.
struct DatosSueno {
    /// Minutos.
    let dormido, enCama, profundo, ligero, rem: DatoConZona
    /// Tanto por ciento.
    let eficiencia, caidaPulso: DatoConZona
    let despertares, acostarse, levantarse: DatoConZona

    /// Los últimos 14 días, el de hoy al final. `nil` es un día sin dato.
    let minutos14, acostarse14, levantarse14: [Double?]

    init(noches: [NocheSueno], dia hoy: Date, calendario: Calendar) {
        let porDia = Dictionary(noches.map { (calendario.startOfDay(for: $0.dia), $0) }, uniquingKeysWith: { $1 })
        func noche(_ hace: Int) -> NocheSueno? { porDia[calendario.date(byAdding: .day, value: -hace, to: hoy)!] }

        // `ancho`: el mínimo de la zona, para que no salga sin grosor si siempre haces casi lo mismo.
        func dato(ancho: Double, conNegativos: Bool = false, _ valor: (NocheSueno) -> Double?) -> DatoConZona {
            var zona = zonaNormal((1...30).compactMap { noche($0).flatMap(valor) }, anchoMinimo: ancho)
            if !conNegativos { zona = zona.map { max(0, $0.lowerBound)...max(0, $0.upperBound) } }
            return DatoConZona(valor: noche(0).flatMap(valor), zona: zona)
        }
        func reloj(_ momento: Date, _ noche: NocheSueno) -> Double {
            let c = calendario.dateComponents([.hour, .minute], from: momento)
            let minutos = Double((c.hour ?? 0) * 60 + (c.minute ?? 0))
            return momento < noche.dia ? minutos - 1440 : minutos
        }
        let acuesta = { (n: NocheSueno) in reloj(n.enCama.start, n) }
        let levanta = { (n: NocheSueno) in reloj(n.enCama.end, n) }

        dormido = dato(ancho: 30) { $0.minutosDormido }
        enCama = dato(ancho: 30) { $0.enCama.duration / 60 }
        profundo = dato(ancho: 15) { $0.minutosProfundo }
        rem = dato(ancho: 15) { $0.minutosREM }
        ligero = dato(ancho: 30) { n in
            guard let p = n.minutosProfundo, let r = n.minutosREM else { return nil }
            return n.minutosDormido - p - r
        }
        eficiencia = dato(ancho: 4) { $0.enCama.duration > 0 ? min(100, $0.minutosDormido / ($0.enCama.duration / 60) * 100) : nil }
        caidaPulso = dato(ancho: 4, conNegativos: true) { n in
            guard let dormido = n.pulsoDormido, let despierto = n.pulsoVigilia, despierto > 0 else { return nil }
            return (despierto - dormido) / despierto * 100
        }
        despertares = dato(ancho: 1) { Double($0.despertares) }
        acostarse = dato(ancho: 30, conNegativos: true, acuesta)
        levantarse = dato(ancho: 30, conNegativos: true, levanta)

        let ultimas = (0..<14).reversed().map(noche)
        minutos14 = ultimas.map { $0?.minutosDormido }
        acostarse14 = ultimas.map { $0.map(acuesta) }
        levantarse14 = ultimas.map { $0.map(levanta) }
    }
}
#endif
