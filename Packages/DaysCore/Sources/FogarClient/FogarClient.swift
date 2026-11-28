import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Cliente del gateway de Fogar (opcional). La URL la pone cada usuario; nunca va en el código.
public struct FogarClient: Sendable {
    public let base: URL

    public init(base: URL) { self.base = base }

    /// Petición a la API de la app, `/app/v1/<ruta>`.
    public func request(_ ruta: String) -> URLRequest {
        var r = URLRequest(url: base.appending(path: "app/v1").appending(path: ruta))
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        return r
    }
}
