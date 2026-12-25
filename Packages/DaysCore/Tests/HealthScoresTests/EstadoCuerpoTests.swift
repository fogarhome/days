import Testing
import Foundation
@testable import HealthScores
import WatchFalso

// MARK: - Utilidades

private func calendarioUTC() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "UTC")!
    return cal
}

private func calendarioMadrid() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
    return cal
}

private func dia(_ cal: Calendar, _ anyo: Int, _ mes: Int, _ d: Int) -> Date {
    cal.date(from: DateComponents(year: anyo, month: mes, day: d))!
}

private func fecha(_ cal: Calendar, _ anyo: Int, _ mes: Int, _ d: Int,
                   _ h: Int, _ m: Int) -> Date {
    cal.date(from: DateComponents(year: anyo, month: mes, day: d,
                                  hour: h, minute: m))!
}

private func totalDias(_ tramos: [Tramo]) -> Int {
    tramos.reduce(0) { total, tramo in
        switch tramo {
        case .normal(let d), .pocoSueno(let d), .enfermo(let d),
             .entrenoFuerte(let d), .vacaciones(let d), .sinReloj(let d):
            return total + d
        }
    }
}

/// Crea un AporteRecuperacion con lectura `.lista`.
private func aporteLista(
    _ senal: SenalRecuperacion,
    valor: Double,
    lineaBase: Double,
    banda: ClosedRange<Double>
) -> AporteRecuperacion {
    let estado: EstadoLectura
    if valor > banda.upperBound { estado = .porEncima }
    else if valor < banda.lowerBound { estado = .porDebajo }
    else { estado = .normal }

    return AporteRecuperacion(
        senal: senal,
        metrica: senal.metricaPrincipal,
        lectura: .lista(valor: valor, lineaBase: lineaBase, banda: banda,
                        estado: estado, confianza: .alta),
        aporte: nil
    )
}

/// Crea un AporteRecuperacion con lectura `.sinDato`.
private func aporteSinDato(_ senal: SenalRecuperacion) -> AporteRecuperacion {
    AporteRecuperacion(senal: senal, metrica: senal.metricaPrincipal,
                       lectura: .sinDato, aporte: nil)
}

/// Genera resúmenes diarios con el Watch falso.
private func generarResumenes(
    tramos: [Tramo],
    semilla: UInt64,
    inicio: Date,
    cal: Calendar
) -> [ResumenDiario] {
    let escenario = Escenario(inicio: inicio, tramos: tramos)
    let watchFalso = WatchFalso(perfil: .generico, escenario: escenario,
                                semilla: semilla, calendario: cal)
    let total = totalDias(tramos)
    let hasta = cal.date(byAdding: .day, value: total, to: inicio)!
    return resumenesDiarios(watchFalso, desde: inicio, hasta: hasta, calendario: cal)
}

/// Evalúa el aviso de enfermedad para un día concreto.
/// Devuelve nil si la recuperación no está `.lista`.
private func avisoEnDia(
    dia: Date,
    resumenes: [ResumenDiario],
    cal: Calendar
) -> Bool? {
    let r = recuperacion(dia: dia, resumenes: resumenes, calendario: cal)
    guard case .lista(_, _, let aportes) = r else { return nil }
    return avisoPosibleEnfermedad(senales: aportes)
}

// MARK: - Tests de estadoVigente

@Test func sinEstadoGuardadoEsActivo() {
    #expect(estadoVigente(nil, ahora: Date(timeIntervalSince1970: 1_773_532_800)) == .activo)
}

@Test func vencimientoHastaManana() {
    let cal = calendarioUTC()
    let desde = dia(cal, 2026, 3, 15)
    let g = EstadoGuardado(estado: .enfermo, duracion: .hastaManana,
                           desde: desde, calendario: cal)

    #expect(g.hasta == dia(cal, 2026, 3, 16))
    #expect(estadoVigente(g, ahora: fecha(cal, 2026, 3, 15, 23, 59)) == .enfermo)
    #expect(estadoVigente(g, ahora: dia(cal, 2026, 3, 16)) == .activo)
}

