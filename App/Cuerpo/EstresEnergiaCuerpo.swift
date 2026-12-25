#if !TIENDA
import Charts
import DesignSystem
import HealthScores
import SwiftUI

/// Pantalla Cuerpo › Estrés y energía (c3.md, tarea 4).
struct EstresEnergiaCuerpo: View {
    let modelo: ModeloCuerpo

    @Environment(\.dynamicTypeSize) private var tamano

    private var esAX: Bool { tamano.isAccessibilitySize }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Espacio.grupo) {
                if modelo.estresHoy != nil || modelo.energiaHoy != nil {
                    seccionEnergia
                    seccionEstres
                    seccionBandas
                    seccionSemana
                } else {
                    seccionSinDato
                }
            }
            .padding(.horizontal, Espacio.margen)
            .padding(.bottom, Espacio.grupo)
        }
        .background(Color(DaysColor.bg))
        .lineaDeProcedencia()
        .navigationTitle("Energía y estrés")
        // CurvaEnergia y la gráfica semanal leen del entorno; sin esto
        // la CI (UTC) agrupa días y formatea horas con otra zona horaria.
        .environment(\.calendar, modelo.calendario)
        .environment(\.timeZone, modelo.calendario.timeZone)
        .environment(\.locale, Locale(identifier: "es_ES"))
    }

    // MARK: - Energía

    @ViewBuilder
    private var seccionEnergia: some View {
        if let energia = modelo.energiaHoy {
            VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
                Text(TextosCuerpo.tituloEnergia)
                    .font(.headline)
                    .foregroundStyle(Color(DaysColor.tx))

                HStack(alignment: .firstTextBaseline, spacing: Espacio.elementoEnGrupo) {
                    Text("\(Int(energia.ahora.rounded()))")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .foregroundStyle(Color(DaysColor.cuerpo))
                        .monospacedDigit()
                    Text(TextosCuerpo.de100)
                        .font(.subheadline)
                        .foregroundStyle(Color(DaysColor.tx2))
                }

                CurvaEnergia(
                    puntos: energia.puntos.map { ($0.momento, $0.valor) },
                    ahora: energia.puntos.last?.momento
                )

                Text(TextosCuerpo.resumenEnergia(
                    gastado: energia.gastado,
                    recargado: energia.recargado,
                    inicio: energia.inicio
                ))
                .font(.footnote)
                .foregroundStyle(Color(DaysColor.tx2))

                if energia.provisional {
                    Text(TextosCuerpo.inicioProvisional)
                        .font(.footnote)
                        .foregroundStyle(Color(DaysColor.tx2))
                }
            }
        }
    }

    // MARK: - Estrés

    @ViewBuilder
    private var seccionEstres: some View {
        if let estres = modelo.estresHoy {
            VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
                Text(TextosCuerpo.tituloEstresDia)
                    .font(.headline)
                    .foregroundStyle(Color(DaysColor.tx))

                HStack(alignment: .firstTextBaseline, spacing: Espacio.elementoEnGrupo) {
                    Text(formatearEstres(estres.estres))
                        .font(.system(.title2, design: .rounded, weight: .semibold))
                        .foregroundStyle(Color(DaysColor.cuerpo))
                        .monospacedDigit()
                    Text(TextosCuerpo.palabraEstres(estres.estres))
                        .font(.subheadline)
                        .foregroundStyle(Color(DaysColor.tx2))
                }

                BarraEstres24h(
                    tramos: estres.tramos,
                    resumenAccesible: TextosCuerpo.resumenBandas(estres.minutosPorBanda)
                )

                if estres.tranquilo.provisional {
                    Text(TextosCuerpo.referenciaProvisional)
                        .font(.footnote)
                        .foregroundStyle(Color(DaysColor.tx2))
                }
            }
        }
    }

    // MARK: - Bandas

    @ViewBuilder
    private var seccionBandas: some View {
        if let estres = modelo.estresHoy {
            VStack(spacing: 0) {
                filaBanda(icono: Icono.pulso, nombre: "Tranquilo", minutos: estres.minutosPorBanda[0])
                filaBanda(icono: Icono.pulso, nombre: "Medio", minutos: estres.minutosPorBanda[1])
                filaBanda(icono: Icono.pulso, nombre: "Alto", minutos: estres.minutosPorBanda[2])
            }
        }
    }

    private func filaBanda(icono: String, nombre: String, minutos: Int) -> some View {
        FilaSenal(
            icono: icono,
            nombre: nombre,
            valor: "\(minutos) min"
        )
    }

    // MARK: - Esta semana

    @ViewBuilder
    private var seccionSemana: some View {
        if !modelo.estresSemana.isEmpty {
            VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
                Text(TextosCuerpo.tituloEstaSemana)
                    .font(.headline)
                    .foregroundStyle(Color(DaysColor.tx))

                // Eje por categorías (una clave por día, calculada con el calendario del modelo):
                // con fechas, Swift Charts agrupa y marca los días en la zona de la máquina
                // (UTC en la CI) y las letras salían desplazadas una barra.
                Chart(barrasSemana) { barra in
                    BarMark(
                        x: .value("Día", barra.clave),
                        y: .value("Estrés", DatosResumen.estres100(barra.estres))
                    )
                    .foregroundStyle(Color(DaysColor.cuerpo))
                    .cornerRadius(Radio.asa)
                }
                .chartYScale(domain: 0...100)
                .chartYAxis {
                    AxisMarks(values: esAX ? [0, 100] : [0, 50, 100]) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: Trazo.rejilla))
                            .foregroundStyle(Color(DaysColor.rejilla))
                        AxisValueLabel()
                            .foregroundStyle(Color(DaysColor.tx2))
                    }
                }
                .chartXAxis {
                    AxisMarks { valor in
                        AxisValueLabel {
                            if let clave = valor.as(String.self),
                               let barra = barrasSemana.first(where: { $0.clave == clave }) {
                                Text(barra.letra)
                                    .foregroundStyle(Color(DaysColor.tx2))
                            }
                        }
                    }
                }
                .frame(height: Espacio.graficaCorta)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(resumenAccesibleSemana)
            }
        }
    }

    private var resumenAccesibleSemana: String {
        let media = modelo.estresSemana.isEmpty ? 0 :
            modelo.estresSemana.map(\.estres).reduce(0, +) / Double(modelo.estresSemana.count)
        return "Estrés de la semana, media \(formatearEstres(media))"
    }

    private struct BarraSemana: Identifiable {
        let clave: String
        let letra: String
        let estres: Double
        var id: String { clave }
    }

    private var barrasSemana: [BarraSemana] {
        let f = DateFormatter()
        f.calendar = modelo.calendario
        f.timeZone = modelo.calendario.timeZone
        f.dateFormat = "yyyy-MM-dd"
        return modelo.estresSemana.map {
            BarraSemana(clave: f.string(from: $0.dia), letra: diaSemanaCorto($0.dia), estres: $0.estres)
        }
    }

    private func diaSemanaCorto(_ fecha: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_ES")
        f.calendar = modelo.calendario
        f.timeZone = modelo.calendario.timeZone
        f.dateFormat = "E"
        return f.string(from: fecha).prefix(1).uppercased()
    }

    // MARK: - Sin dato

    @ViewBuilder
    private var seccionSinDato: some View {
        Text(TextosCuerpo.sinDatosEstresEnergia)
            .font(.title3)
            .foregroundStyle(Color(DaysColor.tx))
            .frame(maxWidth: .infinity)
            .padding(.top, Espacio.grupo)
        if let motivo = modelo.motivoSinDatoEstres {
            PorQueNoHayDatos(motivo: TextosCuerpo.textoMotivoDia(motivo))
        }
    }

    // MARK: - Privado

    private func formatearEstres(_ valor: Double) -> String {
        "\(Int(DatosResumen.estres100(valor).rounded()))"
    }
}
#endif
