import SwiftUI

/// La flor de Cuerpo: un pétalo y un tramo de anillo por dato, sobre tu zona normal (DESIGN.md §9).
/// Con letra grande, los nombres pasan a una lista debajo.
public struct FlorCuerpo: View {
    public struct Petalo: Identifiable, Equatable, Sendable {
        public let dato: DatoCuerpo
        /// De 0 a 100; `nil` si hoy no hay dato.
        public let valor: Double?
        public let zona: ClosedRange<Double>?
        /// «dentro de tu zona», «sin dato»…
        public let estado: String
        public var id: DatoCuerpo { dato }

        public init(dato: DatoCuerpo, valor: Double?, zona: ClosedRange<Double>?, estado: String) {
            self.dato = dato
            self.valor = valor
            self.zona = zona
            self.estado = estado
        }

        var potencia: Double { valor.map { dato.potencia($0, zona: zona) } ?? 0 }
        var cifra: String { valor.map { "\(Int($0.rounded()))" } ?? "\u{2014}" }
        var etiqueta: String {
            valor == nil ? "\(dato.nombre): sin dato" : "\(dato.nombre): \(cifra) de 100, \(estado)"
        }
    }

    private let petalos: [Petalo]
    @Binding private var elegido: DatoCuerpo?
    @State private var abierta = false
    @Environment(\.cuerpoEnMovimiento) private var enMovimiento
    @Environment(\.accessibilityReduceMotion) private var reducir
    @Environment(\.dynamicTypeSize) private var letra
    @Environment(\.redactionReasons) private var tapado

    public init(petalos: [Petalo], elegido: Binding<DatoCuerpo?>) {
        self.petalos = petalos
        _elegido = elegido
    }

    private var enLista: Bool { letra > .xLarge }
    private var visible: Bool { abierta || !enMovimiento || reducir }

