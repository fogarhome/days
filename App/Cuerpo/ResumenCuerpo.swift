#if !TIENDA
import DesignSystem
import HealthScores
import SwiftUI

/// Partes de Cuerpo que se pueden ocultar y ordenar.
enum TarjetaCuerpo: String, CaseIterable, Codable, Identifiable {
    /// Conserva el nombre guardado: si cambia, se pierde el orden que haya elegido cada persona.
    case energiaEstres = "energiaCalma"
    case senales, movimiento, dosSemanas
    var id: String { rawValue }

    var nombre: String {
        switch self {
        case .energiaEstres: "Energía y estrés"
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
    case recuperacion, sueno, energiaEstres, esfuerzo
    case metrica(MetricaDiaria)

    init(_ dato: DatoCuerpo) {
        self = switch dato {
        case .recuperacion:    .recuperacion
        case .sueno:           .sueno
        case .energia, .estres: .energiaEstres
        case .esfuerzo:        .esfuerzo
        }
    }
}

/// Lo que le has contestado hoy a Fogar. Solo en memoria: el motivo es un dato de salud.
struct RespuestaFogar: Equatable {
    let dia: Date
    /// «resaca», «cansancio»…
    let motivo: String?
    /// El estado que había guardado, para «Deshacer».
    let antes: String
}

/// Pantalla Cuerpo (DESIGN.md §9): la flor, lo que cuenta Fogar y el resto del día, en una sola página.
struct ResumenCuerpo: View {
    let modelo: ModeloCuerpo
    @Binding var respuesta: RespuestaFogar?

    @AppStorage("estadoGuardadoJSON") private var estadoJSON: String = ""
    @AppStorage("tarjetasConfigJSON") private var tarjetasJSON: String = ""
    @State private var elegido: DatoCuerpo?
    @State private var mostrarHojaEstado = false
    @State private var mostrarEditarTarjetas = false
    @Environment(\.procedenciaCuerpo) private var procedencia
    @Environment(\.dynamicTypeSize) private var letra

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

    /// «hasta mañana»; `nil` si no tiene fecha.
    private var hasta: String? {
        estadoGuardado?.hasta.map { TextosCuerpo.textoHasta($0, ahora: modelo.hoy, calendario: modelo.calendario) }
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
                fogar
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
        .navigationSubtitle(TextosCuerpo.subtitulo(hoy: modelo.hoy, calendario: modelo.calendario, procedencia))
        .toolbar { ToolbarItem(placement: .topBarTrailing) { botonEstado } }
        .navigationDestination(for: DetalleCuerpo.self) { destino in
            switch destino {
            case .recuperacion:   RecuperacionCuerpo(modelo: modelo, petalos: petalos)
            case .sueno:          SuenoCuerpo(modelo: modelo, petalos: petalos)
            case .energiaEstres:   EstresEnergiaCuerpo(modelo: modelo)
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
                actual: estado, guardado: estadoGuardado, esfuerzo: modelo.resumen.esfuerzo,
                ahora: modelo.hoy, calendario: modelo.calendario
            ) { guardarEstado($0) }
            .presentationDetents(letra > .xLarge ? [.large] : [.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Cabecera

    private var botonEstado: some View {
        let texto = TextosCuerpo.textoEstadoPildora(
            estado, hasta: estadoGuardado?.hasta, ahora: modelo.hoy, calendario: modelo.calendario
        )
        return Button { mostrarHojaEstado = true } label: {
            HStack(spacing: 8) {
                Image(systemName: TextosCuerpo.iconoEstado(estado))
                if estado != .activo {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(TextosCuerpo.nombreEstado(estado)).font(.subheadline.weight(.semibold))
                        Text(hasta ?? "sin fecha").font(.caption).foregroundStyle(Color(DaysColor.tinta2))
                    }
                }
            }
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
                LeyendaZona(texto: "Tu zona normal")
                .frame(minHeight: Espacio.toqueMinimo)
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

    // MARK: - Fogar

    @ViewBuilder private var fogar: some View {
        if estado == .activo, modelo.hayAvisoEnfermedad, respuestaDeHoy == nil {
            TarjetaFogar(
                subtitulo: "Te pregunta \u{00B7} vale hasta mañana",
                parrafos: [TextosFogar.pregunta(senalesDeAviso(modelo.senales).map(\.senal))]
            ) {
                BotonesFogar(columnas: 4) {
                    BotonFogar("Enfermo", Icono.enfermo) { apuntar(.enfermo) }
                    BotonFogar("Resaca", Icono.resaca) { apuntar(.descansando, motivo: "resaca") }
                    BotonFogar("Cansancio", Icono.cansancio) { apuntar(.descansando, motivo: "cansancio") }
                    BotonFogar("Estoy bien", Icono.bien) { apuntar(.activo) }
                }
            }
        } else if estado != .activo, let respuesta = respuestaDeHoy {
            TarjetaFogar(
                subtitulo: "Apuntado",
                parrafos: [TextosFogar.apuntado(estado, motivo: respuesta.motivo, hasta: hasta)]
            ) {
                BotonesFogar(columnas: 2) {
                    BotonFogar("Cambiar", Icono.editar, enLinea: true) { mostrarHojaEstado = true }
                    BotonFogar("Deshacer", Icono.deshacer, enLinea: true) {
                        estadoJSON = respuesta.antes
                        self.respuesta = nil
                    }
                }
            }
        } else {
            TarjetaFogar(parrafos: TextosFogar.resumen(
                datos, recuperacion: modelo.recuperacionHoy,
                dormido: modelo.sueno.dormido, estado: estado
            ))
        }
    }

    private var respuestaDeHoy: RespuestaFogar? {
        respuesta.flatMap { modelo.calendario.isDate($0.dia, inSameDayAs: modelo.hoy) ? $0 : nil }
    }

    private func apuntar(_ estado: EstadoCuerpo, motivo: String? = nil) {
        guardarEstado(EstadoGuardado(
            estado: estado, duracion: estado == .activo ? .indefinido : .hastaManana,
            desde: modelo.hoy, calendario: modelo.calendario
        ), motivo: motivo)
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
                case .energiaEstres: TarjetaEnergiaEstres(datos: datos)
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

    private func guardarEstado(_ guardado: EstadoGuardado, motivo: String? = nil) {
        guard let data = try? JSONEncoder().encode(guardado) else { return }
        // «Deshacer» vuelve a lo que había antes de la primera respuesta de hoy.
        respuesta = RespuestaFogar(dia: modelo.hoy, motivo: motivo, antes: respuestaDeHoy?.antes ?? estadoJSON)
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