@Test func vencimientoSieteDias() {
    let cal = calendarioUTC()
    let desde = dia(cal, 2026, 3, 15)
    let g = EstadoGuardado(estado: .lesionado, duracion: .sieteDias,
                           desde: desde, calendario: cal)

    #expect(g.hasta == dia(cal, 2026, 3, 22))
    #expect(estadoVigente(g, ahora: fecha(cal, 2026, 3, 21, 23, 59)) == .lesionado)
    #expect(estadoVigente(g, ahora: dia(cal, 2026, 3, 22)) == .activo)
}

@Test func vencimientoCatorceDias() {
    let cal = calendarioUTC()
    let desde = dia(cal, 2026, 3, 15)
    let g = EstadoGuardado(estado: .descansando, duracion: .catorceDias,
                           desde: desde, calendario: cal)

    #expect(g.hasta == dia(cal, 2026, 3, 29))
    #expect(estadoVigente(g, ahora: fecha(cal, 2026, 3, 28, 23, 59)) == .descansando)
    #expect(estadoVigente(g, ahora: dia(cal, 2026, 3, 29)) == .activo)
}

@Test func estadoIndefinidoNoVence() {
    let cal = calendarioUTC()
    let desde = dia(cal, 2026, 3, 15)
    let g = EstadoGuardado(estado: .enfermo, duracion: .indefinido,
                           desde: desde, calendario: cal)

    #expect(g.hasta == nil)
    #expect(estadoVigente(g, ahora: fecha(cal, 2027, 1, 1, 0, 0)) == .enfermo)
}

@Test func vencimientoEnCambioDeHora() {
    let cal = calendarioMadrid()
    // CET → CEST: 29-03-2026 02:00 → 03:00

    // hastaManana desde el día del cambio
    let dstDia = dia(cal, 2026, 3, 29)
    let g1 = EstadoGuardado(estado: .enfermo, duracion: .hastaManana,
                            desde: dstDia, calendario: cal)
    #expect(g1.hasta == dia(cal, 2026, 3, 30))
    #expect(estadoVigente(g1, ahora: fecha(cal, 2026, 3, 29, 23, 59)) == .enfermo)
    #expect(estadoVigente(g1, ahora: dia(cal, 2026, 3, 30)) == .activo)

    // hastaManana desde la víspera del cambio
    let previa = dia(cal, 2026, 3, 28)
    let g2 = EstadoGuardado(estado: .lesionado, duracion: .hastaManana,
                            desde: previa, calendario: cal)
    #expect(g2.hasta == dia(cal, 2026, 3, 29))
    #expect(estadoVigente(g2, ahora: fecha(cal, 2026, 3, 28, 23, 59)) == .lesionado)
    #expect(estadoVigente(g2, ahora: dia(cal, 2026, 3, 29)) == .activo)

    // sieteDias cruzando el cambio de hora
    let g3 = EstadoGuardado(estado: .descansando, duracion: .sieteDias,
                            desde: dia(cal, 2026, 3, 26), calendario: cal)
    #expect(g3.hasta == dia(cal, 2026, 4, 2))
    #expect(estadoVigente(g3, ahora: fecha(cal, 2026, 4, 1, 23, 59)) == .descansando)
    #expect(estadoVigente(g3, ahora: dia(cal, 2026, 4, 2)) == .activo)
}

// MARK: - Tests de avisoPosibleEnfermedad

/// Señales normales que no disparan el aviso (las 6, todas en la línea base).
private func senalesNormales() -> [AporteRecuperacion] {
    [
        aporteLista(.vfc, valor: 50, lineaBase: 50, banda: 47...53),
        aporteLista(.pulsoReposo, valor: 55, lineaBase: 55, banda: 52...58),
        aporteLista(.sueno, valor: 7, lineaBase: 7, banda: 6.5...7.5),
        aporteLista(.respiracion, valor: 15, lineaBase: 15, banda: 14...16),
        aporteLista(.temperatura, valor: 36.5, lineaBase: 36.5, banda: 36.2...36.8),
        aporteLista(.saturacion, valor: 96, lineaBase: 96, banda: 95...97),
    ]
}

