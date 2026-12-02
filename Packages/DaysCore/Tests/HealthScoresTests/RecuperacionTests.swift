import Testing
import Foundation
@testable import HealthScores

// MARK: - Utilidades

private func calendarioUTC() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "UTC")!
    return cal
}

private func dia(_ cal: Calendar, _ anyo: Int, _ mes: Int, _ d: Int) -> Date {
    cal.date(from: DateComponents(year: anyo, month: mes, day: d))!
}

/// Genera resúmenes con 30 días anteriores a `hoy` con valores que alternan
/// `base ± spread` para cada métrica, de modo que la línea base salga `base`
/// con banda de media anchura `spread × 1,4826`.
/// Luego pone el valor de `hoy` a lo que diga `valoresHoy`.
/// Con `spread = 0` la banda mide 0.
private func resumenesConLineaBase(
    cal: Calendar,
    hoy: Date,
    base: [MetricaDiaria: Double],
    spread: [MetricaDiaria: Double] = [:],
    valoresHoy: [MetricaDiaria: Double]? = nil,
    diasAnteriores: Int = 30
) -> [ResumenDiario] {
    var resumenes: [ResumenDiario] = []
    for offset in 1...diasAnteriores {
        let fecha = cal.date(byAdding: .day, value: -offset, to: hoy)!
        let d = cal.startOfDay(for: fecha)
        var valores: [MetricaDiaria: Double] = [:]
        for (metrica, b) in base {
            let s = spread[metrica] ?? 2.0
            // Alternar: impares arriba, pares abajo
            valores[metrica] = offset % 2 == 1 ? b + s : b - s
        }
        resumenes.append(ResumenDiario(dia: d, valores: valores, sinReloj: false))
    }

    // Día actual
    let valHoy = valoresHoy ?? base
    resumenes.append(ResumenDiario(dia: hoy, valores: valHoy, sinReloj: false))

    return resumenes
}

/// Base de referencia para las seis señales, todas con spread de 2.
/// Con estos valores, `lectura(...)` devuelve `.lista` con `valor == lineaBase`
/// y z = 0 para todas.
private let baseCompleta: [MetricaDiaria: Double] = [
    .sdnnSueno: 50,
    .pulsoReposoSueno: 55,
    .duracionSueno: 7,
    .respiracionSueno: 15,
    .temperaturaMuneca: 36.5,
    .spo2Sueno: 96,
]

private let spreadUniforme: [MetricaDiaria: Double] = [
    .sdnnSueno: 2,
    .pulsoReposoSueno: 2,
    .duracionSueno: 0.5,
    .respiracionSueno: 1,
    .temperaturaMuneca: 0.3,
    .spo2Sueno: 1,
]

// MARK: - Tests

@Test func todoEnLaLineaBaseDa70() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    let resumenes = resumenesConLineaBase(
        cal: cal, hoy: hoy,
        base: baseCompleta,
        spread: spreadUniforme
    )

    let r = recuperacion(dia: hoy, resumenes: resumenes, calendario: cal)

    guard case .lista(let puntuacion, _, _) = r else {
        Issue.record("Se esperaba .lista, se obtuvo \(r)")
        return
    }
    #expect(puntuacion == 70)
}

@Test func maximoAFavorDa100() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // VFC (SDNN) muy alta, pulso muy bajo → z altos a favor
    // Sueño, respiración, saturación, temperatura en su base (no suman extra, solo no restan)
    var valoresHoy = baseCompleta
    // VFC 3 bandas por encima: z = +3 → aporte = +3 (tope)
    // media anchura = 2 * 1.4826 ≈ 2.9652; 3 bandas = base + 3 * 2 * 2.9652
    // Más simple: valor = base + 10 * spread da z = 10/1.4826 ≈ 6.7 → acotado a +3
    valoresHoy[.sdnnSueno] = 50 + 20
    // Pulso 3 bandas por debajo: aporte = -(-z) = +z → necesito z < 0 → valor < base
    valoresHoy[.pulsoReposoSueno] = 55 - 20

    let resumenes = resumenesConLineaBase(
        cal: cal, hoy: hoy,
        base: baseCompleta,
        spread: spreadUniforme,
        valoresHoy: valoresHoy
    )

    let r = recuperacion(dia: hoy, resumenes: resumenes, calendario: cal)

    guard case .lista(let puntuacion, _, _) = r else {
        Issue.record("Se esperaba .lista, se obtuvo \(r)")
        return
    }
    #expect(puntuacion == 100)
}

