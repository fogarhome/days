/// Texto corto de una duración para la interfaz (DESIGN.md §2.2):
/// «32 min», «1 h», «1 h 20», «2 h 50». Cero o negativo da «0 min».
public func textoDuracion(minutos: Int) -> String {
    guard minutos > 0 else { return "0 min" }
    let horas = minutos / 60
    let resto = minutos % 60
    if horas == 0 { return "\(resto) min" }
    if resto == 0 { return "\(horas) h" }
    return "\(horas) h \(resto)"
}
