/// Tipo de ancla en el día (DESIGN.md §4, Plan).
public enum Ancla: Sendable, Hashable {
    /// Candado cerrado: nunca se mueve, tampoco el agente.
    case fija
    /// Candado abierto (entrenos, comidas): se mueve con un toque largo.
    case suave

    public var laPuedeMoverElAgente: Bool { self == .suave }
}
