import SwiftUI

/// Valor de un token en sus cuatro variantes (DESIGN.md §2.1), siempre en 0xRRGGBBAA.
public struct Token: Sendable, Equatable {
    public let oscuro: UInt32
    public let claro: UInt32
    public let acOscuro: UInt32
    public let acClaro: UInt32

    /// `ac` sin valor en DESIGN.md («por definir») cae al valor normal.
    public init(_ oscuro: UInt32, _ claro: UInt32, ac acOscuro: UInt32? = nil, _ acClaro: UInt32? = nil) {
        self.oscuro = oscuro
        self.claro = claro
        self.acOscuro = acOscuro ?? oscuro
        self.acClaro = acClaro ?? claro
    }

    public func valor(oscuro esOscuro: Bool, altoContraste ac: Bool) -> UInt32 {
        switch (esOscuro, ac) {
        case (true, false): oscuro
        case (false, false): claro
        case (true, true): acOscuro
        case (false, true): acClaro
        }
    }
}

/// Tokens de color. Nombres = los de DESIGN.md sin el prefijo.
public enum DaysColor {
    // Neutros
    public static let bg = Token(0x0E1116FF, 0xF5F5F1FF, ac: 0x0E1116FF, 0xFFFFFFFF)
    public static let tx = Token(0xF2F3F5FF, 0x121416FF, ac: 0xFFFFFFFF, 0x000000FF)
    public static let tx2 = Token(0xA4A9B1FF, 0x595D62FF, ac: 0xD0D4DAFF, 0x3A3D41FF)
    // abierto: he-hora da 4,4:1 / 3,2:1, por debajo de 4,5:1 en horas pequeñas.
    public static let hora = Token(0x737A85FF, 0x868A8FFF, ac: 0xB4BAC3FF, 0x4A4E53FF)
    public static let eje = Token(0x30353EFF, 0xD3D3CCFF, ac: 0x6B7380FF, 0x73766FFF)
    public static let punto = Token(0x5A616CFF, 0x9A9C98FF) // shortcut: ac por definir en DESIGN.md
    public static let panel = Token(0x161B22FF, 0xEAEAE3FF) // shortcut: ac por definir en DESIGN.md
    public static let glass = Token(0x1E232BC7, 0xFFFFFFC7, ac: 0x1E232BFA, 0xFFFFFFFA)
    public static let glassBorde = Token(0xFFFFFF1F, 0x1214161A, ac: 0xFFFFFF66, 0x00000059)
    public static let sel = Token(0xF2F3F51F, 0x12141612) // shortcut: ac por definir en DESIGN.md

    /// Teclas del teclado, sobre el fondo del sistema. shortcut: falta en DESIGN.md
    public static let tecla = Token(0xFFFFFF33, 0xFFFFFFFF)
    public static let teclaSuave = Token(0xFFFFFF1F, 0x12141624)

    // Ámbitos: el color nunca va solo, siempre con icono o etiqueta.
    public static let prog = Token(0x3CCFB8FF, 0x157A6BFF, ac: 0x5CE6CFFF, 0x0B5A4EFF)
    public static let progTexto = Token(0x3CCFB8FF, 0x0F6A5CFF, ac: 0x5CE6CFFF, 0x0B5A4EFF)
    public static let uned = Token(0x7EA2F5FF, 0x2F5FD0FF, ac: 0xA6C0FFFF, 0x1D47B0FF)
    public static let cuerpo = Token(0xF0935AFF, 0xB8561CFF, ac: 0xFFB083FF, 0x8F3F0EFF)
    /// Pista del anillo de Marcas (`ha-prog-pista`): como el eje.
    public static let progPista = eje
    /// Gráficas: franja «tu normal» (eje al 25 %) y rejilla (eje al 40 %). shortcut: falta en DESIGN.md
    public static let bandaNormal = Token(0x30353E40, 0xD3D3CC40, ac: 0x6B738040, 0x73766F40)
    public static let rejilla = Token(0x30353E66, 0xD3D3CC66, ac: 0x6B738066, 0x73766F66)
    /// Alfas de `cu-m1`…`cu-m6`: la luz del anillo de Cuerpo, de tenue a pleno.
    public static let cuerpoLuz: [Double] = [0.35, 0.48, 0.61, 0.74, 0.87, 1]
    public static let comida = Token(0xE0B04AFF, 0xB07A12FF, ac: 0xF2CB6EFF, 0x6E4B06FF)

