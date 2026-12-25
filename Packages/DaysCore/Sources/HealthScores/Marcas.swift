/// Anillo de Recuperación de 50 marcas: 1 marca = 2 puntos, siempre redondeando hacia abajo (DESIGN.md §4, Cuerpo).
public func marcasEncendidas(puntuacion: Int, marcas: Int = 50) -> Int {
    let p = min(max(puntuacion, 0), 100)
    return p * marcas / 100
}
