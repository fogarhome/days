import Foundation
import WatchFalso

// Uso: swift run perfil-salud <export.xml> > <carpeta fuera del repo>/perfil.json
// El perfil sale de datos personales: se guarda fuera del repo y nunca se versiona.

// FileHandle y no fputs(stderr): en Linux `stderr` es una var global y Swift 6 la rechaza.
func avisar(_ texto: String) {
    FileHandle.standardError.write(Data((texto + "\n").utf8))
}

guard CommandLine.arguments.count == 2 else {
    avisar("Uso: perfil-salud <ruta a export.xml>")
    exit(1)
}

let ruta = CommandLine.arguments[1]
let url = URL(fileURLWithPath: ruta)

guard FileManager.default.fileExists(atPath: ruta) else {
    avisar("Error: no se encuentra el archivo \(ruta)")
    exit(1)
}

let calendario: Calendar = {
    var cal = Calendar(identifier: .gregorian)
    cal.locale = Locale(identifier: "es_ES")
    return cal
}()

do {
    let perfil = try perfilDesdeSalud(xml: url, calendario: calendario)
    let codificador = JSONEncoder()
    codificador.outputFormatting = [.prettyPrinted, .sortedKeys]
    let datos = try codificador.encode(perfil)
    if let json = String(data: datos, encoding: .utf8) {
        print(json)
    }
} catch {
    avisar("Error: \(error)")
    exit(1)
}
