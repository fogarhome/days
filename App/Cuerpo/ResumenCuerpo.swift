#if !TIENDA
import DesignSystem
import HealthScores
import SwiftUI

/// Secciones del selector de Cuerpo (c1.md, tarea 5; c3.md, tarea 4).
enum SeccionCuerpo: String, CaseIterable {
    case resumen, sueno, estresEnergia
}

/// Tarjetas editables del Resumen (c4-c0.md, tarea 7; c3.md, tarea 5).
enum TarjetaCuerpo: String, CaseIterable, Codable, Identifiable {
    case monitorSalud, sueno, esfuerzo, energia, estres
    var id: String { rawValue }

    var nombre: String {
        switch self {
        case .monitorSalud: "Monitor de salud"
        case .sueno:        "Sueño"
        case .esfuerzo:     "Esfuerzo"
        case .energia:      "Energía"
        case .estres:       "Estrés"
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

/// Pantalla Cuerpo › Resumen (c4-c0.md, tarea 6).
/// Frase de hoy, tres anillos, píldora de estado, aviso de enfermedad y tarjetas.
struct ResumenCuerpo: View {
    let modelo: ModeloCuerpo
    @Binding var seccion: SeccionCuerpo

    @AppStorage("estadoGuardadoJSON") private var estadoJSON: String = ""
    @AppStorage("avisoDescartadoFecha") private var avisoDescartadoFecha: String = ""
    @AppStorage("tarjetasConfigJSON") private var tarjetasJSON: String = ""
    @State private var mostrarHojaEstado = false
    @State private var mostrarEditarTarjetas = false
    @State private var navegarRecuperacion = false
    @State private var navegarEsfuerzo = false
    @Environment(\.dynamicTypeSize) private var tamanoTexto
    @ScaledMetric(relativeTo: .body) private var ladoAnilloEscalado: CGFloat = Espacio.anilloPequeno

    private var estadoGuardado: EstadoGuardado? {
        guard let data = estadoJSON.data(using: .utf8), !estadoJSON.isEmpty else { return nil }
        return try? JSONDecoder().decode(EstadoGuardado.self, from: data)
    }

    private var estado: EstadoCuerpo {
        estadoVigente(estadoGuardado, ahora: modelo.hoy)
    }

    private var nivelRecuperacion: NivelRecuperacion? {
        if case .lista(let p, _, _) = modelo.recuperacionHoy { return nivel(puntuacion: p) }
        return nil
    }

    private var suenoCorto: Bool {
        guard let ps = modelo.puntuacionSuenoHoy else { return false }
        return ps.puntuacion < 60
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

    var body: some View {
        ScrollView {
            VStack(spacing: Espacio.grupo) {
                seccionFrase
                seccionAnillos
                if debeMostrarAviso {
                    seccionAviso
                }
                seccionTarjetas
            }
            .padding(.horizontal, Espacio.margen)
            .padding(.bottom, Espacio.grupo)
        }
        .background(Color(DaysColor.bg))
        .navigationTitle("Cuerpo")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                PildoraEstado(
                    texto: TextosCuerpo.textoEstadoPildora(
                        estado, hasta: estadoGuardado?.hasta,
                        ahora: modelo.hoy, calendario: modelo.calendario
                    ),
                    alTocar: { mostrarHojaEstado = true }
                )
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Editar") { mostrarEditarTarjetas = true }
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
        .navigationDestination(isPresented: $navegarRecuperacion) {
            DetalleRecuperacion(modelo: modelo)
        }
        .navigationDestination(isPresented: $navegarEsfuerzo) {
            DetalleEsfuerzo(modelo: modelo, mostrarRango: estado == .activo)
        }
    }

    // MARK: - Frase de hoy

    private var seccionFrase: some View {
        Text(TextosCuerpo.fraseHoy(nivel: nivelRecuperacion, suenoCorto: suenoCorto, estado: estado))
            .font(.subheadline)
            .foregroundStyle(Color(DaysColor.tx2))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Tres anillos

    private var seccionAnillos: some View {
        AnillosHoy(anillos: anillosDelModelo, alTocar: { indice in
            switch indice {
            case 0: navegarRecuperacion = true
            case 1: seccion = .sueno
            case 2: navegarEsfuerzo = true
            default: break
            }
        })
    }

    private var anillosDelModelo: [AnilloHoy] {
        let recup: AnilloHoy
        switch modelo.recuperacionHoy {
        case .lista(let p, _, _):
            let niv = nivel(puntuacion: p)
            recup = AnilloHoy(
                nombre: "Recuperación",
                puntuacion: p,
                encendidas: marcasAnilloPequeno(puntuacion: p),
                palabra: TextosCuerpo.palabraNivel(niv)
            )
        case .calibrando, .sinDato:
            recup = AnilloHoy(nombre: "Recuperación", puntuacion: nil, encendidas: 0, palabra: "")
        }

        let sueno: AnilloHoy
        if let ps = modelo.puntuacionSuenoHoy {
            let niv = nivel(puntuacion: ps.puntuacion)
            sueno = AnilloHoy(
                nombre: "Sueño",
                puntuacion: ps.puntuacion,
                encendidas: marcasAnilloPequeno(puntuacion: ps.puntuacion),
                palabra: TextosCuerpo.palabraNivel(niv)
            )
        } else {
            sueno = AnilloHoy(nombre: "Sueño", puntuacion: nil, encendidas: 0, palabra: "")
        }

        let esfuerzo: AnilloHoy
        if let esf = modelo.esfuerzoHoy {
            esfuerzo = AnilloHoy(
                nombre: "Esfuerzo",
                puntuacion: esf.esfuerzo,
                encendidas: marcasAnilloPequeno(puntuacion: esf.esfuerzo),
                palabra: TextosCuerpo.palabraEsfuerzo(esf.esfuerzo)
            )
        } else {
            esfuerzo = AnilloHoy(nombre: "Esfuerzo", puntuacion: nil, encendidas: 0, palabra: "")
        }

        return [recup, sueno, esfuerzo]
    }

    // MARK: - Aviso de enfermedad

    private var seccionAviso: some View {
        VStack(spacing: Espacio.elementoEnGrupo) {
            Text("¿Te encuentras regular? Puedes marcar que estás enfermo")
                .font(.subheadline)
                .foregroundStyle(Color(DaysColor.tx))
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
                .tint(Color(DaysColor.tx))
            }
        }
        .padding(Espacio.margen)
        .background(
            RoundedRectangle(cornerRadius: Radio.panel)
                .fill(Color(DaysColor.panel))
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Aviso de posible enfermedad")
    }

    // MARK: - Tarjetas dinámicas (c4-c0.md, tarea 7)

    @ViewBuilder
    private var seccionTarjetas: some View {
        let config = configTarjetas
        let visibles = config.orden.filter { config.visibles.contains($0) }
        if visibles.isEmpty {
            Button { mostrarEditarTarjetas = true } label: {
                Text("Has ocultado todas las tarjetas \u{00B7} Editar")
                    .font(.subheadline)
                    .foregroundStyle(Color(DaysColor.tx2))
                    .frame(maxWidth: .infinity, minHeight: Espacio.toqueMinimo, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            ForEach(visibles) { tarjeta in
                Group {
                    switch tarjeta {
                    case .monitorSalud: tarjetaSenales
                    case .sueno:        tarjetaSueno
                    case .esfuerzo:     tarjetaEsfuerzo
                    case .energia:      tarjetaEnergia
                    case .estres:       tarjetaEstres
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - Tarjeta de señales (Monitor de salud, c4-c0.md tarea 8)

    private var tarjetaSenales: some View {
        VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
            Button { navegarRecuperacion = true } label: {
                HStack {
                    Text("Monitor de salud")
                        .font(.headline)
                        .foregroundStyle(Color(DaysColor.tx))
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color(DaysColor.tx2))
                }
            }
            .buttonStyle(.plain)

            contenidoMonitor
        }
        .navigationDestination(for: MetricaDiaria.self) { metrica in
            DetalleMetrica(metrica: metrica, modelo: modelo)
        }
    }

    @ViewBuilder
    private var contenidoMonitor: some View {
        switch modelo.recuperacionHoy {
        case .calibrando(let faltan):
            Text("Conociendo tu normal \u{00B7} faltan \(faltan) noches")
                .font(.subheadline)
                .foregroundStyle(Color(DaysColor.tx2))
        case .sinDato:
            Text("Sin datos de esta noche")
                .font(.subheadline)
                .foregroundStyle(Color(DaysColor.tx2))
        case .lista:
            let avisos = senalesQueAvisan(aportes: modelo.senales)
            if avisos.isEmpty {
                Text(TextosCuerpo.todoEnOrden)
                    .font(.subheadline)
                    .foregroundStyle(Color(DaysColor.tx2))
            } else {
                VStack(spacing: 0) {
                    ForEach(avisos, id: \.self) { senal in
                        if let aporte = modelo.senales.first(where: { $0.senal == senal }) {
                            NavigationLink(value: aporte.metrica) {
                                filaDeAporte(aporte)
                                    .frame(minHeight: Espacio.toqueMinimo)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            pieMonitor
        }
    }

    @ViewBuilder
    private var pieMonitor: some View {
        let calibrando = modelo.senales.filter {
            if case .calibrando = $0.lectura { return true }
            return false
        }.map(\.senal)
        let sinDato = modelo.senales.filter {
            if case .sinDato = $0.lectura { return true }
            return false
        }.map(\.senal)

        if !calibrando.isEmpty || !sinDato.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                if !calibrando.isEmpty {
                    Text(TextosCuerpo.textoCalibrando(calibrando))
                        .font(.caption)
                        .foregroundStyle(Color(DaysColor.tx2))
                }
                if !sinDato.isEmpty {
                    Text(TextosCuerpo.textoSinDatoSenal(sinDato))
                        .font(.caption)
                        .foregroundStyle(Color(DaysColor.tx2))
                }
            }
        }
    }

    @ViewBuilder
    private func filaDeAporte(_ aporte: AporteRecuperacion) -> some View {
        let nombre = TextosCuerpo.nombreSenal(aporte.senal)
        let icono = TextosCuerpo.iconoSenal(aporte.senal)

        switch aporte.lectura {
        case .lista(let valor, _, _, let estado, _):
            FilaSenal(
                icono: icono,
                nombre: nombre,
                valor: TextosCuerpo.valorConUnidad(valor, metrica: aporte.metrica),
                estado: TextosCuerpo.textoEstado(estado, metrica: aporte.metrica)
            )
        case .calibrando(let rango, _):
            FilaSenal(
                icono: icono,
                nombre: nombre,
                valor: TextosCuerpo.rangoConUnidad(rango, metrica: aporte.metrica),
                estado: "calibrando"
            )
        case .sinDato:
            FilaSenal(
                icono: icono,
                nombre: nombre,
                valor: "\u{2014}",
                estado: "sin dato"
            )
        }
    }

    // MARK: - Tarjeta de Sueño

    private var tarjetaSueno: some View {
        VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
            Text("Sueño")
                .font(.headline)
                .foregroundStyle(Color(DaysColor.tx))
            Button { seccion = .sueno } label: {
                if let ps = modelo.puntuacionSuenoHoy, let noche = modelo.nocheSuenoHoy {
                    let niv = nivel(puntuacion: ps.puntuacion)
                    let anillo = AnilloMarcas(
                        encendidas: marcasAnilloPequeno(puntuacion: ps.puntuacion),
                        tamano: .pequeno,
                        contenido: .cifra(ps.puntuacion, palabra: TextosCuerpo.palabraNivel(niv), pie: nil),
                        etiquetaAccesible: ""
                    )
                    .frame(
                        width: tamanoTexto.isAccessibilitySize ? ladoAnilloEscalado : Espacio.anilloPequeno,
                        height: tamanoTexto.isAccessibilitySize ? ladoAnilloEscalado : Espacio.anilloPequeno
                    )
                    let texto = Text(TextosCuerpo.horasDormido(noche.minutosDormido))
                        .font(.subheadline)
                        .foregroundStyle(Color(DaysColor.tx2))
                    Group {
                        if tamanoTexto.isAccessibilitySize {
                            VStack(spacing: Espacio.elementoEnGrupo) { anillo; texto }
                        } else {
                            HStack(spacing: Espacio.grupo) { anillo; texto }
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(TextosCuerpo.etiquetaAccesibleSueno(
                        puntuacion: ps.puntuacion, nivel: niv, minutosDormido: noche.minutosDormido
                    ))
                    .accessibilityAddTraits(.isButton)
                } else {
                    Text("Sin datos de esta noche")
                        .font(.subheadline)
                        .foregroundStyle(Color(DaysColor.tx2))
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Tarjeta de Esfuerzo

    private var tarjetaEsfuerzo: some View {
        VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
            Text("Esfuerzo")
                .font(.headline)
                .foregroundStyle(Color(DaysColor.tx))
            Button { navegarEsfuerzo = true } label: {
                if let esf = modelo.esfuerzoHoy {
                    let palabra = TextosCuerpo.palabraEsfuerzo(esf.esfuerzo)
                    let anillo = AnilloMarcas(
                        encendidas: marcasAnilloPequeno(puntuacion: esf.esfuerzo),
                        tamano: .pequeno,
                        contenido: .cifra(esf.esfuerzo, palabra: palabra, pie: nil),
                        etiquetaAccesible: ""
                    )
                    .frame(
                        width: tamanoTexto.isAccessibilitySize ? ladoAnilloEscalado : Espacio.anilloPequeno,
                        height: tamanoTexto.isAccessibilitySize ? ladoAnilloEscalado : Espacio.anilloPequeno
                    )
                    let texto = Text(TextosCuerpo.activoPasivo(activo: esf.activo, pasivo: esf.pasivo))
                        .font(.subheadline)
                        .foregroundStyle(Color(DaysColor.tx2))
                    Group {
                        if tamanoTexto.isAccessibilitySize {
                            VStack(spacing: Espacio.elementoEnGrupo) { anillo; texto }
                        } else {
                            HStack(spacing: Espacio.grupo) { anillo; texto }
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(TextosCuerpo.etiquetaAccesibleEsfuerzo(esfuerzo: esf.esfuerzo))
                    .accessibilityAddTraits(.isButton)
                } else {
                    Text("Sin datos de hoy")
                        .font(.subheadline)
                        .foregroundStyle(Color(DaysColor.tx2))
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Tarjeta de Energía (c3.md, tarea 5)

    private var tarjetaEnergia: some View {
        VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
            Text("Energía")
                .font(.headline)
                .foregroundStyle(Color(DaysColor.tx))
            Button { seccion = .estresEnergia } label: {
                if let energia = modelo.energiaHoy {
                    VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
                        Text("\(Int(energia.ahora.rounded()))")
                            .font(.system(.title2, design: .rounded, weight: .semibold))
                            .foregroundStyle(Color(DaysColor.cuerpo))
                            .monospacedDigit()
                        CurvaEnergia(
                            puntos: energia.puntos.map { ($0.momento, $0.valor) },
                            ahora: energia.puntos.last?.momento,
                            pequena: true
                        )
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(TextosCuerpo.etiquetaAccesibleEnergiaTarjeta(
                        ahora: Int(energia.ahora.rounded())
                    ))
                    .accessibilityAddTraits(.isButton)
                } else {
                    Text("Sin datos de hoy")
                        .font(.subheadline)
                        .foregroundStyle(Color(DaysColor.tx2))
                }
            }
            .buttonStyle(.plain)
        }
        .environment(\.calendar, modelo.calendario)
        .environment(\.timeZone, modelo.calendario.timeZone)
        .environment(\.locale, Locale(identifier: "es_ES"))
    }

    // MARK: - Tarjeta de Estrés (c3.md, tarea 5)

    private var tarjetaEstres: some View {
        VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
            Text("Estrés")
                .font(.headline)
                .foregroundStyle(Color(DaysColor.tx))
            Button { seccion = .estresEnergia } label: {
                if let estres = modelo.estresHoy {
                    VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
                        HStack(alignment: .firstTextBaseline, spacing: Espacio.elementoEnGrupo) {
                            Text(formatearEstres(estres.estres))
                                .font(.system(.title2, design: .rounded, weight: .semibold))
                                .foregroundStyle(Color(DaysColor.cuerpo))
                                .monospacedDigit()
                            Text(TextosCuerpo.palabraEstres(estres.estres))
                                .font(.subheadline)
                                .foregroundStyle(Color(DaysColor.tx2))
                        }
                        BarraEstres24h(
                            tramos: estres.tramos,
                            resumenAccesible: TextosCuerpo.resumenBandas(estres.minutosPorBanda)
                        )
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(TextosCuerpo.etiquetaAccesibleEstresTarjeta(
                        estres: estres.estres, minutosPorBanda: estres.minutosPorBanda
                    ))
                    .accessibilityAddTraits(.isButton)
                } else {
                    Text("Sin datos de hoy")
                        .font(.subheadline)
                        .foregroundStyle(Color(DaysColor.tx2))
                }
            }
            .buttonStyle(.plain)
        }
    }

    private func formatearEstres(_ valor: Double) -> String {
        String(format: "%.1f", valor).replacingOccurrences(of: ".", with: ",")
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

/// Hoja para ocultar, mostrar y reordenar las tarjetas del Resumen.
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
            .navigationTitle("Editar tarjetas")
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

/// Pestaña Cuerpo con selector y menú de escenario (c1.md, tarea 5).
struct CuerpoTab: View {
    let hoy: Date
    let calendario: Calendar
    @AppStorage("escenarioDePrueba") private var escenarioRaw: String = EscenarioDePrueba.semanaNormal.rawValue
    @State private var seccion: SeccionCuerpo = .resumen

    private var escenario: EscenarioDePrueba {
        EscenarioDePrueba(rawValue: escenarioRaw) ?? .semanaNormal
    }

    var body: some View {
        NavigationStack {
            Group {
                switch seccion {
                case .resumen:
                    ResumenCuerpo(modelo: modeloActual, seccion: $seccion)
                case .sueno:
                    SuenoCuerpo(modelo: modeloActual)
                case .estresEnergia:
                    EstresEnergiaCuerpo(modelo: modeloActual)
                }
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Sección", selection: $seccion) {
                        Text("Resumen").tag(SeccionCuerpo.resumen)
                        Text("Sueño").tag(SeccionCuerpo.sueno)
                        Text("Estrés").tag(SeccionCuerpo.estresEnergia)
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 300)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(EscenarioDePrueba.allCases, id: \.self) { e in
                            Button {
                                escenarioRaw = e.rawValue
                            } label: {
                                if e == escenario {
                                    Label(e.titulo, systemImage: Icono.hecho)
                                } else {
                                    Text(e.titulo)
                                }
                            }
                        }
                    } label: {
                        Label("Datos de prueba", systemImage: "flask")
                    }
                }
            }
        }
    }

    private var modeloActual: ModeloCuerpo {
        let fuente = escenario.fuente(hoy: hoy, calendario: calendario)
        return ModeloCuerpo(fuente: fuente, hoy: hoy, calendario: calendario)
    }
}
#endif
