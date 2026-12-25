import Foundation
import AppCore

// MARK: - Tipos públicos

public struct PulsoTranquilo: Sendable, Equatable {
    public let ref: Double
    public let escala: Double
    public let provisional: Bool
}

public struct EstresDia: Sendable, Equatable {
    public let dia: Date
    public let estres: Double                  // 0…3, una décima
    public let minutosPorBanda: [Int]          // tranquilo, medio, alto
    public let tramos: [Double?]               // 15 min; 96 (92 o 100 con cambio de hora)
    public let tranquilo: PulsoTranquilo
}

// MARK: - Funciones públicas

/// Pulso tranquilo de referencia a partir de los 14 días anteriores.
/// Si suman menos de 300 muestras, provisional: ref = pulsoReposo (C4) + 10, escala = 6.
public func pulsoTranquilo(
    _ fuente: any FuenteDeSalud,
    dia: Date,
    calendario: Calendar
) -> PulsoTranquilo {
    pulsoTranquilo(fuente, dia: dia, calendario: calendario) {
        muestrasQueCuentan(fuente: fuente, dia: $0, finDia: $1, calendario: calendario)
    }
}

/// `muestras`: las que cuentan de cada día `(inicio, fin)`.
private func pulsoTranquilo(
    _ fuente: any FuenteDeSalud,
    dia: Date,
    calendario: Calendar,
    muestras: (Date, Date) -> [MuestraSalud]
) -> PulsoTranquilo {
    let inicioDia = calendario.startOfDay(for: dia)
    let hace14 = calendario.date(byAdding: .day, value: -14, to: inicioDia)!

    var valores: [Double] = []
    var d = hace14
    while d < inicioDia {
        guard let sigDia = calendario.date(byAdding: .day, value: 1, to: d)
            .map({ calendario.startOfDay(for: $0) }) else { break }
        valores.append(contentsOf: muestras(d, sigDia).compactMap { extraerCantidad($0) })
        d = sigDia
    }

    guard valores.count >= 300 else {
        let refC4 = pulsoReferencia(fuente, dia: dia, calendario: calendario)
        return PulsoTranquilo(ref: refC4.reposo + 10, escala: 6, provisional: true)
    }

    let ref = medianaEstres(valores)
    let mad = medianaEstres(valores.map { abs($0 - ref) })
    let escala = max(3, 1.4826 * mad)
    return PulsoTranquilo(ref: ref, escala: escala, provisional: false)
}

/// Nivel de estrés de una muestra: `clamp((pulso − ref) / escala, 0, 3)`.
public func nivelEstres(pulso: Double, tranquilo: PulsoTranquilo) -> Double {
    min(3, max(0, (pulso - tranquilo.ref) / tranquilo.escala))
}

/// Estrés del día completo. `nil` si no hay muestras de pulso que cuenten.
public func estresDia(
    dia: Date,
    fuente: any FuenteDeSalud,
    calendario: Calendar
) -> EstresDia? {
    estresDia(dia: dia, fuente: fuente, calendario: calendario) {
        muestrasQueCuentan(fuente: fuente, dia: $0, finDia: $1, calendario: calendario)
    }
}

private func estresDia(
    dia: Date,
    fuente: any FuenteDeSalud,
    calendario: Calendar,
    muestras: (Date, Date) -> [MuestraSalud]
) -> EstresDia? {
    let inicioDia = calendario.startOfDay(for: dia)
    guard let finDia = calendario.date(byAdding: .day, value: 1, to: inicioDia)
        .map({ calendario.startOfDay(for: $0) }) else { return nil }

    let pulsos = muestras(inicioDia, finDia)
    guard !pulsos.isEmpty else { return nil }

    let tranquilo = pulsoTranquilo(fuente, dia: dia, calendario: calendario, muestras: muestras)

    // Tramos de 15 min según la duración real del día (cambio de hora)
    let duracionDia = finDia.timeIntervalSince(inicioDia)
    let numTramos = Int(duracionDia / 900)

    var sumaPonderada = 0.0
    var sumaDuracion = 0.0
    var minutosBanda = [0.0, 0.0, 0.0]  // tranquilo, medio, alto
    var sumaTramo = [Double](repeating: 0, count: numTramos)
    var duracionTramo = [Double](repeating: 0, count: numTramos)

    for (i, muestra) in pulsos.enumerated() {
        guard case .cantidad(let bpm, _) = muestra.contenido else { continue }

        let duracion: TimeInterval
        if i + 1 < pulsos.count {
            duracion = min(pulsos[i + 1].inicio.timeIntervalSince(muestra.inicio), 600)
        } else {
            duracion = 600
        }
        let minutos = duracion / 60.0

        let nivel = nivelEstres(pulso: bpm, tranquilo: tranquilo)
        sumaPonderada += nivel * minutos
        sumaDuracion += minutos

        if nivel < 1 {
            minutosBanda[0] += minutos
        } else if nivel < 2 {
            minutosBanda[1] += minutos
        } else {
            minutosBanda[2] += minutos
        }

        let tramo = Int(muestra.inicio.timeIntervalSince(inicioDia) / 900)
        if tramo >= 0 && tramo < numTramos {
            sumaTramo[tramo] += nivel * minutos
            duracionTramo[tramo] += minutos
        }
    }

    let estres = sumaDuracion > 0
        ? (sumaPonderada / sumaDuracion * 10).rounded() / 10
        : 0

    let tramos: [Double?] = (0..<numTramos).map { i in
        duracionTramo[i] > 0 ? sumaTramo[i] / duracionTramo[i] : nil
    }

    return EstresDia(
        dia: inicioDia,
        estres: estres,
        minutosPorBanda: minutosBanda.map { Int($0.rounded()) },
        tramos: tramos,
        tranquilo: tranquilo
    )
}

