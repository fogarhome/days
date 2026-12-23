import SwiftUI

/// Teclado de days: letras en español y dictado (DesignSystem, sin DaysCore).
/// El controlador (UIInputViewController) aloja esta vista y conecta las acciones.
public struct TecladoDictado: View {
    public enum Aspecto: Sendable {
        case listo, escuchando, transcribiendo, noDisponible
        case sinAccesoCompleto, configurar, faltaFinal
    }

    public enum Mayusculas: Sendable { case no, una, bloqueo }
    public enum Pagina: Sendable { case letras, numeros, simbolos }
    public enum Intro: Sendable { case salto, buscar, ir, enviar, hecho }

    /// Lo que se enseña. Las letras siguen funcionando aunque el dictado no esté disponible.
    public struct Estado: Sendable {
        public var aspecto: Aspecto
        public var mayusculas: Mayusculas
        public var intro: Intro
        public var globo: Bool
        public var ultimoDictado: Bool
        /// Volumen de la voz, de 0 a 1.
        public var nivel: Double

        public init(
            aspecto: Aspecto, mayusculas: Mayusculas = .no, intro: Intro = .salto,
            globo: Bool = false, ultimoDictado: Bool = false, nivel: Double = 0
        ) {
            self.aspecto = aspecto
            self.mayusculas = mayusculas
            self.intro = intro
            self.globo = globo
            self.ultimoDictado = ultimoDictado
            self.nivel = nivel
        }
    }

    public enum Accion: Sendable, Equatable {
        case escribir(String), espacio, borrar, intro, mayusculas, bloquearMayusculas, globo
        case dictar, parar, cancelar, ajustes, insertarUltimo
    }

    private let estado: Estado
    private let hacer: (Accion) -> Void
    @State private var pagina: Pagina
    /// Tecla con las variantes abiertas: se dibuja por encima de las demás.
    @State private var conVariantes: String?

    public init(estado: Estado, pagina: Pagina = .letras, hacer: @escaping (Accion) -> Void) {
        self.estado = estado
        self.hacer = hacer
        _pagina = State(initialValue: pagina)
    }

    public var body: some View {
        Group {
            switch estado.aspecto {
            case .escuchando, .transcribiendo: panelVoz
            default: letras
            }
        }
        .padding(.horizontal, Espacio.entreTeclas)
        .padding(.bottom, Espacio.entreTeclas)
        .frame(maxWidth: .infinity)
        .frame(height: Espacio.altoTeclado)
        .onChange(of: anuncio) { _, nuevo in
            if let nuevo { AccessibilityNotification.Announcement(nuevo).post() }
        }
        // En un teclado, lo del todo transparente no recibe toques.
        .background(Color.black.opacity(0.001))
        // Como el teclado del sistema, las teclas no crecen con el tamaño de letra.
        .dynamicTypeSize(.large)
    }

    /// Lo que VoiceOver dice al cambiar: el panel aparece sin que el foco se mueva.
    private var anuncio: String? {
        switch estado.aspecto {
        case .escuchando, .transcribiendo: textoVoz
        default: aviso
        }
    }

    private var textoVoz: String {
        estado.aspecto == .escuchando ? "Escuchando…" : "Escribiendo lo que has dicho…"
    }

    // MARK: - Dictando

