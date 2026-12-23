import DesignSystem
import SnapshotTesting
import SwiftUI
import XCTest

/// Capturas de los componentes de DesignSystem (k4-c2.md, tarea 4).
/// Configuración de referencia: .iPhone13Pro, perceptualPrecision 0.98 (k4-c2.md restricciones globales).
@MainActor
final class ComponentesTests: XCTestCase {

    // MARK: - Anillo grande (50 marcas)

    func testAnillo74() {
        captura(
            anillo(encendidas: 37, contenido: .cifra(74, palabra: "Bien", pie: "7 d: sin cambio claro")),
            nombre: "anillo-74"
        )
    }

    func testAnillo100() {
        captura(
            anillo(encendidas: 50, contenido: .cifra(100, palabra: "Muy bien", pie: nil)),
            nombre: "anillo-100"
        )
    }

    func testAnillo1() {
        // Puntuación 1 → 0 marcas encendidas (1 * 50 / 100 = 0).
        captura(
            anillo(encendidas: 0, contenido: .cifra(1, palabra: "Hoy, suave", pie: nil)),
            nombre: "anillo-1"
        )
    }

    func testAnilloMensaje() {
        captura(
            anillo(encendidas: 0, contenido: .mensaje("Conociendo tu normal\nFaltan 9 noches")),
            nombre: "anillo-mensaje"
        )
    }

    // MARK: - Anillo pequeño (30 marcas)

    func testAnilloPequeno74() {
        captura(
            anillo(encendidas: 22, tamano: .pequeno, contenido: .cifra(74, palabra: "Bien", pie: nil)),
            nombre: "anillo-pequeno-74",
            lado: 120
        )
    }

    // MARK: - Variantes de apariencia

    func testAnillo74Claro() {
        captura(
            anillo(encendidas: 37, contenido: .cifra(74, palabra: "Bien", pie: "7 d: sin cambio claro")),
            nombre: "anillo-74-claro",
            esquema: .light
        )
    }

