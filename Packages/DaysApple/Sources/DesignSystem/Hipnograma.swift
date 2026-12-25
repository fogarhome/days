import SwiftUI

/// Carril del hipnograma, de arriba (despierto) a abajo (profundo).
public enum CarrilHipnograma: Int, Sendable, CaseIterable {
    case despierto, rem, basico, profundo
}

/// Un tramo del hipnograma. `carril == nil` significa dormido sin fase conocida.
public struct TramoHipnograma: Equatable, Sendable {
    public let carril: CarrilHipnograma?
    public let inicio: Date
    public let fin: Date

    public init(carril: CarrilHipnograma?, inicio: Date, fin: Date) {
        self.carril = carril
        self.inicio = inicio
        self.fin = fin
    }
}

/// Las fases de una noche en carriles: despierto, REM, ligero y profundo (DESIGN.md §9).
/// Si el reloj no dio fases, solo dos: despierto y dormido.
public struct Hipnograma: View {
    private let tramos: [TramoHipnograma]
    private let elegida: CarrilHipnograma?
    private let calendario: Calendar
    private let resumenAccesible: String

    /// Con una fase `elegida`, las demás se atenúan.
    public init(
        tramos: [TramoHipnograma], elegida: CarrilHipnograma? = nil, calendario: Calendar, resumenAccesible: String
    ) {
        self.tramos = tramos.sorted { $0.inicio < $1.inicio }
        self.elegida = elegida
        self.calendario = calendario
        self.resumenAccesible = resumenAccesible
    }

    private static let altoCarril: CGFloat = 33
    private static let filas: [CarrilHipnograma?] = [.despierto, .rem, .basico, .profundo]

    public var body: some View {
        let sinFases = tramos.allSatisfy { $0.carril == nil || $0.carril == .despierto }
        let filas = sinFases ? [.despierto, nil] : Self.filas
        VStack(spacing: Espacio.elementoEnGrupo) {
            ZStack {
                Uniones(tramos: tramos, filas: filas).stroke(Color(DaysColor.zona).opacity(0.7), lineWidth: 1.5)
                ForEach(filas, id: \.self) { fila in
                    Barras(tramos: tramos, fila: fila, filas: filas)
                        .fill(Color(Self.color(fila)))
                        .opacity(elegida == nil || elegida == fila ? 1 : 0.25)
                }
            }
            .frame(height: CGFloat(filas.count) * Self.altoCarril)
            .animation(Movimiento.reducido, value: elegida)
            HStack {
                Text(hora(tramos.map(\.inicio).min()))
                Spacer()
                Text(hora(tramos.map(\.fin).max()))
            }
            .font(.footnote)
            .monospacedDigit()
            .foregroundStyle(Color(DaysColor.tinta2))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(resumenAccesible)
    }

    public static func color(_ fila: CarrilHipnograma?) -> Token {
        switch fila {
        case .despierto: DaysColor.tinta
        case .rem:       DaysColor.suenoREM
        case .basico:    DaysColor.suenoLigero
        case .profundo, nil: DaysColor.suenoProfundo
        }
    }

    private func hora(_ fecha: Date?) -> String {
        guard let fecha else { return "" }
        let c = calendario.dateComponents([.hour, .minute], from: fecha)
        return "\(c.hour ?? 0):" + String(format: "%02d", c.minute ?? 0)
    }
}

/// Dónde cae cada tramo dentro del dibujo.
private struct Escala {
    let inicio: Date
    let duracion: TimeInterval
    let rect: CGRect
    let filas: [CarrilHipnograma?]

    init?(_ tramos: [TramoHipnograma], _ filas: [CarrilHipnograma?], _ rect: CGRect) {
        guard let inicio = tramos.map(\.inicio).min(), let fin = tramos.map(\.fin).max(), fin > inicio else { return nil }
        self.inicio = inicio
        self.duracion = fin.timeIntervalSince(inicio)
        self.rect = rect
        self.filas = filas
    }