    private var panelVoz: some View {
        let escuchando = estado.aspecto == .escuchando
        return VStack {
            HStack {
                if escuchando {
                    BotonRedondo(icono: Icono.cerrar, etiqueta: "Cancelar dictado", principal: false) { hacer(.cancelar) }
                    Spacer()
                    BotonRedondo(icono: Icono.hecho, etiqueta: "Terminar y escribir", principal: true) { hacer(.parar) }
                }
            }
            .frame(height: Espacio.barraTeclado)
            Spacer()
            OndasVoz(nivel: escuchando ? estado.nivel : 0)
                .opacity(escuchando ? 1 : 0.5)
            Text(textoVoz)
                .font(.headline)
                .foregroundStyle(Color(DaysColor.tx))
                .padding(.top, Espacio.margen)
            Spacer()
            Spacer()
            if estado.globo {
                TeclaFuncion(icono: Icono.globo, etiqueta: "Cambiar de teclado") { hacer(.globo) }
                    .frame(width: Espacio.botonCristal)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, Espacio.entreTeclas)
    }

    // MARK: - Letras

    private var letras: some View {
        GeometryReader { geo in
            let ancho = (geo.size.width - 9 * Espacio.entreTeclas) / 10
            VStack(spacing: Espacio.entreFilas) {
                barra
                    .frame(height: Espacio.barraTeclado)
                    .padding(.bottom, -Espacio.entreFilas)
                fila(filas[0], ancho: ancho)
                fila(filas[1], ancho: ancho)
                HStack(spacing: Espacio.entreTeclas) {
                    teclaIzquierda
                    Spacer(minLength: 0)
                    fila(filas[2], ancho: pagina == .letras ? ancho : ancho * 1.25)
                    Spacer(minLength: 0)
                    TeclaBorrar { hacer(.borrar) }
                        .frame(width: ancho * 1.3)
                }
                .zIndex(filas[2].contains { $0 == conVariantes } ? 1 : 0)
                filaInferior(ancho: ancho)
            }
        }
    }

    private var barra: some View {
        HStack(spacing: Espacio.entreTeclas) {
            BotonRedondo(icono: Icono.ajustes, etiqueta: "Ajustes de dictado", principal: false) { hacer(.ajustes) }
            Spacer(minLength: 0)
            if estado.ultimoDictado {
                Button { hacer(.insertarUltimo) } label: {
                    Label("Insertar último dictado", systemImage: Icono.anadir)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color(DaysColor.tx))
                        .padding(.horizontal, Espacio.pastillaH)
                        .frame(minHeight: Espacio.botonCristal)
                        .glassEffect(.regular.interactive(), in: .capsule)
                }
                .buttonStyle(.plain)
            } else if let aviso {
                Text(aviso)
                    .font(.footnote)
                    .foregroundStyle(Color(DaysColor.tx2))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
            BotonRedondo(icono: Icono.dictadoLleno, etiqueta: "Dictado", principal: true) { hacer(.dictar) }
                .accessibilityHint(aviso ?? "")
        }
        .padding(.horizontal, Espacio.entreTeclas)
    }

    private var aviso: String? {
        switch estado.aspecto {
        case .listo, .escuchando, .transcribiendo: nil
        case .noDisponible: "No hay conexión con el dictado. Toca el micro para reintentar."
        case .sinAccesoCompleto: "Para dictar, permite el acceso completo en Ajustes"
        case .configurar: "Toca el micro para configurar el dictado"
        case .faltaFinal: "Puede faltar el final"
        }
    }

    private func fila(_ teclas: [String], ancho: CGFloat) -> some View {
        HStack(spacing: Espacio.entreTeclas) {
            ForEach(Array(teclas.enumerated()), id: \.element) { indice, letra in
                TeclaLetra(
                    texto: conMayusculas(letra),
                    variantes: (Self.variantes[letra] ?? []).map(conMayusculas),
                    haciaLaDerecha: indice < teclas.count / 2,
                    abierta: Binding(
                        get: { conVariantes == letra },
                        set: { conVariantes = $0 ? letra : nil }
                    )
                ) { hacer(.escribir($0)) }
                    .frame(width: ancho)
                    .zIndex(conVariantes == letra ? 1 : 0)
            }
        }
        .zIndex(teclas.contains { $0 == conVariantes } ? 1 : 0)
    }

    @ViewBuilder private var teclaIzquierda: some View {
        switch pagina {
        case .letras:
            TeclaFuncion(
                icono: [.no: Icono.mayus, .una: Icono.mayusUna, .bloqueo: Icono.mayusBloqueo][estado.mayusculas],
                etiqueta: "Mayúsculas",
                resaltada: estado.mayusculas != .no
            ) { hacer(.mayusculas) }
                .simultaneousGesture(TapGesture(count: 2).onEnded { hacer(.bloquearMayusculas) })
                .accessibilityValue([.no: "No", .una: "Una letra", .bloqueo: "Bloqueadas"][estado.mayusculas] ?? "")
                .accessibilityAction(named: "Bloquear mayúsculas") { hacer(.bloquearMayusculas) }
        case .numeros:
            TeclaFuncion(texto: "#+=", etiqueta: "Símbolos") { pagina = .simbolos }
        case .simbolos:
            TeclaFuncion(texto: "123", etiqueta: "Números") { pagina = .numeros }
        }
    }

    private func filaInferior(ancho: CGFloat) -> some View {
        HStack(spacing: Espacio.entreTeclas) {
            TeclaFuncion(
                texto: pagina == .letras ? "123" : "ABC",
                etiqueta: pagina == .letras ? "Números" : "Letras"
            ) { pagina = pagina == .letras ? .numeros : .letras }
                .frame(width: ancho * 2.3)
            if estado.globo {
                TeclaFuncion(icono: Icono.globo, etiqueta: "Cambiar de teclado") { hacer(.globo) }
                    .frame(width: ancho * 1.3)
            }
            TeclaFuncion(texto: "days", etiqueta: "Espacio", clara: true) {
                hacer(.espacio)
                pagina = .letras
            }
            TeclaFuncion(
                icono: iconoIntro.0, etiqueta: iconoIntro.1, destacada: estado.intro != .salto
            ) { hacer(.intro) }
                .frame(width: ancho * 2.3)
        }
    }

    private var iconoIntro: (String, String) {
        switch estado.intro {
        case .salto: (Icono.intro, "Intro")
        case .buscar: (Icono.buscar, "Buscar")
        case .ir: (Icono.ir, "Ir")
        case .enviar: (Icono.enviar, "Enviar")
        case .hecho: (Icono.hecho, "Hecho")
        }
    }

    private func conMayusculas(_ letra: String) -> String {
        pagina == .letras && estado.mayusculas != .no ? letra.uppercased() : letra
    }

    private var filas: [[String]] {
        let texto: [String] = switch pagina {
        case .letras: ["qwertyuiop", "asdfghjklñ", "zxcvbnm"]
        case .numeros: ["1234567890", "-/:;()€&@\"", ".,¿?¡!"]
        case .simbolos: ["[]{}#%^*+=", "_\\|~<>$£¥•", ".,¿?¡!"]
        }
        return texto.map { $0.map(String.init) }
    }

    /// Al mantener pulsada. La primera es la que sale sin mover el dedo.
    private static let variantes: [String: [String]] = [
        "a": ["á", "à", "ä"], "e": ["é", "è", "ë"], "i": ["í", "ì", "ï"],
        "o": ["ó", "ò", "ö"], "u": ["ú", "ü", "ù"], "n": ["ñ"], "c": ["ç"],
    ]
}

// MARK: - Piezas

private struct BotonRedondo: View {
    let icono: String
    let etiqueta: String
    let principal: Bool
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            Image(systemName: icono)
                .font(.system(size: Espacio.iconoTecla, weight: .medium))
                .foregroundStyle(Color(principal ? DaysColor.bg : DaysColor.tx))
                .frame(width: Espacio.botonCristal, height: Espacio.botonCristal)
                .contentShape(Circle())
                .glassEffect(
                    principal ? .regular.tint(Color(DaysColor.tx)).interactive() : .regular.interactive(),
                    in: .circle
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(etiqueta)
    }
}

private struct FondoTecla: View {
    var token: Token? = DaysColor.tecla
    var body: some View {
        RoundedRectangle(cornerRadius: Radio.tecla, style: .continuous)
            .fill(token.map { Color($0) } ?? .clear)
    }
}

/// Tecla de función: responde al soltar.
private struct TeclaFuncion: View {
    var icono: String?
    var texto = ""
    let etiqueta: String
    var clara = false
    var resaltada = false
    var destacada = false
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            Group {
                if let icono { Image(systemName: icono).font(.system(size: Espacio.iconoTecla)) } else { Text(texto).font(.body) }
            }
            .foregroundStyle(Color(destacada || resaltada ? DaysColor.bg : DaysColor.tx))
            .frame(maxWidth: .infinity, minHeight: Espacio.altoTecla, maxHeight: Espacio.altoTecla)
            .background(FondoTecla(token: destacada || resaltada ? DaysColor.tx : clara ? DaysColor.tecla : DaysColor.teclaSuave))
            .contentShape(Rectangle())
        }
        .buttonStyle(PulsacionTecla())
        .accessibilityLabel(etiqueta)
    }
}

