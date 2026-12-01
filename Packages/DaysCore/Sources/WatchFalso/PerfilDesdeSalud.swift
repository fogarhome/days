import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif
import AppCore

/// Tipos de HealthKit que corresponden a un `TipoSalud`. Lo demás se ignora.
private let tiposHK: [String: TipoSalud] = [
    "HKQuantityTypeIdentifierHeartRate": .pulso,
    "HKQuantityTypeIdentifierHeartRateVariabilitySDNN": .vfcSDNN,
    "HKQuantityTypeIdentifierRestingHeartRate": .pulsoReposoApple,
    "HKCategoryTypeIdentifierSleepAnalysis": .sueno,
    "HKQuantityTypeIdentifierRespiratoryRate": .respiracion,
    "HKQuantityTypeIdentifierOxygenSaturation": .spo2,
    "HKQuantityTypeIdentifierAppleSleepingWristTemperature": .temperaturaMuneca,
    "HKQuantityTypeIdentifierStepCount": .pasos,
    "HKQuantityTypeIdentifierActiveEnergyBurned": .energiaActiva,
    "HKQuantityTypeIdentifierBasalEnergyBurned": .energiaReposo,
    "HKQuantityTypeIdentifierVO2Max": .vo2max,
    "HKQuantityTypeIdentifierTimeInDaylight": .luzDiurna,
]

/// Los únicos tipos que alimentan algún campo de `PerfilFisiologico`. Del resto solo se cuenta que existen.
private let tiposDelPerfil: Set<TipoSalud> = [.pulso, .vfcSDNN, .sueno, .respiracion, .spo2, .pasos]

/// Pasa un valor a la unidad con la que trabaja la app: °C y kcal. Lo demás se deja como viene.
func enUnidadCanonica(_ valor: Double, unidad: String) -> Double {
    switch unidad {
    case "degF": (valor - 32) * 5 / 9
    case "kJ": valor / 4.184
    default: valor
    }
}

private struct Muestra {
    let inicio: Date
    let fin: Date
    /// En el sueño es la fase: 0 despierto, 1 básico, 2 profundo, 3 REM, 4 dormido sin fase.
    let valor: Double
}

/// El sueño principal de un día: el bloque dormido más largo que acaba en él.
private struct Noche {
    var inicio: Date
    var fin: Date
    var dormido: TimeInterval = 0
    var profundo: TimeInterval = 0
    var rem: TimeInterval = 0
    /// Los relojes anteriores a watchOS 9 apuntan el sueño sin fases: esas noches no dicen nada de profundo ni de REM.
    var conFases = false

    var horas: Double { dormido / 3600 }
}

// MARK: - Lectura en streaming

/// Guarda solo fecha y valor de cada `Record` útil, separados por fuente. La fuente se elige al final:
/// decidirla al vuelo dependería del orden del archivo.
private final class DelegadoExportacion: NSObject, XMLParserDelegate {
    var porFuente: [TipoSalud: [String: [Muestra]]] = [:]
    var registrosConocidos = 0

    private let formato: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        return f
    }()

    func parser(
        _ parser: XMLParser,
        didStartElement nombre: String,
        namespaceURI: String?,
        qualifiedName: String?,
        attributes attrs: [String: String]
    ) {
        guard nombre == "Record", let tipo = attrs["type"].flatMap({ tiposHK[$0] }) else { return }
        registrosConocidos += 1
        guard tiposDelPerfil.contains(tipo),
              let inicio = attrs["startDate"].flatMap(formato.date(from:)),
              let fin = attrs["endDate"].flatMap(formato.date(from:)),
              let valor = tipo == .sueno ? fase(attrs["value"]) : cantidad(attrs)
        else { return }
        porFuente[tipo, default: [:]][attrs["sourceName"] ?? "", default: []]
            .append(Muestra(inicio: inicio, fin: fin, valor: valor))
    }

    /// Sin valor numérico o sin unidad no se puede interpretar: se ignora.
    private func cantidad(_ attrs: [String: String]) -> Double? {
        guard let valor = attrs["value"].flatMap(Double.init), let unidad = attrs["unit"] else { return nil }
        return enUnidadCanonica(valor, unidad: unidad)
    }

    /// «En cama» no es una fase: se ignora.
    private func fase(_ valor: String?) -> Double? {
        guard let valor else { return nil }
        if valor.hasSuffix("Awake") { return 0 }
        if valor.hasSuffix("AsleepDeep") { return 2 }
        if valor.hasSuffix("AsleepREM") { return 3 }
        if valor.hasSuffix("AsleepCore") { return 1 }
        return valor.contains("Asleep") ? 4 : nil
    }

    /// Las muestras de un tipo, ordenadas: las del Watch si las hay; si no, las de la fuente con más registros
    /// (sumar varias fuentes contaría dos veces los pasos).
    func muestras(_ tipo: TipoSalud) -> [Muestra] {
        let fuentes = porFuente[tipo] ?? [:]
        let watch = fuentes.filter { $0.key.lowercased().contains("watch") }
        let elegidas = watch.isEmpty
            ? fuentes.max { ($0.value.count, $1.key) < ($1.value.count, $0.key) }?.value ?? []
            : watch.values.flatMap { $0 }
        // Orden total: así las sumas no dependen del orden de los diccionarios.
        return elegidas.sorted { ($0.inicio, $0.valor) < ($1.inicio, $1.valor) }
    }
}

