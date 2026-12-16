#if !TIENDA
// Textos provisionales del módulo Dictado (hasta su pasada propia de UX copy).

enum TextosDictado {
    static let titulo = "Dictado"
    static let proveedorGateway = "Gateway de Fogar"
    static let direccion = "Direcci\u{00F3}n"
    static let direccionPlaceholder = "servidor.example"
    static let clave = "Clave de aparato"
    static let ayudaClave = "Crea la clave en el servidor con `fogar-gw clients add --name \"days\" --type app`"
    static let guardar = "Guardar"
    static let cambiar = "Cambiar"
    static let olvidar = "Olvidar"
    static let direccionNoValida = "La direcci\u{00F3}n no es v\u{00E1}lida. Escribe el host o https://host[:puerto]."
    static let configurado = "Configurado"

    // VuelveATuApp
    static let vuelveATuApp = "Vuelve a tu app"
    static let vuelveDescripcion = "El micrófono sigue activo. Dicta desde el teclado de days."
    static let escuchando = "Escuchando…"
    static let transcribiendo = "Transcribiendo…"
    static let terminarSesion = "Terminar sesión"

    // Pasos para activar el teclado
    static let activarTeclado = "Activar el teclado"
    static let paso1 = "Abre Ajustes \u{203A} General \u{203A} Teclado \u{203A} Teclados."
    static let paso2 = "Toca \u{00AB}A\u{00F1}adir un teclado\u{00BB} y elige days."
    static let paso3 = "Activa \u{00AB}Permitir acceso completo\u{00BB}."
}
#endif
