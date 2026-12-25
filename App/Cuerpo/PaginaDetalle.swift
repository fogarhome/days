#if !TIENDA
import DesignSystem
import SwiftUI

// Lo que comparten los detalles de Cuerpo (DESIGN.md §9).

/// El marco de un detalle: su humo, su título y de dónde salen los datos.
struct PaginaDetalle<Contenido: View>: View {
    let dato: DatoCuerpo
    let modelo: ModeloCuerpo
    let petalos: [FlorCuerpo.Petalo]
    @ViewBuilder let contenido: Contenido
    @Environment(\.procedenciaCuerpo) private var procedencia

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Espacio.seccion) { contenido }
                .padding(.horizontal, Espacio.margen)
                .padding(.vertical, Espacio.grupo)
                .background(alignment: .top) { HumoCuerpo(petalos: petalos, elegido: nil, solo: dato) }
        }
        .foregroundStyle(Color(DaysColor.tinta))
        .background(Color(DaysColor.fondoCuerpo))
        .scrollEdgeEffectStyle(.hard, for: .top)
        .navigationTitle(dato.nombre)
        .navigationSubtitle(TextosCuerpo.subtitulo(hoy: modelo.hoy, calendario: modelo.calendario, procedencia))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SeccionDetalle<Contenido: View>: View {
    private let titulo: String
    private let contenido: Contenido

    init(_ titulo: String, @ViewBuilder contenido: () -> Contenido) {
        self.titulo = titulo
        self.contenido = contenido()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Espacio.pastillaH) {
            Text(titulo).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
            contenido
        }
    }
}

/// La muestra gris de tu zona y lo que significa.
struct LeyendaZona: View {
    let texto: String

    var body: some View {
        HStack(spacing: Espacio.elementoEnGrupo) {
            RoundedRectangle(cornerRadius: Radio.asa)
                .fill(Color(DaysColor.zona))
                .frame(width: 20, height: 14)
                .accessibilityHidden(true)
            Text(texto)
        }
        .foregroundStyle(Color(DaysColor.tinta2))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Últimas dos semanas

/// Las dos últimas semanas, con un selector de qué mirar y una frase que lo resume.
struct TarjetaSemanas<Vista: Hashable & RawRepresentable<String>, Grafica: View>: View {
    let vistas: [Vista]
    @Binding var vista: Vista
    let frase: String
    let modelo: ModeloCuerpo
    @ViewBuilder let grafica: (Bool) -> Grafica
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        VStack(alignment: .leading, spacing: Espacio.pastillaH) {
            selector
            AlVerse { visible in grafica(visible) }
                .frame(height: Espacio.graficaCorta)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(vista.rawValue), últimas dos semanas")
                .accessibilityValue(frase)
            HStack {
                Text(TextosCuerpo.diaCorto(
                    modelo.calendario.date(byAdding: .day, value: -13, to: modelo.hoy)!, calendario: modelo.calendario
                ))
                Spacer()
                Text("Hoy")
            }
            .font(.footnote)
            .foregroundStyle(Color(DaysColor.tinta2))
            .accessibilityHidden(true)
            Text(frase).font(.subheadline).fixedSize(horizontal: false, vertical: true)
        }
        .padding(Espacio.margen)
        .tarjetaCristal()
        .sensoryFeedback(.selection, trigger: vista)
    }

    private var selector: some View {
        let forma = letra.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout(spacing: 2))
        return forma {
            ForEach(vistas, id: \.self) { v in
                Button { vista = v } label: {
                    Text(v.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity, minHeight: Espacio.toqueMinimo)
                        .elegible(v == vista, en: RoundedRectangle(cornerRadius: 18, style: .continuous), libre: .clear)
                        .contentShape(Rectangle())
                }
                .buttonStyle(EstiloPulsable())
                .accessibilityAddTraits(v == vista ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color(DaysColor.casilla), in: RoundedRectangle(cornerRadius: 21, style: .continuous))
        .animation(Movimiento.reducido, value: vista)
    }
}

/// Catorce días sobre tu zona, con el de hoy al final.
struct CurvaSemanas: View {
    private let dato: DatoCuerpo
    private let valores: [Double?]
    private let zona: ClosedRange<Double>?
    private let margen: Double
    private let visible: Bool

    init(_ dato: DatoCuerpo, _ valores: [Double?], zona: ClosedRange<Double>?, margen: Double, visible: Bool) {
        self.dato = dato
        self.valores = valores
        self.zona = zona
        self.margen = margen
        self.visible = visible
    }

    var body: some View {
        let vistos = valores.compactMap(\.self) + [zona?.lowerBound, zona?.upperBound].compactMap(\.self)
        CurvaSobreZona(
            puntos: valores.enumerated().map { .init(x: Double($0), y: $1) },
            franja: zona.map { z in (0..<14).map { .init(x: Double($0), zona: z) } } ?? [],
            dato: dato, x: -0.4...13.8, y: (vistos.min() ?? 0) - margen...(vistos.max() ?? 100) + margen,
            grosor: 3.5, liso: true, visible: visible
        )
    }
}
#endif
