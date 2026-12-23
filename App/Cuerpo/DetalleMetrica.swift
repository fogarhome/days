#if !TIENDA
import DesignSystem
import HealthScores
import SwiftUI

/// Detalle de una métrica: valor, gráfica con banda, tendencias y «Qué es» (k4-c2.md, tarea 8).
struct DetalleMetrica: View {
    let metrica: MetricaDiaria
    let modelo: ModeloCuerpo

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Espacio.grupo) {
                seccionValor
                seccionGrafica
                seccionTendencia
                seccionQueEs
            }
            .padding(.horizontal, Espacio.margen)
            .padding(.bottom, Espacio.grupo)
        }
        .background(Color(DaysColor.bg))
        .lineaDeProcedencia()
        .navigationTitle(TextosMetricas.titulo(metrica))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Valor de hoy

    @ViewBuilder
    private var seccionValor: some View {
        let aporte = modelo.senales.first { $0.metrica == metrica }

        if let aporte {
            switch aporte.lectura {
            case .lista(let valor, _, let banda, let estado, _):
                VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
                    Text(TextosCuerpo.valorConUnidad(valor, metrica: metrica))
                        .font(.title2.monospacedDigit())
                        .foregroundStyle(Color(DaysColor.tx))
                    Text(TextosCuerpo.textoEstado(estado, metrica: metrica))
                        .font(.subheadline)
                        .foregroundStyle(Color(DaysColor.tx2))
                    Text("Tu normal: \(TextosCuerpo.rangoConUnidad(banda, metrica: metrica))")
                        .font(.footnote)
                        .foregroundStyle(Color(DaysColor.tx2))
                }

            case .calibrando(let rango, _):
                VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
                    Text(TextosCuerpo.rangoConUnidad(rango, metrica: metrica))
                        .font(.title2.monospacedDigit())
                        .foregroundStyle(Color(DaysColor.tx))
                    Text("calibrando")
                        .font(.subheadline)
                        .foregroundStyle(Color(DaysColor.tx2))
                }

            case .sinDato:
                motivoSinDatoView
            }
        } else {
            motivoSinDatoView
        }
    }

    @ViewBuilder
    private var motivoSinDatoView: some View {
        let diaHoy = modelo.calendario.startOfDay(for: modelo.hoy)
        let motivo = motivoSinDato(metrica, dia: diaHoy, resumenes: modelo.resumenes, calendario: modelo.calendario)
        if let motivo {
            PorQueNoHayDatos(motivo: TextosCuerpo.textoMotivo(motivo))
        } else {
            PorQueNoHayDatos(motivo: TextosCuerpo.textoMotivo(.sinLecturas))
        }
    }

    // MARK: - Gráfica

    @ViewBuilder
    private var seccionGrafica: some View {
        let serie = serieDeMetrica(metrica, resumenes: modelo.resumenes, calendario: modelo.calendario)
        let diaHoy = modelo.calendario.startOfDay(for: modelo.hoy)
        let puntos = serie.map { PuntoGrafica(dia: $0.key, valor: $0.value) }

        // La banda es la de hoy (si la lectura está lista)
        let aporte = modelo.senales.first { $0.metrica == metrica }
        let banda: ClosedRange<Double>? = {
            guard let aporte, case .lista(_, _, let b, _, _) = aporte.lectura else { return nil }
            return b
        }()

        GraficaConBanda(
            puntos: puntos,
            hasta: diaHoy,
            banda: banda,
            unidad: TextosCuerpo.unidadMetrica(metrica),
            calendario: modelo.calendario,
            resumenAccesible: resumenAccesibleGrafica
        )
    }

    private var resumenAccesibleGrafica: String {
        let nombre = TextosMetricas.titulo(metrica)
        let aporte = modelo.senales.first { $0.metrica == metrica }
        if let aporte, case .lista(let valor, _, _, _, _) = aporte.lectura {
            return "\(nombre), hoy \(TextosCuerpo.valorConUnidad(valor, metrica: metrica))"
        }
        return "\(nombre), sin dato hoy"
    }

    // MARK: - Tendencias

    @ViewBuilder
    private var seccionTendencia: some View {
        let serie = serieDeMetrica(metrica, resumenes: modelo.resumenes, calendario: modelo.calendario)
        let diaHoy = modelo.calendario.startOfDay(for: modelo.hoy)
        let excl = diasExcluidos(resumenes: modelo.resumenes, calendario: modelo.calendario)

        let t7 = tendencia(serie, hasta: diaHoy, dias: 7, excluidos: excl, calendario: modelo.calendario)
        let t30 = tendencia(serie, hasta: diaHoy, dias: 30, excluidos: excl, calendario: modelo.calendario)
        let t90 = tendencia(serie, hasta: diaHoy, dias: 90, excluidos: excl, calendario: modelo.calendario)

        TextoTendencia(tramos: [
            ("7 d", TextosCuerpo.textoDireccion(t7)),
            ("30 d", TextosCuerpo.textoDireccion(t30)),
            ("90 d", TextosCuerpo.textoDireccion(t90)),
        ])
    }

    // MARK: - Qué es

    @ViewBuilder
    private var seccionQueEs: some View {
        let texto = TextosMetricas.descripcion(metrica)
        if !texto.isEmpty {
            VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
                Text("Qué es")
                    .font(.headline)
                    .foregroundStyle(Color(DaysColor.tx))
                Text(texto)
                    .font(.subheadline)
                    .foregroundStyle(Color(DaysColor.tx2))
            }
        }
    }
}
#endif
