#if !TIENDA
import AVFoundation
import Dictado
import Foundation
import UIKit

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
    private var toma: TomaEnCurso?
    /// La toma anterior, que puede seguir esperando su texto: nunca hay dos conexiones a la vez.
    private var ultimaTranscripcion: Task<CierreToma, Never>?
    private var ultimaPeticion: UUID?
    private var temporizadorSesion: Task<Void, Never>?
    private var limiteToma: Task<Void, Never>?
    private var observadorOrden: AnyObject?
    private var observadores: [NSObjectProtocol] = []

    private struct TomaEnCurso {
        let id: UUID
        let audio: AsyncStream<[Float]>.Continuation
        let transcripcion: Task<CierreToma, Never>
    }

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

        // Una llamada o Siri apagan el micrófono: se entrega lo dicho y se cierra la sesión.
        observadores.append(NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] notificacion in
            let tipoRaw = notificacion.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard tipoRaw.flatMap(AVAudioSession.InterruptionType.init(rawValue:)) == .began else { return }
            Task { @MainActor [weak self] in
                guard let self, self.grabadora != nil else { return }
                self.cerrarSesion()
            }
        })

        // Al poner o quitar auriculares el motor se para: se vuelve a encender.
        observadores.append(NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let grabadora = self.grabadora, !grabadora.enMarcha else { return }
                do { try grabadora.reiniciar() } catch {
                    self.cerrarSesion()
                }
            }
        })

        // Al arrancar no hay sesión: borra lo que dejó una ejecución anterior.
        publicar(estado)
        caducarResultado()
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

        guard ultimaPeticion != id else { return }
        ultimaPeticion = id

        guard await AVAudioApplication.requestRecordPermission() else {
            publicar(.sinPermisoMicro)
            return
        }

        // El teclado solo abre days si no le ha contestado: la toma que hubiera se queda sin dueño.
        cancelarToma()

        // Antes de encender: el micrófono puede tardar y la persona no debe ver Hoy sin más.
        publicar(.sinSesion)
        mostrarVuelve = true
        grabadora?.apagar()
        let grabadora = Grabadora { [weak self] in self?.recibir($0) }
        self.grabadora = nil
        let encendida = await encender(grabadora, id: id)
        // Mientras tanto pudo tocar «Terminar sesión» o llegar otra petición.
        guard mostrarVuelve, ultimaPeticion == id else {
            if encendida { grabadora.apagar() }
            return
        }
        guard encendida else {
            publicar(.noDisponible)
            return
        }
        self.grabadora = grabadora
        // Se empieza ya: al volver a su app, la persona solo tiene que hablar.
        empezarToma(id: id)
    }

    /// Recién abierta, la app puede no estar activa todavía y iOS niega el micrófono un instante.
    private func encender(_ grabadora: Grabadora, id: UUID) async -> Bool {
        for intento in 0..<5 {
            if intento > 0 { try? await Task.sleep(for: .milliseconds(300)) }
            guard mostrarVuelve, ultimaPeticion == id else { return false }
            if (try? grabadora.encender()) != nil { return true }
        }
        return false
    }

    /// Empieza una toma. El audio se guarda desde ya, aunque la conexión aún no esté lista.
    func empezarToma(id: UUID) {
        guard toma == nil else { return }
        guard let proveedor = crearProveedor() else {
            cerrarSesion()
            publicar(.sinConfigurar)
            return
        }

        let (trozos, audio) = AsyncStream.makeStream(of: [Float].self)
        let anterior = ultimaTranscripcion
        let transcripcion = Task { [weak self] in
            _ = await anterior?.value
            guard let conexion = try? await proveedor.empezarToma() else {
                self?.fallo(id: id)
                return CierreToma(texto: "", completo: false, motivo: .noDisponible)
            }
            for await trozo in trozos {
                guard !Task.isCancelled else { break }
                guard await conexion.enviar(trozo) else {
                    self?.corte(id: id)
                    break
                }
            }
            return await conexion.terminar()
        }
        toma = TomaEnCurso(id: id, audio: audio, transcripcion: transcripcion)
        ultimaTranscripcion = transcripcion
        publicar(.escuchando)
        reiniciarTemporizadorSesion()
        limiteToma?.cancel()
        limiteToma = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Compartido.tomaMax))
            guard !Task.isCancelled, let self, self.toma?.id == id else { return }
            self.cerrarSesion()
        }
    }

    /// Para la toma en curso, espera el texto y lo deja para el teclado.
    func pararToma() async {
        guard let toma else { return }
        self.toma = nil
        toma.audio.finish()
        publicar(.transcribiendo)

        // Con el micrófono apagado, iOS podría dormir la app antes de que llegue el texto.
        let segundoPlano = UIApplication.shared.beginBackgroundTask()
        defer { UIApplication.shared.endBackgroundTask(segundoPlano) }
        let limite = Task {
            try await Task.sleep(for: .seconds(Compartido.textoMax))
            toma.transcripcion.cancel()
        }
        let cierre = await toma.transcripcion.value
        limite.cancel()
        if !cierre.texto.isEmpty || cierre.motivo == .terminado {
            canal.escribir(
                ResultadoDictado(id: toma.id, texto: cierre.texto, completo: cierre.completo, hora: Date()),
                clave: Compartido.claveResultado
            )
            canal.avisar(Compartido.avisoResultado)
            caducarResultado()
        }

        // Mientras llegaba el texto pudo empezar otra toma o cerrarse la sesión.
        guard self.toma == nil else { return }
        switch cierre.motivo {
        case .terminado: publicar(estadoDeReposo)
        case .noDisponible: publicar(.noDisponible)
        case .credencial:
            cerrarSesion()
            ajustes.olvidar()
            publicar(.sinConfigurar)
        }
        if grabadora != nil { reiniciarTemporizadorSesion() }
    }

    /// Deja la toma en curso sin escribir nada.
    func cancelarToma() {
        guard let toma else { return }
        self.toma = nil
        toma.audio.finish()
        toma.transcripcion.cancel() // corta la conexión: lo descartado no se envía
        publicar(estadoDeReposo)
    }

    /// Cierra la sesión: apaga el micrófono y entrega lo que se estuviera dictando.
    func cerrarSesion() {
        temporizadorSesion?.cancel()
        temporizadorSesion = nil
        grabadora?.apagar()
        grabadora = nil
        mostrarVuelve = false
        if toma != nil {
            Task { await pararToma() }
        } else if estado == .listo {
            publicar(.sinSesion)
        }
    }

    func limpiar() {
        temporizadorSesion?.cancel()
        temporizadorSesion = nil
        observadores.forEach(NotificationCenter.default.removeObserver)
        observadores = []
        observadorOrden = nil
    }

    // MARK: - Privado

    private func procesarOrden() async {
        guard let orden: OrdenDictado = canal.leer(OrdenDictado.self, clave: Compartido.claveOrden) else {
            return
        }
        switch orden.tipo {
        case .empezar:
            // Sin micrófono encendido no se responde: el teclado abrirá days.
            guard grabadora != nil else { return }
            empezarToma(id: orden.id)
        case .parar: await pararToma()
        case .cancelar: cancelarToma()
        }
    }

    private var estadoDeReposo: EstadoDictado { grabadora == nil ? .sinSesion : .listo }

    func recibir(_ muestras: [Float]) {
        guard let toma else { return } // fuera de una toma, el audio se tira
        toma.audio.yield(muestras)
        canal.escribirNivel(Self.nivel(muestras))
    }

    /// Volumen de 0 a 1: de −50 dB (silencio) a −10 dB (voz alta).
    static func nivel(_ muestras: [Float]) -> Double {
        guard !muestras.isEmpty else { return 0 }
        let media = muestras.reduce(0) { $0 + Double($1 * $1) } / Double(muestras.count)
        guard media > 0 else { return 0 }
        return min(1, max(0, (10 * log10(media) + 50) / 40))
    }

    /// No se pudo conectar mientras la persona hablaba: se dice ya, sin esperar a que pare.
    private func fallo(id: UUID) {
        guard toma?.id == id else { return }
        toma?.audio.finish()
        toma = nil
        publicar(.noDisponible)
    }

    /// El servidor ha cortado a media toma: se entrega lo llegado en vez de seguir «escuchando».
    private func corte(id: UUID) {
        guard toma?.id == id else { return }
        Task { await pararToma() }
    }

    /// Lo dictado no se queda guardado: pasado su plazo, se borra.
    private func caducarResultado() {
        guard let resultado = canal.leer(ResultadoDictado.self, clave: Compartido.claveResultado) else { return }
        Task { [canal] in
            let queda = Compartido.resultadoVigente - Date().timeIntervalSince(resultado.hora)
            if queda > 0 { try? await Task.sleep(for: .seconds(queda)) }
            guard canal.leer(ResultadoDictado.self, clave: Compartido.claveResultado)?.id == resultado.id else { return }
            canal.borrar(clave: Compartido.claveResultado)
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
            guard !Task.isCancelled, let self else { return }
            // Una toma larga no cuenta como inactividad.
            if self.toma != nil { self.reiniciarTemporizadorSesion() } else { self.cerrarSesion() }
        }
    }
}
#endif
