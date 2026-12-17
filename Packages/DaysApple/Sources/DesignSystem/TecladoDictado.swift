import SwiftUI

/// Componente visual del teclado de dictado (DesignSystem, sin DaysCore).
/// El controlador del teclado (UIInputViewController) aloja esta vista y conecta las acciones.
public struct TecladoDictado: View {
    public enum Aspecto: Sendable {
        case listo, escuchando, transcribiendo, noDisponible
        case sinAccesoCompleto, configurar, faltaFinal
    }

    private let aspecto: Aspecto
    private let globo: Bool
    private let ultimoDictado: Bool
    private let micro: () -> Void
    private let globoAccion: () -> Void
    private let espacio: () -> Void
    private let borrar: () -> Void
    private let intro: () -> Void
    private let ajustes: () -> Void
    private let insertarUltimo: () -> Void

    @ScaledMetric(relativeTo: .title2) private var iconoMicro: CGFloat = Espacio.iconoMicro

    public init(
        aspecto: Aspecto,
        globo: Bool,
        ultimoDictado: Bool,
        micro: @escaping () -> Void,
        globoAccion: @escaping () -> Void,
        espacio: @escaping () -> Void,
        borrar: @escaping () -> Void,
        intro: @escaping () -> Void,
        ajustes: @escaping () -> Void,
        insertarUltimo: @escaping () -> Void
    ) {
        self.aspecto = aspecto
        self.globo = globo
        self.ultimoDictado = ultimoDictado
        self.micro = micro
        self.globoAccion = globoAccion
        self.espacio = espacio
        self.borrar = borrar
        self.intro = intro
        self.ajustes = ajustes
        self.insertarUltimo = insertarUltimo
    }

    public var body: some View {
        VStack(spacing: Espacio.elementoEnGrupo) {
            Spacer(minLength: 0)

            if ultimoDictado {
                botonInsertarUltimo
            }

            Text(textoEstado)
                .font(.footnote)
                .foregroundStyle(Color(colorEstado))
                .multilineTextAlignment(.center)

            botonMicro

            Spacer(minLength: 0)

            filaBotones
        }
        .padding(.horizontal, Espacio.margen / 2)
        .padding(.vertical, Espacio.elementoEnGrupo)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(DaysColor.bg))
    }

    // MARK: - Micrófono

    private var botonMicro: some View {
        Button(action: micro) {
            Image(systemName: Icono.dictado)
                .font(.system(size: iconoMicro))
                .foregroundStyle(Color(colorMicro))
                .frame(
                    width: Espacio.iconoGrande + Espacio.margen,
                    height: Espacio.iconoGrande + Espacio.margen
                )
                .background(Circle().fill(Color(DaysColor.sel)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(etiquetaMicro)
        .disabled(aspecto == .transcribiendo || aspecto == .faltaFinal)
    }

    // MARK: - Fila de teclas

    private var filaBotones: some View {
        HStack(spacing: Espacio.elementoEnGrupo) {
            if globo {
                botonTecla(icono: Icono.globo, accion: globoAccion, etiqueta: "Cambiar teclado")
            }
            botonTecla(icono: Icono.ajustes, accion: ajustes, etiqueta: "Ajustes de dictado")
            botonEspacio
            botonTecla(icono: Icono.borrar, accion: borrar, etiqueta: "Borrar")
            botonTecla(icono: Icono.intro, accion: intro, etiqueta: "Intro")
        }
    }

    private var botonEspacio: some View {
        Button(action: espacio) {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: Espacio.toqueMinimo)
                .background(teclaFondo)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Espacio")
    }

    private func botonTecla(
        icono: String,
        accion: @escaping () -> Void,
        etiqueta: String
    ) -> some View {
        Button(action: accion) {
            Image(systemName: icono)
                .font(.system(size: Espacio.iconoTecla))
                .foregroundStyle(Color(DaysColor.tx))
                .frame(width: Espacio.toqueMinimo, height: Espacio.toqueMinimo)
                .background(teclaFondo)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(etiqueta)
    }

    @ViewBuilder
    private var teclaFondo: some View {
        RoundedRectangle(cornerRadius: Radio.tecla)
            .fill(Color(DaysColor.glass))
            .overlay(
                RoundedRectangle(cornerRadius: Radio.tecla)
                    .stroke(Color(DaysColor.glassBorde), lineWidth: Trazo.fino)
            )
    }

    // MARK: - Insertar último dictado

    private var botonInsertarUltimo: some View {
        Button(action: insertarUltimo) {
            Text("Insertar último dictado")
                .font(.caption)
                .foregroundStyle(Color(DaysColor.cuerpo))
                .padding(.horizontal, Espacio.pastillaH)
                .padding(.vertical, Espacio.elementoEnGrupo)
                .background(
                    Capsule()
                        .stroke(Color(DaysColor.cuerpo), lineWidth: Trazo.fino)
                )
        }
        .buttonStyle(.plain)
        .frame(minHeight: Espacio.toqueMinimo)
        .contentShape(Capsule())
        .accessibilityLabel("Insertar último dictado")
    }

    // MARK: - Texto y color según aspecto

    private var textoEstado: String {
        switch aspecto {
        case .listo: "Toca para dictar"
        case .escuchando: "Escuchando…"
        case .transcribiendo: "Transcribiendo…"
        case .noDisponible: "No disponible ahora"
        case .sinAccesoCompleto: "Permite el acceso completo en Ajustes"
        case .configurar: "Configura el dictado en days"
        case .faltaFinal: "Puede faltar el final"
        }
    }

    private var colorMicro: Token {
        switch aspecto {
        case .escuchando: DaysColor.cuerpo
        case .transcribiendo, .noDisponible, .faltaFinal: DaysColor.tx2
        default: DaysColor.tx
        }
    }

    private var colorEstado: Token {
        switch aspecto {
        case .faltaFinal: DaysColor.cuerpo
        default: DaysColor.tx2
        }
    }

    private var etiquetaMicro: String {
        switch aspecto {
        case .listo: "Dictar"
        case .faltaFinal: "Puede faltar el final"
        case .escuchando: "Parar dictado"
        case .transcribiendo: "Transcribiendo"
        case .noDisponible: "No disponible"
        case .sinAccesoCompleto: "Permitir acceso completo"
        case .configurar: "Configurar dictado"
        }
    }
}
