#if !TIENDA
import AppCore
import DesignSystem
import HealthScores
import SwiftUI

/// Pantalla Cuerpo › Sueño (c1.md, tarea 6).
struct SuenoCuerpo: View {
    let modelo: ModeloCuerpo
    @AppStorage("estadoGuardadoJSON") private var estadoJSON: String = ""

    var body: some View {
        ScrollView {
            VStack(spacing: Espacio.grupo) {
                if let ps = modelo.puntuacionSuenoHoy, let noche = modelo.nocheSuenoHoy {
                    seccionAnillo(noche: noche, puntuacion: ps)
                    seccionHipnograma(noche: noche)
                    seccionContribuyentes(noche: noche, puntuacion: ps)
                    if let semana = modelo.semanaSuenoHoy {
                        seccionSemana(semana)
                    }
                    seccionSuenoNecesario
                    if let reg = modelo.regularidadHoy {
                        // shortcut: usa la hora de esta noche; con horarios regulares es parecida a la mediana
                        seccionHorarios(reg, acostarse: noche.acostarse)
                    }
                } else {
                    seccionSinDato
                }
            }
            .padding(.horizontal, Espacio.margen)
            .padding(.bottom, Espacio.grupo)
        }
        .background(Color(DaysColor.bg))
        .lineaDeProcedencia()
        .navigationTitle("Sueño")
    }

    // MARK: - Anillo

    private func seccionAnillo(noche: NocheSueno, puntuacion: PuntuacionSueno) -> some View {
        let niv = nivel(puntuacion: puntuacion.puntuacion)
        return VStack(spacing: Espacio.elementoEnGrupo) {
            AnilloMarcas(
                encendidas: marcasEncendidas(puntuacion: puntuacion.puntuacion),
                contenido: .cifra(
                    puntuacion.puntuacion,
                    palabra: TextosCuerpo.palabraNivel(niv),
                    pie: TextosCuerpo.horasDormido(noche.minutosDormido)
                ),
                etiquetaAccesible: TextosCuerpo.etiquetaAccesibleSueno(
                    puntuacion: puntuacion.puntuacion,
                    nivel: niv,
                    minutosDormido: noche.minutosDormido
                )
            )
            if puntuacion.referenciaProvisional {
                Text("referencia provisional")
                    .font(.footnote)
                    .foregroundStyle(Color(DaysColor.tx2))
            }
        }
    }

    // MARK: - Hipnograma

    private func seccionHipnograma(noche: NocheSueno) -> some View {
        Hipnograma(
            tramos: tramosHipnograma(noche),
            calendario: modelo.calendario,
            resumenAccesible: TextosCuerpo.resumenAccesibleHipnograma(noche)
        )
    }

    // MARK: - Contribuyentes

    @ViewBuilder
    private func seccionContribuyentes(noche: NocheSueno, puntuacion: PuntuacionSueno) -> some View {
        VStack(spacing: 0) {
            ForEach(ContribuyenteSueno.allCases, id: \.self) { c in
                filaContribuyente(c, noche: noche, puntuacion: puntuacion)
            }
        }
        .navigationDestination(for: MetricaDiaria.self) { metrica in
            DetalleMetrica(metrica: metrica, modelo: modelo)
        }
    }

    @ViewBuilder
    private func filaContribuyente(
        _ c: ContribuyenteSueno,
        noche: NocheSueno,
        puntuacion: PuntuacionSueno
    ) -> some View {
        let nombre = TextosCuerpo.nombreContribuyente(c)
        let icono = TextosCuerpo.iconoContribuyente(c)

        if let valor = TextosCuerpo.valorContribuyente(c, noche: noche),
           let p = puntuacion.contribuyentes[c] {
            if c == .tiempo {
                NavigationLink(value: MetricaDiaria.duracionSueno) {
                    FilaSenal(icono: icono, nombre: nombre, valor: valor, estado: TextosCuerpo.estadoContribuyente(p))
                }
                .buttonStyle(.plain)
            } else {
                FilaSenal(icono: icono, nombre: nombre, valor: valor, estado: TextosCuerpo.estadoContribuyente(p))
            }
        } else {
            FilaSenal(icono: icono, nombre: nombre, valor: "\u{2014}", estado: TextosCuerpo.sinDatoContribuyente(c))
        }
    }

