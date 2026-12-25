#if !TIENDA
import AppCore
import Charts
import DesignSystem
import HealthScores
import SwiftUI

/// Cuerpo › Sueño: el pétalo de cerca, tu noche y tus dos últimas semanas (DESIGN.md §9).
struct SuenoCuerpo: View {
    let modelo: ModeloCuerpo
    let petalos: [FlorCuerpo.Petalo]
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        PaginaDetalle(dato: .sueno, modelo: modelo, petalos: petalos) {
            cabecera
            TarjetaFogar(parrafos: modelo.nocheSuenoHoy.map {
                TextosFogar.sueno($0, zonaMinutos: modelo.sueno.dormido.zona)
            } ?? TextosFogar.sinNoche(modelo.motivoSinDatoSueno, midio: "tu sueño"))
            if let noche = modelo.nocheSuenoHoy {
                SeccionDetalle("Tu noche") {
                    TarjetaTuNoche(noche: noche, datos: modelo.sueno, calendario: modelo.calendario)
                }
                SeccionDetalle("Cómo ha ido") { fichas }
            }
            if modelo.sueno.minutos14.contains(where: { $0 != nil }) {
                SeccionDetalle("Últimas dos semanas") { TarjetaSemanasSueno(modelo: modelo) }
            }
        }
    }

    // MARK: - Cabecera

    private var cabecera: some View {
        VStack(spacing: Espacio.margen) {
            PetaloDeCerca(.sueno, petalos: petalos)
            VStack(spacing: 4) {
                LeyendaZona(texto: TextosCuerpo.textoZona(modelo.resumen.sueno)).font(.subheadline.weight(.medium))
                if modelo.puntuacionSuenoHoy?.referenciaProvisional == true {
                    Text("Provisional: de momento la comparo con 8 h").font(.footnote)
                }
            }
            .foregroundStyle(Color(DaysColor.tinta2))
            .frame(maxWidth: .infinity)
            if modelo.nocheSuenoHoy != nil { tiempos }
        }
    }

    @ViewBuilder private var tiempos: some View {
        if letra > .xLarge {
            VStack(alignment: .leading, spacing: Espacio.pastillaH) {
                tiempo("Dormido", Icono.dormir, modelo.sueno.dormido)
                tiempo("En la cama", Icono.cama, modelo.sueno.enCama)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: 0) {
                tiempo("Dormido", Icono.dormir, modelo.sueno.dormido).frame(maxWidth: .infinity)
                tiempo("En la cama", Icono.cama, modelo.sueno.enCama).frame(maxWidth: .infinity)
            }
        }
    }

    private func tiempo(_ nombre: String, _ icono: String, _ dato: DatoConZona) -> some View {
        VStack(alignment: letra > .xLarge ? .leading : .center, spacing: 4) {
            Text(dato.valor.map(TextosCuerpo.duracion(minutos:)) ?? "\u{2014}")
                .font(.title.weight(.bold))
                .monospacedDigit()
            Label { Text(nombre) } icon: { Image(systemName: icono).foregroundStyle(Color(DaysColor.trazoSueno)) }
                .labelIconToTitleSpacing(Espacio.elementoEnGrupo)
                .font(.subheadline.weight(.semibold))
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Cómo ha ido

    private var fichas: some View {
        let d = modelo.sueno
        let porCiento = { (v: Double) in "\(Int(v.rounded())) %" }
        let datos: [(nombre: String, icono: String, dato: DatoConZona, texto: (Double) -> String)] = [
            ("Eficiencia", Icono.cama, d.eficiencia, porCiento),
            ("Despertares", Icono.despertares, d.despertares, { "\(Int($0))" }),
            ("Caída de pulso", Icono.caidaPulso, d.caidaPulso, porCiento),
            ("Acostarte", Icono.hora, d.acostarse, TextosCuerpo.horaReloj),
        ]
        return RejillaFichas(datos: Array(datos.indices)) { i in
            let f = datos[i], esHora = f.nombre == "Acostarte"
            let estado = switch f.dato.posicion {
            case .porEncima where esHora: "Más tarde"
            case .porDebajo where esHora: "Más pronto"
            default: f.dato.valor == nil ? "Sin dato" : TextosCuerpo.enZonaCorto(f.dato.posicion)
            }
            FichaHilo(
                nombre: f.nombre, icono: f.icono, texto: f.dato.valor.map(f.texto), unidad: "%",
                estado: estado, valor: f.dato.valor, zona: f.dato.zona
            )
        }
    }
}

// MARK: - Tu noche

/// Las fases, y cuánto de cada una. Tocar una atenúa las demás y dice su zona.
private struct TarjetaTuNoche: View {
    let noche: NocheSueno
    let datos: DatosSueno
    let calendario: Calendar
    @State private var elegida: CarrilHipnograma?
    @Environment(\.dynamicTypeSize) private var letra

    var body: some View {
        VStack(alignment: .leading, spacing: Espacio.pastillaH) {
            Hipnograma(
                tramos: noche.tramosHipnograma, elegida: elegida, calendario: calendario,
                resumenAccesible: TextosCuerpo.resumenAccesibleHipnograma(noche)
            )
            if noche.tieneFases {
                VStack(spacing: 0) {
                    fila(.profundo, datos.profundo)
                    fila(.basico, datos.ligero)
                    fila(.rem, datos.rem)
                }
                LeyendaZona(texto: leyenda).font(.footnote)
            } else {
                Text("Esta noche el reloj no ha dado las fases.")
                    .font(.footnote)
                    .foregroundStyle(Color(DaysColor.tinta2))
            }
        }
        .padding(Espacio.margen)
        .tarjetaCristal()
        .sensoryFeedback(.selection, trigger: elegida)
    }

    private var leyenda: String {
        guard let elegida else { return datos.rem.zona == nil ? "Todavía no conozco tu zona" : "Tu zona normal" }
        let dato = elegida == .profundo ? datos.profundo : elegida == .rem ? datos.rem : datos.ligero
        return "\(TextosCuerpo.nombreFase(elegida)): \(zona(dato) ?? "todavía no conozco tu zona")"
    }

    private func zona(_ dato: DatoConZona) -> String? {
        dato.zona.map {
            "tu zona va de \(TextosCuerpo.duracion(minutos: $0.lowerBound)) a \(TextosCuerpo.duracion(minutos: $0.upperBound))"
        }
    }

    private func fila(_ fase: CarrilHipnograma, _ dato: DatoConZona) -> some View {
        let nombre = TextosCuerpo.nombreFase(fase), valor = dato.valor ?? 0
        let titulo = HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: Radio.asa).fill(Color(Hipnograma.color(fase))).frame(width: 12, height: 12)
            Text(nombre).font(.subheadline.weight(.semibold))
        }
        let cifra = Text(TextosCuerpo.duracion(minutos: valor)).font(.headline).monospacedDigit()
        let carril = AlVerse { visible in
            CarrilZona(valor: valor, zona: dato.zona, color: Hipnograma.color(fase), visible: visible)
        }
        return Button { elegida = elegida == fase ? nil : fase } label: {
            Group {
                if letra > .xLarge {
                    VStack(alignment: .leading, spacing: Espacio.elementoEnGrupo) { titulo; cifra; carril }
                        .padding(.vertical, 10)
                } else {
                    HStack(spacing: 10) {
                        titulo.frame(width: 96, alignment: .leading)
                        carril
                        cifra.frame(width: 72, alignment: .trailing)
                    }
                }
            }
            .frame(minHeight: Espacio.toqueMinimo)
            .contentShape(Rectangle())
            .opacity(elegida == nil || elegida == fase ? 1 : 0.6)
            .animation(Movimiento.reducido, value: elegida)
        }
        .buttonStyle(EstiloPulsable())
        .accessibilityLabel(
            "\(nombre): \(TextosCuerpo.duracion(minutos: valor)), \(TextosCuerpo.enZona(dato.posicion))"
                + (zona(dato).map { ", \($0)" } ?? "")
        )
        .accessibilityAddTraits(elegida == fase ? .isSelected : [])
    }
}

