#if !TIENDA
import DesignSystem
import SwiftUI

/// Pestaña Cuerpo: elige de dónde salen los datos y los carga (c1.md, tarea 5; k5.md, tarea 4).
struct CuerpoTab: View {
    @AppStorage("escenarioDePrueba") private var escenario = EscenarioDePrueba.semanaNormal.rawValue
    @AppStorage("cuerpoConSalud") private var conSalud = false
    @State private var cargador: CargadorCuerpo
    @Environment(\.scenePhase) private var fase

    init(calendario: Calendar) {
        let guardado = UserDefaults.standard.string(forKey: "escenarioDePrueba")
        let procedencia: ProcedenciaCuerpo = UserDefaults.standard.bool(forKey: "cuerpoConSalud")
            ? .salud : .prueba(guardado.flatMap(EscenarioDePrueba.init) ?? .semanaNormal)
        _cargador = State(initialValue: CargadorCuerpo(procedencia: procedencia, calendario: calendario))
    }

    var body: some View {
        ContenidoCuerpo(
            carga: cargador.carga, procedencia: cargador.procedencia,
            prueba: EscenarioDePrueba(rawValue: escenario) ?? .semanaNormal, elegir: elegir
        )
            .onAppear { cargador.ponerAlDia() }
            .onChange(of: fase) { _, nueva in
                if nueva == .active { cargador.ponerAlDia() }
            }
    }

    private func elegir(_ nueva: ProcedenciaCuerpo) {
        conSalud = nueva == .salud
        if case .prueba(let elegido) = nueva { escenario = elegido.rawValue }
        cargador.elegir(nueva)
    }
}

/// Dice siempre si lo que se ve es real o de prueba, también en los detalles.
private struct LineaProcedencia: ViewModifier {
    @Environment(\.procedenciaCuerpo) private var procedencia

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .top) {
            if let procedencia {
                Text(TextosCuerpo.procedencia(procedencia))
                    .font(.footnote)
                    .foregroundStyle(Color(DaysColor.tx2))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Espacio.margen)
                    .background(Color(DaysColor.bg), ignoresSafeAreaEdges: []) // si no, tapa el título
            }
        }
    }
}

extension EnvironmentValues {
    @Entry var procedenciaCuerpo: ProcedenciaCuerpo?
}

extension View {
    func lineaDeProcedencia() -> some View { modifier(LineaProcedencia()) }
}

/// Lo que se ve en la pestaña, sin saber cómo se carga.
struct ContenidoCuerpo: View {
    let carga: CargaCuerpo
    let procedencia: ProcedenciaCuerpo
    /// El último escenario de prueba elegido.
    var prueba = EscenarioDePrueba.semanaNormal
    let elegir: (ProcedenciaCuerpo) -> Void
    @State private var seccion: SeccionCuerpo = .resumen
    /// En memoria: que hubo un aviso es un dato de salud.
    @State private var avisoDescartado = ""

    var body: some View {
        NavigationStack {
            contenido
                .lineaDeProcedencia()
                .toolbar {
                    if case .lista = carga { ToolbarItem(placement: .principal) { selector } }
                    ToolbarItem(placement: .topBarTrailing) { menuDeDatos }
                }
        }
        .environment(\.procedenciaCuerpo, procedencia)
        .onChange(of: procedencia) { avisoDescartado = "" }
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
                Button(TextosCuerpo.reintentar, action: { elegir(procedencia) }).buttonStyle(.bordered)
                Button(TextosCuerpo.usarPrueba) { elegir(.prueba(prueba)) }
            }
            .tint(Color(DaysColor.tx))
            .navigationTitle("Cuerpo")
            .background(Color(DaysColor.bg))
        case .lista(let modelo):
            switch seccion {
            case .resumen: ResumenCuerpo(modelo: modelo, seccion: $seccion, avisoDescartadoFecha: $avisoDescartado)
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
