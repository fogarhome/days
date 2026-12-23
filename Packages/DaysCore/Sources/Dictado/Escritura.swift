// Reglas de escritura del teclado, sin UIKit.

import Foundation

public enum Escritura {
    /// La siguiente letra va en mayúscula: campo vacío, línea nueva o frase terminada.
    public static func empiezaFrase(antes: String?) -> Bool {
        guard let antes, let ultimo = antes.last else { return true }
        if ultimo.isNewline { return true }
        guard ultimo.isWhitespace else { return "¿¡".contains(ultimo) && empiezaFrase(antes: String(antes.dropLast())) }
        guard let signo = antes.last(where: { !$0.isWhitespace || $0.isNewline }) else { return true }
        return signo.isNewline || ".?!…".contains(signo)
    }

    /// Dos espacios seguidos tras una palabra escriben un punto.
    public static func dobleEspacioEsPunto(antes: String?) -> Bool {
        guard let antes, antes.last == " ", let previo = antes.dropLast().last else { return false }
        return previo.isLetter || previo.isNumber
    }

    /// El texto dictado, separado de lo que ya hay si hace falta.
    public static func separado(_ texto: String, antes: String?) -> String {
        guard let ultimo = antes?.last, !ultimo.isWhitespace, !"¿¡([{«\"".contains(ultimo) else { return texto }
        return " " + texto
    }
}