    // Cuerpo (DESIGN.md §9): neutros grises y un color por dato.
    public static let fondoCuerpo = Token(0x17181BFF, 0xF3F4F6FF, ac: 0x0C0D0FFF, 0xFFFFFFFF)
    /// Translúcida: deja pasar algo del humo. Con más contraste, opaca.
    public static let tarjeta = Token(0x24262BC7, 0xFFFFFFB8, ac: 0x1C1E22FF, 0xFFFFFFFF)
    public static let tinta = Token(0xF5F5F7FF, 0x17181BFF, ac: 0xFFFFFFFF, 0x000000FF)
    public static let tinta2 = Token(0xABAEB6FF, 0x5A5E67FF, ac: 0xD5D7DCFF, 0x3A3D43FF)
    public static let carril = Token(0x363A43FF, 0xCDD2DBFF)
    public static let zona = Token(0x7E8492FF, 0x747B89FF, ac: 0xA4AAB6FF, 0x5A606CFF)
    public static let filoLuz = Token(0xFFFFFF24, 0xFFFFFFFF, ac: 0xFFFFFF80, 0x00000080)
    public static let filo = Token(0xFFFFFF0A, 0x17181B0F, ac: 0xFFFFFF80, 0x00000080)
    /// Botones y casillas sin elegir, sobre una tarjeta o una hoja.
    public static let casilla = Token(0x33363DFF, 0xE6E8EDFF)
    static let apagadoLuz = Token(0x5B5F69FF, 0xB9BDC6FF)
    static let apagadoTrazo = Token(0x868B97FF, 0x737987FF)
    public static let luzRecuperacion = Token(0x2BD07BFF, 0x2BD07BFF)
    public static let luzSueno = Token(0x5C8DFFFF, 0x5C8DFFFF)
    public static let luzEnergia = Token(0xFFC233FF, 0xFFC233FF)
    public static let luzEstres = Token(0x22C7C9FF, 0x22C7C9FF)
    public static let luzEsfuerzo = Token(0xFF6B3DFF, 0xFF6B3DFF)
    public static let trazoRecuperacion = Token(0x2BD07BFF, 0x0A7A42FF)
    public static let trazoSueno = Token(0x5C8DFFFF, 0x2A5BE0FF)
    public static let trazoEnergia = Token(0xFFC233FF, 0x9A6400FF)
    public static let trazoEstres = Token(0x22C7C9FF, 0x0A757AFF)
    public static let trazoEsfuerzo = Token(0xFF6B3DFF, 0xC63A12FF)

    // Fases del sueño: el azul de Sueño en tres tonos. Van siempre con su nombre.
    public static let suenoProfundo = trazoSueno
    public static let suenoLigero = Token(0x496CBFFF, 0x6A8CE7FF)
    public static let suenoREM = Token(0xA5C0FFFF, 0x95ACEBFF)

    // Fogar: noche, hueso y brasa de su marca.
    public static let fogarTarjeta = Token(0x10181AC7, 0xFFFDF9C7, ac: 0x0B1012FF, 0xFFFDF9FF)
    public static let fogarHueso = Token(0xECE6DCFF, 0x0B1012FF, ac: 0xFFFFFFFF, 0x000000FF)
    public static let fogarBoton = Token(0xECE6DC1F, 0x0B101212)
    public static let fogarNoche = Token(0x0B1012FF, 0x0B1012FF)
    public static let fogarSombra = Token(0x2A1512FF, 0x2A1512FF)
    public static let fogarBrasa = Token(0xEE6A2CFF, 0xEE6A2CFF)
    public static let fogarAscua = Token(0xB8361AFF, 0xB8361AFF)
    public static let fogarTrazo = Token(0xECE6DCFF, 0xECE6DCFF)

    /// Solo Chispa y el agente.
    public static let chispa = Token(0xA995FFFF, 0x6B4FD8FF, ac: 0xC6B8FFFF, 0x4F33C4FF)

    /// Tinte de lo en marcha: el ámbito al 11 % en oscuro y al 8 % en claro.
    public static func tinte(_ ambito: Token, _ esquema: ColorScheme) -> Color {
        Color(ambito).opacity(esquema == .dark ? 0.11 : 0.08)
    }
}

extension Color {
    public init(_ token: Token) {
        #if os(iOS)
        self.init(uiColor: UIColor { traits in
            UIColor(rgba: token.valor(
                oscuro: traits.userInterfaceStyle != .light,
                altoContraste: traits.accessibilityContrast == .high
            ))
        })
        #else
        // watchOS siempre es oscuro.
        self.init(uiColor: UIColor(rgba: token.oscuro))
        #endif
    }
}

extension UIColor {
    convenience init(rgba: UInt32) {
        self.init(
            red: CGFloat((rgba >> 24) & 0xFF) / 255,
            green: CGFloat((rgba >> 16) & 0xFF) / 255,
            blue: CGFloat((rgba >> 8) & 0xFF) / 255,
            alpha: CGFloat(rgba & 0xFF) / 255
        )
    }
}
