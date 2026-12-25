#if !TIENDA
import DesignSystem
import HealthScores
import SwiftUI

/// Partes de Cuerpo que se pueden ocultar y ordenar.
enum TarjetaCuerpo: String, CaseIterable, Codable, Identifiable {
    case energiaCalma, senales, movimiento, dosSemanas
    var id: String { rawValue }

    var nombre: String {
        switch self {
        case .energiaCalma: "Energía y calma"
        case .senales:      "Señales de la noche"
        case .movimiento:   "Movimiento"
        case .dosSemanas:   "Últimas dos semanas"
        }
    }
}

/// Orden y visibilidad de las tarjetas, persistida en @AppStorage (c4-c0.md, tarea 7).
struct ConfigTarjetas: Codable, Equatable {
    var orden: [TarjetaCuerpo]
    var visibles: Set<TarjetaCuerpo>

    static let porDefecto = ConfigTarjetas(
        orden: TarjetaCuerpo.allCases,
        visibles: Set(TarjetaCuerpo.allCases)
    )
}

/// Lo que se abre al tocar un dato.
enum DetalleCuerpo: Hashable {
    case recuperacion, sueno, energiaCalma, esfuerzo
    case metrica(MetricaDiaria)

    init(_ dato: DatoCuerpo) {
        self = switch dato {
        case .recuperacion:    .recuperacion
        case .sueno:           .sueno
        case .energia, .calma: .energiaCalma
        case .esfuerzo:        .esfuerzo
        }
    }
}

/// Pantalla Cuerpo (DESIGN.md §9): la flor, lo que cuenta Fogar y el resto del día, en una sola página.
struct ResumenCuerpo: View {
    let modelo: ModeloCuerpo
    @Binding var avisoDescartadoFecha: String

    @AppStorage("estadoGuardadoJSON") private var estadoJSON: String = ""
    @AppStorage("tarjetasConfigJSON") private var tarjetasJSON: String = ""
    @State private var elegido: DatoCuerpo?
    @State private var mostrarHojaEstado = false
    @State private var mostrarEditarTarjetas = false
    @Environment(\.procedenciaCuerpo) private var procedencia

    private var datos: DatosResumen {
        estado == .activo ? modelo.resumen : modelo.resumen.sinCompararEsfuerzo()
    }

    private var estadoGuardado: EstadoGuardado? {
        guard let data = estadoJSON.data(using: .utf8), !estadoJSON.isEmpty else { return nil }
        return try? JSONDecoder().decode(EstadoGuardado.self, from: data)
    }

    private var estado: EstadoCuerpo {
        estadoVigente(estadoGuardado, ahora: modelo.hoy)
    }

    private var configTarjetas: ConfigTarjetas {
        guard let data = tarjetasJSON.data(using: .utf8), !tarjetasJSON.isEmpty,
              let config = try? JSONDecoder().decode(ConfigTarjetas.self, from: data),
              Set(config.orden) == Set(TarjetaCuerpo.allCases) else {
            return .porDefecto
        }
        return config
    }

    private var debeMostrarAviso: Bool {
        guard estado == .activo, modelo.hayAvisoEnfermedad else { return false }
        let hoyStr = fechaStr(modelo.calendario.startOfDay(for: modelo.hoy))
        return avisoDescartadoFecha != hoyStr
    }

    private var petalos: [FlorCuerpo.Petalo] {
        DatoCuerpo.allCases.map { dato in
            let d = datos[dato]
            let texto = d.valor == nil ? "sin dato"
                : dato == .esfuerzo && !datos.comparaEsfuerzo ? "hoy sin comparar" : TextosCuerpo.enZona(d.posicion)
            return .init(dato: dato, valor: d.valor, zona: d.zona, estado: texto)
        }
    }