@Test func maximoEnContraDa1() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // VFC muy baja, pulso muy alto, sueño muy corto, respiración muy alta,
    // temperatura lejos, saturación muy baja → todo en contra al tope
    var valoresHoy = baseCompleta
    valoresHoy[.sdnnSueno] = 50 - 20          // z muy negativo → aporte VFC = -3
    valoresHoy[.pulsoReposoSueno] = 55 + 20   // z muy positivo → aporte pulso = -(-z) → -3... espera
    // pulso: aporte = -z. z positivo → aporte negativo. z = +grandes → aporte = -3
    valoresHoy[.duracionSueno] = 7 - 5        // z muy negativo → z+1 muy negativo → min(0, z+1) = -3
    valoresHoy[.respiracionSueno] = 15 + 10   // z muy positivo → 1-z muy negativo → min(0, 1-z) = -3
    valoresHoy[.temperaturaMuneca] = 36.5 + 5 // |z| enorme → -(|z|-1) = -3
    valoresHoy[.spo2Sueno] = 96 - 10          // z muy negativo → z+1 < 0 → min(0, z+1) = -3

    let resumenes = resumenesConLineaBase(
        cal: cal, hoy: hoy,
        base: baseCompleta,
        spread: spreadUniforme,
        valoresHoy: valoresHoy
    )

    let r = recuperacion(dia: hoy, resumenes: resumenes, calendario: cal)

    guard case .lista(let puntuacion, _, _) = r else {
        Issue.record("Se esperaba .lista, se obtuvo \(r)")
        return
    }
    #expect(puntuacion == 1)
}

@Test func senalQueSoloRestaNoCambiaDentroDeLaBanda() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // Señales que solo restan: sueño, respiración, temperatura, saturación.
    // Dentro de la banda: |z| ≤ 1. Para estas, aporte = 0 dentro de la banda.
    // Solo dejamos VFC y pulso en su base para que no aporten.
    // Movemos una señal «solo resta» dentro de la banda y comprobamos que da 70.

    let senalesSoloRestan: [(MetricaDiaria, Double, Double)] = [
        // (métrica, base, spread)
        (.duracionSueno, 7, 0.5),      // sueño: por encima de base, z > 0, z+1 > 0 → min(0,..)=0
        (.respiracionSueno, 15, 1),     // respiración: por debajo de base, z < 0, 1-z > 0 → min(0,..)=0
        (.temperaturaMuneca, 36.5, 0.3),// temperatura: justo en la base, |z|-1 < 0 → max(0,..)=0
        (.spo2Sueno, 96, 1),            // saturación: por encima de base, z > 0, z+1 > 0 → min(0,..)=0
    ]

    for (metrica, base, spread) in senalesSoloRestan {
        // Probar un poco por encima de la base
        var valoresArriba = baseCompleta
        valoresArriba[metrica] = base + spread * 0.5  // z ≈ 0.34, dentro de banda

        let resumeArriba = resumenesConLineaBase(
            cal: cal, hoy: hoy,
            base: baseCompleta,
            spread: spreadUniforme,
            valoresHoy: valoresArriba
        )
        let rArriba = recuperacion(dia: hoy, resumenes: resumeArriba, calendario: cal)
        guard case .lista(let pArriba, _, _) = rArriba else {
            Issue.record("\(metrica) arriba: se esperaba .lista, se obtuvo \(rArriba)")
            return
        }
        #expect(pArriba == 70, "\(metrica) por encima dentro de banda debería ser 70, fue \(pArriba)")

        // Probar un poco por debajo de la base
        var valoresAbajo = baseCompleta
        valoresAbajo[metrica] = base - spread * 0.5

        let resumeAbajo = resumenesConLineaBase(
            cal: cal, hoy: hoy,
            base: baseCompleta,
            spread: spreadUniforme,
            valoresHoy: valoresAbajo
        )
        let rAbajo = recuperacion(dia: hoy, resumenes: resumeAbajo, calendario: cal)
        guard case .lista(let pAbajo, _, _) = rAbajo else {
            Issue.record("\(metrica) abajo: se esperaba .lista, se obtuvo \(rAbajo)")
            return
        }
        #expect(pAbajo == 70, "\(metrica) por debajo dentro de banda debería ser 70, fue \(pAbajo)")
    }
}

