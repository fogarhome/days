#if !TIENDA
import DesignSystem
import HealthScores
import SwiftUI

// Las tarjetas de Cuerpo (DESIGN.md §9). Cada dato lleva la gráfica que le va:
// lo que cambia durante el día, curva; lo que se mide una vez, hilo; lo que se suma, carril.

/// Una cifra grande con su unidad pequeña al lado.
struct CifraConUnidad: View {
    let cifra: String
    var unidad = ""
    var estilo: Font = .title2

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(cifra)
                .font(estilo.weight(.bold))
                .monospacedDigit()
                .contentTransition(.numericText())
            if !unidad.isEmpty {
                Text(unidad).font(.footnote).foregroundStyle(Color(DaysColor.tinta2))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}

/// «En tu zona» se queda en segundo plano; estar fuera se lee un poco más. Sin colores de aviso.
private struct TextoZona: View {
    let texto: String
    let dentro: Bool

    var body: some View {
        Text(texto)
            .font(.footnote.weight(dentro ? .regular : .semibold))
            .foregroundStyle(Color(dentro ? DaysColor.tinta2 : DaysColor.tinta))
    }
}

// MARK: - Energía y estrés

struct TarjetaEnergiaEstres: View {
    let datos: DatosResumen

    var body: some View {
        NavigationLink(value: DetalleCuerpo.energiaEstres) {
            VStack(alignment: .leading, spacing: Espacio.grupo) {
                curva(.energia, datos.energia, datos.curvaEnergia, datos.franjaEnergia)
                curva(.estres, datos.estres, datos.curvaEstres, datos.franjaEstres)
                HStack {
                    ForEach([0, 6, 12, 18, 24], id: \.self) { h in
                        Text("\(h)")
                        if h < 24 { Spacer(minLength: 0) }
                    }
                }
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(Color(DaysColor.tinta2))
                .accessibilityHidden(true)
            }
            .padding(Espacio.margen)
            .tarjetaCristal()
        }
        .buttonStyle(EstiloPulsable())
    }

    /// Se ajusta a lo que hay, sin exagerar: siempre enseña al menos 50 de los 100 puntos.
    private func escala(_ puntos: [PuntoHora], _ franja: [FranjaHora]) -> ClosedRange<Double> {
        let valores = puntos.map(\.valor) + franja.flatMap { [$0.zona.lowerBound, $0.zona.upperBound] }
        let alto = min(104, max(50, (valores.max() ?? 100) + 8))
        return max(-4, min((valores.min() ?? 0) - 8, alto - 50))...alto
    }

    private func curva(_ dato: DatoCuerpo, _ hoy: DatoConZona, _ puntos: [PuntoHora], _ franja: [FranjaHora]) -> some View {
        // La energía parte de la Recuperación: sin ella puede faltar aunque lleves el reloj.
        let sinDatos = dato == .energia ? "todavía no puedo calcularla" : "sin datos de hoy"
        return VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
            HStack {
                Label { Text(dato.nombre) } icon: {
                    Image(systemName: dato.icono).foregroundStyle(Color(dato.trazo))
                }
                .font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
                CifraConUnidad(cifra: hoy.valor.map { "\(Int($0.rounded()))" } ?? "\u{2014}")
            }
            if puntos.isEmpty {
                Text(sinDatos.prefix(1).uppercased() + sinDatos.dropFirst())
                    .font(.footnote)
                    .foregroundStyle(Color(DaysColor.tinta2))
            } else {
                AlVerse { visible in
                    CurvaSobreZona(
                        puntos: puntos.map { .init(x: $0.hora, y: $0.valor) },
                        franja: franja.map { .init(x: $0.hora, zona: $0.zona) },
                        dato: dato, x: 0...24, y: escala(puntos, franja), visible: visible
                    )
                    .frame(height: Espacio.curvaDia)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hoy.valor.map {
            "\(dato.nombre): \(dato == .energia ? "ahora" : "hoy, de media,") \(Int($0.rounded())) de 100, \(TextosCuerpo.enZona(hoy.posicion))"
        } ?? "\(dato.nombre): \(sinDatos)")
    }
}

// MARK: - Señales de la noche

/// Fichas de dos en dos; con letra muy grande, en una columna.
struct RejillaFichas<Dato: Hashable, Ficha: View>: View {
    let datos: [Dato]
    @ViewBuilder let ficha: (Dato) -> Ficha
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let columnas = letra.isAccessibilitySize ? 1 : 2
        // Rejilla normal: una perezosa olvida las fichas al salir y volvería a animarlas.
        Grid(horizontalSpacing: 10, verticalSpacing: 10) {
            ForEach(Array(stride(from: 0, to: datos.count, by: columnas)), id: \.self) { i in
                GridRow {
                    ForEach(datos[i..<min(i + columnas, datos.count)], id: \.self, content: ficha)
                }
            }
        }
    }
}

/// Lo que se mide una vez por noche: la cifra, dónde cae y su hilo.
struct FichaHilo: View {
    let nombre: String
    let icono: String
    /// `nil` si esta noche no hay dato.
    let texto: String?
    let unidad: String
    let estado: String
    let valor: Double?
    let zona: ClosedRange<Double>?
    @ScaledMetric(relativeTo: .footnote) private var anchoIcono: CGFloat = 18

