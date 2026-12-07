#if !TIENDA
import DesignSystem
import HealthScores
import SwiftUI

/// Secciones del selector de Cuerpo (c1.md, tarea 5).
enum SeccionCuerpo: String, CaseIterable {
    case resumen, sueno
}

/// Pantalla Cuerpo › Resumen (k4-c2.md, tarea 7).
struct ResumenCuerpo: View {
    let modelo: ModeloCuerpo
    @Binding var seccion: SeccionCuerpo

    var body: some View {
        ScrollView {
            VStack(spacing: Espacio.grupo) {
                seccionAnillo
                seccionSenales
                tarjetaSueno
                enlaceEsfuerzo
            }
            .padding(.horizontal, Espacio.margen)
            .padding(.bottom, Espacio.grupo)
        }
        .background(Color(DaysColor.bg))
        .navigationTitle("Cuerpo")
    }

    // MARK: - Anillo

    @ViewBuilder
    private var seccionAnillo: some View {
        switch modelo.recuperacionHoy {
        case .lista(let puntuacion, let confianza, _):
            let niv = nivel(puntuacion: puntuacion)
            AnilloMarcas(
                encendidas: marcasEncendidas(puntuacion: puntuacion),
                contenido: .cifra(
                    puntuacion,
                    palabra: TextosCuerpo.palabraNivel(niv),
                    pie: pieTendencia
                ),
                etiquetaAccesible: TextosCuerpo.etiquetaAccesibleAnillo(
                    puntuacion: puntuacion, nivel: niv, tendencia7: modelo.tendencia7
                )
            )
            Text(TextosCuerpo.textoConfianza(confianza, noches: modelo.nochesConDato))
                .font(.footnote)
                .foregroundStyle(Color(DaysColor.tx2))

        case .calibrando(let faltan):
            AnilloMarcas(
                encendidas: 0,
                contenido: .mensaje("Conociendo tu normal\nFaltan \(faltan) noches"),
                etiquetaAccesible: "Recuperación, conociendo tu normal, faltan \(faltan) noches"
            )

        case .sinDato:
            AnilloMarcas(
                encendidas: 0,
                contenido: .mensaje("Sin datos de esta noche"),
                etiquetaAccesible: "Recuperación, sin datos de esta noche"
            )
            if let motivo = modelo.motivoSinDatoHoy {
                PorQueNoHayDatos(motivo: TextosCuerpo.textoMotivo(motivo))
            }
        }
    }

    private var pieTendencia: String? {
        guard let t = modelo.tendencia7 else { return nil }
        return "7 d: \(TextosCuerpo.textoDireccion(t))"
    }

    // MARK: - Señales

    @ViewBuilder
    private var seccionSenales: some View {
        VStack(spacing: 0) {
            ForEach(Array(modelo.senales.enumerated()), id: \.offset) { _, aporte in
                NavigationLink(value: aporte.metrica) {
                    filaDeAporte(aporte)
                        .frame(minHeight: Espacio.toqueMinimo)
                }
                .buttonStyle(.plain)
            }
        }
        .navigationDestination(for: MetricaDiaria.self) { metrica in
            DetalleMetrica(metrica: metrica, modelo: modelo)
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

    // MARK: - Enlace provisional a Esfuerzo (c4-c0.md, tarea 5; la tarea 6 lo cambia al anillo)

    private var enlaceEsfuerzo: some View {
        NavigationLink {
            DetalleEsfuerzo(modelo: modelo)
        } label: {
            if let esf = modelo.esfuerzoHoy {
                let palabra = TextosCuerpo.palabraEsfuerzo(esf.esfuerzo)
                AnilloMarcas(
                    encendidas: marcasEncendidas(puntuacion: esf.esfuerzo, marcas: 30),
                    tamano: .pequeno,
                    contenido: .cifra(esf.esfuerzo, palabra: palabra, pie: nil),
                    etiquetaAccesible: TextosCuerpo.etiquetaAccesibleEsfuerzo(esfuerzo: esf.esfuerzo)
                )
            } else {
                AnilloMarcas(
                    encendidas: 0,
                    tamano: .pequeno,
                    contenido: .mensaje("Esfuerzo\nsin dato"),
                    etiquetaAccesible: "Esfuerzo, sin datos de hoy"
                )
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Tarjeta de Sueño (c1.md, tarea 5)

    @ViewBuilder
    private var tarjetaSueno: some View {
        Button {
            seccion = .sueno
        } label: {
            if let ps = modelo.puntuacionSuenoHoy, let noche = modelo.nocheSuenoHoy {
                let niv = nivel(puntuacion: ps.puntuacion)
                AnilloMarcas(
                    encendidas: marcasEncendidas(puntuacion: ps.puntuacion, marcas: 30),
                    tamano: .pequeno,
                    contenido: .cifra(
                        ps.puntuacion,
                        palabra: TextosCuerpo.palabraNivel(niv),
                        pie: TextosCuerpo.horasDormido(noche.minutosDormido)
                    ),
                    etiquetaAccesible: TextosCuerpo.etiquetaAccesibleSueno(
                        puntuacion: ps.puntuacion,
                        nivel: niv,
                        minutosDormido: noche.minutosDormido
                    )
                )
            } else {
                AnilloMarcas(
                    encendidas: 0,
                    tamano: .pequeno,
                    contenido: .mensaje("Sin datos\nde esta noche"),
                    etiquetaAccesible: "Sueño, sin datos de esta noche"
                )
            }
        }
        .buttonStyle(.plain)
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
                }
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("Sección", selection: $seccion) {
                        Text("Resumen").tag(SeccionCuerpo.resumen)
                        Text("Sueño").tag(SeccionCuerpo.sueno)
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 200)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(EscenarioDePrueba.allCases, id: \.self) { e in
                            Button {
                                escenarioRaw = e.rawValue
                            } label: {
                                if e == escenario {
                                    Label(e.titulo, systemImage: "checkmark")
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