// MARK: - Cálculo

private func media(_ v: [Double]) -> Double? {
    v.isEmpty ? nil : v.reduce(0, +) / Double(v.count)
}

private func rango(_ v: [Double]) -> Rango? {
    guard v.count >= 2, let m = media(v) else { return nil }
    let varianza = v.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(v.count - 1)
    return Rango(media: m, desviacion: max(varianza.squareRoot(), 0.01))
}

/// Recta de mínimos cuadrados. `nil` si hay menos de 7 pares o si `x` no varía.
private func recta(_ pares: [(x: Double, y: Double)]) -> (pendiente: Double, ordenada: Double)? {
    guard pares.count >= 7, let mx = media(pares.map(\.x)), let my = media(pares.map(\.y)) else { return nil }
    let sxx = pares.reduce(0) { $0 + ($1.x - mx) * ($1.x - mx) }
    guard sxx > 1e-9 else { return nil }
    let pendiente = pares.reduce(0) { $0 + ($1.x - mx) * ($1.y - my) } / sxx
    return (pendiente, my - pendiente * mx)
}

/// Agrupa los tramos por continuidad (huecos de hasta 15 min, como en el resumen diario) y deja,
/// por cada día de despertar, el bloque más dormido. Agrupar por el día de cada tramo partiría la noche a las 00:00.
private func nochesPrincipales(_ tramos: [Muestra], calendario: Calendar) -> [Noche] {
    var bloques: [Noche] = []
    var ultimoFin = Date.distantPast
    var enCurso: Noche?
    for tramo in tramos {
        if tramo.inicio.timeIntervalSince(ultimoFin) > 15 * 60 {
            if let enCurso { bloques.append(enCurso) }
            enCurso = nil
        }
        ultimoFin = max(ultimoFin, tramo.fin)
        guard tramo.valor > 0 else { continue }  // despierto: une el bloque, pero no cuenta como dormido
        var noche = enCurso ?? Noche(inicio: tramo.inicio, fin: tramo.fin)
        let duracion = tramo.fin.timeIntervalSince(tramo.inicio)
        noche.fin = max(noche.fin, tramo.fin)
        noche.dormido += duracion
        if tramo.valor == 2 { noche.profundo += duracion }
        if tramo.valor == 3 { noche.rem += duracion }
        if tramo.valor < 4 { noche.conFases = true }
        enCurso = noche
    }
    if let enCurso { bloques.append(enCurso) }

    var porDia: [Date: Noche] = [:]
    for bloque in bloques where bloque.dormido > 0 {
        let dia = calendario.startOfDay(for: bloque.fin)
        if bloque.dormido > porDia[dia]?.dormido ?? 0 { porDia[dia] = bloque }
    }
    return porDia.values.sorted { $0.fin < $1.fin }
}