    public var body: some View {
        VStack(spacing: Espacio.grupo) {
            GeometryReader { geo in
                let centro = CGPoint(x: geo.size.width / 2, y: enLista ? geo.size.height / 2 : Flor.centroY)
                figura
                    .frame(width: Flor.lado, height: Flor.lado)
                    .position(centro)
                if !enLista {
                    let escala = min(1, geo.size.width / Flor.ancho)
                    ForEach(Array(petalos.enumerated()), id: \.element.id) { i, petalo in
                        boton(petalo) { etiquetaCorta(petalo) }
                            .position(x: centro.x + Flor.etiquetas[i].x * escala, y: centro.y + Flor.etiquetas[i].y)
                    }
                }
            }
            .frame(height: enLista ? Flor.lado : Flor.alto)
            .padding(.top, enLista ? Espacio.seccion : 0) // el subtítulo crece y se echa encima
            if enLista {
                VStack(spacing: 0) {
                    ForEach(petalos) { petalo in boton(petalo) { fila(petalo) } }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: elegido)
        .onAppear { abierta = true }
    }

    // MARK: - Figura

    private var figura: some View {
        ZStack {
            ForEach(Array(petalos.enumerated()), id: \.element.id) { i, petalo in
                HuecoZona(zona: petalo.zona)
                    .fill(Color(DaysColor.zona), style: FillStyle(eoFill: true))
                    .opacity(0.32 * atenuacion(petalo))
                    .rotationEffect(.degrees(Double(i) * 72))
            }
            petalosDeLuz.compositingGroup()
            ForEach(Array(petalos.enumerated()), id: \.element.id) { i, petalo in
                TramoAnillo(petalo: petalo, visible: visible)
                    .opacity(atenuacion(petalo))
                    .rotationEffect(.degrees(Double(i) * 72 - 30))
                    .animation(muelle(i), value: visible)
                    .animation(muelle(0), value: petalo.valor)
            }
        }
        .animation(Movimiento.reducido, value: elegido)
        .contentShape(Circle())
        .onTapGesture { punto in
            guard let i = Flor.indice(en: punto) else { return elegido = nil }
            alternar(petalos[i].dato)
        }
        .accessibilityHidden(true) // las etiquetas ya dicen cada dato y son botones
    }

    private var petalosDeLuz: some View {
        ZStack {
            ForEach(Array(petalos.enumerated()), id: \.element.id) { i, petalo in
                if let valor = petalo.valor {
                    PetaloDeLuz(tono: petalo.dato.tono(petalo.potencia), potencia: petalo.potencia,
                                largo: visible ? Flor.largo(valor) : 0)
                        .opacity(atenuacion(petalo))
                        .rotationEffect(.degrees(Double(i) * 72))
                        .animation(muelle(i), value: visible)
                        .animation(muelle(0), value: valor)
                }
            }
        }
    }

    /// Los pétalos se abren uno detrás de otro.
    private func muelle(_ i: Int) -> Animation? {
        enMovimiento && !reducir ? Movimiento.abrirFlor.delay(Double(i) * Movimiento.escalon) : nil
    }

    private func atenuacion(_ petalo: Petalo) -> Double {
        elegido == nil || elegido == petalo.dato ? 1 : 0.3
    }

    // MARK: - Etiquetas

    private func alternar(_ dato: DatoCuerpo) {
        elegido = elegido == dato ? nil : dato
    }

    private func boton(_ petalo: Petalo, @ViewBuilder etiqueta: () -> some View) -> some View {
        Button { alternar(petalo.dato) } label: { etiqueta().contentShape(Rectangle()) }
            .buttonStyle(EstiloPulsable())
            .opacity(elegido == nil || elegido == petalo.dato ? 1 : 0.86)
            .accessibilityLabel(petalo.etiqueta)
            .accessibilityAddTraits(elegido == petalo.dato ? .isSelected : [])
    }

    private func icono(_ petalo: Petalo) -> some View {
        Image(systemName: petalo.dato.icono)
            .foregroundStyle(Color(petalo.valor == nil ? DaysColor.tinta2 : petalo.dato.trazo))
    }

    private func cifra(_ petalo: Petalo) -> some View {
        Text(tapado.isEmpty ? petalo.cifra : "00") // al cargar, una barra del ancho de una cifra
            .font(.title.weight(.bold))
            .monospacedDigit()
            .contentTransition(.numericText())
    }

    private func etiquetaCorta(_ petalo: Petalo) -> some View {
        VStack(spacing: 2) {
            cifra(petalo)
            HStack(spacing: 4) {
                icono(petalo)
                Text(petalo.dato.nombre)
            }
            .font(.footnote.weight(.semibold))
            .unredacted()
        }
        .fixedSize()
        .foregroundStyle(Color(DaysColor.tinta))
        .frame(minWidth: Espacio.toqueMinimo, minHeight: Espacio.toqueMinimo)
        .background {
            // Aparta el humo de detrás del texto.
            Ellipse()
                .fill(EllipticalGradient(
                    colors: [Color(DaysColor.fondoCuerpo).opacity(0.85), Color(DaysColor.fondoCuerpo).opacity(0)]
                ))
                .padding(.horizontal, -Espacio.grupo)
                .padding(.vertical, -14)
        }
    }

    private func fila(_ petalo: Petalo) -> some View {
        let nombre = Text(petalo.dato.nombre).fontWeight(.semibold).unredacted()
        let estado = Text(petalo.estado.prefix(1).uppercased() + petalo.estado.dropFirst())
            .font(.footnote)
            .foregroundStyle(Color(DaysColor.tinta2))
        return Group {
            if letra.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    nombre
                    HStack { icono(petalo); cifra(petalo) }
                    estado
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: Espacio.pastillaH) {
                    icono(petalo).frame(width: Espacio.grupo)
                    VStack(alignment: .leading, spacing: 2) { nombre; estado }
                    Spacer(minLength: 0)
                    cifra(petalo)
                }
            }
        }
        .foregroundStyle(Color(DaysColor.tinta))
        .multilineTextAlignment(.leading)
        .padding(.vertical, Espacio.elementoEnGrupo)
        .frame(minHeight: Espacio.toqueMinimo)
    }
}

/// Geometría de la flor, en puntos.
enum Flor {
    static let lado: CGFloat = 254
    static let ancho: CGFloat = 370
    static let alto: CGFloat = 352
    static let centroY: CGFloat = 188
    static let radio: CGFloat = 113
    static let etiquetas = [
        CGPoint(x: 0, y: -155), CGPoint(x: 152, y: -86), CGPoint(x: 108, y: 127),
        CGPoint(x: -108, y: 127), CGPoint(x: -147, y: -88),
    ]

    static func largo(_ valor: Double) -> CGFloat { 12 + 0.86 * min(100, max(0, valor)) }

    /// Pétalo tocado, o `nil` fuera del anillo.
    static func indice(en punto: CGPoint) -> Int? {
        let x = punto.x - lado / 2, y = punto.y - lado / 2
        guard hypot(x, y) <= lado / 2 else { return nil }
        let grados = atan2(x, -y) * 180 / .pi
        return Int(((grados + 360 + 36) / 72).rounded(.down)) % 5
    }

    /// Elipse que nace en el centro y sube.
    static func elipse(largo: CGFloat, en rect: CGRect) -> CGRect {
        CGRect(x: rect.midX - 0.34 * largo, y: rect.midY - largo, width: 0.68 * largo, height: largo)
    }
}