extension NocheSueno {
    /// Sin fases, lo dormido son los huecos entre lo despierto.
    fileprivate var tramosHipnograma: [TramoHipnograma] {
        if tieneFases {
            return tramos.compactMap { tramo in
                let carril: CarrilHipnograma? = switch tramo.fase {
                case .despierto: .despierto
                case .rem:       .rem
                case .basico:    .basico
                case .profundo:  .profundo
                case .enCama:    nil
                }
                return carril.map { TramoHipnograma(carril: $0, inicio: tramo.inicio, fin: tramo.fin) }
            }
        }
        var resultado: [TramoHipnograma] = []
        var cursor = acostarse
        for d in tramos where d.fase == .despierto {
            if cursor < d.inicio { resultado.append(TramoHipnograma(carril: nil, inicio: cursor, fin: d.inicio)) }
            resultado.append(TramoHipnograma(carril: .despierto, inicio: d.inicio, fin: d.fin))
            cursor = max(cursor, d.fin)
        }
        if cursor < despertar { resultado.append(TramoHipnograma(carril: nil, inicio: cursor, fin: despertar)) }
        return resultado
    }
}

// MARK: - Últimas dos semanas

private struct TarjetaSemanasSueno: View {
    let modelo: ModeloCuerpo
    @State private var vista = Vista.puntos

