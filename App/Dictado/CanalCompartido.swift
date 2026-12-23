#if !TIENDA
import Dictado
import Foundation

/// Canal de comunicación entre la app y el teclado vía UserDefaults del grupo
/// y notificaciones Darwin (CFNotificationCenter).
final class CanalCompartido: @unchecked Sendable {
    private let defaults: UserDefaults

    init() {
        self.defaults = UserDefaults(suiteName: Compartido.grupo)
            ?? UserDefaults.standard
    }

    /// Inicializador para tests con una suite propia.
    init(suiteName: String) {
        self.defaults = UserDefaults(suiteName: suiteName)
            ?? UserDefaults.standard
    }

    func escribir<T: Codable>(_ valor: T, clave: String) {
        let data = try? JSONEncoder().encode(valor)
        defaults.set(data, forKey: clave)
    }

    func leer<T: Codable>(_ tipo: T.Type, clave: String) -> T? {
        guard let data = defaults.data(forKey: clave) else { return nil }
        return try? JSONDecoder().decode(tipo, from: data)
    }

    func borrar(clave: String) { defaults.removeObject(forKey: clave) }

    var nivel: Double { defaults.double(forKey: Compartido.claveNivel) }
    func escribirNivel(_ nivel: Double) { defaults.set(nivel, forKey: Compartido.claveNivel) }

    func avisar(_ nombre: String) {
        let centro = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterPostNotification(
            centro,
            CFNotificationName(nombre as CFString),
            nil,
            nil,
            true
        )
    }

    /// Observa una notificación Darwin. Soltar el token devuelto deja de observar.
    func observar(_ nombre: String, _ alRecibir: @escaping @Sendable () -> Void) -> AnyObject {
        ObservadorDarwin(nombre: nombre, alRecibir: alRecibir)
    }
}

// MARK: - Observador Darwin

private final class ObservadorDarwin: @unchecked Sendable {
    private let nombre: CFNotificationName
    private let alRecibir: @Sendable () -> Void

    init(nombre: String, alRecibir: @escaping @Sendable () -> Void) {
        self.nombre = CFNotificationName(nombre as CFString)
        self.alRecibir = alRecibir
        let centro = CFNotificationCenterGetDarwinNotifyCenter()
        let puntero = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterAddObserver(
            centro,
            puntero,
            { _, observador, _, _, _ in
                guard let observador else { return }
                let yo = Unmanaged<ObservadorDarwin>.fromOpaque(observador)
                    .takeUnretainedValue()
                yo.alRecibir()
            },
            nombre as CFString,
            nil,
            .deliverImmediately
        )
    }

    deinit {
        let centro = CFNotificationCenterGetDarwinNotifyCenter()
        let puntero = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterRemoveObserver(centro, puntero, nombre, nil)
    }
}
#endif