    // MARK: - Semana

    private func seccionSemana(_ semana: SemanaSueno) -> some View {
        VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
            Text("Esta semana")
                .font(.headline)
                .foregroundStyle(Color(DaysColor.tx))
            Text(TextosCuerpo.textoSemana(semana))
                .font(.subheadline)
                .foregroundStyle(Color(DaysColor.tx2))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Horarios

    private func seccionHorarios(_ reg: Regularidad, acostarse: Date) -> some View {
        VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) {
            Text("Horarios")
                .font(.headline)
                .foregroundStyle(Color(DaysColor.tx))
            Text(TextosCuerpo.textoHorarios(reg, acostarse: acostarse, calendario: modelo.calendario))
                .font(.subheadline)
                .foregroundStyle(Color(DaysColor.tx2))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Sueño necesario (c4-c0.md, tarea 7)

    private var seccionSuenoNecesario: some View {
        let enfermo: Bool = {
            guard let data = estadoJSON.data(using: .utf8), !estadoJSON.isEmpty,
                  let guardado = try? JSONDecoder().decode(EstadoGuardado.self, from: data) else { return false }
            return estadoVigente(guardado, ahora: modelo.hoy) == .enfermo
        }()
        let horas = suenoNecesario(
            referenciaHoras: modelo.referenciaHorasSueno,
            esfuerzoHoy: modelo.esfuerzoHoy?.esfuerzo,
            enfermo: enfermo
        )
        return Text(TextosCuerpo.textoSuenoNecesario(horas))
            .font(.subheadline)
            .foregroundStyle(Color(DaysColor.tx2))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Sin dato

    @ViewBuilder
    private var seccionSinDato: some View {
        AnilloMarcas(
            encendidas: 0,
            contenido: .mensaje("Sin datos de esta noche"),
            etiquetaAccesible: "Sueño, sin datos de esta noche"
        )
        if let motivo = modelo.motivoSinDatoSueno {
            PorQueNoHayDatos(motivo: TextosCuerpo.textoMotivo(motivo))
        }
    }

    // MARK: - Conversión de tramos

    private func tramosHipnograma(_ noche: NocheSueno) -> [TramoHipnograma] {
        if noche.tieneFases {
            return noche.tramos.map { tramo in
                TramoHipnograma(
                    carril: carrilParaFase(tramo.fase),
                    inicio: tramo.inicio,
                    fin: tramo.fin
                )
            }
        }
        // Sin fases: generar tramos «dormido» (nil) entre los despiertos
        var resultado: [TramoHipnograma] = []
        let despiertos = noche.tramos
            .filter { $0.fase == .despierto }
            .sorted { $0.inicio < $1.inicio }

        var cursor = noche.acostarse
        for d in despiertos {
            if cursor < d.inicio {
                resultado.append(TramoHipnograma(carril: nil, inicio: cursor, fin: d.inicio))
            }
            resultado.append(TramoHipnograma(carril: .despierto, inicio: d.inicio, fin: d.fin))
            cursor = d.fin
        }
        if cursor < noche.despertar {
            resultado.append(TramoHipnograma(carril: nil, inicio: cursor, fin: noche.despertar))
        }
        return resultado
    }

    private func carrilParaFase(_ fase: FaseSueno) -> CarrilHipnograma? {
        switch fase {
        case .despierto: .despierto
        case .rem:       .rem
        case .basico:    .basico
        case .profundo:  .profundo
        case .enCama:    nil
        }
    }
}
#endif
