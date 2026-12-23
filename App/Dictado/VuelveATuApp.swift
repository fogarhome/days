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

            if estado == .escuchando || estado == .transcribiendo {
                Text(textoEstado)
                    .font(.headline)
                    .foregroundStyle(Color(DaysColor.tx2))
            }

            Text(titulo)
                .font(.title2.bold())
                .foregroundStyle(Color(DaysColor.tx))
                .multilineTextAlignment(.center)

            if let descripcion {
                Text(descripcion)
                    .font(.subheadline)
                    .foregroundStyle(Color(DaysColor.tx2))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Espacio.margen)
            }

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

    private var titulo: String {
        switch estado {
        case .noDisponible: TextosDictado.sinConexion
        case .sinSesion: TextosDictado.encendiendo
        default: TextosDictado.vuelveATuApp
        }
    }

    /// Mientras se enciende el micrófono no se invita a volver: iOS no dejaría encenderlo fuera.
    private var descripcion: String? {
        switch estado {
        case .noDisponible: TextosDictado.sinConexionDescripcion
        case .sinSesion: nil
        default: TextosDictado.vuelveDescripcion
        }
    }

    private var textoEstado: String {
        switch estado {
        case .escuchando: TextosDictado.escuchando
        default: TextosDictado.transcribiendo
        }
    }
}

#Preview("VuelveATuApp") {
    VuelveATuApp(estado: .listo, cerrarSesion: {})
        .preferredColorScheme(.dark)
}
#endif
