#if !TIENDA
import DesignSystem
import HealthScores
import SwiftUI

// MARK: - Botones de Fogar

/// Respuestas en una fila; con letra grande, en menos columnas.
struct BotonesFogar<Contenido: View>: View {
    let columnas: Int
    @ViewBuilder let contenido: Contenido
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        let n = letra.isAccessibilitySize ? 1 : letra > .xLarge ? 2 : columnas
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: n), spacing: 8) { contenido }
    }
}

/// Icono y palabra, sobre la tarjeta de Fogar.
struct BotonFogar: View {
    let texto: String
    let icono: String
    let enLinea: Bool
    let accion: () -> Void
    @Environment(\.dynamicTypeSize) private var letra

    init(_ texto: String, _ icono: String, enLinea: Bool = false, accion: @escaping () -> Void) {
        self.texto = texto
        self.icono = icono
        self.enLinea = enLinea
        self.accion = accion
    }

    var body: some View {
        let enLinea = enLinea || letra > .xLarge
        let forma = enLinea ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 6))
        Button(action: accion) {
            forma {
                Image(systemName: icono).font(enLinea ? .body : .title3)
                    .frame(minHeight: enLinea ? 0 : 24)
                Text(texto).font((enLinea ? Font.subheadline : .footnote).weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, minHeight: enLinea ? Espacio.toqueMinimo : 66)
            .background(Color(DaysColor.fogarBoton), in: RoundedRectangle(cornerRadius: Radio.ficha, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Radio.ficha, style: .continuous))
        }
        .buttonStyle(EstiloPulsable())
    }
}

// MARK: - Hoja de estado

/// «¿Cómo estás?»: tu estado, hasta cuándo y qué cambia mientras tanto (DESIGN.md §9).
struct HojaEstado: View {
    let actual: EstadoCuerpo
    let guardado: EstadoGuardado?
    let esfuerzo: DatoConZona
    let ahora: Date
    let calendario: Calendar
    let alGuardar: (EstadoGuardado) -> Void

    @State private var elegido: EstadoCuerpo
    @State private var duracion: DuracionEstado
    @Environment(\.dismiss) private var dismiss

    init(
        actual: EstadoCuerpo, guardado: EstadoGuardado?, esfuerzo: DatoConZona,
        ahora: Date, calendario: Calendar, alGuardar: @escaping (EstadoGuardado) -> Void
    ) {
        self.actual = actual
        self.guardado = actual == .activo ? nil : guardado
        self.esfuerzo = esfuerzo
        self.ahora = ahora
        self.calendario = calendario
        self.alGuardar = alGuardar
        _elegido = State(initialValue: actual)
        _duracion = State(initialValue: self.guardado?.duracionElegida ?? .hastaManana)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                OpcionesEstado(
                    elegido: $elegido, duracion: $duracion, guardado: guardado,
                    esfuerzo: esfuerzo, ahora: ahora, calendario: calendario
                )
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationTitle("¿Cómo estás?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar sin cambiar", systemImage: Icono.cerrar) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar", systemImage: Icono.hecho, role: .confirm, action: guardar)
                        .tint(Color(DaysColor.tinta))
                }
            }
        }
        .sensoryFeedback(.selection, trigger: elegido)
        .sensoryFeedback(.selection, trigger: duracion)
    }

    private func guardar() {
        if elegido != actual || (elegido != .activo && duracion != guardado?.duracionElegida) {
            alGuardar(EstadoGuardado(
                estado: elegido, duracion: elegido == .activo ? .indefinido : duracion,
                desde: ahora, calendario: calendario
            ))
        }
        dismiss()
    }
}

extension EstadoGuardado {
    /// Lo guardado antes de recordar la duración solo dice si tenía fecha.
    fileprivate var duracionElegida: DuracionEstado { duracion ?? (hasta == nil ? .indefinido : .hastaManana) }
}

struct OpcionesEstado: View {
    @Binding var elegido: EstadoCuerpo
    @Binding var duracion: DuracionEstado
    /// Lo que ya está puesto; `nil` si estás activo.
    let guardado: EstadoGuardado?
    let esfuerzo: DatoConZona
    let ahora: Date
    let calendario: Calendar
    @Environment(\.dynamicTypeSize) private var letra

    private var enLista: Bool { letra > .xLarge }