private func construirPerfil(_ datos: DelegadoExportacion, calendario: Calendar) -> PerfilFisiologico {
    let gen = PerfilFisiologico.generico
    let noches = nochesPrincipales(datos.muestras(.sueno), calendario: calendario)

    // Media por noche de lo que cae dentro del sueño principal (el pulso en reposo es la media del pulso durante el sueño).
    func porNoche(_ tipo: TipoSalud) -> [[Double]] {
        let muestras = datos.muestras(tipo)
        return noches.map { noche in
            muestras.filter { $0.inicio >= noche.inicio && $0.inicio <= noche.fin }.map(\.valor)
        }
    }
    let pulsos = datos.muestras(.pulso)
    let pulsoNoche = porNoche(.pulso).map(media)
    let sdnnDeNoche = porNoche(.vfcSDNN)
    let sdnnNoche = sdnnDeNoche.map(media)
    // La saturación viene como fracción (0,97) o como porcentaje (97).
    let spo2Noche = porNoche(.spo2).map { media($0.map { $0 <= 1 ? $0 * 100 : $0 }) }

    // Pulso diurno: fuera del sueño, en casillas de 5 min, para que un entreno con una muestra cada 5 s no pese cien veces más.
    var casillas: [Date: [Int: [Double]]] = [:]
    var n = 0
    for pulso in pulsos {
        while n < noches.count, noches[n].fin < pulso.inicio { n += 1 }
        if n < noches.count, pulso.inicio >= noches[n].inicio { continue }
        casillas[calendario.startOfDay(for: pulso.inicio), default: [:]][
            Int(pulso.inicio.timeIntervalSinceReferenceDate / 300), default: []].append(pulso.valor)
    }
    let pulsoDia = casillas.sorted { $0.key < $1.key }.compactMap { media($0.value.sorted { $0.key < $1.key }.compactMap { media($0.value) }) }

    var pasosPorDia: [Date: Double] = [:]
    for pasos in datos.muestras(.pasos) {
        pasosPorDia[calendario.startOfDay(for: pasos.inicio), default: 0] += pasos.valor
    }

    let horasAcostarse = noches.map { noche -> Double in
        let c = calendario.dateComponents([.hour, .minute], from: noche.inicio)
        let hora = Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
        return hora < 12 ? hora + 24 : hora  // de madrugada: 25 = la 1:00
    }

    // Noches sin sueño registrado entre la primera y la última.
    var probSinReloj = gen.probNocheSinReloj
    if let primera = noches.first, let ultima = noches.last {
        let dias = (calendario.dateComponents(
            [.day], from: calendario.startOfDay(for: primera.fin), to: calendario.startOfDay(for: ultima.fin)).day ?? 0) + 1
        probSinReloj = Double(dias - noches.count) / Double(dias)
    }

    // Efectos: regresión entre noches contra las horas perdidas, medidas como las mide el Watch falso
    // (max(0, media − dormidas)). Se acotan entre 0 y el triple del genérico: con pocas noches la recta es ruidosa.
    var efectos = gen.efectos
    if let mediaHoras = media(noches.map(\.horas)) {
        func pares(_ valores: [Double?]) -> [(x: Double, y: Double)] {
            zip(noches, valores).compactMap { noche, y in y.map { (max(0, mediaHoras - noche.horas), $0) } }
        }
        func acotado(_ valor: Double, _ generico: Double) -> Double { min(max(0, valor), 3 * generico) }
        if let r = recta(pares(pulsoNoche)) {
            efectos.pulsoPorHoraDeSuenoPerdida = acotado(r.pendiente, gen.efectos.pulsoPorHoraDeSuenoPerdida)
        }
        if let r = recta(pares(sdnnNoche)), r.ordenada > 0 {
            efectos.vfcPorHoraDeSuenoPerdida = acotado(-r.pendiente / r.ordenada, gen.efectos.vfcPorHoraDeSuenoPerdida)
        }
    }

    return PerfilFisiologico(
        pulsoReposoSueno: rango(pulsoNoche.compactMap { $0 }) ?? gen.pulsoReposoSueno,
        rmssdSueno: gen.rmssdSueno,  // los registros de la exportación no traen RMSSD
        sdnnSueno: rango(sdnnNoche.compactMap { $0 }) ?? gen.sdnnSueno,
        horaAcostarse: rango(horasAcostarse) ?? gen.horaAcostarse,
        duracionSueno: rango(noches.map(\.horas)) ?? gen.duracionSueno,
        fraccionProfundo: rango(noches.filter(\.conFases).map { $0.profundo / $0.dormido }) ?? gen.fraccionProfundo,
        fraccionREM: rango(noches.filter(\.conFases).map { $0.rem / $0.dormido }) ?? gen.fraccionREM,
        respiracionSueno: rango(porNoche(.respiracion).compactMap(media)) ?? gen.respiracionSueno,
        spo2Sueno: rango(spo2Noche.compactMap { $0 }) ?? gen.spo2Sueno,
        pasosDia: rango(pasosPorDia.sorted { $0.key < $1.key }.map(\.value)) ?? gen.pasosDia,
        pulsoDiurno: rango(pulsoDia) ?? gen.pulsoDiurno,
        lecturasSDNNPorNoche: media(sdnnDeNoche.map { Double($0.count) }).map { max(1, Int($0.rounded())) }
            ?? gen.lecturasSDNNPorNoche,
        seriesLatidosPorDia: gen.seriesLatidosPorDia,  // no se deduce de los registros
        probNocheSinReloj: probSinReloj,
        probEntrenoDia: gen.probEntrenoDia,  // los entrenos no son `Record`: no se leen
        efectos: efectos
    )
}

// MARK: - API pública

/// Lee una exportación de Salud de Apple (`export.xml`) en streaming y construye un perfil fisiológico
/// solo con agregados: medias, desviaciones y frecuencias. Lo que no se puede deducir queda como en `.generico`.
///
/// - Parameters:
///   - xml: URL del archivo `export.xml`.
///   - calendario: Calendario para agrupar por día.
public func perfilDesdeSalud(xml: URL, calendario: Calendar) throws -> PerfilFisiologico {
    // shortcut: en Linux, XMLParser se cae con el DOCTYPE de un export real (<!ATTLIST>); la herramienta se usa en macOS. Si hiciera falta en Linux, quitar el DOCTYPE antes de analizar.
    guard let parser = XMLParser(contentsOf: xml) else {
        throw ErrorPerfilSalud.archivoNoLegible
    }
    let delegado = DelegadoExportacion()
    parser.delegate = delegado
    parser.shouldResolveExternalEntities = false
    // Un XML sucio no es motivo para lanzar: vale lo leído hasta el error. Pero sin ningún registro no hay perfil.
    _ = parser.parse()
    guard delegado.registrosConocidos > 0 else {
        throw ErrorPerfilSalud.sinDatos
    }
    return construirPerfil(delegado, calendario: calendario)
}

/// Errores al leer la exportación de Salud.
public enum ErrorPerfilSalud: Error, Sendable {
    case archivoNoLegible
    /// El archivo no tiene ningún registro de Salud que se pueda usar (o no es una exportación).
    case sinDatos
}