@Test func avisoConUnaLecturaClaramenteFueraNoSalta() {
    // Solo pulso claramente arriba → 1 señal → no salta
    // banda 52…58, halfWidth = 3, umbral = 4,5. valor 65 > 55 + 4,5 = 59,5 ✓
    var s = senalesNormales()
    s[1] = aporteLista(.pulsoReposo, valor: 65, lineaBase: 55, banda: 52...58)
    #expect(!avisoPosibleEnfermedad(senales: s))
}

@Test func avisoConDosLecturasClaramenteFueraSalta() {
    // Pulso arriba + VFC abajo → 2 señales → salta
    var s = senalesNormales()
    s[0] = aporteLista(.vfc, valor: 40, lineaBase: 50, banda: 47...53)      // 40 < 50 − max(4,5; 5) = 45
    s[1] = aporteLista(.pulsoReposo, valor: 65, lineaBase: 55, banda: 52...58) // 65 > 59,5
    #expect(avisoPosibleEnfermedad(senales: s))
}

@Test func lecturaPorEncimaQueNoSuperaUmbralNoCuenta() {
    // Pulso: porEncima (59 > 58) pero no claramente (59 < 59,5) → no cuenta
    // Respiración claramente arriba → 1 señal sola → no salta
    var s = senalesNormales()
    s[1] = aporteLista(.pulsoReposo, valor: 59, lineaBase: 55, banda: 52...58)
    s[3] = aporteLista(.respiracion, valor: 17.5, lineaBase: 15, banda: 14...16) // 17,5 > 15 + 1,5 = 16,5
    #expect(!avisoPosibleEnfermedad(senales: s))

    // Si el pulso sube a 60 (> 59,5), ya son 2 → salta
    s[1] = aporteLista(.pulsoReposo, valor: 60, lineaBase: 55, banda: 52...58)
    #expect(avisoPosibleEnfermedad(senales: s))
}

@Test func lecturaSinDatoNoDispara() {
    // 4 señales clave sin dato → no salta aunque serían 4 si tuvieran lectura
    let s: [AporteRecuperacion] = [
        aporteSinDato(.vfc),
        aporteSinDato(.pulsoReposo),
        aporteLista(.sueno, valor: 7, lineaBase: 7, banda: 6.5...7.5),
        aporteSinDato(.respiracion),
        aporteSinDato(.temperatura),
        aporteLista(.saturacion, valor: 96, lineaBase: 96, banda: 95...97),
    ]
    #expect(!avisoPosibleEnfermedad(senales: s))
}

@Test func senalesQueNoParticipaNoSuman() {
    // Sueño y saturación claramente fuera no disparan el aviso
    var s = senalesNormales()
    s[2] = aporteLista(.sueno, valor: 2, lineaBase: 7, banda: 6.5...7.5)    // claramente abajo
    s[5] = aporteLista(.saturacion, valor: 90, lineaBase: 96, banda: 95...97) // claramente abajo
    // Pulso claramente arriba → solo 1 de las 4 que cuentan
    s[1] = aporteLista(.pulsoReposo, valor: 65, lineaBase: 55, banda: 52...58)
    #expect(!avisoPosibleEnfermedad(senales: s))
}

// MARK: - Tests con Watch falso (solo relaciones)

private let cincoSemillas: [UInt64] = [1, 2, 3, 4, 5]

@Test(arguments: cincoSemillas)
func avisoSaltaEnEnfermo(semilla: UInt64) {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)
    let resumenes = generarResumenes(
        tramos: [.normal(dias: 60), .enfermo(dias: 4)],
        semilla: semilla, inicio: inicio, cal: cal)

    var saltaAlMenosUno = false
    for offset in 60..<64 {
        let d = cal.date(byAdding: .day, value: offset, to: inicio)!
        if avisoEnDia(dia: d, resumenes: resumenes, cal: cal) == true {
            saltaAlMenosUno = true
            break
        }
    }

    #expect(saltaAlMenosUno,
            "Semilla \(semilla): el aviso debería saltar al menos 1 de los 4 días de enfermo")
}