    /// Lo que ya estaba puesto conserva su fecha: volver a abrir la hoja no lo alarga.
    private func fecha(_ d: DuracionEstado) -> Date? {
        if let guardado, elegido == guardado.estado, d == guardado.duracionElegida { return guardado.hasta }
        return d.hasta(desde: ahora, calendario: calendario)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Espacio.grupo) {
            estados
            if elegido != .activo { duraciones }
            Rectangle().fill(Color(DaysColor.carril)).frame(height: Trazo.fino)
            loQueCambia
        }
        .padding(.horizontal, Espacio.margen)
        .padding(.vertical, Espacio.pastillaH)
        .foregroundStyle(Color(DaysColor.tinta))
        .animation(Movimiento.reducido, value: elegido)
    }

    // MARK: - Estado

    @ViewBuilder private var estados: some View {
        if enLista {
            VStack(spacing: Espacio.elementoEnGrupo) {
                ForEach(EstadoCuerpo.allCases, id: \.self) { e in
                    opcion(e == elegido) { elegido = e } etiqueta: {
                        Label(TextosCuerpo.nombreEstado(e), systemImage: TextosCuerpo.iconoEstado(e))
                            .fontWeight(.semibold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .fila(e == elegido)
                    }
                }
            }
        } else {
            HStack(spacing: 4) {
                ForEach(EstadoCuerpo.allCases, id: \.self) { e in
                    opcion(e == elegido) { elegido = e } etiqueta: {
                        VStack(spacing: 9) {
                            Image(systemName: TextosCuerpo.iconoEstado(e))
                                .font(.title2.weight(.medium))
                                .frame(width: 66, height: 66)
                                .elegible(e == elegido, en: Circle())
                            Text(TextosCuerpo.nombreEstado(e))
                                .font(.footnote.weight(e == elegido ? .bold : .medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    // MARK: - Duración

    private var duraciones: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Hasta").font(.headline).accessibilityAddTraits(.isHeader)
            if enLista {
                VStack(spacing: Espacio.elementoEnGrupo) {
                    ForEach(DuracionEstado.allCases, id: \.self) { d in
                        opcion(d == duracion) { duracion = d } etiqueta: {
                            ViewThatFits(in: .horizontal) {
                                HStack { nombre(d); Spacer(); cuando(d) }
                                VStack(alignment: .leading) { nombre(d); cuando(d) }
                            }
                            .fila(d == duracion)
                        }
                    }
                }
            } else {
                HStack(spacing: 2) {
                    ForEach(DuracionEstado.allCases, id: \.self) { d in
                        opcion(d == duracion) { duracion = d } etiqueta: {
                            VStack(spacing: 3) {
                                nombre(d).font(.subheadline)
                                cuando(d).font(.caption)
                            }
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 60)
                            .elegible(d == duracion, en: RoundedRectangle(cornerRadius: 18, style: .continuous), libre: .clear)
                        }
                    }
                }
                .padding(3)
                .background(Color(DaysColor.casilla), in: RoundedRectangle(cornerRadius: 21, style: .continuous))
            }
        }
        .transition(.opacity)
    }

    private func nombre(_ d: DuracionEstado) -> some View {
        Text(TextosCuerpo.nombreDuracion(d)).fontWeight(.semibold)
    }

    private func cuando(_ d: DuracionEstado) -> some View {
        Text(fecha(d).map { TextosCuerpo.diaCorto($0, calendario: calendario) } ?? "lo quitas tú")
    }

    // MARK: - Qué cambia

    private var loQueCambia: some View {
        let compara = elegido == .activo
        let forma = enLista
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 14))
        return forma {
            VStack(alignment: .leading, spacing: 8) {
                Label { Text("Esfuerzo") } icon: {
                    Image(systemName: DatoCuerpo.esfuerzo.icono).foregroundStyle(Color(DatoCuerpo.esfuerzo.trazo))
                }
                .labelIconToTitleSpacing(Espacio.elementoEnGrupo)
                .font(.footnote.weight(.semibold))
                CarrilZona(
                    valor: esfuerzo.valor ?? 0, zona: compara ? esfuerzo.zona : nil, color: DatoCuerpo.esfuerzo.trazo,
                    hasta: esfuerzo.zona.map { $0.upperBound * 1.5 } ?? 100
                )
            }
            .frame(width: enLista ? nil : 104)
            Text(explicacion)
                .font(.subheadline)
                .foregroundStyle(Color(DaysColor.tinta2))
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var explicacion: String {
        if elegido == .activo { return "Tu esfuerzo se compara con tu zona normal, en gris." }
        guard let fin = fecha(duracion) else { return "No se compara con tu zona hasta que lo cambies." }
        return "No se compara con tu zona. El \(TextosCuerpo.diaCorto(fin, calendario: calendario)) vuelves a Activo."
    }

    private func opcion(
        _ puesta: Bool, accion: @escaping () -> Void, @ViewBuilder etiqueta: () -> some View
    ) -> some View {
        Button(action: accion) { etiqueta().contentShape(Rectangle()) }
            .buttonStyle(EstiloPulsable())
            .accessibilityAddTraits(puesta ? .isSelected : [])
    }
}

extension View {
    /// Lo elegido va en tinta sobre fondo, al revés que el resto: se distingue sin color.
    func elegible(_ elegido: Bool, en forma: some Shape, libre: Color = Color(DaysColor.casilla)) -> some View {
        foregroundStyle(Color(elegido ? DaysColor.fondoCuerpo : DaysColor.tinta))
            .background(elegido ? Color(DaysColor.tinta) : libre, in: forma)
    }

    /// Opción a todo el ancho, para letra grande.
    fileprivate func fila(_ elegido: Bool) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Espacio.margen)
            .padding(.vertical, 10)
            .frame(minHeight: 56)
            .elegible(elegido, en: RoundedRectangle(cornerRadius: Radio.ficha, style: .continuous))
    }
}
#endif