    var body: some View {
        let petalos = self.petalos
        ScrollView {
            VStack(alignment: .leading, spacing: Espacio.seccion) {
                VStack(spacing: Espacio.pastillaH) {
                    FlorCuerpo(petalos: petalos, elegido: $elegido)
                    leyenda(petalos)
                }
                if debeMostrarAviso { seccionAviso }
                TarjetaFogar(parrafos: TextosFogar.resumen(
                    datos, recuperacion: modelo.recuperacionHoy,
                    horasDormido: modelo.nocheSuenoHoy.map { $0.minutosDormido / 60 }, estado: estado
                ))
                ForEach(configTarjetas.orden.filter(configTarjetas.visibles.contains)) { tarjeta in
                    seccion(tarjeta)
                }
                editar
            }
            .padding(.horizontal, Espacio.margen)
            .padding(.vertical, Espacio.grupo)
            .background(alignment: .top) { HumoCuerpo(petalos: petalos, elegido: elegido) }
        }
        .foregroundStyle(Color(DaysColor.tinta))
        .background(Color(DaysColor.fondoCuerpo))
        .scrollEdgeEffectStyle(.hard, for: .top)
        .navigationTitle("Cuerpo")
        .navigationSubtitle(subtitulo)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { botonEstado } }
        .navigationDestination(for: DetalleCuerpo.self) { destino in
            switch destino {
            case .recuperacion:   DetalleRecuperacion(modelo: modelo)
            case .sueno:          SuenoCuerpo(modelo: modelo)
            case .energiaCalma:   EstresEnergiaCuerpo(modelo: modelo)
            case .esfuerzo:       DetalleEsfuerzo(modelo: modelo, mostrarRango: estado == .activo)
            case .metrica(let m): DetalleMetrica(metrica: m, modelo: modelo)
            }
        }
        .sheet(isPresented: $mostrarEditarTarjetas) {
            HojaEditarTarjetas(config: configTarjetas) { nuevaConfig in
                guardarConfig(nuevaConfig)
            }
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $mostrarHojaEstado) {
            HojaEstado(
                estadoActual: estado,
                ahora: modelo.hoy,
                calendario: modelo.calendario
            ) { nuevoEstado in
                guardarEstado(nuevoEstado)
            }
            .presentationDetents([.medium])
        }
    }

    // MARK: - Cabecera

    /// «Hoy, 15 mar» y, siempre, si lo que se ve es real o de prueba.
    private var subtitulo: String {
        var formato = Date.FormatStyle(locale: Locale(identifier: "es_ES"), calendar: modelo.calendario)
            .day().month(.abbreviated)
        formato.timeZone = modelo.calendario.timeZone
        let fecha = "Hoy, " + modelo.hoy.formatted(formato)
        return procedencia.map { "\(fecha) \u{00B7} \(TextosCuerpo.procedencia($0))" } ?? fecha
    }

    private var botonEstado: some View {
        let texto = TextosCuerpo.textoEstadoPildora(
            estado, hasta: estadoGuardado?.hasta, ahora: modelo.hoy, calendario: modelo.calendario
        )
        return Button { mostrarHojaEstado = true } label: {
            Label(texto, systemImage: TextosCuerpo.iconoEstado(estado))
        }
        .accessibilityLabel("Tu estado: \(texto)")
    }

    // MARK: - Leyenda de la flor

    /// Sin nada elegido explica el gris; con un dato, dice tu zona y lleva a su detalle.
    private func leyenda(_ petalos: [FlorCuerpo.Petalo]) -> some View {
        ZStack {
            if let petalo = petalos.first(where: { $0.dato == elegido }) {
                NavigationLink(value: DetalleCuerpo(petalo.dato)) {
                    HStack(spacing: Espacio.elementoEnGrupo) {
                        Text(textoZona(petalo))
                        Image(systemName: Icono.abrir).font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(Color(DaysColor.tinta))
                    .frame(minHeight: Espacio.toqueMinimo)
                    .contentShape(Rectangle())
                }
                .buttonStyle(EstiloPulsable())
                .accessibilityHint("Abre \(petalo.dato.nombre)")
                .transition(.opacity)
            } else {
                HStack(spacing: Espacio.elementoEnGrupo) {
                    RoundedRectangle(cornerRadius: Radio.asa)
                        .fill(Color(DaysColor.zona))
                        .frame(width: 20, height: 14)
                    Text("Tu zona normal")
                }
                .foregroundStyle(Color(DaysColor.tinta2))
                .frame(minHeight: Espacio.toqueMinimo)
                .accessibilityElement(children: .combine)
                .transition(.opacity)
            }
        }
        .font(.subheadline.weight(.medium))
        .frame(maxWidth: .infinity)
        .animation(Movimiento.reducido, value: elegido)
    }

    private func textoZona(_ p: FlorCuerpo.Petalo) -> String {
        guard p.valor != nil else { return "Hoy no hay dato de \(p.dato.nombre.lowercased())" }
        guard let zona = p.zona else {
            return p.dato == .esfuerzo && !datos.comparaEsfuerzo ? "Hoy no lo comparo con tu zona" : "Todavía no conozco tu zona"
        }
        let numeros = "de \(Int(max(0, zona.lowerBound).rounded())) a \(Int(min(100, zona.upperBound).rounded()))"
        return "Tu zona: \(numeros). Estás \(p.estado.replacingOccurrences(of: " de tu zona", with: ""))"
    }

    // MARK: - Aviso de enfermedad

    private var seccionAviso: some View {
        VStack(spacing: Espacio.elementoEnGrupo) {
            Text("¿Te encuentras regular? Puedes marcar que estás enfermo")
                .font(.subheadline)
                .foregroundStyle(Color(DaysColor.tinta))
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: Espacio.grupo) {
                Button {
                    let guardado = EstadoGuardado(
                        estado: .enfermo,
                        duracion: .hastaManana,
                        desde: modelo.hoy,
                        calendario: modelo.calendario
                    )
                    guardarEstado(guardado)
                } label: {
                    Label("Marcar enfermo", systemImage: Icono.enfermo)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(DaysColor.cuerpo))

                Button {
                    avisoDescartadoFecha = fechaStr(modelo.calendario.startOfDay(for: modelo.hoy))
                } label: {
                    Label("Ahora no", systemImage: Icono.cerrar)
                }
                .buttonStyle(.borderless)
                .tint(Color(DaysColor.tinta))
            }
        }
        .padding(Espacio.margen)
        .tarjetaCristal()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Aviso de posible enfermedad")
    }

    // MARK: - Secciones

    @ViewBuilder
    private func seccion(_ tarjeta: TarjetaCuerpo) -> some View {
        if tarjeta != .dosSemanas || !datos.dosSemanas.isEmpty {
            VStack(alignment: .leading, spacing: Espacio.pastillaH) {
                Text(tarjeta.nombre)
                    .font(.title3.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                switch tarjeta {
                case .energiaCalma: TarjetaEnergiaCalma(datos: datos)
                case .senales:      FichasNoche(modelo: modelo)
                case .movimiento:   TarjetaMovimiento(datos: datos)
                case .dosSemanas:   TarjetaDosSemanas(datos: datos)
                }
            }
        }
    }

    private var editar: some View {
        Button { mostrarEditarTarjetas = true } label: {
            Label("Editar Cuerpo", systemImage: Icono.editarPantalla)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(DaysColor.tinta2))
                .frame(maxWidth: .infinity, minHeight: Espacio.toqueMinimo)
                .contentShape(Rectangle())
        }
        .buttonStyle(EstiloPulsable())
    }

    // MARK: - Privado

    private func guardarEstado(_ guardado: EstadoGuardado) {
        guard let data = try? JSONEncoder().encode(guardado) else { return }
        estadoJSON = String(data: data, encoding: .utf8) ?? ""
    }

    private func guardarConfig(_ config: ConfigTarjetas) {
        if config == .porDefecto {
            tarjetasJSON = ""
        } else {
            guard let data = try? JSONEncoder().encode(config) else { return }
            tarjetasJSON = String(data: data, encoding: .utf8) ?? ""
        }
    }

    private func fechaStr(_ date: Date) -> String {
        let c = modelo.calendario.dateComponents([.year, .month, .day], from: date)
        return "\(c.year!)-\(c.month!)-\(c.day!)"
    }
}

