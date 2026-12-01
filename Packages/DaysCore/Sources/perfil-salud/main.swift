import Foundation
import WatchFalso

// Uso: swift run perfil-salud <export.xml> > perfil.json
// La salida va fuera del repo; nunca se versiona.

guard CommandLine.arguments.count == 2 else {
    fputs("Uso: perfil-salud <ruta a export.xml>\n", stderr)
    exit(1)
}

let ruta = CommandLine.arguments[1]
let url = URL(fileURLWithPath: ruta)

guard FileManager.default.fileExists(atPath: ruta) else {
    fputs("Error: no se encuentra el archivo \(ruta)\n", stderr)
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
    fputs("Error: \(error)\n", stderr)
    exit(1)
}
