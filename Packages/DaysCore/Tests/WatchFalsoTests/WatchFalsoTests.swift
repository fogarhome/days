import Foundation
import Testing
import AppCore
@testable import WatchFalso

@Suite struct WatchFalsoTests {

    private static let calendario: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return cal
    }()

    private func fecha(_ anio: Int, _ mes: Int, _ dia: Int) -> Date {
        Self.calendario.date(from: DateComponents(year: anio, month: mes, day: dia))!
    }

    // MARK: - Helpers

    /// Calcula la RMSSD a partir de intervalos RR en ms.
    /// Descarta RR fuera de 300…2000 ms y los que cambian más de un 20 % respecto al anterior aceptado.
    private func rmssd(rr: [Double]) -> Double? {
        var filtrados: [Double] = []
        for valor in rr {
            guard valor >= 300, valor <= 2000 else { continue }
            if let ultimo = filtrados.last {
                let cambio = abs(valor - ultimo) / ultimo
                guard cambio <= 0.2 else { continue }
            }
            filtrados.append(valor)
        }
        guard filtrados.count >= 10 else { return nil }
        var sumaCuadrados = 0.0
        for i in 1..<filtrados.count {
            let diff = filtrados[i] - filtrados[i - 1]
            sumaCuadrados += diff * diff
        }
        return (sumaCuadrados / Double(filtrados.count - 1)).squareRoot()
    }

    /// RMSSD de sueño de un día: convierte los pulsos nocturnos a RR y calcula RMSSD.
    private func rmssdDeSueno(
        watch: WatchFalso, dia: Date, cal: Calendar
    ) -> Double? {
        // Buscar la ventana de sueño (enCama) cuyo inicio cae en la noche anterior
        let noche = cal.date(byAdding: .hour, value: -8, to: dia)!
        let manana = cal.date(byAdding: .hour, value: 12, to: dia)!
        let sueno = watch.muestras(.sueno, desde: noche, hasta: manana)
        let enCama = sueno.first {
            if case .faseSueno(.enCama) = $0.contenido { return true }
            return false
        }
        guard let cama = enCama else { return nil }

        // Pulsos dentro del sueño
        let pulsos = watch.muestras(.pulso, desde: cama.inicio, hasta: cama.fin)
            .sorted { $0.inicio < $1.inicio }

        // Convertir pulso → RR (ms)
        let rrs = pulsos.compactMap { m -> Double? in
            if case .cantidad(let v, _) = m.contenido, v > 0 {
                return 60_000.0 / v
            }
            return nil
        }
        return rmssd(rr: rrs)
    }

    // MARK: - Tests requeridos

    /// 30 semillas, tramo pocoSueno entre dos normal: la RMSSD de sueño media del día siguiente
    /// a una noche corta es menor que tras una normal. RMSSD calculada con el RR.
    @Test func relacionNocheCortaVFC() {
        let cal = Self.calendario

        var sumaRmssdNormal = 0.0
        var contNormal = 0
        var sumaRmssdCorta = 0.0
        var contCorta = 0

        for i: UInt64 in 0..<30 {
            let inicio = fecha(2026, 3, 1)
            // 7 normal + 5 pocoSueno + 7 normal
            let escenario = Escenario(inicio: inicio, tramos: [
                .normal(dias: 7),
                .pocoSueno(dias: 5),
                .normal(dias: 7),
            ])

            let watch = WatchFalso(
                perfil: .generico,
                escenario: escenario,
                semilla: i * 1000 + 42,
                calendario: cal
            )

            // Días normales del primer tramo (días 3-6): referencia «normal»
            for d in 3..<7 {
                let dia = cal.date(byAdding: .day, value: d, to: inicio)!
                if let r = rmssdDeSueno(watch: watch, dia: dia, cal: cal) {
                    sumaRmssdNormal += r
                    contNormal += 1
                }
            }

            // Días de pocoSueno (días 8-11): noches cortas
            for d in 8..<12 {
                let dia = cal.date(byAdding: .day, value: d, to: inicio)!
                if let r = rmssdDeSueno(watch: watch, dia: dia, cal: cal) {
                    sumaRmssdCorta += r
                    contCorta += 1
                }
            }
        }

        #expect(contNormal > 0 && contCorta > 0,
                "Debe haber datos suficientes en ambos tramos")

        let promedioNormal = sumaRmssdNormal / Double(contNormal)
        let promedioCorta = sumaRmssdCorta / Double(contCorta)

        #expect(promedioCorta < promedioNormal,
                "RMSSD tras noche corta (\(promedioCorta)) debe ser menor que tras normal (\(promedioNormal))")
    }

    /// 60 días normales: media del pulso nocturno dentro de media ± desviación de pulsoReposoSueno.
    @Test func parecidoAlPerfil() {
        let cal = Self.calendario
        let inicio = fecha(2026, 1, 5)
        let escenario = Escenario(inicio: inicio, tramos: [.normal(dias: 60)])

        let watch = WatchFalso(
            perfil: .generico,
            escenario: escenario,
            semilla: 7777,
            calendario: cal
        )

        let desde = inicio
        let hasta = cal.date(byAdding: .day, value: 60, to: inicio)!

        // Usar pulsoReposoApple: es exactamente la media del pulso en sueño, una por día
        let muestras = watch.muestras(.pulsoReposoApple, desde: desde, hasta: hasta)
        #expect(!muestras.isEmpty, "Debe haber muestras de pulso en reposo de Apple")

        var suma = 0.0
        var cont = 0
        for m in muestras {
            if case .cantidad(let v, _) = m.contenido {
                suma += v
                cont += 1
            }
        }

        #expect(cont > 0, "Debe haber pulsos nocturnos")
        let media = suma / Double(cont)
        let perfil = PerfilFisiologico.generico
        let limiteInferior = perfil.pulsoReposoSueno.media - perfil.pulsoReposoSueno.desviacion
        let limiteSuperior = perfil.pulsoReposoSueno.media + perfil.pulsoReposoSueno.desviacion

        #expect(media >= limiteInferior && media <= limiteSuperior,
                "Media del pulso nocturno (\(media)) debe estar en [\(limiteInferior), \(limiteSuperior)]")
    }

    /// Filtra por tipo y por intervalo temporal.
    @Test func filtraPorTipoEIntervalo() {
        let cal = Self.calendario
        let inicio = fecha(2026, 6, 1)
        let escenario = Escenario(inicio: inicio, tramos: [.normal(dias: 7)])

        let watch = WatchFalso(
            perfil: .generico,
            escenario: escenario,
            semilla: 123,
            calendario: cal
        )

        let hastaTotal = cal.date(byAdding: .day, value: 7, to: inicio)!

        // Filtra por tipo: solo pulso
        let pulsos = watch.muestras(.pulso, desde: inicio, hasta: hastaTotal)
        for m in pulsos {
            #expect(m.tipo == .pulso, "Solo deben salir muestras de pulso")
        }

        // Filtra por intervalo: solo el día 3
        let dia3 = cal.date(byAdding: .day, value: 2, to: inicio)!
        let dia4 = cal.date(byAdding: .day, value: 3, to: inicio)!
        let pulsosDia3 = watch.muestras(.pulso, desde: dia3, hasta: dia4)
        for m in pulsosDia3 {
            #expect(m.inicio >= dia3, "inicio >= desde")
            #expect(m.inicio < dia4, "inicio < hasta")
        }

        // Intervalo vacío
        let futuro = fecha(2030, 1, 1)
        let futuro2 = fecha(2030, 1, 2)
        let vacio = watch.muestras(.pulso, desde: futuro, hasta: futuro2)
        #expect(vacio.isEmpty, "Fuera de rango no debe devolver nada")

        // Muestras ordenadas por inicio
        let todas = watch.muestras(.pulso, desde: inicio, hasta: hastaTotal)
        for i in 1..<todas.count {
            #expect(todas[i].inicio >= todas[i - 1].inicio,
                    "Las muestras deben estar ordenadas por inicio")
        }
    }

    // MARK: - Consulta por intervalo

    /// La búsqueda binaria devuelve lo mismo que filtrar todas las muestras del tipo.
    @Test func muestrasPorIntervaloIgualQueFiltrar() {
        let inicio = fecha(2026, 3, 1)
        let watch = WatchFalso(escenario: Escenario(inicio: inicio, tramos: [.normal(dias: 7)]),
                               semilla: 3, calendario: Self.calendario)
        let fin = fecha(2026, 3, 9)
        let cortes: [(Date, Date)] = [
            (fecha(2026, 3, 2), fecha(2026, 3, 3)),
            (fecha(2026, 3, 4).addingTimeInterval(3_600 * 7.5), fecha(2026, 3, 4).addingTimeInterval(3_600 * 13)),
            (fecha(2026, 2, 1), fecha(2026, 3, 1)),
        ]
        for tipo in TipoSalud.allCases {
            let todas = watch.muestras(tipo, desde: .distantPast, hasta: .distantFuture)
            #expect(todas.allSatisfy { $0.tipo == tipo })
            #expect(zip(todas, todas.dropFirst()).allSatisfy { $0.inicio <= $1.inicio })
            for (d, h) in cortes {
                let esperadas = todas.filter { $0.inicio >= d && $0.inicio < h }.map(\.inicio)
                #expect(watch.muestras(tipo, desde: d, hasta: h).map(\.inicio) == esperadas)
            }
            #expect(watch.muestras(tipo, desde: fin, hasta: inicio).isEmpty)
        }
    }
}
