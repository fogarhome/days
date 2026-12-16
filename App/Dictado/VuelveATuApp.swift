#if !TIENDA
import DesignSystem
import Dictado
import SwiftUI

/// Vista que se muestra mientras la sesión de dictado está activa.
/// Indica a la persona que vuelva a su app y ofrece terminar la sesión.
struct VuelveATuApp: View {
    let estado: EstadoDictado
    let cerrarSesion: () -> Void

    @ScaledMetric(relativeTo: .largeTitle) private var iconoEscalado = Espacio.iconoGrande

    var body: some View {
        VStack(spacing: Espacio.grupo) {
            Spacer()

            Image(systemName: Icono.dictado)
                .font(.system(size: iconoEscalado))
                .foregroundStyle(Color(DaysColor.tx))
                .accessibilityHidden(true)

            Text(textoEstado)
                .font(.title2)
                .foregroundStyle(Color(DaysColor.tx))
                .multilineTextAlignment(.center)

            Text(TextosDictado.vuelveDescripcion)
                .font(.subheadline)
                .foregroundStyle(Color(DaysColor.tx2))
                .multilineTextAlignment(.center)

            Spacer()

            Button(role: .destructive) {
                cerrarSesion()
            } label: {
                Label(TextosDictado.terminarSesion, systemImage: Icono.cerrar)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .padding(.horizontal, Espacio.margen)
            .padding(.bottom, Espacio.grupo)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(DaysColor.bg))
    }

    private var textoEstado: String {
        switch estado {
        case .escuchando: TextosDictado.escuchando
        case .transcribiendo: TextosDictado.transcribiendo
        case .listo: TextosDictado.vuelveATuApp
        default: TextosDictado.vuelveATuApp
        }
    }
}

#Preview("VuelveATuApp") {
    VuelveATuApp(estado: .listo, cerrarSesion: {})
        .preferredColorScheme(.dark)
}
#endif
