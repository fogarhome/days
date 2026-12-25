#if !TIENDA
import AppCore
import DesignSystem
import Foundation
import HealthScores

/// Lo que cuenta Fogar en Cuerpo: cómo estás, en uno o dos párrafos y sin mandar nada (DESIGN.md §9).
// shortcut: frases escritas aquí con tus datos; las escribirá la IA cuando exista el módulo del Gateway.
enum TextosFogar {
    /// Un trozo de texto, con el color de su dato si nombra uno.
    struct Trozo: Equatable {
        let texto: String
        var dato: DatoCuerpo?
        /// En negrita, para lo que se nombra y no es un dato de la flor.
        var fuerte = false
    }

    typealias Parrafo = [Trozo]

    /// `dormido`, en minutos.
    static func resumen(_ d: DatosResumen, recuperacion: Recuperacion, dormido: DatoConZona, estado: EstadoCuerpo) -> [Parrafo] {
        [noche(d, recuperacion, dormido), dia(d, estado)].filter { !$0.isEmpty }
    }

    // MARK: - Tu estado

    /// «Tu pulso y tu temperatura están por encima de tu zona. ¿Cómo te encuentras?»
    static func pregunta(_ senales: [SenalRecuperacion]) -> Parrafo {
        // La variabilidad es la única que avisa al bajar.
        let arriba = senales.filter { $0 != .vfc }
        let nombres = arriba.enumerated().flatMap { i, senal -> Parrafo in
            [.init(texto: i == 0 ? "Tu " : i == arriba.count - 1 ? " y tu " : ", tu "),
             .init(texto: TextosCuerpo.nombreFicha(senal).lowercased(), fuerte: true)]
        }
        var frase = nombres + [.init(texto: (arriba.count == 1 ? " está" : " están") + " por encima de tu zona")]
        if senales.contains(.vfc) {
            frase += [.init(texto: " y tu "), .init(texto: "variabilidad", fuerte: true), .init(texto: ", por debajo")]
        }
        return frase + [.init(texto: ". ¿Cómo te encuentras?")]
    }

    /// Lo que Fogar ha apuntado. `hasta` ya viene escrito: «hasta mañana».
    static func apuntado(_ estado: EstadoCuerpo, motivo: String?, hasta: String?) -> Parrafo {
        let hasta = hasta ?? "hasta que lo cambies"
        let inicio = motivo.map { "Apuntado: \($0). Cuentas como descansando \(hasta)." }
            ?? "Estás \(TextosCuerpo.nombreEstado(estado).lowercased()) \(hasta)."
        return [.init(texto: inicio + " Mientras tanto, no comparo tu esfuerzo con tu zona.")]
    }

    // MARK: - Tu sueño

    /// Solo dice lo que la noche cumple: sin fases no las nombra.
    static func sueno(_ noche: NocheSueno, zonaMinutos: ClosedRange<Double>?) -> [Parrafo] {
        let normal = switch DatoConZona(valor: noche.minutosDormido, zona: zonaMinutos).posicion {
        case .dentro:    ", lo normal en ti"
        case .porEncima: ", más de lo normal en ti"
        case .porDebajo: ", menos de lo normal en ti"
        case nil:        ""
        }
        // Los de menos de 5 minutos no cuentan como despertar, pero se ven en la gráfica.
        let breves = noche.tramos.contains { $0.fase == .despierto && $0.inicio > noche.acostarse && $0.fin < noche.despertar }
        let cortes = switch noche.despertares {
        case 0:  breves ? ", y casi del tirón." : ", y del tirón."
        case 1:  ", con un despertar."
        default: ", con \(noche.despertares) despertares."
        }
        let horas: Parrafo = [
            .init(texto: "Has dormido "),
            .init(texto: TextosCuerpo.duracion(minutos: noche.minutosDormido), dato: .sueno),
            .init(texto: normal + cortes),
        ]
        let profundo = Trozo(texto: "profundo", dato: .sueno), rem = Trozo(texto: "REM", dato: .sueno)
        let fases: Parrafo? = switch (
            (parteEnLaPrimeraMitad(.profundo, noche) ?? 0) >= 0.6, (parteEnLaPrimeraMitad(.rem, noche) ?? 1) <= 0.4
        ) {
        case (true, true):
            [.init(texto: "El sueño "), profundo, .init(texto: " llegó pronto y el "), rem, .init(texto: ", al final de la noche.")]
        case (true, false):  [.init(texto: "El sueño "), profundo, .init(texto: " llegó pronto.")]
        case (false, true):  [.init(texto: "El sueño "), rem, .init(texto: " llegó al final de la noche.")]
        case (false, false): nil
        }
        return [horas, fases].compactMap(\.self)
    }

