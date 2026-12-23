#if !TIENDA
import DesignSystem
import HealthScores
import SwiftUI

/// Pantalla de detalle de Recuperación (c4-c0.md, tareas 6 y 8).
/// Anillo grande, «Por qué tienes N» y las seis señales con enlace a DetalleMetrica.
struct DetalleRecuperacion: View {
    let modelo: ModeloCuerpo
    @Environment(\.dynamicTypeSize) private var tamano

    var body: some View {
        ScrollView {
            VStack(spacing: Espacio.grupo) {
                seccionAnillo
                seccionExplicacion
                seccionSenales
            }
            .padding(.horizontal, Espacio.margen)
            .padding(.bottom, Espacio.grupo)
        }
        .background(Color(DaysColor.bg))
        .lineaDeProcedencia()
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

    // MARK: - Explicación «Por qué tienes N» (c4-c0.md, tarea 8)

    @ViewBuilder
    private var seccionExplicacion: some View {
        if case .lista(let puntuacion, _, _) = modelo.recuperacionHoy {
            let explicaciones = explicacionRecuperacion(aportes: modelo.senales)
            let maxAbs = explicaciones.map { abs($0.contribucion) }.max() ?? 0

            VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
                Text("Por qué tienes \(puntuacion)")
                    .font(.headline)
                    .foregroundStyle(Color(DaysColor.tx))

                if explicaciones.allSatisfy({ $0.contribucion == 0 }) {
                    Text(TextosCuerpo.todasNeutras)
                        .font(.subheadline)
                        .foregroundStyle(Color(DaysColor.tx2))
                } else {
                    ForEach(Array(explicaciones.enumerated()), id: \.offset) { _, exp in
                        filaExplicacion(exp, maxAbs: maxAbs)
                    }
                }

                let noContribuyen = SenalRecuperacion.allCases.filter { senal in
                    !explicaciones.contains { $0.senal == senal }
                }
                if !noContribuyen.isEmpty {
                    Text(TextosCuerpo.noContribuyenHoy(noContribuyen))
                        .font(.caption)
                        .foregroundStyle(Color(DaysColor.tx2))
                }
            }
        }
    }

    @ViewBuilder
    private func filaExplicacion(_ exp: ExplicacionSenal, maxAbs: Double) -> some View {
        let icono = TextosCuerpo.iconoSenal(exp.senal)
        let nombre = TextosCuerpo.nombreSenal(exp.senal)
        let palabra = TextosCuerpo.palabraEfecto(exp.efecto)

        Group {
            if tamano.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: icono)
                            .foregroundStyle(Color(DaysColor.cuerpo))
                        Text(nombre)
                            .foregroundStyle(Color(DaysColor.tx))
                    }
                    Text(palabra)
                        .font(.subheadline)
                        .foregroundStyle(Color(DaysColor.tx2))
                    if exp.efecto != .neutro {
                        barraContribucion(exp, maxAbs: maxAbs)
                    }
                }
            } else {
                HStack(spacing: 6) {
                    Image(systemName: icono)
                        .foregroundStyle(Color(DaysColor.cuerpo))
                    Text(nombre)
                        .foregroundStyle(Color(DaysColor.tx))
                    Text(palabra)
                        .font(.subheadline)
                        .foregroundStyle(Color(DaysColor.tx2))
                    if exp.efecto != .neutro {
                        barraContribucion(exp, maxAbs: maxAbs)
                    }
                }
            }
        }
        .frame(minHeight: Espacio.toqueMinimo)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(nombre), \(palabra)")
    }

    private func barraContribucion(_ exp: ExplicacionSenal, maxAbs: Double) -> some View {
        GeometryReader { geo in
            let mitad = geo.size.width / 2
            let proporcion = maxAbs > 0 ? abs(exp.contribucion) / maxAbs : 0
            let ancho = max(proporcion * mitad, 4)

            if exp.efecto == .sube {
                Capsule()
                    .fill(Color(DaysColor.cuerpo).opacity(DaysColor.cuerpoLuz[3]))
                    .frame(width: ancho, height: 6)
                    .position(x: mitad + ancho / 2, y: geo.size.height / 2)
            } else {
                Capsule()
                    .fill(Color(DaysColor.tx2))
                    .frame(width: ancho, height: 6)
                    .position(x: mitad - ancho / 2, y: geo.size.height / 2)
            }
        }
        .frame(height: 6)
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
