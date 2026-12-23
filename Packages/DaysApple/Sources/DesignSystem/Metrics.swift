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
    /// Teclado: medidas del teclado del sistema en vertical.
    public static let iconoTecla: CGFloat = 20
    public static let letraTecla: CGFloat = 24
    public static let altoTecla: CGFloat = 43
    public static let entreTeclas: CGFloat = 6
    public static let entreFilas: CGFloat = 11
    /// Botones redondos de cristal sobre las teclas, con aire alrededor.
    public static let botonCristal: CGFloat = 48
    public static let barraTeclado: CGFloat = 76
    /// Alto total: barra, cuatro filas de teclas y margen inferior.
    public static let altoTeclado: CGFloat = barraTeclado + 4 * altoTecla + 3 * entreFilas + entreTeclas
    /// Padding horizontal de pastillas (botón «Insertar último dictado»).
    public static let pastillaH: CGFloat = 12
}

public enum Radio {
    public static let asa: CGFloat = 3
    public static let enMarcha: CGFloat = 14
    public static let panel: CGFloat = 26
    public static let pestanaActiva: CGFloat = 27
    public static let tabBar: CGFloat = 31
    /// Teclas del teclado.
    public static let tecla: CGFloat = 9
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