    private enum Vista: String, CaseIterable {
        case puntos = "Puntos", horas = "Horas", horario = "Horario"
    }

    var body: some View {
        TarjetaSemanas(vistas: Vista.allCases, vista: $vista, frase: frase, modelo: modelo) { grafica($0) }
    }

    private var frase: String {
        let d = modelo.sueno, falta = "Todavía no conozco tu zona."
        switch vista {
        case .puntos:
            return modelo.resumen.sueno.zona.map {
                "Sueles moverte entre \(Int($0.lowerBound.rounded())) y \(Int($0.upperBound.rounded()))."
            } ?? falta
        case .horas:
            return d.dormido.zona.map {
                "Sueles dormir de \(TextosCuerpo.duracion(minutos: $0.lowerBound)) a \(TextosCuerpo.duracion(minutos: $0.upperBound))."
            } ?? falta
        case .horario:
            guard let a = d.acostarse.zona, let l = d.levantarse.zona else { return falta }
            let media = { (z: ClosedRange<Double>) in
                let hora = TextosCuerpo.horaReloj(((z.lowerBound + z.upperBound) / 2 / 5).rounded() * 5)
                return (hora.hasPrefix("1:") ? "la " : "las ") + hora
            }
            return "Te acuestas hacia \(media(a)) y te levantas hacia \(media(l))."
        }
    }

    @ViewBuilder private func grafica(_ visible: Bool) -> some View {
        switch vista {
        case .puntos:  CurvaSemanas(.sueno, modelo.resumen.puntos14(.sueno), zona: modelo.resumen.sueno.zona, margen: 6, visible: visible)
        case .horas:   CurvaSemanas(.sueno, modelo.sueno.minutos14, zona: modelo.sueno.dormido.zona, margen: 20, visible: visible)
        case .horario: horario
        }
    }

    /// De arriba abajo, de cuando te acuestas a cuando te levantas.
    private var horario: some View {
        let d = modelo.sueno
        let barras = zip(d.acostarse14, d.levantarse14).enumerated().compactMap { i, par in
            par.0.flatMap { a in par.1.map { (dia: Double(i), acostarse: a, levantarse: $0) } }
        }
        return Chart {
            ForEach([d.acostarse.zona, d.levantarse.zona].compactMap(\.self), id: \.lowerBound) { zona in
                RectangleMark(
                    xStart: .value("Desde", -0.4), xEnd: .value("Hasta", 13.4),
                    yStart: .value("Zona", -zona.lowerBound), yEnd: .value("Zona", -zona.upperBound)
                )
                .foregroundStyle(Color(DaysColor.zona).opacity(0.34))
            }
            ForEach(barras, id: \.dia) { b in
                BarMark(
                    x: .value("Día", b.dia), yStart: .value("Acostarte", -b.acostarse),
                    yEnd: .value("Levantarte", -b.levantarse), width: 7
                )
                .cornerRadius(3.5)
                .foregroundStyle(Color(DaysColor.trazoSueno).opacity(b.dia == 13 ? 1 : 0.62))
            }
        }
        .chartXScale(domain: -0.4...13.8)
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
    }
}
#endif