    var body: some View {
        let partes = partir(texto, unidad: unidad)
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 10) {
                Label(nombre, systemImage: icono)
                    .labelIconToTitleSpacing(Espacio.elementoEnGrupo)
                    .labelReservedIconWidth(anchoIcono)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color(DaysColor.tinta2))
                CifraConUnidad(cifra: partes.cifra, unidad: partes.unidad)
                TextoZona(texto: estado, dentro: estado == "En tu zona" || zona == nil)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            AlVerse { visible in HiloZona(valor: valor, zona: zona, visible: visible) }
        }
        .padding(14)
        .tarjetaCristal(radio: Radio.ficha)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([nombre, texto, estado.lowercased()].compactMap(\.self).joined(separator: ", "))
    }

    private func partir(_ texto: String?, unidad: String) -> (cifra: String, unidad: String) {
        guard let texto else { return ("\u{2014}", "") }
        guard !unidad.isEmpty, texto.hasSuffix(unidad) else { return (texto, "") }
        return (texto.dropLast(unidad.count).trimmingCharacters(in: .whitespaces), unidad)
    }
}

struct FichasNoche: View {
    let modelo: ModeloCuerpo

    private static let orden: [SenalRecuperacion] = [.pulsoReposo, .vfc, .respiracion, .saturacion, .temperatura, .sueno]

    var body: some View {
        RejillaFichas(datos: Self.orden) { senal in
            if let aporte = modelo.senales.first(where: { $0.senal == senal }) {
                NavigationLink(value: DetalleCuerpo.metrica(aporte.metrica)) { ficha(aporte) }
                    .buttonStyle(EstiloPulsable())
            }
        }
    }

    private func ficha(_ aporte: AporteRecuperacion) -> some View {
        // Mientras te conoce hay valor de hoy, pero todavía no hay zona.
        let hoy = modelo.resumenes.last?.valores[aporte.metrica]
        let (valor, zona, estado): (Double?, ClosedRange<Double>?, String) = switch aporte.lectura {
        case .lista(let v, _, let banda, let e, _):
            (v, banda, e == .normal ? "En tu zona" : e == .porEncima ? "Por encima" : "Por debajo")
        case .calibrando: (hoy, nil, TextosCuerpo.enZonaCorto(nil))
        // Con menos de dos noches antes, la lectura es `sinDato` aunque hoy sí haya valor.
        case .sinDato:    (hoy, nil, hoy == nil ? "Sin dato" : TextosCuerpo.enZonaCorto(nil))
        }
        return FichaHilo(
            nombre: TextosCuerpo.nombreFicha(aporte.senal), icono: TextosCuerpo.iconoSenal(aporte.senal),
            texto: valor.map { TextosCuerpo.valorConUnidad($0, metrica: aporte.metrica) },
            unidad: TextosCuerpo.unidadMetrica(aporte.metrica), estado: estado, valor: valor, zona: zona
        )
    }
}