    /// Qué parte de una fase cae en la primera mitad de la noche; `nil` si no la hubo.
    private static func parteEnLaPrimeraMitad(_ fase: FaseSueno, _ noche: NocheSueno) -> Double? {
        let mitad = noche.acostarse.addingTimeInterval(noche.despertar.timeIntervalSince(noche.acostarse) / 2)
        let tramos = noche.tramos.filter { $0.fase == fase }
        let total = tramos.map { $0.fin.timeIntervalSince($0.inicio) }.reduce(0, +)
        guard total > 0 else { return nil }
        return tramos.map { max(0, min($0.fin, mitad).timeIntervalSince($0.inicio)) }.reduce(0, +) / total
    }

    /// `midio`: «tu sueño» o «tu pulso».
    static func sinNoche(_ motivo: MotivoSinDato?, midio: String) -> [Parrafo] {
        let porque = motivo == .sinLecturas
            ? "Llevabas el reloj, pero no midió \(midio)."
            : "Suele pasar cuando el reloj se queda sin batería o no lo llevas puesto."
        return [
            [.init(texto: "No tengo datos de esta noche. " + porque)],
            [.init(texto: "Tu puntuación aparecerá aquí en cuanto haya una noche nueva.")],
        ]
    }

    // MARK: - Tu recuperación

    /// Las señales, de la que más mueve la puntuación a la que menos; al final, las que hoy no cuentan.
    static func porPeso(_ senales: [AporteRecuperacion], _ puntos: [SenalRecuperacion: Int]) -> [AporteRecuperacion] {
        let orden = senales.enumerated().sorted { a, b in
            let pa = puntos[a.element.senal].map(abs) ?? -1, pb = puntos[b.element.senal].map(abs) ?? -1
            return pa == pb ? a.offset < b.offset : pa > pb
        }
        return orden.map(\.element)
    }

    /// Dice qué la mueve hoy, sin recitar la cuenta que va debajo.
    static func recuperacion(_ hoy: Recuperacion, _ dato: DatoConZona, motivo: MotivoSinDato?) -> [Parrafo] {
        let tu = Trozo(texto: "recuperación", dato: .recuperacion)
        switch hoy {
        case .sinDato:
            return sinNoche(motivo, midio: "tu pulso")
        case .calibrando(let faltan):
            let noches = faltan == 1 ? "una noche" : "\(faltan) noches"
            return [
                [.init(texto: "Todavía estoy conociéndote: me faltan \(noches) para calcular tu "), tu, .init(texto: ".")],
                [.init(texto: "Mientras tanto, esto es lo que ha medido tu reloj.")],
            ]
        case .lista(_, _, let aportes):
            let inicio: Parrafo = switch dato.posicion {
            case .porEncima: [.init(texto: "Tu "), tu, .init(texto: " está por encima de lo normal en ti.")]
            case .porDebajo: [.init(texto: "Tu "), tu, .init(texto: " está por debajo de lo normal en ti.")]
            case .dentro:    [.init(texto: "Tu "), tu, .init(texto: " está en su sitio.")]
            case nil:        [.init(texto: "Ya puedo calcular tu "), tu, .init(texto: ", pero todavía no sé cuál es la normal en ti.")]
            }
            return [inicio, loQueMueve(aportes)]
        }
    }

    private static func loQueMueve(_ aportes: [AporteRecuperacion]) -> Parrafo {
        let puntos = puntosPorSenal(aportes: aportes)
        // Menos de 3 puntos no es noticia.
        let orden = porPeso(aportes, puntos).map(\.senal).filter { abs(puntos[$0] ?? 0) >= 3 }
        let suben = orden.filter { puntos[$0]! > 0 }, bajan = orden.filter { puntos[$0]! < 0 }
        func tu(_ senal: SenalRecuperacion) -> Parrafo {
            let nombre = senal == .sueno ? "tiempo en la cama" : TextosCuerpo.nombreFicha(senal).lowercased()
            return [.init(texto: "tu "), .init(texto: nombre, fuerte: true)]
        }
        func seguidas(_ senales: [SenalRecuperacion]) -> Parrafo {
            tu(senales[0]) + (senales.count > 1 ? [.init(texto: " y después ")] + tu(senales[1]) : [])
        }
        return switch (suben.first, bajan.first) {
        case (nil, nil):
            [.init(texto: "Ninguna señal la mueve mucho: están casi como siempre.")]
        case (_?, nil):
            [.init(texto: "Lo que más la sube es ")] + seguidas(suben) + [.init(texto: ".")]
        case (nil, _?):
            [.init(texto: "Lo que más la baja es ")] + seguidas(bajan) + [.init(texto: ".")]
        case (let sube?, let baja?):
            [.init(texto: "La sube ")] + tu(sube) + [.init(texto: " y la baja ")] + tu(baja) + [.init(texto: ".")]
        }
    }

