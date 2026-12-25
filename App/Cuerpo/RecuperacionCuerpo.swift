#if !TIENDA
import DesignSystem
import HealthScores
import SwiftUI

/// Cuerpo › Recuperación: el pétalo de cerca, qué la mueve hoy y tus dos últimas semanas (DESIGN.md §9).
struct RecuperacionCuerpo: View {
    let modelo: ModeloCuerpo
    let petalos: [FlorCuerpo.Petalo]

    var body: some View {
        PaginaDetalle(dato: .recuperacion, modelo: modelo, petalos: petalos) {
            cabecera
            TarjetaFogar(parrafos: TextosFogar.recuperacion(
                modelo.recuperacionHoy, modelo.resumen.recuperacion, motivo: modelo.motivoSinDatoHoy
            ))
            if modelo.recuperacionHoy != .sinDato {
                SeccionDetalle(puntuacion == nil ? "Tus señales de la noche" : "Qué la mueve hoy") {
                    TarjetaQueLaMueve(modelo: modelo, puntuacion: puntuacion)
                }
            }
            if !SemanasRecuperacion.vistas(modelo).isEmpty {
                SeccionDetalle("Últimas dos semanas") { SemanasRecuperacion(modelo: modelo) }
            }
        }
    }

    private var puntuacion: Int? {
        if case .lista(let p, _, _) = modelo.recuperacionHoy { p } else { nil }
    }

    private var cabecera: some View {
        VStack(spacing: Espacio.margen) {
            PetaloDeCerca(.recuperacion, petalos: petalos, sinCifra: esCalibrando ? "Aún\nno" : "Sin\ndatos")
            VStack(spacing: 4) {
                LeyendaZona(texto: TextosCuerpo.textoZona(modelo.resumen.recuperacion)).font(.subheadline.weight(.medium))
                if case .lista(_, .baja, _) = modelo.recuperacionHoy {
                    Text("Provisional: todavía conozco pocas noches tuyas").font(.footnote)
                }
            }
            .foregroundStyle(Color(DaysColor.tinta2))
            .frame(maxWidth: .infinity)
        }
    }

    private var esCalibrando: Bool {
        if case .calibrando = modelo.recuperacionHoy { true } else { false }
    }
}

// MARK: - Qué la mueve hoy

/// Una cuenta: con todo como siempre salen 70, y cada señal suma o resta hasta la cifra de hoy.
private struct TarjetaQueLaMueve: View {
    let modelo: ModeloCuerpo
    /// `nil` mientras te conoce: se ven las señales, sin cuenta.
    let puntuacion: Int?
    @Environment(\.dynamicTypeSize) private var letra
    @ScaledMetric(relativeTo: .subheadline) private var anchoIcono: CGFloat = 24
    @ScaledMetric(relativeTo: .headline) private var anchoPuntos: CGFloat = 38

    var body: some View {
        let puntos = puntuacion == nil ? [:] : puntosPorSenal(aportes: modelo.senales)
        // Con menos de 15 puntos la escala no crece: un punto suelto no debe parecer mucho.
        let tope = max(15, puntos.values.map(abs).max() ?? 0)
        VStack(spacing: 0) {
            if puntuacion != nil {
                extremo("Con todo como siempre", partidaRecuperacion, fuerte: false)
                raya
            }
            ForEach(TextosFogar.porPeso(modelo.senales, puntos), id: \.senal) { aporte in
                NavigationLink(value: DetalleCuerpo.metrica(aporte.metrica)) {
                    fila(aporte, puntos: puntos[aporte.senal], tope: tope)
                }
                .buttonStyle(EstiloPulsable())
            }
            if let puntuacion {
                raya
                extremo("Hoy", puntuacion, fuerte: true)
            }
        }
        .padding(.horizontal, Espacio.margen)
        .padding(.vertical, 6)
        .tarjetaCristal()
    }

    private var raya: some View {
        Rectangle().fill(Color(DaysColor.carril)).frame(height: Trazo.fino)
    }

    private func extremo(_ texto: String, _ cifra: Int, fuerte: Bool) -> some View {
        HStack {
            Text(texto).font(.subheadline.weight(fuerte ? .semibold : .regular))
            Spacer(minLength: 8)
            Text("\(cifra)").font(fuerte ? .title2.weight(.bold) : .headline).monospacedDigit()
        }
        .foregroundStyle(Color(fuerte ? DaysColor.tinta : DaysColor.tinta2))
        .padding(.trailing, letra > .xLarge ? 0 : 18) // en línea con los puntos, que llevan flecha detrás
        .padding(.vertical, 8)
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
    }

