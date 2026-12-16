#if !TIENDA
import DesignSystem
import Dictado
import SwiftUI

/// Pantalla de ajustes de dictado. Se abre como hoja desde `days://dictado`.
struct PantallaDictado: View {
    @Bindable var ajustes: AjustesDictado

    @State private var direccion: String
    @State private var clave: String
    @State private var direccionNoValida: Bool
    @State private var editando = false

    init(ajustes: AjustesDictado, direccionNoValida: Bool = false) {
        self.ajustes = ajustes
        self._direccion = State(initialValue: "")
        self._clave = State(initialValue: "")
        self._direccionNoValida = State(initialValue: direccionNoValida)
    }

    var body: some View {
        NavigationStack {
            Form {
                seccionProveedor
                if ajustes.configurado && !editando {
                    seccionConfigurado
                } else {
                    seccionFormulario
                }
                seccionTeclado
            }
            .scrollContentBackground(.hidden)
            .background(Color(DaysColor.bg))
            .navigationTitle(TextosDictado.titulo)
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: - Secciones

    private var seccionProveedor: some View {
        Section {
            Label(TextosDictado.proveedorGateway, systemImage: Icono.dictado)
                .foregroundStyle(Color(DaysColor.tx))
        }
    }

    private var seccionConfigurado: some View {
        Section {
            HStack {
                Label(TextosDictado.configurado, systemImage: Icono.hecho)
                    .foregroundStyle(Color(DaysColor.tx))
                Spacer()
                if let base = ajustes.gateway?.base.host {
                    Text(base)
                        .foregroundStyle(Color(DaysColor.tx2))
                        .font(.footnote)
                }
            }
            Button {
                if let base = ajustes.gateway?.base {
                    direccion = base.host ?? ""
                    if let puerto = base.port, puerto != 8004 {
                        direccion += ":\(puerto)"
                    }
                }
                clave = ""
                editando = true
            } label: {
                Label(TextosDictado.cambiar, systemImage: Icono.editar)
            }
            Button(role: .destructive) {
                ajustes.olvidar()
                direccion = ""
                clave = ""
                direccionNoValida = false
            } label: {
                Label(TextosDictado.olvidar, systemImage: Icono.cerrar)
            }
        }
    }

    private var seccionFormulario: some View {
        Section {
            TextField(TextosDictado.direccion, text: $direccion, prompt: Text(TextosDictado.direccionPlaceholder))
                .textContentType(.URL)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .foregroundStyle(Color(DaysColor.tx))

            SecureField(TextosDictado.clave, text: $clave)
                .textContentType(.password)
                .foregroundStyle(Color(DaysColor.tx))

            Text(TextosDictado.ayudaClave)
                .font(.caption)
                .foregroundStyle(Color(DaysColor.tx2))

            if direccionNoValida {
                Text(TextosDictado.direccionNoValida)
                    .font(.caption)
                    .foregroundStyle(Color(DaysColor.cuerpo))
            }

            Button {
                if ajustes.guardarGateway(direccion: direccion, clave: clave) {
                    direccionNoValida = false
                    editando = false
                } else {
                    direccionNoValida = true
                }
            } label: {
                Label(TextosDictado.guardar, systemImage: Icono.hecho)
            }
            .disabled(direccion.isEmpty || clave.isEmpty)
        }
    }

    private var seccionTeclado: some View {
        Section(TextosDictado.activarTeclado) {
            pasoTeclado(1, TextosDictado.paso1)
            pasoTeclado(2, TextosDictado.paso2)
            pasoTeclado(3, TextosDictado.paso3)
        }
    }

    private func pasoTeclado(_ numero: Int, _ texto: String) -> some View {
        Label {
            Text(texto)
                .font(.footnote)
                .foregroundStyle(Color(DaysColor.tx2))
        } icon: {
            Text("\(numero)")
                .font(.caption2.bold())
                .foregroundStyle(Color(DaysColor.tx))
        }
    }
}

#Preview("Sin configurar") {
    PantallaDictado(ajustes: AjustesDictado())
        .preferredColorScheme(.dark)
}
#endif