// MARK: - Hoja de estado (c4-c0.md, tarea 6)

/// Hoja para elegir el estado del cuerpo y su duración.
private struct HojaEstado: View {
    let estadoActual: EstadoCuerpo
    let ahora: Date
    let calendario: Calendar
    let alGuardar: (EstadoGuardado) -> Void

    @State private var estadoElegido: EstadoCuerpo = .activo
    @State private var duracion: DuracionEstado = .hastaManana
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Estado") {
                    ForEach(EstadoCuerpo.allCases, id: \.self) { e in
                        Button {
                            estadoElegido = e
                        } label: {
                            HStack {
                                Text(TextosCuerpo.nombreEstado(e))
                                    .foregroundStyle(Color(DaysColor.tx))
                                Spacer()
                                if e == estadoElegido {
                                    Image(systemName: Icono.hecho)
                                        .foregroundStyle(Color(DaysColor.cuerpo))
                                }
                            }
                        }
                        .frame(minHeight: Espacio.toqueMinimo)
                    }
                }
                if estadoElegido != .activo {
                    Section("Duración") {
                        ForEach(DuracionEstado.allCases, id: \.self) { d in
                            Button {
                                duracion = d
                            } label: {
                                HStack {
                                    Text(TextosCuerpo.nombreDuracion(d))
                                        .foregroundStyle(Color(DaysColor.tx))
                                    Spacer()
                                    if d == duracion {
                                        Image(systemName: Icono.hecho)
                                            .foregroundStyle(Color(DaysColor.cuerpo))
                                    }
                                }
                            }
                            .frame(minHeight: Espacio.toqueMinimo)
                        }
                    }
                }
            }
            .navigationTitle("Estado del cuerpo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        let guardado = EstadoGuardado(
                            estado: estadoElegido,
                            duracion: estadoElegido == .activo ? .indefinido : duracion,
                            desde: ahora,
                            calendario: calendario
                        )
                        alGuardar(guardado)
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            estadoElegido = estadoActual
        }
    }
}