    func x(_ fecha: Date) -> CGFloat { rect.minX + rect.width * CGFloat(fecha.timeIntervalSince(inicio) / duracion) }
    func y(_ fila: CarrilHipnograma?) -> CGFloat {
        rect.minY + rect.height * (CGFloat(filas.firstIndex(of: fila) ?? 0) + 0.5) / CGFloat(filas.count)
    }
}

private struct Barras: Shape {
    let tramos: [TramoHipnograma]
    let fila: CarrilHipnograma?
    let filas: [CarrilHipnograma?]

    func path(in rect: CGRect) -> Path {
        guard let e = Escala(tramos, filas, rect) else { return Path() }
        return tramos.filter { $0.carril == fila }.reduce(into: Path()) { t, tramo in
            let x = e.x(tramo.inicio), ancho = max(2, e.x(tramo.fin) - x - 1.2)
            let radio = min(7, ancho / 2)
            t.addRoundedRect(in: CGRect(x: x + 0.6, y: e.y(fila) - 11, width: ancho, height: 22),
                             cornerSize: CGSize(width: radio, height: radio))
        }
    }
}

/// Las líneas finas que llevan de una fase a la siguiente.
private struct Uniones: Shape {
    let tramos: [TramoHipnograma]
    let filas: [CarrilHipnograma?]

    func path(in rect: CGRect) -> Path {
        guard let e = Escala(tramos, filas, rect) else { return Path() }
        return zip(tramos, tramos.dropFirst()).reduce(into: Path()) { t, par in
            guard par.0.carril != par.1.carril else { return }
            t.move(to: CGPoint(x: e.x(par.1.inicio), y: e.y(par.0.carril)))
            t.addLine(to: CGPoint(x: e.x(par.1.inicio), y: e.y(par.1.carril)))
        }
    }
}

// MARK: - Preview

private func _calPreview() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
    cal.locale = Locale(identifier: "es_ES")
    return cal
}

private func _basePreview() -> Date {
    _calPreview().date(from: DateComponents(year: 2026, month: 3, day: 14, hour: 23, minute: 30))!
}

private func _d(_ minutos: Int) -> Date {
    _basePreview().addingTimeInterval(Double(minutos) * 60)
}

#Preview("Normal") {
    Hipnograma(
        tramos: [
            TramoHipnograma(carril: .basico, inicio: _d(0), fin: _d(30)),
            TramoHipnograma(carril: .profundo, inicio: _d(30), fin: _d(90)),
            TramoHipnograma(carril: .basico, inicio: _d(90), fin: _d(120)),
            TramoHipnograma(carril: .rem, inicio: _d(120), fin: _d(150)),
            TramoHipnograma(carril: .despierto, inicio: _d(150), fin: _d(160)),
            TramoHipnograma(carril: .basico, inicio: _d(160), fin: _d(210)),
            TramoHipnograma(carril: .profundo, inicio: _d(210), fin: _d(260)),
            TramoHipnograma(carril: .rem, inicio: _d(260), fin: _d(300)),
            TramoHipnograma(carril: .basico, inicio: _d(300), fin: _d(360)),
            TramoHipnograma(carril: .rem, inicio: _d(360), fin: _d(420)),
            TramoHipnograma(carril: .basico, inicio: _d(420), fin: _d(450)),
        ],
        calendario: _calPreview(),
        resumenAccesible: "Hipnograma de la noche"
    )
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}

#Preview("Sin fases") {
    Hipnograma(
        tramos: [
            TramoHipnograma(carril: nil, inicio: _d(0), fin: _d(120)),
            TramoHipnograma(carril: .despierto, inicio: _d(120), fin: _d(130)),
            TramoHipnograma(carril: nil, inicio: _d(130), fin: _d(420)),
        ],
        calendario: _calPreview(),
        resumenAccesible: "Hipnograma sin fases"
    )
    .padding()
    .background(Color(DaysColor.bg))
    .preferredColorScheme(.dark)
}
