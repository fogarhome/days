#if !TIENDA
import Dictado
import Foundation

/// Configuración persistente del dictado.
/// El tipo y la config del gateway van en UserDefaults de la app;
/// la clave va en el Llavero (cuenta = tipo.rawValue).
@MainActor @Observable
final class AjustesDictado {
    var tipo: TipoProveedor {
        didSet { UserDefaults.standard.set(tipo.rawValue, forKey: Self.claveTipo) }
    }

    var gateway: ConfigGateway? {
        didSet {
            if let gateway {
                let data = try? JSONEncoder().encode(gateway)
                UserDefaults.standard.set(data, forKey: Self.claveGateway)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.claveGateway)
            }
        }
    }

    // En tests el Llavero del simulador no siempre funciona.
    var _configuradoOverride: Bool?

    var configurado: Bool {
        if let override = _configuradoOverride { return override }
        return gateway != nil && Llavero.leer(cuenta: tipo.rawValue) != nil
    }

    init() {
        let tipoGuardado = UserDefaults.standard.string(forKey: Self.claveTipo)
            .flatMap(TipoProveedor.init(rawValue:))
        self.tipo = tipoGuardado ?? .gateway

        if let data = UserDefaults.standard.data(forKey: Self.claveGateway) {
            self.gateway = try? JSONDecoder().decode(ConfigGateway.self, from: data)
        } else {
            self.gateway = nil
        }
    }

    /// Guarda la dirección y la clave. Devuelve `false` si la dirección no es válida.
    func guardarGateway(direccion: String, clave: String) -> Bool {
        guard let base = ConfigGateway.base(desde: direccion) else { return false }
        let config = ConfigGateway(base: base)
        self.gateway = config
        try? Llavero.guardar(clave, cuenta: tipo.rawValue)
        publicarEstado(.sinSesion)
        return true
    }

    /// Borra la configuración y la clave del Llavero.
    func olvidar() {
        gateway = nil
        Llavero.borrar(cuenta: tipo.rawValue)
        publicarEstado(.sinConfigurar)
    }

    /// Publica el estado en el contenedor compartido y avisa con la notificación Darwin.
    func publicarEstado(_ estado: EstadoDictado) {
        guard let defaults = UserDefaults(suiteName: Compartido.grupo) else { return }
        defaults.set(estado.rawValue, forKey: Compartido.claveEstado)
        let centro = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterPostNotification(
            centro,
            CFNotificationName(Compartido.avisoEstado as CFString),
            nil,
            nil,
            true
        )
    }

    // MARK: - Claves de UserDefaults

    private static let claveTipo = "dictado.tipo"
    private static let claveGateway = "dictado.gateway"
}
#endif
