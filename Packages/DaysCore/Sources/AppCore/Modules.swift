/// Módulos opcionales de days. El núcleo (Hoy, Plan, Ámbitos) siempre está.
public struct Modules: Hashable, Sendable {
    public var cuerpo: Bool
    public var comida: Bool
    public var fogar: Bool

    public init(cuerpo: Bool, comida: Bool, fogar: Bool) {
        self.cuerpo = cuerpo
        self.comida = comida
        self.fogar = fogar
    }

    /// Build de la tienda: Plan sale primero y sin HealthKit.
    public static let tienda = Modules(cuerpo: false, comida: false, fogar: false)
    /// Build interna (TestFlight): todo encendido.
    public static let interna = Modules(cuerpo: true, comida: true, fogar: true)

    /// Todas las combinaciones, para probar el arranque de cada una.
    public static let todas: [Modules] = [false, true].flatMap { c in
        [false, true].flatMap { co in [false, true].map { f in Modules(cuerpo: c, comida: co, fogar: f) } }
    }

    /// Sin Cuerpo desaparecen Cuerpo y Comida (3 pestañas); sin Comida queda Cuerpo (4).
    public var tabs: [Tab] {
        var t: [Tab] = [.hoy, .plan, .ambitos]
        if cuerpo { t.append(.cuerpo) }
        if cuerpo && comida { t.append(.comida) }
        return t
    }
}

public enum Tab: String, CaseIterable, Hashable, Sendable {
    case hoy, plan, ambitos, cuerpo, comida

    public var titulo: String {
        switch self {
        case .hoy: "Hoy"
        case .plan: "Plan"
        case .ambitos: "Ámbitos"
        case .cuerpo: "Cuerpo"
        case .comida: "Comida"
        }
    }
}
