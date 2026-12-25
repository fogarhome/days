import AppCore
import DesignSystem
import HealthScores
import SnapshotTesting
import SwiftUI
import WatchFalso
import XCTest
@testable import Days

/// Capturas de Cuerpo: Resumen, Recuperación, Sueño y DetalleEsfuerzo.
/// Configuración: .iPhone13Pro, perceptualPrecision 0.98, fecha 2026-03-15, semilla 1, Europe/Madrid.
@MainActor
final class CuerpoTests: XCTestCase {

    // MARK: - Fecha y calendario fijos (restricciones globales)

    private var calendario: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
        cal.locale = Locale(identifier: "es_ES")
        return cal
    }

    private var hoy: Date {
        calendario.date(from: DateComponents(year: 2026, month: 3, day: 15))!
    }

    override func setUp() {
        super.setUp()
        // Limpiar @AppStorage para que cada test parta de estado por defecto.
        UserDefaults.standard.removeObject(forKey: "estadoGuardadoJSON")
        UserDefaults.standard.removeObject(forKey: "tarjetasConfigJSON")
    }

    // MARK: - Capturas del Resumen (c4-c0.md, tarea 6)

    func testResumenNormal() {
        capturaResumen(.semanaNormal, nombre: "resumen-normal")
    }

    func testResumenEnfermoAviso() {
        capturaResumen(.enfermo, nombre: "resumen-enfermo-aviso")
    }

    func testResumenEnfermoAvisoClaro() {
        capturaResumen(.enfermo, nombre: "resumen-enfermo-aviso-claro", esquema: .light)
    }

    func testResumenEnfermoAvisoAX5() {
        capturaResumen(.enfermo, nombre: "resumen-enfermo-aviso-ax5", sizeCategory: .accessibilityExtraExtraExtraLarge)
    }

    /// Recién contestado, Fogar dice qué ha apuntado; al día siguiente vuelve el resumen.
    func testResumenApuntado() {
        fijarEstado(.descansando, duracion: .hastaManana)
        capturaResumen(
            .enfermo, nombre: "resumen-apuntado",
            respuesta: RespuestaFogar(dia: tarde, motivo: "resaca", antes: "")
        )
    }

    // MARK: - Hoja de estado

    func testHojaEstado() {
        capturaHojaEstado(.enfermo, .hastaManana, nombre: "hoja-estado")
    }

    /// Dos días después de ponerlo, la fecha sigue siendo la que se eligió.
    func testHojaEstadoConservaLaFecha() {
        let hace2 = calendario.date(byAdding: .day, value: -2, to: hoy)!
        capturaHojaEstado(.lesionado, .sieteDias, desde: hace2, nombre: "hoja-estado-claro", esquema: .light)
    }

    func testHojaEstadoActivo() {
        capturaHojaEstado(.activo, .indefinido, nombre: "hoja-estado-activo")
    }

    func testHojaEstadoAX5() {
        capturaHojaEstado(
            .enfermo, .hastaManana, nombre: "hoja-estado-ax5", alto: 2300,
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    func testFogarNombraSoloLasSenalesQueSaltan() {
        func texto(_ senales: SenalRecuperacion...) -> String {
            TextosFogar.pregunta(senales).map(\.texto).joined()
        }
        XCTAssertEqual(
            texto(.pulsoReposo, .temperatura),
            "Tu pulso y tu temperatura están por encima de tu zona. ¿Cómo te encuentras?"
        )
        XCTAssertEqual(
            texto(.vfc, .pulsoReposo),
            "Tu pulso está por encima de tu zona y tu variabilidad, por debajo. ¿Cómo te encuentras?"
        )
        XCTAssertEqual(
            texto(.vfc, .pulsoReposo, .respiracion, .temperatura),
            "Tu pulso, tu respiración y tu temperatura están por encima de tu zona y tu variabilidad, por debajo. ¿Cómo te encuentras?"
        )
    }

    func testResumenEstadoLesionado() {
        fijarEstado(.lesionado, duracion: .sieteDias)
        capturaResumen(.semanaNormal, nombre: "resumen-estado-lesionado")
    }

    func testResumenSinDato() {
        capturaResumen(.relojOlvidado, nombre: "resumen-sin-dato")
    }

    func testResumenCalibrando() {
        capturaResumen(.primerosDias, nombre: "resumen-calibrando")
    }

    func testResumenNormalClaro() {
        capturaResumen(.semanaNormal, nombre: "resumen-normal-claro", esquema: .light)
    }

    func testResumenAX5() {
        capturaResumen(
            .semanaNormal, nombre: "resumen-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    // MARK: - Capturas de tarjetas y sueño necesario (c4-c0.md, tarea 7)

    func testResumenEditarTarjetas() {
        let vista = HojaEditarTarjetas(config: .porDefecto) { _ in }
        let host = UIHostingController(
            rootView: vista
                .preferredColorScheme(.dark)
                .environment(\.sizeCategory, .large)
        )
        host.overrideUserInterfaceStyle = .dark
        assertSnapshot(
            of: host,
            as: .image(on: .iPhone13Pro, perceptualPrecision: 0.98),
            named: "resumen-editar-tarjetas",
            testName: "cuerpo"
        )
    }

    func testResumenTarjetasOcultas() {
        ocultarTodasTarjetas()
        capturaResumen(.semanaNormal, nombre: "resumen-tarjetas-ocultas")
    }

    func testEsfuerzoSinRangoLesionado() {
        capturaEsfuerzo(.semanaNormal, nombre: "esfuerzo-sin-rango-lesionado", mostrarRango: false)
    }

    func testResumenPocoSueno() {
        capturaResumen(.pocoSueno, nombre: "resumen-poco-sueno")
    }

    func testResumenPocoSuenoClaro() {
        capturaResumen(.pocoSueno, nombre: "resumen-poco-sueno-claro", esquema: .light)
    }

    // MARK: - Capturas de Recuperación

    func testDetalleRecuperacion() {
        capturaDetalleRecuperacion(.semanaNormal, nombre: "detalle-recuperacion")
    }

    func testDetalleRecuperacionEnfermo() {
        capturaDetalleRecuperacion(.enfermo, nombre: "detalle-recuperacion-enfermo")
    }

    func testDetalleRecuperacionPrimerosDias() {
        capturaDetalleRecuperacion(.primerosDias, nombre: "detalle-recuperacion-primeros-dias")
    }

    func testDetalleRecuperacionSinDato() {
        capturaDetalleRecuperacion(.relojOlvidado, nombre: "detalle-recuperacion-sin-dato")
    }

    func testDetalleRecuperacionClaro() {
        capturaDetalleRecuperacion(.semanaNormal, nombre: "detalle-recuperacion-claro", esquema: .light)
    }

    func testDetalleRecuperacionAX5() {
        capturaDetalleRecuperacion(
            .semanaNormal, nombre: "detalle-recuperacion-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    // MARK: - Capturas del Detalle de métrica (tarea 8)

    func testDetallePulsoNormal() {
        capturaDetalle(.semanaNormal, metrica: .pulsoReposoSueno, nombre: "detalle-pulso-normal")
    }

    func testDetallePulsoEnfermo() {
        capturaDetalle(.enfermo, metrica: .pulsoReposoSueno, nombre: "detalle-pulso-enfermo")
    }

    func testDetalleSinDato() {
        capturaDetalle(.relojOlvidado, metrica: .pulsoReposoSueno, nombre: "detalle-sin-dato")
    }

    func testDetalleCalibrando() {
        capturaDetalle(.primerosDias, metrica: .pulsoReposoSueno, nombre: "detalle-calibrando")
    }

    func testDetallePulsoAX5() {
        capturaDetalle(
            .semanaNormal, metrica: .pulsoReposoSueno, nombre: "detalle-pulso-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    // MARK: - Capturas de Sueño (c1.md, tarea 6)

    func testSuenoNormal() {
        capturaSueno(.semanaNormal, nombre: "sueno-normal")
    }

    func testSuenoClaro() {
        capturaSueno(.semanaNormal, nombre: "sueno-claro", esquema: .light)
    }

    func testSuenoPrimerosDias() {
        capturaSueno(.primerosDias, nombre: "sueno-primeros-dias")
    }

    func testSuenoPocoSueno() {
        capturaSueno(.pocoSueno, nombre: "sueno-poco-sueno")
    }

    func testSuenoSinDato() {
        capturaSueno(.relojOlvidado, nombre: "sueno-sin-dato")
    }

    func testSuenoSinFases() {
        let cal = calendario
        let h = hoy
        let base = EscenarioDePrueba.semanaNormal.fuente(hoy: h, calendario: cal)
        let fuente = FuenteNocheSinFases(base: base)
        capturaSueno(fuente: fuente, nombre: "sueno-sin-fases")
    }

    func testSuenoAX5() {
        capturaSueno(
            .semanaNormal, nombre: "sueno-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    // MARK: - Capturas de DetalleEsfuerzo (c4-c0.md, tarea 5)

    func testEsfuerzoNormal() {
        capturaEsfuerzo(.semanaNormal, nombre: "esfuerzo-normal")
    }

    func testEsfuerzoEntrenoFuerte() {
        capturaEsfuerzo(.entrenoFuerte, nombre: "esfuerzo-entreno-fuerte", conEntrenoHoy: true)
    }

    func testEsfuerzoEnfermo() {
        capturaEsfuerzo(.enfermo, nombre: "esfuerzo-enfermo")
    }

    func testEsfuerzoSinDato() {
        capturaEsfuerzo(.relojOlvidado, nombre: "esfuerzo-sin-dato")
    }

    func testEsfuerzoAX5() {
        capturaEsfuerzo(
            .semanaNormal, nombre: "esfuerzo-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge,
            conEntrenoHoy: true
        )
    }

    // MARK: - Capturas de Estrés y energía (c3.md, tarea 4)

    func testEstresEnergiaNormal() {
        capturaEstresEnergia(.semanaNormal, nombre: "estres-energia-normal")
    }

    func testEstresEnergiaPocoSueno() {
        capturaEstresEnergia(.pocoSueno, nombre: "estres-energia-poco-sueno")
    }

    func testEstresEnergiaEntreno() {
        capturaEstresEnergia(.entrenoFuerte, nombre: "estres-energia-entreno", conEntrenoHoy: true)
    }

    func testEstresEnergiaSinDato() {
        capturaEstresEnergia(.relojOlvidado, nombre: "estres-energia-sin-dato")
    }

    func testEstresEnergiaAX5() {
        capturaEstresEnergia(
            .semanaNormal, nombre: "estres-energia-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    // MARK: - Arranque Tienda sin Cuerpo

    func testTiendaSigueSinCuerpo() {
        let vc = UIHostingController(rootView: RootView(modules: .tienda))
        vc.loadViewIfNeeded()
        XCTAssertNotNil(vc.view)
    }

    // MARK: - Textos de Esfuerzo

    func testPalabraEsfuerzoEnLosBordes() {
        XCTAssertEqual(TextosCuerpo.palabraEsfuerzo(29), "suave")
        XCTAssertEqual(TextosCuerpo.palabraEsfuerzo(30), "moderado")
        XCTAssertEqual(TextosCuerpo.palabraEsfuerzo(54), "moderado")
        XCTAssertEqual(TextosCuerpo.palabraEsfuerzo(55), "alto")
        XCTAssertEqual(TextosCuerpo.palabraEsfuerzo(74), "alto")
        XCTAssertEqual(TextosCuerpo.palabraEsfuerzo(75), "muy alto")
    }

    func testDuracionEntreno() {
        let t0 = Date(timeIntervalSince1970: 1_773_532_800)
        XCTAssertEqual(TextosCuerpo.duracionEntreno(inicio: t0, fin: t0.addingTimeInterval(59 * 60)), "59 min")
        XCTAssertEqual(TextosCuerpo.duracionEntreno(inicio: t0, fin: t0.addingTimeInterval(60 * 60)), "1 h 00")
        XCTAssertEqual(TextosCuerpo.duracionEntreno(inicio: t0, fin: t0.addingTimeInterval(75 * 60)), "1 h 15")
    }

    // MARK: - Textos de Estrés y energía (c3.md, tarea 4)

    func testPalabraEstresEnLosBordes() {
        XCTAssertEqual(TextosCuerpo.palabraEstres(0), "tranquilo")
        XCTAssertEqual(TextosCuerpo.palabraEstres(0.9), "tranquilo")
        XCTAssertEqual(TextosCuerpo.palabraEstres(1.0), "algo de estrés")
        XCTAssertEqual(TextosCuerpo.palabraEstres(1.9), "algo de estrés")
        XCTAssertEqual(TextosCuerpo.palabraEstres(2.0), "bastante estrés")
        XCTAssertEqual(TextosCuerpo.palabraEstres(3.0), "bastante estrés")
    }

    func testMotivoEsfuerzoSinDatoEsSiempreDelDia() {
        XCTAssertEqual(TextosCuerpo.textoMotivoDia(.sinReloj), "Hoy no llevabas el reloj")
        XCTAssertEqual(TextosCuerpo.textoMotivoDia(.calibrando(faltan: 3)), "Hoy no hay pulso fuera del sueño")
    }

    // MARK: - Textos de estado (c4-c0.md, tarea 6)

    /// Solo cuenta cómo estás, y dice cuándo no lo sabe.
    func testFogarCuentaLoQueHay() {
        func texto(_ escenario: EscenarioDePrueba, _ estado: HealthScores.EstadoCuerpo = .activo) -> [String] {
            let m = ModeloCuerpo(fuente: escenario.fuente(hoy: tarde, calendario: calendario), hoy: tarde, calendario: calendario)
            return TextosFogar.resumen(
                m.resumen, recuperacion: m.recuperacionHoy,
                dormido: m.sueno.dormido, estado: estado
            ).map { $0.map(\.texto).joined() }
        }
        let normal = texto(.semanaNormal)
        XCTAssertEqual(normal.count, 2)
        XCTAssert(normal[0].hasPrefix("Has dormido"), normal[0])
        XCTAssert(normal.allSatisfy { $0.hasSuffix(".") && !$0.contains("  ") && !$0.contains("..") }, "\(normal)")
        XCTAssert(texto(.pocoSueno)[0].hasPrefix("Has dormido menos de lo habitual"), texto(.pocoSueno)[0])
        // Muchas horas y puntos normales: la frase habla de las horas, como el detalle.
        XCTAssert(texto(.enfermo)[0].hasPrefix("Has dormido más de lo habitual"), texto(.enfermo)[0])
        XCTAssert(texto(.relojOlvidado)[0].hasPrefix("No tengo datos"))
        XCTAssert(texto(.primerosDias)[0].contains("conociéndote"))
        XCTAssert(texto(.semanaNormal, .enfermo)[1].contains("no miro tu esfuerzo"))
    }

    /// La cuenta que se enseña llega a la cifra del pétalo, y Fogar nombra lo que más la mueve.
    func testLaRecuperacionCuadra() {
        for escenario in EscenarioDePrueba.allCases {
            let m = ModeloCuerpo(fuente: escenario.fuente(hoy: tarde, calendario: calendario), hoy: tarde, calendario: calendario)
            let textos = TextosFogar.recuperacion(m.recuperacionHoy, m.resumen.recuperacion, motivo: m.motivoSinDatoHoy)
                .map { $0.map(\.texto).joined() }
            XCTAssertEqual(textos.count, 2, "\(escenario)")
            XCTAssert(textos.allSatisfy { $0.hasSuffix(".") && !$0.contains("  ") }, "\(textos)")
            guard case .lista(let puntuacion, _, let aportes) = m.recuperacionHoy else { continue }
            XCTAssertEqual(partidaRecuperacion + puntosPorSenal(aportes: aportes).values.reduce(0, +), puntuacion, "\(escenario)")
        }
        XCTAssertEqual(TextosCuerpo.puntos(-20), "\u{2212}20")
        XCTAssertEqual(TextosCuerpo.puntosHablados(1), "suma 1 punto")
        XCTAssertEqual(TextosCuerpo.puntosHablados(nil), "hoy no cuenta")
    }

    func testLaPosicionSaleDeTuZona() {
        XCTAssertEqual(DatoConZona(valor: 34, zona: 40...60).posicion, .porDebajo)
        XCTAssertEqual(DatoConZona(valor: 40, zona: 40...60).posicion, .dentro)
        XCTAssertEqual(DatoConZona(valor: 61, zona: 40...60).posicion, .porEncima)
        XCTAssertNil(DatoConZona(valor: 61, zona: nil).posicion)
        XCTAssertNil(DatoConZona(valor: nil, zona: 40...60).posicion)
        XCTAssertEqual(DatosResumen.estres100(0.9), 30, accuracy: 0.001)
    }

    /// Las fases suman lo dormido, y acostarse antes de medianoche queda en negativo.
    func testDatosDeSueno() throws {
        let m = ModeloCuerpo(
            fuente: EscenarioDePrueba.semanaNormal.fuente(hoy: tarde, calendario: calendario), hoy: tarde, calendario: calendario
        )
        let d = m.sueno, noche = try XCTUnwrap(m.nocheSuenoHoy)
        let fases = try [d.profundo, d.ligero, d.rem].map { try XCTUnwrap($0.valor) }
        XCTAssertEqual(fases.reduce(0, +), noche.minutosDormido, accuracy: 0.01)
        XCTAssertEqual(d.minutos14.count, 14)
        XCTAssertEqual(d.minutos14.last, d.dormido.valor)
        XCTAssertNotNil(d.acostarse.zona)
        let acostarse = try XCTUnwrap(d.acostarse.valor)
        XCTAssertEqual(acostarse < 0, noche.enCama.start < noche.dia)
        XCTAssertEqual(TextosCuerpo.horaReloj(-19), "23:41")
        XCTAssertEqual(TextosCuerpo.horaReloj(466), "7:46")
        XCTAssertEqual(TextosCuerpo.duracion(minutos: 452), "7 h 32")
        XCTAssertEqual(TextosCuerpo.duracion(minutos: 59.7), "1 h 00")
        let textos = TextosFogar.sueno(noche, zonaMinutos: d.dormido.zona).map { $0.map(\.texto).joined() }
        XCTAssert(textos[0].hasPrefix("Has dormido "), textos[0])
        XCTAssert(textos.allSatisfy { $0.hasSuffix(".") && !$0.contains("  ") }, "\(textos)")
    }

    /// Los días de cambio de hora, las doce siguen siendo las doce y la medianoche final es 24.
    func testHoraDelDiaConCambioDeHora() {
        for (mes, d) in [(3, 29), (10, 25), (3, 15)] {
            let dia = calendario.date(from: DateComponents(year: 2026, month: mes, day: d))!
            let doce = calendario.date(from: DateComponents(year: 2026, month: mes, day: d, hour: 12, minute: 30))!
            let fin = calendario.date(byAdding: .day, value: 1, to: dia)!
            XCTAssertEqual(DatosResumen.hora(dia, delDia: dia, calendario: calendario), 0)
            XCTAssertEqual(DatosResumen.hora(doce, delDia: dia, calendario: calendario), 12.5)
            XCTAssertEqual(DatosResumen.hora(fin, delDia: dia, calendario: calendario), 24)
        }
    }

    func testLesionadoNoComparaElEsfuerzo() {
        let m = ModeloCuerpo(
            fuente: EscenarioDePrueba.semanaNormal.fuente(hoy: tarde, calendario: calendario), hoy: tarde, calendario: calendario
        )
        XCTAssertNotNil(m.resumen.esfuerzo.zona)
        let sin = m.resumen.sinCompararEsfuerzo()
        XCTAssertNil(sin.esfuerzo.zona)
        XCTAssertEqual(sin.esfuerzo.valor, m.resumen.esfuerzo.valor)
        XCTAssertNil(sin.dosSemanas.first { $0.dato == .esfuerzo }?.zona)
        XCTAssertNotNil(sin.dosSemanas.first { $0.dato == .sueno }?.zona)
    }

    /// Los primeros días la energía parte de un inicio inventado: no se enseña.
    func testSinRecuperacionNoHayEnergia() {
        let m = ModeloCuerpo(
            fuente: EscenarioDePrueba.primerosDias.fuente(hoy: tarde, calendario: calendario), hoy: tarde, calendario: calendario
        )
        XCTAssertNotNil(m.energiaHoy)
        XCTAssertNil(m.resumen.energia.valor)
        XCTAssert(m.resumen.curvaEnergia.isEmpty)
    }

    func testTextoEstadoPildora() {
        let cal = calendario
        let ahora = hoy
        XCTAssertEqual(TextosCuerpo.textoEstadoPildora(.activo, hasta: nil, ahora: ahora, calendario: cal), "Activo")
        // Enfermo hasta mañana.
        let manana = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: ahora))!
        XCTAssertEqual(TextosCuerpo.textoEstadoPildora(.enfermo, hasta: manana, ahora: ahora, calendario: cal), "Enfermo hasta mañana")
        // Vencido → Activo.
        let ayer = cal.date(byAdding: .day, value: -1, to: ahora)!
        XCTAssertEqual(TextosCuerpo.textoEstadoPildora(.enfermo, hasta: ayer, ahora: ahora, calendario: cal), "Activo")
        // Varios días → fecha de fin, sin cuenta atrás.
        let enSiete = cal.date(byAdding: .day, value: 7, to: cal.startOfDay(for: ahora))!
        XCTAssertEqual(TextosCuerpo.textoEstadoPildora(.lesionado, hasta: enSiete, ahora: ahora, calendario: cal), "Lesionado hasta el 22\u{00A0}mar")
        // Sin fecha de fin → solo el nombre.
        XCTAssertEqual(TextosCuerpo.textoEstadoPildora(.descansando, hasta: nil, ahora: ahora, calendario: cal), "Descansando")
    }

    // MARK: - Helpers

    private func ocultarTodasTarjetas() {
        let config = ConfigTarjetas(orden: TarjetaCuerpo.allCases, visibles: [])
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(String(data: data, encoding: .utf8), forKey: "tarjetasConfigJSON")
        }
    }

    private func fijarEstado(_ estado: HealthScores.EstadoCuerpo, duracion: HealthScores.DuracionEstado) {
        let guardado = EstadoGuardado(estado: estado, duracion: duracion, desde: hoy, calendario: calendario)
        if let data = try? JSONEncoder().encode(guardado) {
            UserDefaults.standard.set(String(data: data, encoding: .utf8), forKey: "estadoGuardadoJSON")
        }
    }

    /// Las cinco de la tarde: la curva del día ya tiene recorrido.
    private var tarde: Date { hoy.addingTimeInterval(17 * 3600) }

    private func capturaResumen(
        _ escenario: EscenarioDePrueba,
        nombre: String,
        esquema: ColorScheme = .dark,
        sizeCategory: ContentSizeCategory = .large,
        respuesta: RespuestaFogar? = nil
    ) {
        let cal = calendario
        let h = tarde
        let fuente = escenario.fuente(hoy: h, calendario: cal)
        let modelo = ModeloCuerpo(fuente: fuente, hoy: h, calendario: cal)
        let vista = NavigationStack {
            ResumenCuerpo(modelo: modelo, respuesta: .constant(respuesta))
        }
        let host = UIHostingController(
            rootView: vista
                .preferredColorScheme(esquema)
                .environment(\.sizeCategory, sizeCategory)
                .environment(\.cuerpoEnMovimiento, false)
        )
        host.overrideUserInterfaceStyle = esquema == .dark ? .dark : .light
        let alto: CGFloat
        switch sizeCategory {
        case .accessibilityMedium, .accessibilityLarge, .accessibilityExtraLarge,
             .accessibilityExtraExtraLarge, .accessibilityExtraExtraExtraLarge:
            alto = 5200
        default:
            alto = 2300
        }
        let config = ViewImageConfig(
            safeArea: UIEdgeInsets(top: 47, left: 0, bottom: 34, right: 0),
            size: CGSize(width: 390, height: alto),
            traits: UITraitCollection(traitsFrom: [
                UITraitCollection(displayScale: 3),
                UITraitCollection(userInterfaceStyle: esquema == .dark ? .dark : .light),
            ])
        )
        assertSnapshot(
            of: host,
            as: .image(on: config, perceptualPrecision: 0.98),
            named: nombre,
            testName: "cuerpo"
        )
    }

    private func capturaHojaEstado(
        _ estado: HealthScores.EstadoCuerpo, _ duracion: HealthScores.DuracionEstado, desde: Date? = nil,
        nombre: String, esquema: ColorScheme = .dark, alto: CGFloat = 400, sizeCategory: ContentSizeCategory = .large
    ) {
        let opciones = OpcionesEstado(
            elegido: .constant(estado), duracion: .constant(duracion),
            guardado: estado == .activo ? nil
                : EstadoGuardado(estado: estado, duracion: duracion, desde: desde ?? hoy, calendario: calendario),
            esfuerzo: DatoConZona(valor: 14, zona: 40...60), ahora: tarde, calendario: calendario
        )
        let host = UIHostingController(
            rootView: opciones
                .frame(maxHeight: .infinity, alignment: .top)
                .background(Color(DaysColor.fondoCuerpo))
                .preferredColorScheme(esquema)
                .environment(\.sizeCategory, sizeCategory)
        )
        host.overrideUserInterfaceStyle = esquema == .dark ? .dark : .light
        assertSnapshot(
            of: host,
            as: .image(
                on: ViewImageConfig(
                    size: CGSize(width: 390, height: alto),
                    traits: UITraitCollection(traitsFrom: [
                        UITraitCollection(displayScale: 3),
                        UITraitCollection(userInterfaceStyle: esquema == .dark ? .dark : .light),
                    ])
                ),
                perceptualPrecision: 0.98
            ),
            named: nombre,
            testName: "cuerpo"
        )
    }

    private func capturaDetalleRecuperacion(
        _ escenario: EscenarioDePrueba,
        nombre: String,
        esquema: ColorScheme = .dark,
        sizeCategory: ContentSizeCategory = .large
    ) {
        capturaConPetalos(
            fuente: escenario.fuente(hoy: hoy, calendario: calendario), nombre: nombre, prueba: "cuerpo",
            esquema: esquema, sizeCategory: sizeCategory
        ) { RecuperacionCuerpo(modelo: $0, petalos: $1) }
    }

    private func capturaDetalle(
        _ escenario: EscenarioDePrueba,
        metrica: MetricaDiaria,
        nombre: String,
        esquema: ColorScheme = .dark,
        sizeCategory: ContentSizeCategory = .large
    ) {
        let cal = calendario
        let h = hoy
        let fuente = escenario.fuente(hoy: h, calendario: cal)
        let modelo = ModeloCuerpo(fuente: fuente, hoy: h, calendario: cal)
        let vista = NavigationStack {
            DetalleMetrica(metrica: metrica, modelo: modelo)
        }
        let host = UIHostingController(
            rootView: vista
                .preferredColorScheme(esquema)
                .environment(\.sizeCategory, sizeCategory)
        )
        host.overrideUserInterfaceStyle = esquema == .dark ? .dark : .light
        assertSnapshot(
            of: host,
            as: .image(on: .iPhone13Pro, perceptualPrecision: 0.98),
            named: nombre,
            testName: "detalle"
        )
    }

    // MARK: - Helpers de Esfuerzo (c4-c0.md, tarea 5)

    private func capturaEsfuerzo(
        _ escenario: EscenarioDePrueba,
        nombre: String,
        esquema: ColorScheme = .dark,
        sizeCategory: ContentSizeCategory = .large,
        conEntrenoHoy: Bool = false,
        mostrarRango: Bool = true
    ) {
        let cal = calendario
        let h = hoy
        let base = escenario.fuente(hoy: h, calendario: cal)
        let fuente: any FuenteDeSalud = conEntrenoHoy
            ? FuenteConEntrenoHoy(base: base, hoy: h, calendario: cal) : base
        let modelo = ModeloCuerpo(fuente: fuente, hoy: h, calendario: cal)
        let vista = NavigationStack {
            DetalleEsfuerzo(modelo: modelo, mostrarRango: mostrarRango)
        }
        let host = UIHostingController(
            rootView: vista
                .preferredColorScheme(esquema)
                .environment(\.sizeCategory, sizeCategory)
        )
        host.overrideUserInterfaceStyle = esquema == .dark ? .dark : .light
        let alto: CGFloat
        switch sizeCategory {
        case .accessibilityMedium, .accessibilityLarge, .accessibilityExtraLarge,
             .accessibilityExtraExtraLarge, .accessibilityExtraExtraExtraLarge:
            alto = 2000
        default:
            alto = 1300
        }
        let config = ViewImageConfig(
            safeArea: UIEdgeInsets(top: 47, left: 0, bottom: 34, right: 0),
            size: CGSize(width: 390, height: alto),
            traits: UITraitCollection(traitsFrom: [
                UITraitCollection(displayScale: 3),
                UITraitCollection(userInterfaceStyle: esquema == .dark ? .dark : .light),
            ])
        )
        assertSnapshot(
            of: host,
            as: .image(on: config, perceptualPrecision: 0.98),
            named: nombre,
            testName: "esfuerzo"
        )
    }

    // MARK: - Helpers de Estrés y energía (c3.md, tarea 4)

    /// «hoy» a las 21:00 Europe/Madrid para que la curva de energía tenga
    /// puntos desde la mañana hasta la noche (a las 00:00 era un solo punto).
    private var hoyEstresEnergia: Date {
        calendario.date(from: DateComponents(year: 2026, month: 3, day: 15, hour: 21))!
    }

    private func capturaEstresEnergia(
        _ escenario: EscenarioDePrueba,
        nombre: String,
        esquema: ColorScheme = .dark,
        sizeCategory: ContentSizeCategory = .large,
        conEntrenoHoy: Bool = false
    ) {
        let cal = calendario
        let h = hoyEstresEnergia
        let base = escenario.fuente(hoy: h, calendario: cal)
        let fuente: any FuenteDeSalud = conEntrenoHoy
            ? FuenteConEntrenoHoy(base: base, hoy: h, calendario: cal) : base
        let modelo = ModeloCuerpo(fuente: fuente, hoy: h, calendario: cal)
        let vista = NavigationStack {
            EstresEnergiaCuerpo(modelo: modelo)
        }
        let host = UIHostingController(
            rootView: vista
                .preferredColorScheme(esquema)
                .environment(\.sizeCategory, sizeCategory)
        )
        host.overrideUserInterfaceStyle = esquema == .dark ? .dark : .light
        let alto: CGFloat
        switch sizeCategory {
        case .accessibilityMedium, .accessibilityLarge, .accessibilityExtraLarge,
             .accessibilityExtraExtraLarge, .accessibilityExtraExtraExtraLarge:
            alto = 2600
        default:
            alto = 1300
        }
        let config = ViewImageConfig(
            safeArea: UIEdgeInsets(top: 47, left: 0, bottom: 34, right: 0),
            size: CGSize(width: 390, height: alto),
            traits: UITraitCollection(traitsFrom: [
                UITraitCollection(displayScale: 3),
                UITraitCollection(userInterfaceStyle: esquema == .dark ? .dark : .light),
            ])
        )
        assertSnapshot(
            of: host,
            as: .image(on: config, perceptualPrecision: 0.98),
            named: nombre,
            testName: "estres-energia"
        )
    }

    // MARK: - Helpers de Sueño (c1.md, tarea 6)

    private func capturaSueno(
        _ escenario: EscenarioDePrueba,
        nombre: String,
        esquema: ColorScheme = .dark,
        sizeCategory: ContentSizeCategory = .large
    ) {
        capturaSueno(
            fuente: escenario.fuente(hoy: hoy, calendario: calendario),
            nombre: nombre, esquema: esquema, sizeCategory: sizeCategory
        )
    }

    private func capturaSueno(
        fuente: any FuenteDeSalud,
        nombre: String,
        esquema: ColorScheme = .dark,
        sizeCategory: ContentSizeCategory = .large
    ) {
        capturaConPetalos(
            fuente: fuente, nombre: nombre, prueba: "sueno", esquema: esquema, sizeCategory: sizeCategory
        ) { SuenoCuerpo(modelo: $0, petalos: $1) }
    }

    /// El detalle de un dato de la flor, entero.
    private func capturaConPetalos(
        fuente: any FuenteDeSalud,
        nombre: String,
        prueba: String,
        esquema: ColorScheme,
        sizeCategory: ContentSizeCategory,
        detalle: (ModeloCuerpo, [FlorCuerpo.Petalo]) -> some View
    ) {
        let cal = calendario
        let h = hoy
        let modelo = ModeloCuerpo(fuente: fuente, hoy: h, calendario: cal)
        let vista = NavigationStack {
            detalle(modelo, DatoCuerpo.allCases.map {
                .init(dato: $0, valor: modelo.resumen[$0].valor, zona: modelo.resumen[$0].zona, estado: "")
            })
        }
        let host = UIHostingController(
            rootView: vista
                .preferredColorScheme(esquema)
                .environment(\.sizeCategory, sizeCategory)
                .environment(\.cuerpoEnMovimiento, false)
        )
        host.overrideUserInterfaceStyle = esquema == .dark ? .dark : .light
        let alto: CGFloat
        switch sizeCategory {
        case .accessibilityMedium, .accessibilityLarge, .accessibilityExtraLarge,
             .accessibilityExtraExtraLarge, .accessibilityExtraExtraExtraLarge:
            alto = 4600
        default:
            alto = 1950
        }
        let config = ViewImageConfig(
            safeArea: UIEdgeInsets(top: 47, left: 0, bottom: 34, right: 0),
            size: CGSize(width: 390, height: alto),
            traits: UITraitCollection(traitsFrom: [
                UITraitCollection(displayScale: 3),
                UITraitCollection(userInterfaceStyle: esquema == .dark ? .dark : .light),
            ])
        )
        assertSnapshot(
            of: host,
            as: .image(on: config, perceptualPrecision: 0.98),
            named: nombre,
            testName: prueba
        )
    }
}

// MARK: - Fuente sin fases para capturas (c1.md, tarea 6)

/// Envuelve un WatchFalso y quita las fases de sueño (basico, profundo, rem),
/// dejando solo enCama y despierto para producir una noche sin fases.
private struct FuenteNocheSinFases: FuenteDeSalud {
    let base: WatchFalso

    func muestras(_ tipo: TipoSalud, desde: Date, hasta: Date) -> [MuestraSalud] {
        let todas = base.muestras(tipo, desde: desde, hasta: hasta)
        guard tipo == .sueno else { return todas }
        return todas.filter { m in
            guard case .faseSueno(let fase) = m.contenido else { return true }
            return fase == .enCama || fase == .despierto
        }
    }

}

// MARK: - Fuente con un entreno hoy para capturas (c4-c0.md, tarea 5)

/// Con la fecha y la semilla fijas, hoy es día de descanso en todos los escenarios.
/// Copia a hoy el último entreno de la semana anterior (la muestra de entreno y su pulso)
/// y quita el pulso de hoy que caiga en ese tramo.
private struct FuenteConEntrenoHoy: FuenteDeSalud {
    let base: any FuenteDeSalud
    let desplazamiento: TimeInterval
    let original: DateInterval?

    init(base: any FuenteDeSalud, hoy: Date, calendario: Calendar) {
        self.base = base
        let inicioHoy = calendario.startOfDay(for: hoy)
        var encontrado: (DateInterval, TimeInterval)?
        for k in 1...7 where encontrado == nil {
            let dia = calendario.date(byAdding: .day, value: -k, to: inicioHoy)!
            let fin = calendario.date(byAdding: .day, value: 1, to: dia)!
            if let e = base.muestras(.entreno, desde: dia, hasta: fin).last {
                encontrado = (DateInterval(start: e.inicio, end: e.fin), inicioHoy.timeIntervalSince(dia))
            }
        }
        original = encontrado?.0
        desplazamiento = encontrado?.1 ?? 0
    }

    func muestras(_ tipo: TipoSalud, desde: Date, hasta: Date) -> [MuestraSalud] {
        let todas = base.muestras(tipo, desde: desde, hasta: hasta)
        guard let original, tipo == .entreno || tipo == .pulso else { return todas }
        let hoyIni = original.start.addingTimeInterval(desplazamiento)
        let hoyFin = original.end.addingTimeInterval(desplazamiento)
        let copiadas = base.muestras(tipo, desde: original.start, hasta: original.end).map {
            MuestraSalud(tipo: $0.tipo, inicio: $0.inicio.addingTimeInterval(desplazamiento),
                         fin: $0.fin.addingTimeInterval(desplazamiento),
                         contenido: $0.contenido, fuente: $0.fuente)
        }.filter { $0.inicio >= desde && $0.inicio < hasta }
        let resto = todas.filter { !($0.inicio >= hoyIni && $0.inicio < hoyFin) }
        return (resto + copiadas).sorted { $0.inicio < $1.inicio }
    }
}