    func testAnillo74AX5() {
        captura(
            anillo(encendidas: 37, contenido: .cifra(74, palabra: "Bien", pie: "7 d: sin cambio claro")),
            nombre: "anillo-74-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    // MARK: - FilaSenal (tarea 5)

    func testFilaNormal() {
        capturaAncha(
            FilaSenal(icono: Icono.vfc, nombre: "VFC", valor: "48 ms", estado: "normal"),
            nombre: "fila-normal"
        )
    }

    func testFilaEstadoLargo() {
        capturaAncha(
            FilaSenal(
                icono: Icono.pulso,
                nombre: "Pulso en reposo",
                valor: "53 lpm",
                estado: "por debajo \u{00B7} suele ser buena señal"
            ),
            nombre: "fila-estado-largo"
        )
    }

    func testFilaAX5() {
        // Peor caso: nombre y estado largos (en AX5 la fila se apila).
        capturaAncha(
            FilaSenal(
                icono: Icono.pulso,
                nombre: "Pulso en reposo",
                valor: "53 lpm",
                estado: "por debajo \u{00B7} suele ser buena señal"
            ),
            nombre: "fila-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    // MARK: - TextoTendencia (tarea 5)

    func testTendencia() {
        capturaAncha(
            TextoTendencia(tramos: [
                ("7 d", "sin cambio claro"),
                ("30 d", "baja"),
                ("90 d", "\u{2014}"),
            ]),
            nombre: "tendencia"
        )
    }

    // MARK: - PorQueNoHayDatos (tarea 5)

    func testPorQue() {
        capturaAncha(
            PorQueNoHayDatos(motivo: "Esa noche no llevabas el reloj"),
            nombre: "por-que"
        )
    }

    // MARK: - GraficaConBanda (tarea 6)

    /// Fecha fija y calendario para las gráficas (restricciones globales: 2026-03-15, Europe/Madrid).
    private var calGrafica: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
        cal.locale = Locale(identifier: "es_ES")
        return cal
    }

    private var hoyGrafica: Date {
        calGrafica.date(from: DateComponents(year: 2026, month: 3, day: 15))!
    }

    func testGrafica30d() {
        let cal = calGrafica
        let hoy = hoyGrafica
        let puntos = (0..<30).compactMap { i -> PuntoGrafica? in
            guard let dia = cal.date(byAdding: .day, value: -i, to: hoy) else { return nil }
            return PuntoGrafica(dia: dia, valor: 52 + Double(i % 7) * 1.5)
        }
        capturaAncha(
            GraficaConBanda(
                puntos: puntos, hasta: hoy, banda: 53...57,
                unidad: "lpm", calendario: cal,
                resumenAccesible: "Pulso en reposo, últimos 30 días"
            ),
            nombre: "grafica-30d"
        )
    }

    func testGraficaConHuecos() {
        let cal = calGrafica
        let hoy = hoyGrafica
        // Días 0-4, hueco 5-7, días 8-15, hueco 16-19, días 20-25
        let indices = Array(0...4) + Array(8...15) + Array(20...25)
        let puntos = indices.compactMap { i -> PuntoGrafica? in
            guard let dia = cal.date(byAdding: .day, value: -i, to: hoy) else { return nil }
            return PuntoGrafica(dia: dia, valor: 54 + Double(i % 5) * 2)
        }
        capturaAncha(
            GraficaConBanda(
                puntos: puntos, hasta: hoy, banda: 54...58,
                unidad: "lpm", calendario: cal,
                resumenAccesible: "Con huecos"
            ),
            nombre: "grafica-con-huecos"
        )
    }

    func testGraficaSinBanda() {
        let cal = calGrafica
        let hoy = hoyGrafica
        let puntos = (0..<15).compactMap { i -> PuntoGrafica? in
            guard let dia = cal.date(byAdding: .day, value: -i, to: hoy) else { return nil }
            return PuntoGrafica(dia: dia, valor: 95.5 + Double(i % 3) * 0.5)
        }
        capturaAncha(
            GraficaConBanda(
                puntos: puntos, hasta: hoy, banda: nil,
                unidad: "%", calendario: cal,
                resumenAccesible: "Saturación sin banda"
            ),
            nombre: "grafica-sin-banda"
        )
    }

    func testGraficaUnPunto() {
        let cal = calGrafica
        let hoy = hoyGrafica
        capturaAncha(
            GraficaConBanda(
                puntos: [PuntoGrafica(dia: hoy, valor: 55)],
                hasta: hoy, banda: 53...57,
                unidad: "lpm", calendario: cal,
                resumenAccesible: "Un solo punto"
            ),
            nombre: "grafica-un-punto"
        )
    }

    func testGraficaVacia() {
        let cal = calGrafica
        let hoy = hoyGrafica
        capturaAncha(
            GraficaConBanda(
                puntos: [], hasta: hoy, banda: 53...57,
                unidad: "lpm", calendario: cal,
                resumenAccesible: "Sin datos"
            ),
            nombre: "grafica-vacia"
        )
    }

    // MARK: - Hipnograma (tarea 4)

    private var calHipno: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
        cal.locale = Locale(identifier: "es_ES")
        return cal
    }

    /// Base: 23:30 del 14 de marzo de 2026 en Europe/Madrid.
    private var baseHipno: Date {
        calHipno.date(from: DateComponents(year: 2026, month: 3, day: 14, hour: 23, minute: 30))!
    }

    private func minutos(_ m: Int) -> Date { baseHipno.addingTimeInterval(Double(m) * 60) }

    /// Tramos de una noche típica con fases.
    private var tramosNormales: [TramoHipnograma] {
        [
            TramoHipnograma(carril: .basico, inicio: minutos(0), fin: minutos(30)),
            TramoHipnograma(carril: .profundo, inicio: minutos(30), fin: minutos(90)),
            TramoHipnograma(carril: .basico, inicio: minutos(90), fin: minutos(120)),
            TramoHipnograma(carril: .rem, inicio: minutos(120), fin: minutos(150)),
            TramoHipnograma(carril: .despierto, inicio: minutos(150), fin: minutos(160)),
            TramoHipnograma(carril: .basico, inicio: minutos(160), fin: minutos(210)),
            TramoHipnograma(carril: .profundo, inicio: minutos(210), fin: minutos(260)),
            TramoHipnograma(carril: .rem, inicio: minutos(260), fin: minutos(300)),
            TramoHipnograma(carril: .basico, inicio: minutos(300), fin: minutos(360)),
            TramoHipnograma(carril: .rem, inicio: minutos(360), fin: minutos(420)),
            TramoHipnograma(carril: .basico, inicio: minutos(420), fin: minutos(450)),
        ]
    }

    /// Tramos de una noche sin fases (dormido sin fase + un despertar).
    private var tramosSinFases: [TramoHipnograma] {
        [
            TramoHipnograma(carril: nil, inicio: minutos(0), fin: minutos(120)),
            TramoHipnograma(carril: .despierto, inicio: minutos(120), fin: minutos(130)),
            TramoHipnograma(carril: nil, inicio: minutos(130), fin: minutos(420)),
        ]
    }

    func testHipnogramaNormal() {
        capturaAncha(
            Hipnograma(
                tramos: tramosNormales,
                calendario: calHipno,
                resumenAccesible: "Hipnograma"
            ),
            nombre: "hipnograma-normal"
        )
    }

    func testHipnogramaSinFases() {
        capturaAncha(
            Hipnograma(
                tramos: tramosSinFases,
                calendario: calHipno,
                resumenAccesible: "Hipnograma sin fases"
            ),
            nombre: "hipnograma-sin-fases"
        )
    }

    func testHipnogramaAX5() {
        capturaAncha(
            Hipnograma(
                tramos: tramosNormales,
                calendario: calHipno,
                resumenAccesible: "Hipnograma"
            ),
            nombre: "hipnograma-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    func testHipnogramaClaro() {
        capturaAncha(
            Hipnograma(
                tramos: tramosNormales,
                calendario: calHipno,
                resumenAccesible: "Hipnograma"
            ),
            nombre: "hipnograma-claro",
            esquema: .light
        )
    }

    // MARK: - AnillosHoy (tarea 4, c4-c0)

    private var anillosNormales: [AnilloHoy] {
        [
            AnilloHoy(nombre: "Recuperación", puntuacion: 74, encendidas: 22, palabra: "Bien"),
            AnilloHoy(nombre: "Sueño", puntuacion: 68, encendidas: 20, palabra: "Justo"),
            AnilloHoy(nombre: "Esfuerzo", puntuacion: 54, encendidas: 16, palabra: "Moderado"),
        ]
    }

    func testAnillosHoy() {
        capturaAncha(
            AnillosHoy(anillos: anillosNormales, alTocar: { _ in }),
            nombre: "anillos-hoy"
        )
    }

    func testAnillosHoySinDato() {
        let anillos = [
            AnilloHoy(nombre: "Recuperación", puntuacion: 74, encendidas: 22, palabra: "Bien"),
            AnilloHoy(nombre: "Sueño", puntuacion: 68, encendidas: 20, palabra: "Justo"),
            AnilloHoy(nombre: "Esfuerzo", puntuacion: nil, encendidas: 0, palabra: ""),
        ]
        capturaAncha(
            AnillosHoy(anillos: anillos, alTocar: { _ in }),
            nombre: "anillos-hoy-sin-dato"
        )
    }

    func testAnillosHoyAX5() {
        capturaAncha(
            AnillosHoy(anillos: anillosNormales, alTocar: { _ in }),
            nombre: "anillos-hoy-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    // MARK: - BarrasZonas (tarea 4, c4-c0)

    func testBarrasZonas() {
        capturaAncha(
            BarrasZonas(
                minutos: [2, 15, 25, 10, 5],
                resumenAccesible: "Zonas: 2, 15, 25, 10, 5 minutos"
            ),
            nombre: "barras-zonas"
        )
    }

    // MARK: - PildoraEstado (tarea 4, c4-c0)

    func testPildoraEstado() {
        capturaAncha(
            PildoraEstado(texto: "Activo", alTocar: {}),
            nombre: "pildora-estado"
        )
    }

    // MARK: - CurvaEnergia (tarea 3, c3)

    /// Base: 15 de marzo de 2026, 07:00 en Europe/Madrid (despertar).
    private var baseCurva: Date {
        calGrafica.date(from: DateComponents(year: 2026, month: 3, day: 15, hour: 7))!
    }

    /// Puntos de energía de un día normal: empieza en 72, baja gradualmente.
    private var puntosCurva: [(Date, Double)] {
        (0..<40).map { i in
            let fecha = baseCurva.addingTimeInterval(Double(i) * 15 * 60)
            let valor = 72.0 - Double(i) * 0.8 + (i % 8 == 0 ? 1.5 : 0)
            return (fecha, max(0, min(100, valor)))
        }
    }

    func testCurvaEnergia() {
        let ahora = puntosCurva.last!.0
        capturaAncha(
            CurvaEnergia(puntos: puntosCurva, ahora: ahora)
                .environment(\.locale, Locale(identifier: "es_ES"))
                .environment(\.calendar, calGrafica)
                .environment(\.timeZone, calGrafica.timeZone),
            nombre: "curva-energia"
        )
    }

    func testCurvaEnergiaPequena() {
        capturaAncha(
            CurvaEnergia(puntos: puntosCurva, ahora: puntosCurva.last!.0, pequena: true),
            nombre: "curva-energia-pequena",
            ancho: 180
        )
    }

    // MARK: - BarraEstres24h (tarea 3, c3)

    /// 96 tramos con datos de día: noche nil, vigilia con niveles variados.
    private var tramosEstres: [Double?] {
        (0..<96).map { i -> Double? in
            // 0-27 (00:00–07:00) y 89-95 (22:15–24:00): noche, sin dato
            if i < 28 || i > 88 { return nil }
            let base = sin(Double(i - 28) * 0.1) * 1.2 + 0.6
            return max(0, min(3, base))
        }
    }

    /// 96 tramos con huecos intermedios (reloj quitado).
    private var tramosEstresHuecos: [Double?] {
        var tramos: [Double?] = Array(repeating: nil, count: 96)
        for i in 28..<44 { tramos[i] = 0.5 }
        // Hueco 44–52: sin reloj
        for i in 52..<72 { tramos[i] = 1.8 }
        // Hueco 72–80
        for i in 80..<88 { tramos[i] = 0.3 }
        return tramos
    }

    func testBarraEstres() {
        capturaAncha(
            BarraEstres24h(
                tramos: tramosEstres,
                resumenAccesible: "Estrés: 200 min tranquilo, 80 min medio, 10 min alto"
            ),
            nombre: "barra-estres"
        )
    }

    func testBarraEstresHuecos() {
        capturaAncha(
            BarraEstres24h(
                tramos: tramosEstresHuecos,
                resumenAccesible: "Estrés: con huecos por reloj quitado"
            ),
            nombre: "barra-estres-huecos"
        )
    }

    func testComponentesC3AX5() {
        let ahora = puntosCurva.last!.0
        let vista = VStack(spacing: Espacio.grupo) {
            CurvaEnergia(puntos: puntosCurva, ahora: ahora)
            BarraEstres24h(
                tramos: tramosEstres,
                resumenAccesible: "Estrés: 200 min tranquilo, 80 min medio, 10 min alto"
            )
        }
        .environment(\.locale, Locale(identifier: "es_ES"))
        .environment(\.calendar, calGrafica)
        .environment(\.timeZone, calGrafica.timeZone)
        capturaAncha(
            vista,
            nombre: "componentes-c3-ax5",
            sizeCategory: .accessibilityExtraExtraExtraLarge
        )
    }

    // MARK: - TecladoDictado (dictado, tarea 4)

    private func capturaTeclado(
        _ estado: TecladoDictado.Estado, _ nombre: String,
        pagina: TecladoDictado.Pagina = .letras, esquema: ColorScheme = .dark
    ) {
        let host = UIHostingController(
            rootView: TecladoDictado(estado: estado, pagina: pagina) { _ in }
                .background(Color(DaysColor.bg))
        )
        host.safeAreaRegions = []
        host.overrideUserInterfaceStyle = esquema == .dark ? .dark : .light
        assertSnapshot(
            of: enVentana(host, CGSize(width: 390, height: Espacio.altoTeclado)),
            // El borde del cristal cambia un poco en cada pasada: algo más de margen que las demás.
            as: .image(precision: 0.99, perceptualPrecision: 0.95, scale: 3),
            named: "teclado-\(nombre)",
            testName: "componentes"
        )
    }

    /// Liquid Glass solo se pinta en una ventana de verdad. No se usa `drawHierarchyInKeyWindow`
    /// porque encoge la ventana de la app y estropea las capturas de gráficas que van después.
    private func enVentana(_ host: UIViewController, _ tamano: CGSize) -> UIImage {
        guard let escena = UIApplication.shared.connectedScenes.first as? UIWindowScene else {
            XCTFail("Sin escena")
            return UIImage()
        }
        let ventana = UIWindow(windowScene: escena)
        ventana.frame = CGRect(origin: .zero, size: tamano)
        ventana.rootViewController = host
        ventana.isHidden = false
        ventana.layoutIfNeeded()
        defer { ventana.isHidden = true }
        let formato = UIGraphicsImageRendererFormat()
        formato.scale = 3
        return UIGraphicsImageRenderer(size: tamano, format: formato).image { _ in
            host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
    }

    func testTecladoLetras() {
        capturaTeclado(.init(aspecto: .listo), "letras")
        capturaTeclado(.init(aspecto: .listo), "letras-claro", esquema: .light)
        capturaTeclado(.init(aspecto: .listo, mayusculas: .una, intro: .buscar, globo: true), "mayusculas-globo-buscar")
    }

    func testTecladoNumerosYSimbolos() {
        capturaTeclado(.init(aspecto: .listo), "numeros", pagina: .numeros)
        capturaTeclado(.init(aspecto: .listo), "simbolos", pagina: .simbolos)
    }

    func testTecladoVoz() {
        capturaTeclado(.init(aspecto: .escuchando, nivel: 0.8), "escuchando")
        capturaTeclado(.init(aspecto: .transcribiendo), "transcribiendo")
    }

    func testTecladoAvisos() {
        capturaTeclado(.init(aspecto: .noDisponible), "no-disponible")
        capturaTeclado(.init(aspecto: .sinAccesoCompleto), "sin-acceso-completo")
        capturaTeclado(.init(aspecto: .configurar), "configurar")
        capturaTeclado(.init(aspecto: .faltaFinal), "falta-final")
        capturaTeclado(.init(aspecto: .listo, ultimoDictado: true), "insertar-ultimo")
    }

    // MARK: - Helpers

    private func anillo(
        encendidas: Int,
        tamano: AnilloMarcas.Tamano = .grande,
        contenido: AnilloMarcas.Contenido
    ) -> some View {
        AnilloMarcas(
            encendidas: encendidas,
            tamano: tamano,
            contenido: contenido,
            etiquetaAccesible: "Test"
        )
    }

    private func captura(
        _ vista: some View,
        nombre: String,
        lado: CGFloat = 240,
        esquema: ColorScheme = .dark,
        sizeCategory: ContentSizeCategory = .large
    ) {
        let host = UIHostingController(
            rootView: vista
                .frame(width: lado, height: lado)
                .padding()
                .background(Color(DaysColor.bg))
                .preferredColorScheme(esquema)
                .environment(\.sizeCategory, sizeCategory)
        )
        host.overrideUserInterfaceStyle = esquema == .dark ? .dark : .light
        assertSnapshot(
            of: host,
            as: .image(on: .iPhone13Pro, perceptualPrecision: 0.98),
            named: nombre,
            testName: "componentes"
        )
    }

    /// Helper para componentes de ancho fijo y alto flexible (filas, tendencia, etc.).
    private func capturaAncha(
        _ vista: some View,
        nombre: String,
        ancho: CGFloat = 360,
        esquema: ColorScheme = .dark,
        sizeCategory: ContentSizeCategory = .large
    ) {
        let host = UIHostingController(
            rootView: vista
                .frame(width: ancho)
                .fixedSize(horizontal: false, vertical: true)
                .padding()
                .background(Color(DaysColor.bg))
                .preferredColorScheme(esquema)
                .environment(\.sizeCategory, sizeCategory)
        )
        host.overrideUserInterfaceStyle = esquema == .dark ? .dark : .light
        assertSnapshot(
            of: host,
            as: .image(on: .iPhone13Pro, perceptualPrecision: 0.98),
            named: nombre,
            testName: "componentes"
        )
    }
}