@Test func cadaSenalMueveEnSuSentido() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // VFC alta → sube; VFC baja → baja
    func probar(metrica: MetricaDiaria, base: Double, spread: Double,
                valorAlto: Double, valorBajo: Double,
                subeConAlto: Bool, nombre: String) {
        var valAlto = baseCompleta
        valAlto[metrica] = valorAlto
        let rAlto = recuperacion(
            dia: hoy,
            resumenes: resumenesConLineaBase(
                cal: cal, hoy: hoy, base: baseCompleta,
                spread: spreadUniforme, valoresHoy: valAlto),
            calendario: cal
        )
        var valBajo = baseCompleta
        valBajo[metrica] = valorBajo
        let rBajo = recuperacion(
            dia: hoy,
            resumenes: resumenesConLineaBase(
                cal: cal, hoy: hoy, base: baseCompleta,
                spread: spreadUniforme, valoresHoy: valBajo),
            calendario: cal
        )

        guard case .lista(let pAlto, _, _) = rAlto,
              case .lista(let pBajo, _, _) = rBajo else {
            Issue.record("\(nombre): se esperaba .lista")
            return
        }

        if subeConAlto {
            #expect(pAlto > 70, "\(nombre) alto debería subir de 70, fue \(pAlto)")
            #expect(pBajo < 70, "\(nombre) bajo debería bajar de 70, fue \(pBajo)")
        } else {
            #expect(pAlto < 70, "\(nombre) alto debería bajar de 70, fue \(pAlto)")
            #expect(pBajo > 70, "\(nombre) bajo debería subir de 70, fue \(pBajo)")
        }
    }

    // VFC: más alta → mejor
    probar(metrica: .sdnnSueno, base: 50, spread: 2,
           valorAlto: 60, valorBajo: 40,
           subeConAlto: true, nombre: "VFC")

    // Pulso: más bajo → mejor
    probar(metrica: .pulsoReposoSueno, base: 55, spread: 2,
           valorAlto: 65, valorBajo: 45,
           subeConAlto: false, nombre: "Pulso")
}

@Test func senalesQueSoloRestanNoSuben() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // Sueño mucho más largo: no debería subir la puntuación
    var valoresLargo = baseCompleta
    valoresLargo[.duracionSueno] = 7 + 5  // z >> 1, pero min(0, z+1) = 0 (no sube)

    let r = recuperacion(
        dia: hoy,
        resumenes: resumenesConLineaBase(
            cal: cal, hoy: hoy, base: baseCompleta,
            spread: spreadUniforme, valoresHoy: valoresLargo),
        calendario: cal
    )
    guard case .lista(let p, _, _) = r else {
        Issue.record("Se esperaba .lista, se obtuvo \(r)")
        return
    }
    #expect(p == 70, "Sueño largo no debería subir de 70, fue \(p)")
}

