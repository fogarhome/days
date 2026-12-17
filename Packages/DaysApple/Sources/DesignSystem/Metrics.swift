import SwiftUI

/// Espaciado y radios (DESIGN.md §2.4). En pt.
public enum Espacio {
    public static let margen: CGFloat = 16
    public static let grupo: CGFloat = 20
    public static let filaHecha: CGFloat = 34
    public static let elementoEnGrupo: CGFloat = 6
    public static let toqueMinimo: CGFloat = 44
    public static let ptPorHora: CGFloat = 60
    public static let hipnograma: CGFloat = 160
    /// Lado del anillo pequeño (fila de hoy y tarjetas del Resumen).
    public static let anilloPequeno: CGFloat = 80
    /// Icono decorativo grande (pantallas de estado como VuelveATuApp).
    public static let iconoGrande: CGFloat = 48
    /// Gráfica semanal de barras (Estrés y energía).
    public static let graficaCorta: CGFloat = 120
    /// SF Symbol en teclas del teclado de dictado.
    public static let iconoTecla: CGFloat = 16
    /// Icono del micro en el teclado de dictado (escala con .title2).
    public static let iconoMicro: CGFloat = 28
    /// Padding horizontal de pastillas (botón «Insertar último dictado»).
    public static let pastillaH: CGFloat = 12
}

public enum Radio {
    public static let asa: CGFloat = 3
    public static let enMarcha: CGFloat = 14
    public static let panel: CGFloat = 26
    public static let pestanaActiva: CGFloat = 27
    public static let tabBar: CGFloat = 31
    /// Teclas del teclado de dictado.
    public static let tecla: CGFloat = 5
}

/// Grosor de trazo (bordes y contornos).
public enum Trazo {
    public static let fino: CGFloat = 1
    /// Línea de rejilla de los ejes (Charts AxisGridLine).
    public static let rejilla: CGFloat = 0.5
}

/// Movimiento (DESIGN.md §5): ease-out, menos de 300 ms, sin bucles.
public enum Movimiento {
    public static let pulsado: CGFloat = 0.97
    public static let estandar = Animation.easeOut(duration: 0.25)
    /// Con Reducir movimiento: fundidos de 200 ms.
    public static let reducido = Animation.easeOut(duration: 0.2)
}

extension Font {
    /// Voz de Chispa: Source Serif 4 cursiva 15, escalada con .subheadline.
    // shortcut: serif del sistema hasta empaquetar Source Serif 4 (licencia OFL, falta añadir el archivo).
    public static let chispa = Font.system(.subheadline, design: .serif).italic()
}