@Test(arguments: cincoSemillas)
func avisoNormalComoMuchoUnoCadaCatorce(semilla: UInt64) {
    let cal = calendarioUTC()
    let inicio = dia(cal, 2026, 1, 1)
    let resumenes = generarResumenes(
        tramos: [.normal(dias: 60)],
        semilla: semilla, inicio: inicio, cal: cal)

    var diasConDato = 0
    var diasConAviso = 0

    for offset in 14..<60 {
        let d = cal.date(byAdding: .day, value: offset, to: inicio)!
        guard let aviso = avisoEnDia(dia: d, resumenes: resumenes, cal: cal) else { continue }
        diasConDato += 1
        if aviso { diasConAviso += 1 }
    }

    guard diasConDato >= 14 else {
        Issue.record("Semilla \(semilla): menos de 14 días con dato")
        return
    }

    let maxEsperado = max(1, diasConDato / 14)
    #expect(diasConAviso <= maxEsperado,
            "Semilla \(semilla): aviso \(diasConAviso)/\(diasConDato) días, máximo \(maxEsperado)")
}

@Test func bandaEstrechaPideElMinimoAbsoluto() {
    // Banda de pulso de ±0,5 lpm: 1,5 medias anchuras serían 0,75, pero el mínimo es 3 lpm
    var s = senalesNormales()
    s[3] = aporteLista(.respiracion, valor: 17.5, lineaBase: 15, banda: 14...16)
    s[1] = aporteLista(.pulsoReposo, valor: 57, lineaBase: 55, banda: 54.5...55.5) // +2 < 3 → no cuenta
    #expect(!avisoPosibleEnfermedad(senales: s))
    s[1] = aporteLista(.pulsoReposo, valor: 58.5, lineaBase: 55, banda: 54.5...55.5) // +3,5 → cuenta
    #expect(avisoPosibleEnfermedad(senales: s))
}

@Test func minimoAbsolutoEnVfcYTemperatura() {
    // Bandas de ancho 0: solo manda el mínimo (10 % de la VFC, 0,3 °C)
    var s = senalesNormales()
    s[0] = aporteLista(.vfc, valor: 46, lineaBase: 50, banda: 50...50)              // −8 % → no
    s[4] = aporteLista(.temperatura, valor: 36.7, lineaBase: 36.5, banda: 36.5...36.5) // +0,2 → no
    #expect(!avisoPosibleEnfermedad(senales: s))
    s[0] = aporteLista(.vfc, valor: 44, lineaBase: 50, banda: 50...50)              // −12 % → sí
    s[4] = aporteLista(.temperatura, valor: 36.9, lineaBase: 36.5, banda: 36.5...36.5) // +0,4 → sí
    #expect(avisoPosibleEnfermedad(senales: s))
}

@Test func minimoAbsolutoEnRespiracion() {
    // Banda ±0,2 rpm: 1,5 medias anchuras serían 0,3, pero el mínimo es 1 rpm
    var s = senalesNormales()
    s[1] = aporteLista(.pulsoReposo, valor: 65, lineaBase: 55, banda: 52...58)
    s[3] = aporteLista(.respiracion, valor: 15.8, lineaBase: 15, banda: 14.8...15.2) // +0,8 → no
    #expect(!avisoPosibleEnfermedad(senales: s))
    s[3] = aporteLista(.respiracion, valor: 16.2, lineaBase: 15, banda: 14.8...15.2) // +1,2 → sí
    #expect(avisoPosibleEnfermedad(senales: s))
}

// MARK: - Lo guardado

@Test func loGuardadoAntesDeTenerDuracionSigueValiendo() throws {
    let viejo = Data(#"{"estado":"lesionado","hasta":800000000}"#.utf8)
    let guardado = try JSONDecoder().decode(EstadoGuardado.self, from: viejo)
    #expect(guardado.estado == .lesionado)
    #expect(guardado.hasta != nil)
    #expect(guardado.duracion == nil)
}

@Test func laDuracionElegidaSeConserva() throws {
    let cal = calendarioMadrid()
    let nuevo = EstadoGuardado(estado: .enfermo, duracion: .sieteDias, desde: dia(cal, 2026, 3, 15), calendario: cal)
    let vuelta = try JSONDecoder().decode(EstadoGuardado.self, from: JSONEncoder().encode(nuevo))
    #expect(vuelta == nuevo)
    #expect(vuelta.duracion == .sieteDias)
}
