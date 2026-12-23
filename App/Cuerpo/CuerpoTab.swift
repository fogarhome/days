#if !TIENDA
import DesignSystem
import SwiftUI

/// Pestaña Cuerpo: elige de dónde salen los datos y los carga (c1.md, tarea 5; k5.md, tarea 4).
struct CuerpoTab: View {
    let calendario: Calendar
    var leer: LectorSalud = lectorDeSalud

    @AppStorage("escenarioDePrueba") private var elegida = EscenarioDePrueba.semanaNormal.rawValue
    @AppStorage("cuerpoConSalud") private var conSalud = false
    @State private var carga: CargaCuerpo = .cargando
    @State private var hora = Date()
    @State private var cargada: Peticion?
    @Environment(\.scenePhase) private var fase

    private struct Peticion: Hashable {
        let procedencia: ProcedenciaCuerpo
        let hora: Date
    }

    private var procedencia: ProcedenciaCuerpo {
        conSalud ? .salud : .prueba(EscenarioDePrueba(rawValue: elegida) ?? .semanaNormal)
    }

    private var peticion: Peticion { Peticion(procedencia: procedencia, hora: hora) }

    var body: some View {
        ContenidoCuerpo(carga: carga, procedencia: procedencia, elegir: elegir) { hora = Date() }
            .task(id: peticion) { await cargar(peticion) }
            .onChange(of: fase) { _, nueva in
                if nueva == .active, tocaRecargar(cargado: hora, ahora: Date(), calendario: calendario) {
                    hora = Date()
                }
            }
    }

    private func elegir(_ nueva: ProcedenciaCuerpo) {
        switch nueva {
        case .salud: conSalud = true
        case .prueba(let escenario):
            conSalud = false
            elegida = escenario.rawValue
        }
    }

    private func cargar(_ peticion: Peticion) async {
        // `task` se repite al volver a la pestaña: lo ya cargado se queda.
        guard cargada != peticion else { return }
        // Al recargar lo mismo se sigue viendo lo anterior; al cambiar de datos, no.
        if case .lista = carga, cargada?.procedencia == peticion.procedencia {} else { carga = .cargando }
        let nueva = await cargarCuerpo(peticion.procedencia, hoy: peticion.hora, calendario: calendario, leer: leer)
        guard !Task.isCancelled else { return }
        carga = nueva
        cargada = peticion
    }
}

/// Lo que se ve en la pestaña, sin saber cómo se carga.
struct ContenidoCuerpo: View {
    let carga: CargaCuerpo
    let procedencia: ProcedenciaCuerpo
    let elegir: (ProcedenciaCuerpo) -> Void
    let reintentar: () -> Void
    @State private var seccion: SeccionCuerpo = .resumen

    var body: some View {
        NavigationStack {
            contenido
                .safeAreaInset(edge: .top) {
                    Text(TextosCuerpo.procedencia(procedencia))
                        .font(.footnote)
                        .foregroundStyle(Color(DaysColor.tx2))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Espacio.margen)
                }
                .toolbar {
                    if case .lista = carga { ToolbarItem(placement: .principal) { selector } }
                    ToolbarItem(placement: .topBarTrailing) { menuDeDatos }
                }
        }
    }

    @ViewBuilder private var contenido: some View {
        switch carga {
        case .cargando:
            ProgressView(procedencia == .salud ? TextosCuerpo.leyendoSalud : TextosCuerpo.preparandoPrueba)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(DaysColor.bg))
                .navigationTitle("Cuerpo")
        case .sinDatos:
            ContentUnavailableView {
                Label(TextosCuerpo.sinDatosTitulo, systemImage: Icono.salud)
            } description: {
                Text(TextosCuerpo.sinDatosTexto)
            } actions: {
                Button(TextosCuerpo.reintentar, action: reintentar).buttonStyle(.bordered)
                Button(TextosCuerpo.usarPrueba) { elegir(.prueba(.semanaNormal)) }
            }
            .tint(Color(DaysColor.tx))
            .navigationTitle("Cuerpo")
            .background(Color(DaysColor.bg))
        case .lista(let modelo):
            switch seccion {
            case .resumen: ResumenCuerpo(modelo: modelo, seccion: $seccion)
            case .sueno: SuenoCuerpo(modelo: modelo)
            case .estresEnergia: EstresEnergiaCuerpo(modelo: modelo)
            }
        }
    }

    private var selector: some View {
        Picker("Sección", selection: $seccion) {
            Text("Resumen").tag(SeccionCuerpo.resumen)
            Text("Sueño").tag(SeccionCuerpo.sueno)
            Text("Estrés").tag(SeccionCuerpo.estresEnergia)
        }
        .pickerStyle(.segmented)
        .frame(maxWidth: 300)
    }

    private var menuDeDatos: some View {
        Menu {
            opcion(TextosCuerpo.misDatos, .salud)
            Section("Datos de prueba") {
                ForEach(EscenarioDePrueba.allCases, id: \.self) { opcion($0.titulo, .prueba($0)) }
            }
        } label: {
            Label("Elegir datos", systemImage: Icono.datosDePrueba)
        }
    }

    private func opcion(_ titulo: String, _ opcion: ProcedenciaCuerpo) -> some View {
        Button { elegir(opcion) } label: {
            if opcion == procedencia { Label(titulo, systemImage: Icono.hecho) } else { Text(titulo) }
        }
    }
}
#endif