/// Estrés de cada día en `[desde, hasta)`.
public func estresesDia(
    desde: Date,
    hasta: Date,
    fuente: any FuenteDeSalud,
    calendario: Calendar
) -> [EstresDia] {
    var resultado: [EstresDia] = []
    var dia = calendario.startOfDay(for: desde)
    let fin = calendario.startOfDay(for: hasta)

    // Cada día mira los 14 anteriores: se filtran una vez.
    var filtradas: [Date: [MuestraSalud]] = [:]
    func muestras(_ inicio: Date, _ fin: Date) -> [MuestraSalud] {
        if let ya = filtradas[inicio] { return ya }
        let nuevas = muestrasQueCuentan(fuente: fuente, dia: inicio, finDia: fin, calendario: calendario)
        filtradas[inicio] = nuevas
        return nuevas
    }

    while dia < fin {
        if let e = estresDia(dia: dia, fuente: fuente, calendario: calendario, muestras: muestras) {
            resultado.append(e)
        }
        guard let siguiente = calendario.date(byAdding: .day, value: 1, to: dia) else { break }
        dia = calendario.startOfDay(for: siguiente)
    }

    return resultado
}

// MARK: - Interno

/// Muestras de pulso que cuentan para el estrés: fuera del sueño, fuera de entrenos
/// y fuera de los 10 minutos posteriores a acabar un entreno.
private func muestrasQueCuentan(
    fuente: any FuenteDeSalud,
    dia: Date,
    finDia: Date,
    calendario: Calendar
) -> [MuestraSalud] {
    let prevDia = calendario.date(byAdding: .day, value: -1, to: dia)
        .map { calendario.startOfDay(for: $0) } ?? dia.addingTimeInterval(-86400)

    // Sueño: fases enCama que solapan el día (también la noche que empieza antes de medianoche)
    let tramosSueno: [(inicio: Date, fin: Date)] = fuente.muestras(.sueno, desde: prevDia, hasta: finDia)
        .compactMap { m in
            guard case .faseSueno(.enCama) = m.contenido, m.fin > dia, m.inicio < finDia else { return nil }
            return (m.inicio, m.fin)
        }

    // Entrenos que tocan el día, contando sus 10 min posteriores (también los que cruzan medianoche)
    let intervalosEntreno: [(inicio: Date, fin: Date)] = fuente.muestras(.entreno, desde: prevDia, hasta: finDia)
        .compactMap { m in
            guard case .entreno = m.contenido, m.fin.addingTimeInterval(600) > dia else { return nil }
            return (m.inicio, m.fin)
        }

    // Pulsos del día
    let todosPulsos = fuente.muestras(.pulso, desde: prevDia, hasta: finDia)
        .filter { $0.inicio >= dia && $0.inicio < finDia }

    return todosPulsos.filter { m in
        // Dentro del sueño: no cuenta
        if tramosSueno.contains(where: { m.inicio >= $0.inicio && m.inicio < $0.fin }) { return false }
        // Dentro de un entreno o en los 10 min posteriores: no cuenta
        for e in intervalosEntreno {
            if m.inicio >= e.inicio && m.inicio < e.fin.addingTimeInterval(600) { return false }
        }
        return true
    }
}

/// Mediana de un array no vacío.
private func medianaEstres(_ valores: [Double]) -> Double {
    let ordenados = valores.sorted()
    let n = ordenados.count
    if n % 2 == 0 {
        return (ordenados[n / 2 - 1] + ordenados[n / 2]) / 2.0
    }
    return ordenados[n / 2]
}