@Test func unaSenalDisparadaTieneTope() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // VFC 10 bandas por debajo debería dar lo mismo que 3 bandas
    // media anchura = spread * 1.4826 = 2 * 1.4826 = 2.9652
    // 3 bandas: valor = 50 - 3 * 2 * 2.9652 ≈ 50 - 17.8 → z = -6, acotado a -3
    // 10 bandas: valor = 50 - 10 * 2 * 2.9652 ≈ 50 - 59.3 → z = -20, acotado a -3
    var valores3 = baseCompleta
    valores3[.sdnnSueno] = 50 - 18

    var valores10 = baseCompleta
    valores10[.sdnnSueno] = 50 - 60

    let r3 = recuperacion(
        dia: hoy,
        resumenes: resumenesConLineaBase(
            cal: cal, hoy: hoy, base: baseCompleta,
            spread: spreadUniforme, valoresHoy: valores3),
        calendario: cal
    )
    let r10 = recuperacion(
        dia: hoy,
        resumenes: resumenesConLineaBase(
            cal: cal, hoy: hoy, base: baseCompleta,
            spread: spreadUniforme, valoresHoy: valores10),
        calendario: cal
    )

    guard case .lista(let p3, _, _) = r3,
          case .lista(let p10, _, _) = r10 else {
        Issue.record("Se esperaba .lista")
        return
    }
    #expect(p3 == p10, "VFC 10 bandas abajo (\(p10)) debería dar igual que 3 (\(p3))")
}

@Test func bandaDeAnchuraCeroNoEntra() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // Saturación con spread 0 → banda [96, 96], anchura 0 → no entra en la suma
    // El resto de señales en su base → 70
    let resumenes = resumenesConLineaBase(
        cal: cal, hoy: hoy,
        base: baseCompleta,
        spread: [
            .sdnnSueno: 2,
            .pulsoReposoSueno: 2,
            .duracionSueno: 0.5,
            .respiracionSueno: 1,
            .temperaturaMuneca: 0.3,
            .spo2Sueno: 0,  // spread 0 → banda anchura 0
        ]
    )

    let r = recuperacion(dia: hoy, resumenes: resumenes, calendario: cal)

    guard case .lista(let puntuacion, _, let aportes) = r else {
        Issue.record("Se esperaba .lista, se obtuvo \(r)")
        return
    }

    // La saturación no debería tener aporte
    let aporteSat = aportes.first { $0.senal == .saturacion }!
    #expect(aporteSat.aporte == nil, "Saturación con banda 0 no debería aportar")

    // La puntuación debería seguir siendo 70 (todo en base)
    #expect(puntuacion == 70)
}

@Test func sinVFCNiPulsoEsSinDato() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // Un día sin SDNN, sin RMSSD y sin pulso reposo → sinDato
    // Tiene sueño y el resto, pero no VFC ni pulso
    var base = baseCompleta
    base.removeValue(forKey: .sdnnSueno)
    base.removeValue(forKey: .pulsoReposoSueno)

    var valoresHoy: [MetricaDiaria: Double] = baseCompleta
    valoresHoy.removeValue(forKey: .sdnnSueno)
    valoresHoy.removeValue(forKey: .pulsoReposoSueno)

    let resumenes = resumenesConLineaBase(
        cal: cal, hoy: hoy,
        base: base,
        spread: spreadUniforme,
        valoresHoy: valoresHoy
    )

    let r = recuperacion(dia: hoy, resumenes: resumenes, calendario: cal)
    #expect(r == .sinDato)
}

