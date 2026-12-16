#if !TIENDA
import AVFoundation
import Dictado
import Foundation

/// Servicio de dictado: coordina la grabadora, el proveedor y el canal compartido.
/// Solo conoce `any ProveedorDictado`, nunca el gateway.
@MainActor @Observable
final class ServicioDictado {
    private let ajustes: AjustesDictado
    private let canal: CanalCompartido
    private let crearProveedor: @MainActor () -> (any ProveedorDictado)?

    private(set) var estado: EstadoDictado = .sinConfigurar
    private(set) var mostrarVuelve = false

    private var grabadora: Grabadora?
    private var tomaActual: (any TomaDictado)?
    private var idTomaActual: UUID?
    private var temporizadorSesion: Task<Void, Never>?
    private var observadorOrden: AnyObject?
    private var observadorInterrupcion: NSObjectProtocol?

    init(
        ajustes: AjustesDictado,
        canal: CanalCompartido,
        proveedor: @escaping @MainActor () -> (any ProveedorDictado)?
    ) {
        self.ajustes = ajustes
        self.canal = canal
        self.crearProveedor = proveedor
        self.estado = ajustes.configurado ? .sinSesion : .sinConfigurar

        // Escuchar órdenes del teclado
        observadorOrden = canal.observar(Compartido.avisoOrden) { [weak self] in
            Task { @MainActor [weak self] in
                await self?.procesarOrden()
            }
        }

        // Escuchar interrupciones de audio (llamada, Siri…)
        observadorInterrupcion = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notificacion in
            let tipoRaw = notificacion.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let esComienzo = tipoRaw.flatMap(AVAudioSession.InterruptionType.init(rawValue:)) == .began
            guard esComienzo else { return }
            Task { @MainActor [weak self] in
                guard let self, self.tomaActual != nil else { return }
                await self.pararToma()
            }
        }
    }

    // MARK: - API pública

    /// Abre una sesión de dictado desde `days://dictar?id=<uuid>`.
    func abrir(url: URL) async {
        guard url.scheme == "days",
              url.host == "dictar",
              let componentes = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let idStr = componentes.queryItems?.first(where: { $0.name == "id" })?.value,
              let id = UUID(uuidString: idStr) else {
            return
        }

        // Validar petición
        guard let peticion: PeticionDictado = canal.leer(PeticionDictado.self, clave: Compartido.clavePeticion),
              peticion.valida(id: id, ahora: Date()) else {
            return
        }

        // Pedir permiso de micrófono si hace falta
        let permiso: Bool = await withCheckedContinuation { cont in
            AVAudioSession.sharedInstance().requestRecordPermission { concedido in
                cont.resume(returning: concedido)
            }
        }
        guard permiso else {
            publicar(.sinPermisoMicro)
            return
        }

        // Encender grabadora
        let grabadora = Grabadora { [weak self] muestras in
            Task { @MainActor [weak self] in
                await self?.tomaActual?.enviar(muestras)
            }
        }
        do {
            try grabadora.encender()
        } catch {
            publicar(.noDisponible)
            return
        }
        self.grabadora = grabadora

        mostrarVuelve = true
        publicar(.listo)
        reiniciarTemporizadorSesion()
    }

    /// Empieza una nueva toma de dictado.
    func empezarToma() async {
        guard tomaActual == nil else { return }

        // Leer la orden del canal para obtener el id
        let orden: OrdenDictado? = canal.leer(OrdenDictado.self, clave: Compartido.claveOrden)
        let id = orden?.id ?? UUID()

        guard let proveedor = crearProveedor() else {
            publicar(.noDisponible)
            return
        }

        do {
            let toma = try await proveedor.empezarToma()
            tomaActual = toma
            idTomaActual = id
            publicar(.escuchando)
            reiniciarTemporizadorSesion()
        } catch {
            publicar(.noDisponible)
        }
    }

    /// Para la toma en curso.
    func pararToma() async {
        guard let toma = tomaActual else { return }
        let id = idTomaActual ?? UUID()
        tomaActual = nil
        idTomaActual = nil

        publicar(.transcribiendo)

        let cierre = await toma.terminar()

        switch cierre.motivo {
        case .terminado:
            publicar(.listo)
        case .noDisponible:
            publicar(.noDisponible)
        case .credencial:
            ajustes.olvidar()
            publicar(.sinConfigurar)
        }

        // Escribir resultado si hay texto
        if !cierre.texto.isEmpty || cierre.motivo == .terminado {
            let resultado = ResultadoDictado(
                id: id,
                texto: cierre.texto,
                completo: cierre.completo,
                hora: Date()
            )
            canal.escribir(resultado, clave: Compartido.claveResultado)
            canal.avisar(Compartido.avisoResultado)
        }

        reiniciarTemporizadorSesion()
    }

    /// Cierra la sesión de dictado por completo.
    func cerrarSesion() {
        temporizadorSesion?.cancel()
        temporizadorSesion = nil

        if let toma = tomaActual {
            let id = idTomaActual ?? UUID()
            tomaActual = nil
            idTomaActual = nil
            let canal = self.canal
            Task {
                let cierre = await toma.terminar()
                if !cierre.texto.isEmpty {
                    let resultado = ResultadoDictado(
                        id: id,
                        texto: cierre.texto,
                        completo: cierre.completo,
                        hora: Date()
                    )
                    canal.escribir(resultado, clave: Compartido.claveResultado)
                    canal.avisar(Compartido.avisoResultado)
                }
            }
        }

        grabadora?.apagar()
        grabadora = nil
        mostrarVuelve = false
        publicar(.sinSesion)
    }

    func limpiar() {
        temporizadorSesion?.cancel()
        temporizadorSesion = nil
        if let obs = observadorInterrupcion {
            NotificationCenter.default.removeObserver(obs)
            observadorInterrupcion = nil
        }
        observadorOrden = nil
    }

    // MARK: - Privado

    private func procesarOrden() async {
        guard let orden: OrdenDictado = canal.leer(OrdenDictado.self, clave: Compartido.claveOrden) else {
            return
        }
        switch orden.tipo {
        case .empezar:
            await empezarToma()
        case .parar:
            await pararToma()
        }
    }

    private func publicar(_ nuevo: EstadoDictado) {
        estado = nuevo
        ajustes.publicarEstado(nuevo)
    }

    private func reiniciarTemporizadorSesion() {
        temporizadorSesion?.cancel()
        temporizadorSesion = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Compartido.sesionInactivaMax))
            guard !Task.isCancelled else { return }
            self?.cerrarSesion()
        }
    }
}
#endif