// MARK: - Hoja de editar tarjetas (c4-c0.md, tarea 7)

/// Hoja para ocultar, mostrar y reordenar las partes de Cuerpo.
struct HojaEditarTarjetas: View {
    @State private var config: ConfigTarjetas
    let alGuardar: (ConfigTarjetas) -> Void
    @Environment(\.dismiss) private var dismiss

    init(config: ConfigTarjetas, alGuardar: @escaping (ConfigTarjetas) -> Void) {
        _config = State(initialValue: config)
        self.alGuardar = alGuardar
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(config.orden) { tarjeta in
                    Toggle(tarjeta.nombre, isOn: binding(for: tarjeta))
                        .tint(Color(DaysColor.tx2))
                        .frame(minHeight: Espacio.toqueMinimo)
                }
                .onMove { from, to in
                    config.orden.move(fromOffsets: from, toOffset: to)
                }
                .deleteDisabled(true)
            }
            .navigationTitle("Editar Cuerpo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") {
                        alGuardar(config)
                        dismiss()
                    }
                }
                ToolbarItem(placement: .bottomBar) {
                    Button("Restaurar") {
                        config = .porDefecto
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
        }
        // Se guarda también al cerrar deslizando o tocando fuera, no solo con «Cerrar».
        .onDisappear { alGuardar(config) }
    }

    private func binding(for tarjeta: TarjetaCuerpo) -> Binding<Bool> {
        Binding(
            get: { config.visibles.contains(tarjeta) },
            set: { visible in
                if visible {
                    config.visibles.insert(tarjeta)
                } else {
                    config.visibles.remove(tarjeta)
                }
            }
        )
    }
}
#endif
