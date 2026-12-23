#if !TIENDA
import DesignSystem
import HealthScores
import SwiftUI

/// Pantalla de detalle del esfuerzo del día (c4-c0.md, tarea 5).
struct DetalleEsfuerzo: View {
    let modelo: ModeloCuerpo
    var mostrarRango: Bool = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Espacio.grupo) {
                if let esf = modelo.esfuerzoHoy {
                    seccionAnillo(esf)
                    seccionEntrenos(esf)
                    seccionZonas(esf)
                    seccionGrafica
                    seccionResumen(esf)
                } else {
                    seccionSinDato
                }
            }
            .padding(.horizontal, Espacio.margen)
            .padding(.bottom, Espacio.grupo)
        }
        .background(Color(DaysColor.bg))
        .lineaDeProcedencia()
        .navigationTitle("Esfuerzo")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Anillo

    private func seccionAnillo(_ esf: EsfuerzoDia) -> some View {
        let palabra = TextosCuerpo.palabraEsfuerzo(esf.esfuerzo)
        return VStack(spacing: Espacio.elementoEnGrupo) {
            AnilloMarcas(
                encendidas: marcasEncendidas(puntuacion: esf.esfuerzo),
                contenido: .cifra(
                    esf.esfuerzo,
                    palabra: palabra,
                    pie: nil
                ),
                etiquetaAccesible: TextosCuerpo.etiquetaAccesibleEsfuerzo(esfuerzo: esf.esfuerzo)
            )
            Text(TextosCuerpo.activoPasivo(activo: esf.activo, pasivo: esf.pasivo))
                .font(.subheadline)
                .foregroundStyle(Color(DaysColor.tx2))
            if mostrarRango, let rango = modelo.rangoHoy {
                let pos = rango.posicion(esf.esfuerzo)
                Text(TextosCuerpo.textoRango(bajo: rango.bajo, alto: rango.alto, posicion: pos))
                    .font(.footnote)
                    .foregroundStyle(Color(DaysColor.tx2))
                    .multilineTextAlignment(.center)
            }
            if esf.referencia.provisional {
                Text("referencia provisional")
                    .font(.footnote)
                    .foregroundStyle(Color(DaysColor.tx2))
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Entrenos

    @ViewBuilder
    private func seccionEntrenos(_ esf: EsfuerzoDia) -> some View {
        if !esf.entrenos.isEmpty {
            VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
                Text("Entrenos")
                    .font(.headline)
                    .foregroundStyle(Color(DaysColor.tx))
                ForEach(Array(esf.entrenos.enumerated()), id: \.offset) { _, entreno in
                    filaEntreno(entreno)
                }
            }
        }
    }

    private func filaEntreno(_ entreno: EsfuerzoEntreno) -> some View {
        FilaSenal(
            icono: Icono.entreno,
            nombre: entreno.tipo,
            valor: "\(entreno.esfuerzo)",
            estado: "\(TextosCuerpo.duracionEntreno(inicio: entreno.inicio, fin: entreno.fin)) \u{00B7} \(TextosCuerpo.pulsoMedio(entreno.pulsoMedio))"
        )
    }

    // MARK: - Zonas

    private func seccionZonas(_ esf: EsfuerzoDia) -> some View {
        VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
            Text("Zonas")
                .font(.headline)
                .foregroundStyle(Color(DaysColor.tx))
            BarrasZonas(
                minutos: esf.minutosPorZona,
                resumenAccesible: TextosCuerpo.resumenAccesibleZonas(esf.minutosPorZona)
            )
        }
    }

    // MARK: - Gráfica

    @ViewBuilder
    private var seccionGrafica: some View {
        let diaHoy = modelo.calendario.startOfDay(for: modelo.hoy)
        let puntos = modelo.esfuerzos90.map {
            PuntoGrafica(dia: $0.dia, valor: Double($0.esfuerzo))
        }
        GraficaConBanda(
            puntos: puntos,
            hasta: diaHoy,
            banda: modelo.bandaHoy,
            unidad: "",
            calendario: modelo.calendario,
            resumenAccesible: resumenAccesibleGrafica
        )
    }

    private var resumenAccesibleGrafica: String {
        if let esf = modelo.esfuerzoHoy {
            return "Esfuerzo, hoy \(esf.esfuerzo)"
        }
        return "Esfuerzo, sin dato hoy"
    }

    // MARK: - Resumen del día

    private func seccionResumen(_ esf: EsfuerzoDia) -> some View {
        let minEjercicio = esf.entrenos.reduce(0) { acc, e in
            acc + Int(e.fin.timeIntervalSince(e.inicio) / 60)
        }
        return VStack(spacing: 0) {
            if let pasos = modelo.pasosHoy {
                FilaSenal(
                    icono: Icono.pasosIcono,
                    nombre: "Pasos",
                    valor: formatearEntero(pasos),
                    estado: ""
                )
            }
            if let kcal = modelo.energiaActivaHoy {
                FilaSenal(
                    icono: Icono.energia,
                    nombre: "Energía activa",
                    valor: "\(kcal) kcal",
                    estado: ""
                )
            }
            if minEjercicio > 0 {
                FilaSenal(
                    icono: Icono.entreno,
                    nombre: "Ejercicio",
                    valor: "\(minEjercicio) min",
                    estado: ""
                )
            }
        }
    }

    // MARK: - Sin dato

    @ViewBuilder
    private var seccionSinDato: some View {
        AnilloMarcas(
            encendidas: 0,
            contenido: .mensaje("Sin datos de hoy"),
            etiquetaAccesible: "Esfuerzo, sin datos de hoy"
        )
        if let motivo = modelo.motivoSinDatoEsfuerzo {
            PorQueNoHayDatos(motivo: TextosCuerpo.textoMotivoDia(motivo))
        }
    }

    // MARK: - Privado

    private func formatearEntero(_ n: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "es_ES")
        return formatter.string(from: NSNumber(value: n)) ?? "\(n)"
    }
}
#endif