// MARK: - Movimiento

struct TarjetaMovimiento: View {
    let datos: DatosResumen
    @Environment(\.dynamicTypeSize) private var letra
    @ScaledMetric(relativeTo: .subheadline) private var anchoIcono: CGFloat = 22

    var body: some View {
        NavigationLink(value: DetalleCuerpo.esfuerzo) {
            VStack(spacing: letra > .xLarge ? Espacio.grupo : 4) {
                fila("Pasos", Icono.pasosIcono, datos.pasos)
                fila("Ejercicio", Icono.ejercicio, datos.ejercicio, "min")
                fila("Activa", Icono.energia, datos.activa, "kcal")
            }
            .padding(.horizontal, Espacio.margen)
            .padding(.vertical, 10)
            .tarjetaCristal()
        }
        .buttonStyle(EstiloPulsable())
    }

    private func fila(_ nombre: String, _ icono: String, _ dato: DatoConZona, _ unidad: String = "") -> some View {
        let numero = dato.valor.map { Int($0.rounded()).formatted(.number.locale(Locale(identifier: "es_ES"))) }
        let cifra = CifraConUnidad(cifra: numero ?? "\u{2014}", unidad: numero == nil ? "" : unidad, estilo: .headline)
        let titulo = Label(nombre, systemImage: icono)
            .labelReservedIconWidth(anchoIcono)
            .font(.subheadline.weight(.semibold))
        let carril = AlVerse { visible in CarrilZona(valor: dato.valor ?? 0, zona: dato.zona, visible: visible) }
        return Group {
            if letra > .xLarge {
                VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) { titulo; cifra; carril }
            } else {
                HStack(spacing: 10) {
                    titulo.frame(width: 112, alignment: .leading)
                    carril
                    cifra.frame(width: 82, alignment: .trailing)
                }
            }
        }
        .frame(minHeight: Espacio.toqueMinimo)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(numero.map {
            "\(nombre): \($0) \(unidad), \(TextosCuerpo.enZona(dato.posicion))"
        } ?? "\(nombre): sin datos de hoy")
    }
}

// MARK: - Últimas dos semanas

struct TarjetaDosSemanas: View {
    let datos: DatosResumen
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        VStack(spacing: 0) {
            ForEach(datos.dosSemanas, id: \.dato) { serie in
                NavigationLink(value: DetalleCuerpo(serie.dato)) { fila(serie.dato, serie.valores, serie.zona) }
                    .buttonStyle(EstiloPulsable())
                if serie.dato != datos.dosSemanas.last?.dato {
                    Rectangle().fill(Color(DaysColor.carril)).frame(height: Trazo.fino)
                }
            }
        }
        .padding(.horizontal, Espacio.margen)
        .tarjetaCristal()
    }

    private func fila(_ dato: DatoCuerpo, _ valores: [Double?], _ zona: ClosedRange<Double>?) -> some View {
        let hoy = valores.last ?? nil
        let posicion = DatoConZona(valor: hoy, zona: zona).posicion
        let estado = hoy == nil ? "Hoy, sin dato"
            : dato == .esfuerzo && !datos.comparaEsfuerzo ? "Hoy sin comparar" : TextosCuerpo.enZonaCorto(posicion)
        let vistos = valores.compactMap(\.self) + [zona?.lowerBound, zona?.upperBound].compactMap(\.self)
        let escala = (vistos.min() ?? 0) - 6...(vistos.max() ?? 100) + 6
        let resumen = VStack(alignment: .leading, spacing: 4) {
            Label { Text(dato.nombre) } icon: {
                Image(systemName: dato.icono).foregroundStyle(Color(dato.trazo))
            }
            .labelIconToTitleSpacing(Espacio.elementoEnGrupo)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color(DaysColor.tinta2))
            CifraConUnidad(cifra: hoy.map { "\(Int($0.rounded()))" } ?? "\u{2014}")
            TextoZona(texto: estado, dentro: posicion == .dentro || posicion == nil)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        let curva = AlVerse { visible in
            CurvaSobreZona(
                puntos: valores.enumerated().map { .init(x: Double($0), y: $1) },
                franja: zona.map { z in (0..<14).map { CurvaSobreZona.Franja(x: Double($0), zona: z) } } ?? [],
                dato: dato, x: -0.4...13.8, y: escala, grosor: 3, visible: visible
            )
            .frame(height: Espacio.curvaSemanas)
        }
        return HStack(spacing: 10) {
            if letra > .xLarge {
                VStack(alignment: .leading, spacing: Espacio.pastillaH) { resumen; curva }
            } else {
                resumen
                curva.frame(width: 150)
            }
            Image(systemName: Icono.abrir)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color(DaysColor.tinta2))
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(dato.nombre), últimas dos semanas. "
                + (hoy.map { "Hoy \(Int($0.rounded())), \(estado.lowercased())" } ?? "Hoy, sin dato")
        )
    }
}