private struct FormaPetalo: Shape {
    var largo: CGFloat
    var animatableData: CGFloat {
        get { largo }
        set { largo = newValue }
    }

    func path(in rect: CGRect) -> Path { Path(ellipseIn: Flor.elipse(largo: max(0, largo), en: rect)) }
}

/// Lo que ocuparía el pétalo entre el principio y el final de tu zona.
private struct HuecoZona: Shape {
    let zona: ClosedRange<Double>?
    var escala: CGFloat = 1

    func path(in rect: CGRect) -> Path {
        guard let zona else { return Path() }
        var t = Path(ellipseIn: Flor.elipse(largo: escala * Flor.largo(zona.upperBound), en: rect))
        t.addEllipse(in: Flor.elipse(largo: escala * Flor.largo(zona.lowerBound), en: rect))
        return t
    }
}

private struct PetaloDeLuz: View {
    let tono: Token
    let potencia: Double
    let largo: CGFloat
    var lado = Flor.lado
    @Environment(\.colorScheme) private var esquema

    var body: some View {
        let color = Color(tono)
        FormaPetalo(largo: largo)
            .fill(LinearGradient(
                stops: [
                    .init(color: color.opacity(0.10 + 0.12 * potencia), location: 0),
                    .init(color: color.opacity(0.28 + 0.38 * potencia), location: 0.55),
                    .init(color: color.opacity(0.50 + 0.50 * potencia), location: 1),
                ],
                startPoint: .center, endPoint: UnitPoint(x: 0.5, y: 0.5 - max(1, largo) / lado)
            ))
            .overlay { FormaPetalo(largo: largo).stroke(color, lineWidth: 1.5) }
            .blendMode(esquema == .dark ? .screen : .multiply)
    }
}

/// Un tramo de 60° del anillo: carril, tu zona, el valor y su punta.
private struct TramoAnillo: View {
    let petalo: FlorCuerpo.Petalo
    let visible: Bool
    var radio = Flor.radio
    /// Del carril, del hueco alrededor del valor y del valor.
    var anchos: (carril: CGFloat, hueco: CGFloat, valor: CGFloat) = (22, 13.5, 10)

    var body: some View {
        let hasta = visible ? petalo.valor ?? 0 : 0
        ZStack {
            Arco(desde: 0, hasta: 100, radio: radio)
                .stroke(Color(DaysColor.carril), style: StrokeStyle(lineWidth: anchos.carril, lineCap: .round))
            if let zona = petalo.zona {
                TramoZona(zona: zona, radio: radio, ancho: anchos.carril).fill(Color(DaysColor.zona))
            }
            if petalo.valor != nil {
                Arco(desde: 0, hasta: hasta, radio: radio)
                    .stroke(Color(DaysColor.carril), style: StrokeStyle(lineWidth: anchos.hueco, lineCap: .round))
                Arco(desde: 0, hasta: hasta, radio: radio)
                    .stroke(Color(petalo.dato.tonoTrazo(petalo.potencia)),
                            style: StrokeStyle(lineWidth: anchos.valor, lineCap: .round))
                Circle().fill(.white)
                    .frame(width: 0.64 * anchos.valor, height: 0.64 * anchos.valor)
                    .offset(y: -radio)
                    .rotationEffect(.degrees(0.6 * hasta))
            }
        }
    }
}

/// Arco del anillo entre dos valores de 0 a 100. Empieza arriba y cada punto son 0,6°.
private struct Arco: Shape {
    let desde: Double
    var hasta: Double
    let radio: CGFloat
    var animatableData: Double {
        get { hasta }
        set { hasta = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var t = Path()
        // Un arco sin longitud no pinta su remate redondo.
        t.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: radio,
                 startAngle: .degrees(0.6 * desde - 90),
                 endAngle: .degrees(0.6 * max(desde + 0.1, min(100, hasta)) - 90), clockwise: false)
        return t
    }
}

/// Tu zona sobre el carril, con las esquinas suaves.
private struct TramoZona: Shape {
    let zona: ClosedRange<Double>
    let radio: CGFloat
    let ancho: CGFloat

    func path(in rect: CGRect) -> Path {
        let esquina = 3 / radio * 180 / .pi / 0.6
        let desde = max(0, zona.lowerBound) + esquina
        let base = Arco(desde: desde, hasta: max(desde, min(100, zona.upperBound) - esquina), radio: radio)
            .path(in: rect).strokedPath(StrokeStyle(lineWidth: ancho - 8))
        return base.union(base.strokedPath(StrokeStyle(lineWidth: 6, lineJoin: .round)))
    }
}

// MARK: - Un pétalo de cerca