    // MARK: - Tu resumen

    private static func noche(_ d: DatosResumen, _ recuperacion: Recuperacion, _ dormido: DatoConZona) -> Parrafo {
        guard let minutos = dormido.valor else {
            return [.init(texto: "No tengo datos de esta noche, así que no puedo decirte cómo has dormido ni cuánto te has recuperado.")]
        }
        let horas = Trozo(texto: TextosCuerpo.duracion(minutos: minutos), dato: .sueno)
        let inicio: Parrafo = switch dormido.posicion {
        case .porEncima: [.init(texto: "Has dormido más de lo habitual, "), horas]
        case .porDebajo: [.init(texto: "Has dormido menos de lo habitual, "), horas]
        case .dentro:    [.init(texto: "Has dormido como sueles, "), horas]
        case nil:        [.init(texto: "Has dormido "), horas]
        }
        let tu = Trozo(texto: "recuperación", dato: .recuperacion)
        if case .calibrando(let faltan) = recuperacion {
            let noches = faltan == 1 ? "una noche" : "\(faltan) noches"
            return inicio + [.init(texto: ". Todavía estoy conociéndote: me faltan \(noches) para calcular tu "), tu, .init(texto: ".")]
        }
        return switch d.recuperacion.posicion {
        case .porEncima: inicio + [.init(texto: ", y tu "), tu, .init(texto: " está por encima de lo normal en ti.")]
        case .porDebajo: inicio + [.init(texto: ", y tu "), tu, .init(texto: " está por debajo de lo normal en ti.")]
        case .dentro:    inicio + [.init(texto: ", y tu "), tu, .init(texto: " está en su sitio.")]
        case nil:
            d.recuperacion.valor == nil
                ? inicio + [.init(texto: ". Me falta parte de la noche para calcular tu "), tu, .init(texto: ".")]
                : inicio + [.init(texto: ".")]
        }
    }

    private static func dia(_ d: DatosResumen, _ estado: EstadoCuerpo) -> Parrafo {
        switch estado {
        case .enfermo:     return [.init(texto: "Has marcado que estás enfermo, así que hoy no miro tu esfuerzo.")]
        case .lesionado:   return [.init(texto: "Has marcado que estás lesionado, así que hoy no miro tu esfuerzo.")]
        case .descansando: return [.init(texto: "Has marcado que estás descansando, así que hoy no miro tu esfuerzo.")]
        case .activo:      break
        }
        let energia = Trozo(texto: "energía", dato: .energia), estres = Trozo(texto: "estrés", dato: .estres)
        var frase: Parrafo = switch d.energia.posicion {
        case .porEncima: [.init(texto: "Tienes más "), energia, .init(texto: " que otros días a esta hora")]
        case .porDebajo: [.init(texto: "Tienes menos "), energia, .init(texto: " que otros días a esta hora")]
        case .dentro:    [.init(texto: "Tu "), energia, .init(texto: " va como otros días a esta hora")]
        case nil:        []
        }
        let resto: Parrafo = switch d.estres.posicion {
        case .porEncima: [.init(texto: "el día está siendo de más "), estres, .init(texto: " de lo habitual")]
        case .porDebajo: [.init(texto: "el día está siendo de menos "), estres, .init(texto: " de lo habitual")]
        case .dentro:    [.init(texto: "el día lleva el "), estres, .init(texto: " de siempre")]
        case nil:        []
        }
        if frase.isEmpty {
            guard let primero = resto.first else { return [] }
            frase = [.init(texto: primero.texto.prefix(1).uppercased() + primero.texto.dropFirst())] + resto.dropFirst()
        } else if !resto.isEmpty {
            frase += [.init(texto: ", y ")] + resto
        }
        return frase + [.init(texto: ".")]
    }
}
#endif
