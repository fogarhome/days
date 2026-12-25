#if !TIENDA
import DesignSystem
import HealthScores

/// Lo que cuenta Fogar en Cuerpo: cómo estás, en uno o dos párrafos y sin mandar nada (DESIGN.md §9).
// shortcut: frases escritas aquí con tus datos; las escribirá la IA cuando exista el módulo del Gateway.
enum TextosFogar {
    /// Un trozo de texto, con el color de su dato si nombra uno.
    struct Trozo: Equatable {
        let texto: String
        var dato: DatoCuerpo?
    }

    typealias Parrafo = [Trozo]

    static func resumen(_ d: DatosResumen, recuperacion: Recuperacion, horasDormido: Double?, estado: EstadoCuerpo) -> [Parrafo] {
        [noche(d, recuperacion, horasDormido), dia(d, estado)].filter { !$0.isEmpty }
    }

    private static func noche(_ d: DatosResumen, _ recuperacion: Recuperacion, _ dormido: Double?) -> Parrafo {
        guard let dormido else {
            return [.init(texto: "No tengo datos de esta noche, así que no puedo decirte cómo has dormido ni cuánto te has recuperado.")]
        }
        let horas = Trozo(texto: TextosCuerpo.valorConUnidad(dormido, metrica: .duracionSueno), dato: .sueno)
        let inicio: Parrafo = switch d.sueno.posicion {
        case .porEncima: [.init(texto: "Has dormido mejor de lo habitual, "), horas]
        case .porDebajo: [.init(texto: "Has dormido algo por debajo de lo habitual, "), horas]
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
        let energia = Trozo(texto: "energía", dato: .energia), calma = Trozo(texto: "calma", dato: .calma)
        var frase: Parrafo = switch d.energia.posicion {
        case .porEncima: [.init(texto: "Tienes más "), energia, .init(texto: " que otros días a esta hora")]
        case .porDebajo: [.init(texto: "Tienes menos "), energia, .init(texto: " que otros días a esta hora")]
        case .dentro:    [.init(texto: "Tu "), energia, .init(texto: " va como otros días a esta hora")]
        case nil:        []
        }
        let resto: Parrafo = switch d.calma.posicion {
        case .porEncima: [.init(texto: "el día está siendo de más "), calma, .init(texto: " de lo habitual")]
        case .porDebajo: [.init(texto: "el día está siendo de menos "), calma, .init(texto: " de lo habitual")]
        case .dentro:    [.init(texto: "el día lleva la "), calma, .init(texto: " de siempre")]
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