@Test func pocasNochesEsCalibrando() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // 5 noches anteriores con dato → calibrando(faltan: 9)
    let resumenes5 = resumenesConLineaBase(
        cal: cal, hoy: hoy,
        base: baseCompleta,
        spread: spreadUniforme,
        diasAnteriores: 5
    )
    let r5 = recuperacion(dia: hoy, resumenes: resumenes5, calendario: cal)
    guard case .calibrando(let faltan5) = r5 else {
        Issue.record("Se esperaba .calibrando con 5 noches, se obtuvo \(r5)")
        return
    }
    #expect(faltan5 == 9, "Con 5 noches, faltan debería ser 9, fue \(faltan5)")

    // Ninguna noche anterior (solo hoy) → calibrando(faltan: 14)
    // Con 0 días anteriores necesitamos al menos que hoy tenga valor
    // pero que `lectura(...)` devuelva `.sinDato` para <2 anteriores…
    // Necesitamos al menos 1 día anterior para que no sea sinDato de lectura.
    // Si hay 0 anteriores, lectura devuelve .sinDato (< 2).
    // Pero la spec dice: «también las dos primeras noches son calibrando, no sinDato».
    // ¿Cómo? Si es la primera noche (0 anteriores), lectura da .sinDato,
    // pero si hay valor de VFC o pulso hoy, no debería ser sinDato de Recuperación…
    // Revisando: «.sinDato si el día no tiene valor ni de VFC ni de pulso».
    // «.calibrando si hay valor pero ni VFC ni pulso tienen lectura .lista».
    // Con 0 anteriores, lectura da .sinDato. ¿El día tiene valor? Sí.
    // Pero lectura da .sinDato (no .calibrando), así que ¿es sinDato o calibrando?
    //
    // La spec dice: las dos primeras noches son calibrando.
    // «.sinDato si el día no tiene valor ni de VFC ni de pulso en reposo».
    // «valor» aquí se refiere a si el resumen tiene el campo, no a lectura.
    // Revisemos: el día tiene sdnnSueno y pulsoReposoSueno en sus valores.
    // La lectura puede ser .sinDato por falta de base, pero el día tiene valor.
    // → hay que comprobar si el resumen tiene valor, no si la lectura es .sinDato.

    // Con 1 día anterior: lectura es .sinDato (< 2 anteriores)
    // pero el día tiene valor → no es sinDato de Recuperación → es calibrando
    let resumenes1 = resumenesConLineaBase(
        cal: cal, hoy: hoy,
        base: baseCompleta,
        spread: spreadUniforme,
        diasAnteriores: 1
    )
    let r1 = recuperacion(dia: hoy, resumenes: resumenes1, calendario: cal)
    guard case .calibrando(let faltan1) = r1 else {
        Issue.record("Se esperaba .calibrando con 1 noche, se obtuvo \(r1)")
        return
    }
    #expect(faltan1 == 13, "Con 1 noche, faltan debería ser 13, fue \(faltan1)")

    // Con 0 días anteriores (solo el propio día) → calibrando(faltan: 14)
    let resumenes0: [ResumenDiario] = [
        ResumenDiario(dia: hoy, valores: baseCompleta, sinReloj: false)
    ]
    let r0 = recuperacion(dia: hoy, resumenes: resumenes0, calendario: cal)
    guard case .calibrando(let faltan0) = r0 else {
        Issue.record("Se esperaba .calibrando con 0 noches, se obtuvo \(r0)")
        return
    }
    #expect(faltan0 == 14, "Con 0 noches, faltan debería ser 14, fue \(faltan0)")
}

@Test func faltaUnaSenalReparteLosPesos() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // Sin saturación en el día de hoy → su aporte es nil, pesos se reparten entre 5
    let base = baseCompleta
    var valoresHoy = baseCompleta
    valoresHoy.removeValue(forKey: .spo2Sueno)

    let resumenes = resumenesConLineaBase(
        cal: cal, hoy: hoy,
        base: base,
        spread: spreadUniforme,
        valoresHoy: valoresHoy
    )

    let r = recuperacion(dia: hoy, resumenes: resumenes, calendario: cal)
    guard case .lista(let puntuacion, _, let aportes) = r else {
        Issue.record("Se esperaba .lista, se obtuvo \(r)")
        return
    }

    // La saturación no tiene aporte
    let aporteSat = aportes.first { $0.senal == .saturacion }!
    #expect(aporteSat.aporte == nil)

    // Con el resto en su base, la puntuación sigue siendo 70
    #expect(puntuacion == 70)
}