private struct PulsacionTecla: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Letra: escribe al soltar y, si se mantiene, ofrece sus variantes con tilde.
private struct TeclaLetra: View {
    let texto: String
    let variantes: [String]
    let haciaLaDerecha: Bool
    @Binding var abierta: Bool
    let escribir: (String) -> Void

    @State private var elegida = 0
    @State private var espera: Task<Void, Never>?
    @GestureState private var pulsada = false

    private let anchoVariante = Espacio.toqueMinimo

    var body: some View {
        Text(texto)
            .font(.system(size: Espacio.letraTecla))
            .foregroundStyle(Color(DaysColor.tx))
            .frame(maxWidth: .infinity)
            .frame(height: Espacio.altoTecla)
            .background(FondoTecla())
            .opacity(pulsada ? 0.6 : 1)
            // El hueco entre teclas también cuenta: así no se pierden toques al escribir rápido.
            .contentShape(Rectangle().inset(by: -Espacio.entreTeclas / 2))
            .gesture(toque)
            .overlay(alignment: haciaLaDerecha ? .bottomLeading : .bottomTrailing) {
                if abierta { panel.fixedSize().offset(y: -Espacio.altoTecla - Espacio.entreTeclas) }
            }
            .onChange(of: pulsada) { _, ahora in
                // También cuando iOS cancela el toque a medias.
                if !ahora { espera?.cancel(); espera = nil; abierta = false }
            }
            .accessibilityElement()
            .accessibilityLabel(texto)
            .accessibilityAddTraits(.isKeyboardKey)
            .accessibilityAction { escribir(texto) }
            .accessibilityActions {
                ForEach(variantes, id: \.self) { v in Button(v) { escribir(v) } }
            }
    }

