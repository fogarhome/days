#if !TIENDA
import DesignSystem
import HealthScores
import SwiftUI

/// Pantalla de detalle de Recuperación (c4-c0.md, tarea 6).
/// Mueve el anillo grande y las señales que antes estaban en ResumenCuerpo.
struct DetalleRecuperacion: View {
    let modelo: ModeloCuerpo

    var body: some View {
        ScrollView {
            VStack(spacing: Espacio.grupo) {
                seccionAnillo
                seccionSenales
            }
            .padding(.horizontal, Espacio.margen)
            .padding(.bottom, Espacio.grupo)
        }
        .background(Color(DaysColor.bg))
        .navigationTitle("Recuperación")
        .navigationBarTitleDisplayMode(.inline)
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
}
#endif