@Test func sinRMSSDListaUsaSDNN() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // 30 días con SDNN pero sin RMSSD → la VFC usa SDNN
    // SDNN alta hoy → la puntuación debería subir
    let base: [MetricaDiaria: Double] = [
        .sdnnSueno: 50,
        .pulsoReposoSueno: 55,
        .duracionSueno: 7,
        .respiracionSueno: 15,
        .temperaturaMuneca: 36.5,
        .spo2Sueno: 96,
    ]
    // Sin RMSSD en ningún día

    var valoresHoy = base
    valoresHoy[.sdnnSueno] = 60  // Bastante por encima de la base

    let resumenes = resumenesConLineaBase(
        cal: cal, hoy: hoy,
        base: base,
        spread: spreadUniforme,
        valoresHoy: valoresHoy
    )

    let r = recuperacion(dia: hoy, resumenes: resumenes, calendario: cal)
    guard case .lista(let puntuacion, _, let aportes) = r else {
        Issue.record("Se esperaba .lista, se obtuvo \(r)")
        return
    }

    // La VFC debería usar SDNN
    let aporteVFC = aportes.first { $0.senal == .vfc }!
    #expect(aporteVFC.metrica == .sdnnSueno, "Sin RMSSD lista, la VFC debería usar SDNN")
    #expect(puntuacion > 70, "SDNN alta debería subir de 70, fue \(puntuacion)")
}

@Test func confianzaEsLaMasBaja() {
    let cal = calendarioUTC()
    let hoy = dia(cal, 2026, 3, 15)

    // 20 días con dato → confianza media para ambas.
    // Pero quitamos los 7 recientes de SDNN → su confianza baja a baja.
    // La confianza de Recuperación debería ser baja.
    var resumenes: [ResumenDiario] = []
    for offset in 1...30 {
        let fecha = cal.date(byAdding: .day, value: -offset, to: hoy)!
        let d = cal.startOfDay(for: fecha)
        var valores: [MetricaDiaria: Double] = [:]
        for (metrica, b) in baseCompleta {
            let s = spreadUniforme[metrica] ?? 2.0
            valores[metrica] = offset % 2 == 1 ? b + s : b - s
        }
        // Quitar SDNN de los 7 días más recientes
        if offset <= 7 {
            valores.removeValue(forKey: .sdnnSueno)
        }
        resumenes.append(ResumenDiario(dia: d, valores: valores, sinReloj: false))
    }
    resumenes.append(ResumenDiario(dia: hoy, valores: baseCompleta, sinReloj: false))

    let r = recuperacion(dia: hoy, resumenes: resumenes, calendario: cal)
    guard case .lista(_, let confianza, _) = r else {
        Issue.record("Se esperaba .lista, se obtuvo \(r)")
        return
    }

    // VFC: 23 días de dato, recientes < 4 → media baja a baja
    // Pulso: 30 días de dato, recientes ≥ 4 → alta
    // Mínima: baja
    #expect(confianza == .baja, "Confianza debería ser baja, fue \(confianza)")
}

@Test(arguments: [
    (100, NivelRecuperacion.muyBien),
    (85, NivelRecuperacion.muyBien),
    (84, NivelRecuperacion.bien),
    (60, NivelRecuperacion.bien),
    (59, NivelRecuperacion.justo),
    (45, NivelRecuperacion.justo),
    (44, NivelRecuperacion.suave),
    (1, NivelRecuperacion.suave),
])
func nivelesEnSusCortes(puntuacion: Int, esperado: NivelRecuperacion) {
    #expect(nivel(puntuacion: puntuacion) == esperado,
            "nivel(\(puntuacion)) debería ser \(esperado)")
}