    private func fila(_ aporte: AporteRecuperacion, puntos: Int?, tope: Int) -> some View {
        let nombre = TextosCuerpo.nombreFicha(aporte.senal)
        let hoy = modelo.lecturaDeHoy(aporte)
        let valor = hoy.valor.map { TextosCuerpo.valorConUnidad($0, metrica: aporte.metrica) }
        let estado = hoy.valor == nil ? "Sin dato" : TextosCuerpo.enZonaCorto(hoy.posicion)
        // Con letra enorme el icono va encima: al lado, los nombres se parten.
        let forma = letra.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        let titulo = forma {
            Image(systemName: TextosCuerpo.iconoSenal(aporte.senal))
                .font(.subheadline)
                .foregroundStyle(Color(DaysColor.trazoRecuperacion))
                .frame(width: letra.isAccessibilitySize ? nil : anchoIcono)
            VStack(alignment: .leading, spacing: 2) {
                Text(nombre).font(.subheadline.weight(.semibold))
                Text([valor, estado].compactMap(\.self).joined(separator: " \u{00B7} "))
                    .font(.footnote)
                    .foregroundStyle(Color(DaysColor.tinta2))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        let balanza = AlVerse { visible in BalanzaPuntos(puntos: puntos ?? 0, tope: tope, visible: visible) }
        let cifra = Text(puntos.map(TextosCuerpo.puntos) ?? "\u{2014}")
            .font(.headline)
            .monospacedDigit()
            .foregroundStyle(Color((puntos ?? 0) == 0 ? DaysColor.tinta2 : DaysColor.tinta))
        let flecha = Image(systemName: Icono.abrir)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color(DaysColor.tinta2))
        return Group {
            if letra > .xLarge {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
                        titulo
                        if puntuacion != nil { cifra; balanza }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    flecha
                }
            } else {
                HStack(spacing: 8) {
                    titulo.frame(maxWidth: .infinity, alignment: .leading)
                    if puntuacion != nil {
                        balanza.frame(width: 84)
                        cifra.frame(width: anchoPuntos, alignment: .trailing)
                    }
                    flecha
                }
            }
        }
        .padding(.vertical, 8)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([
            nombre, valor, estado.lowercased(), puntuacion == nil ? nil : TextosCuerpo.puntosHablados(puntos),
        ].compactMap(\.self).joined(separator: ", "))
    }
}

// MARK: - Últimas dos semanas

private struct SemanasRecuperacion: View {
    let modelo: ModeloCuerpo
    @State private var vista: Vista

    enum Vista: String, CaseIterable {
        case puntos = "Puntos", variabilidad = "Variabilidad", pulso = "Pulso"
    }

    init(modelo: ModeloCuerpo) {
        self.modelo = modelo
        _vista = State(initialValue: Self.vistas(modelo).first ?? .puntos)
    }

    /// Mientras te conoce no hay puntos, pero sí señales.
    static func vistas(_ modelo: ModeloCuerpo) -> [Vista] {
        Vista.allCases.filter { valores($0, modelo).contains { $0 != nil } }
    }

    private static func valores(_ vista: Vista, _ modelo: ModeloCuerpo) -> [Double?] {
        guard let aporte = aporte(vista, modelo) else { return modelo.resumen.puntos14(.recuperacion) }
        return modelo.ultimos14(aporte.metrica)
    }

    private static func aporte(_ vista: Vista, _ modelo: ModeloCuerpo) -> AporteRecuperacion? {
        switch vista {
        case .puntos:       nil
        case .variabilidad: modelo.senales.first { $0.senal == .vfc }
        case .pulso:        modelo.senales.first { $0.senal == .pulsoReposo }
        }
    }

    var body: some View {
        TarjetaSemanas(vistas: Self.vistas(modelo), vista: $vista, frase: frase, modelo: modelo) { visible in
            CurvaSemanas(
                .recuperacion, Self.valores(vista, modelo), zona: zona, margen: vista == .puntos ? 6 : 4, visible: visible
            )
        }
    }

    private var zona: ClosedRange<Double>? {
        Self.aporte(vista, modelo).map { modelo.lecturaDeHoy($0).zona } ?? modelo.resumen.recuperacion.zona
    }

    private var frase: String {
        guard let zona else { return "Todavía no conozco tu zona." }
        if let aporte = Self.aporte(vista, modelo) {
            return "Sueles moverte entre \(TextosCuerpo.rangoConUnidad(zona, metrica: aporte.metrica, union: "y"))."
        }
        let tendencia = switch modelo.tendencia7 {
        case .sube: " En los últimos 7 días va a más."
        case .baja: " En los últimos 7 días va a menos."
        default:    ""
        }
        return "Sueles moverte entre \(Int(zona.lowerBound.rounded())) y \(Int(zona.upperBound.rounded()))." + tendencia
    }
}
#endif