    private var toque: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($pulsada) { _, pulsada, _ in pulsada = true }
            .onChanged { valor in
                if espera == nil, !variantes.isEmpty {
                    elegida = 0
                    espera = Task {
                        try? await Task.sleep(for: .milliseconds(350))
                        if !Task.isCancelled { abierta = true }
                    }
                }
                guard abierta else { return }
                let pasos = Int((valor.translation.width * (haciaLaDerecha ? 1 : -1) / anchoVariante).rounded())
                elegida = min(max(pasos, 0), variantes.count - 1)
            }
            .onEnded { _ in
                espera?.cancel()
                espera = nil
                escribir(abierta ? variantes[elegida] : texto)
                abierta = false
            }
    }

    private var panel: some View {
        let orden = haciaLaDerecha ? Array(variantes.enumerated()) : variantes.enumerated().reversed()
        return HStack(spacing: 0) {
            ForEach(orden, id: \.offset) { indice, variante in
                Text(variante)
                    .font(.system(size: Espacio.letraTecla))
                    .foregroundStyle(Color(indice == elegida ? DaysColor.bg : DaysColor.tx))
                    .frame(width: anchoVariante, height: Espacio.altoTecla)
                    .background(FondoTecla(token: indice == elegida ? DaysColor.tx : nil))
            }
        }
        .glassEffect(.regular, in: .rect(cornerRadius: Radio.tecla))
    }
}

/// Borra al tocar y sigue borrando mientras se mantiene.
private struct TeclaBorrar: View {
    let borrar: () -> Void
    @State private var repeticion: Task<Void, Never>?
    @GestureState private var pulsada = false

    var body: some View {
        Image(systemName: Icono.borrar)
            .font(.system(size: Espacio.iconoTecla))
            .foregroundStyle(Color(DaysColor.tx))
            .frame(maxWidth: .infinity)
            .frame(height: Espacio.altoTecla)
            .background(FondoTecla(token: DaysColor.teclaSuave))
            .opacity(pulsada ? 0.6 : 1)
            .contentShape(Rectangle().inset(by: -Espacio.entreTeclas / 2))
            .gesture(DragGesture(minimumDistance: 0).updating($pulsada) { _, p, _ in p = true })
            .onChange(of: pulsada) { _, ahora in
                repeticion?.cancel()
                guard ahora else { return }
                borrar()
                repeticion = Task {
                    try? await Task.sleep(for: .milliseconds(450))
                    while !Task.isCancelled {
                        borrar()
                        try? await Task.sleep(for: .milliseconds(80))
                    }
                }
            }
            .onDisappear { repeticion?.cancel() }
            .accessibilityElement()
            .accessibilityLabel("Borrar")
            .accessibilityAddTraits(.isKeyboardKey)
            .accessibilityAction(.default, borrar)
    }
}

/// Barras que siguen el volumen de la voz. No se mueven solas (DESIGN.md §5: sin bucles).
private struct OndasVoz: View {
    let nivel: Double
    @Environment(\.accessibilityReduceMotion) private var reducir
    private static let forma: [CGFloat] = [0.25, 0.4, 0.6, 0.85, 1, 0.9, 0.7, 0.5, 0.35, 0.25]

    var body: some View {
        HStack(spacing: Espacio.entreTeclas) {
            ForEach(Self.forma.indices, id: \.self) { i in
                Capsule()
                    .fill(Color(DaysColor.tx))
                    .frame(
                        width: Espacio.entreTeclas,
                        height: Espacio.entreTeclas + Self.forma[i] * (reducir ? 0.3 : nivel) * Espacio.iconoGrande
                    )
            }
        }
        .frame(height: Espacio.iconoGrande + Espacio.entreTeclas)
        .animation(reducir ? nil : .easeOut(duration: 0.1), value: nivel)
        .accessibilityHidden(true)
    }
}