// MARK: - Fogar

/// El mensaje de Fogar, con su propia cara: noche, hueso y brasa.
struct TarjetaFogar<Acciones: View>: View {
    let subtitulo: String
    let parrafos: [TextosFogar.Parrafo]
    let acciones: Acciones
    @Environment(\.colorScheme) private var esquema

    init(
        subtitulo: String = "Tu resumen de hoy", parrafos: [TextosFogar.Parrafo],
        @ViewBuilder acciones: () -> Acciones = { EmptyView() }
    ) {
        self.subtitulo = subtitulo
        self.parrafos = parrafos
        self.acciones = acciones()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Espacio.margen) {
            VStack(alignment: .leading, spacing: Espacio.pastillaH) {
                HStack(spacing: 10) {
                    cara
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Fogar").font(.fogarFuerte)
                        Text(subtitulo).font(.footnote).foregroundStyle(Color(DaysColor.tinta2))
                    }
                }
                .unredacted() // mientras carga, solo se tapa lo que dirá
                ForEach(Array(parrafos.enumerated()), id: \.offset) { _, parrafo in
                    Text(conColor(parrafo))
                        .font(.fogar)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            acciones
        }
        .foregroundStyle(Color(DaysColor.fogarHueso))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Espacio.margen)
        .background { brasa }
        .tarjetaCristal(relleno: DaysColor.fogarTarjeta)
    }

    /// Las palabras que nombran un dato llevan su color y van en negrita: el color no va solo.
    private func conColor(_ parrafo: TextosFogar.Parrafo) -> AttributedString {
        parrafo.reduce(into: AttributedString()) { total, trozo in
            var a = AttributedString(trozo.texto)
            if trozo.dato != nil || trozo.fuerte { a.font = .fogarFuerte }
            if let dato = trozo.dato { a.foregroundColor = Color(dato.trazo) }
            total += a
        }
    }

    private var cara: some View {
        Circle()
            .fill(RadialGradient(
                stops: [
                    .init(color: Color(DaysColor.fogarBrasa), location: 0),
                    .init(color: Color(DaysColor.fogarAscua), location: 0.26),
                    .init(color: Color(DaysColor.fogarSombra), location: 0.52),
                    .init(color: Color(DaysColor.fogarNoche), location: 0.74),
                ],
                center: UnitPoint(x: 0.3, y: 1.05), startRadius: 0, endRadius: 46
            ))
            .overlay { LogoFogar().fill(Color(DaysColor.fogarTrazo)).padding(6) }
            .frame(width: 38, height: 38)
            .accessibilityHidden(true)
    }

    private var brasa: some View {
        EllipticalGradient(
            colors: [
                Color(DaysColor.fogarBrasa).opacity(esquema == .dark ? 0.40 : 0.30),
                Color(DaysColor.fogarAscua).opacity(esquema == .dark ? 0.22 : 0.10),
                Color(DaysColor.fogarAscua).opacity(0),
            ],
            center: UnitPoint(x: 0.88, y: -0.12), startRadiusFraction: 0, endRadiusFraction: 0.6
        )
        .clipShape(RoundedRectangle(cornerRadius: Radio.panel, style: .continuous))
    }
}
#endif