/// La cabecera de un detalle: la flor ampliada y girada, con su pétalo arriba y los demás de fondo (DESIGN.md §9).
public struct PetaloDeCerca: View {
    private let dato: DatoCuerpo
    private let petalos: [FlorCuerpo.Petalo]
    private let sinCifra: String
    @State private var abierto = false
    @Environment(\.cuerpoEnMovimiento) private var enMovimiento
    @Environment(\.accessibilityReduceMotion) private var reducir

    /// `sinCifra`: lo que se lee en el hueco cuando hoy no hay valor.
    public init(_ dato: DatoCuerpo, petalos: [FlorCuerpo.Petalo], sinCifra: String = "Sin\ndatos") {
        self.dato = dato
        self.sinCifra = sinCifra
        self.petalos = petalos
    }

    private static let escala: CGFloat = 2.25
    private static let alto: CGFloat = 330
    /// El centro de la flor queda cerca del borde de abajo, y el dibujo es un cuadrado a su alrededor.
    private static let lado: CGFloat = 536
    private static let alturaCifra: CGFloat = 152

    private var visible: Bool { abierto || !enMovimiento || reducir }

    public var body: some View {
        let giro = petalos.firstIndex { $0.dato == dato } ?? 0
        Color.clear
            .frame(height: Self.alto)
            .overlay(alignment: .top) {
                ZStack {
                    ZStack {
                        ForEach(Array(petalos.enumerated()), id: \.element.id) { i, petalo in
                            if petalo.dato != dato { fondo(petalo).rotationEffect(.degrees(Double(i - giro) * 72)) }
                        }
                    }
                    .mask {
                        LinearGradient(
                            colors: [.black, .clear],
                            startPoint: UnitPoint(x: 0.5, y: 0.72 * Self.alto / Self.lado),
                            endPoint: UnitPoint(x: 0.5, y: Self.alto / Self.lado)
                        )
                    }
                    if let petalo = petalos.first(where: { $0.dato == dato }) { principal(petalo) }
                }
                .frame(width: Self.lado, height: Self.lado)
            }
            .animation(enMovimiento && !reducir ? Movimiento.abrirFlor : nil, value: visible)
            .onAppear { abierto = true }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(petalos.first { $0.dato == dato }?.etiqueta ?? dato.nombre)
    }

    private func fondo(_ petalo: FlorCuerpo.Petalo) -> some View {
        let forma = FormaPetalo(largo: petalo.valor.map { Self.escala * Flor.largo($0) } ?? 0)
        return ZStack {
            HuecoZona(zona: petalo.zona, escala: Self.escala)
                .fill(Color(DaysColor.zona).opacity(0.16), style: FillStyle(eoFill: true))
            if petalo.valor != nil {
                forma.fill(Color(petalo.dato.luz).opacity(0.2))
                forma.stroke(Color(petalo.dato.luz).opacity(0.4), lineWidth: 2)
            }
        }
    }

    private func principal(_ petalo: FlorCuerpo.Petalo) -> some View {
        ZStack {
            HuecoZona(zona: petalo.zona, escala: Self.escala)
                .fill(Color(DaysColor.zona).opacity(0.36), style: FillStyle(eoFill: true))
            if let valor = petalo.valor {
                PetaloDeLuz(tono: dato.tono(petalo.potencia), potencia: petalo.potencia,
                            largo: visible ? Self.escala * Flor.largo(valor) : 0, lado: Self.lado)
            }
            TramoAnillo(petalo: petalo, visible: visible, radio: 248, anchos: (30, 19, 14))
                .rotationEffect(.degrees(-30))
            Group {
                if petalo.valor != nil {
                    Text(petalo.cifra).font(.system(size: 68, weight: .bold)).monospacedDigit()
                } else {
                    Text(sinCifra).font(.headline).multilineTextAlignment(.center)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge) // cabe en el hueco del pétalo
                }
            }
            .foregroundStyle(Color(DaysColor.tinta))
            .position(x: Self.lado / 2, y: petalo.valor == nil ? Self.alturaCifra + 14 : Self.alturaCifra)
        }
    }
}

#Preview("Flor") {
    @Previewable @State var elegido: DatoCuerpo?
    let datos: [(DatoCuerpo, Double?, ClosedRange<Double>)] = [
        (.recuperacion, 74, 60...82), (.sueno, 81, 70...88), (.energia, 62, 50...75),
        (.estres, nil, 20...45), (.esfuerzo, 34, 40...60),
    ]
    FlorCuerpo(petalos: datos.map { .init(dato: $0.0, valor: $0.1, zona: $0.2, estado: "en tu zona") }, elegido: $elegido)
        .padding()
        .background(Color(DaysColor.fondoCuerpo))
        .preferredColorScheme(.dark)
}
