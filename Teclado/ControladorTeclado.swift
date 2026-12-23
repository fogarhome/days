#if !TIENDA
import DesignSystem
import Dictado
import SwiftUI
import UIKit

/// Controlador del teclado de days (app-extension, com.apple.keyboard-service).
/// Aloja TecladoDictado (SwiftUI) y coordina el canal compartido con la app, que es quien graba.
final class ControladorTeclado: UIInputViewController {

    // MARK: - Estado

    private let canal = CanalCompartido()
    private let defaults = UserDefaults(suiteName: Compartido.grupo) ?? .standard

    private var estado = TecladoDictado.Estado(aspecto: .configurar)
    private var tecladoVisible = false
    private var faltaFinalHasta = Date.distantPast
    private var ultimoEspacio = Date.distantPast

    private var observadores: [AnyObject] = []
    private var espera: Task<Void, Never>?
    private var nivel: Timer?
    private var host: UIHostingController<TecladoDictado>?

    // MARK: - Ciclo de vida

    override func loadView() {
        // `UIInputView` propio para que suene el clic de las teclas.
        inputView = VistaTeclado(frame: .zero, inputViewStyle: .keyboard)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        montarVista()
        observadores = [
            canal.observar(Compartido.avisoEstado) { [weak self] in
                DispatchQueue.main.async { self?.recibirEstado() }
            },
            canal.observar(Compartido.avisoResultado) { [weak self] in
                DispatchQueue.main.async { self?.procesarResultado() }
            },
        ]
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        actualizar()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        tecladoVisible = true
        actualizar()
        esperarTexto()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        tecladoVisible = false
        espera?.cancel()
        nivel?.invalidate()
        nivel = nil
    }

    override func textDidChange(_ textInput: (any UITextInput)?) {
        super.textDidChange(textInput)
        actualizarMayusculas()
        actualizar()
    }

    // MARK: - Vista

    private func montarVista() {
        let host = UIHostingController(rootView: crearVista())
        host.view.translatesAutoresizingMaskIntoConstraints = false
        host.view.backgroundColor = .clear
        addChild(host)
        view.addSubview(host.view)
        let alto = host.view.heightAnchor.constraint(equalToConstant: Espacio.altoTeclado)
        alto.priority = .init(999) // el sistema pone un alto provisional al aparecer
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            alto,
        ])
        host.didMove(toParent: self)
        self.host = host
    }

    private func crearVista() -> TecladoDictado {
        TecladoDictado(estado: estado) { [weak self] in self?.hacer($0) }
    }

    /// Relee el estado compartido y repinta.
    private func actualizar() {
        estado.aspecto = aspectoActual()
        estado.globo = needsInputModeSwitchKey
        estado.intro = intro
        estado.ultimoDictado = resultadoPendiente != nil
        overrideUserInterfaceStyle = textDocumentProxy.keyboardAppearance == .dark ? .dark : .unspecified
        vigilarNivel(estado.aspecto == .escuchando && tecladoVisible)
        repintar()
    }

    /// days ha contestado, aunque el estado acabe siendo el mismo de antes.
    private func recibirEstado() {
        espera?.cancel()
        esperarTexto()
        actualizar()
    }

    private func repintar() { host?.rootView = crearVista() }

    private func aspectoActual() -> TecladoDictado.Aspecto {
        guard hasFullAccess else { return .sinAccesoCompleto }
        if faltaFinalHasta > Date() { return .faltaFinal }
        switch estadoCompartido {
        case nil, .sinConfigurar, .sinPermisoMicro: return .configurar
        case .sinSesion, .listo: return .listo
        case .escuchando: return .escuchando
        case .transcribiendo: return .transcribiendo
        case .noDisponible: return .noDisponible
        }
    }

    private var estadoCompartido: EstadoDictado? {
        defaults.string(forKey: Compartido.claveEstado).flatMap(EstadoDictado.init(rawValue:))
    }

    private var intro: TecladoDictado.Intro {
        switch textDocumentProxy.returnKeyType {
        case .search, .google, .yahoo: .buscar
        case .go, .join, .route, .next, .continue: .ir
        case .send: .enviar
        case .done: .hecho
        default: .salto
        }
    }

    private func vigilarNivel(_ activo: Bool) {
        guard activo else {
            nivel?.invalidate()
            nivel = nil
            return
        }
        guard nivel == nil else { return }
        nivel = .scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.estado.nivel = self.canal.nivel
                self.repintar()
            }
        }
    }

    // MARK: - Acciones

    private func hacer(_ accion: TecladoDictado.Accion) {
        switch accion {
        case .escribir, .espacio, .borrar, .intro, .mayusculas: UIDevice.current.playInputClick()
        default: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }

        switch accion {
        case .escribir(let texto):
            textDocumentProxy.insertText(texto)
            if estado.mayusculas == .una { estado.mayusculas = .no }
        case .espacio: espacio()
        case .borrar: textDocumentProxy.deleteBackward()
        case .intro: textDocumentProxy.insertText("\n")
        case .mayusculas: estado.mayusculas = estado.mayusculas == .no ? .una : .no
        case .bloquearMayusculas: estado.mayusculas = .bloqueo
        case .globo: advanceToNextInputMode()
        case .dictar: dictar()
        case .parar: ordenarATomaActual(.parar)
        case .cancelar: ordenarATomaActual(.cancelar)
        case .ajustes: abrir(URL(string: "days://dictado")!)
        case .insertarUltimo: if let resultadoPendiente { insertar(resultadoPendiente) }
        }

        switch accion {
        case .espacio, .borrar, .intro: actualizarMayusculas()
        default: break
        }
        repintar()
    }

    private func espacio() {
        let ahora = Date()
        if ahora.timeIntervalSince(ultimoEspacio) < 0.7,
           Escritura.dobleEspacioEsPunto(antes: textDocumentProxy.documentContextBeforeInput) {
            textDocumentProxy.deleteBackward()
            textDocumentProxy.insertText(". ")
            ultimoEspacio = .distantPast
        } else {
            textDocumentProxy.insertText(" ")
            ultimoEspacio = ahora
        }
    }

    private func actualizarMayusculas() {
        guard estado.mayusculas != .bloqueo else { return }
        let automaticas = (textDocumentProxy.autocapitalizationType ?? .sentences) == .sentences
        estado.mayusculas = automaticas
            && Escritura.empiezaFrase(antes: textDocumentProxy.documentContextBeforeInput) ? .una : .no
    }

    // MARK: - Dictado

    private func dictar() {
        guard hasFullAccess, let compartido = estadoCompartido,
              compartido != .sinConfigurar, compartido != .sinPermisoMicro else {
            abrir(URL(string: "days://dictado")!)
            return
        }
        guard compartido != .sinSesion else {
            abrirSesion()
            return
        }
        faltaFinalHasta = .distantPast
        // iOS pudo cerrar days sin que se enterara nadie: si no contesta, se abre.
        mandar(OrdenDictado(tipo: .empezar, id: UUID())) { $0.abrirSesion() }
    }

    /// Un teclado no puede usar el micrófono: lo enciende days, que se abre un momento.
    private func abrirSesion() {
        let id = UUID()
        canal.escribir(PeticionDictado(id: id, hora: Date()), clave: Compartido.clavePeticion)
        abrir(URL(string: "days://dictar?id=\(id.uuidString)")!)
    }

    private func ordenarATomaActual(_ tipo: OrdenDictado.Tipo) {
        mandar(.paraTomaActual(
            tipo,
            orden: canal.leer(OrdenDictado.self, clave: Compartido.claveOrden),
            peticion: canal.leer(PeticionDictado.self, clave: Compartido.clavePeticion)
        )) { $0.darPorCerrada() }
    }

    private func mandar(_ orden: OrdenDictado, siNoResponde: @escaping (ControladorTeclado) -> Void) {
        canal.escribir(orden, clave: Compartido.claveOrden)
        esperar(Compartido.esperaRespuesta, siNoResponde: siNoResponde)
        canal.avisar(Compartido.avisoOrden)
    }

    private func esperarTexto() {
        guard estadoCompartido == .transcribiendo else { return }
        esperar(Compartido.esperaTexto) { $0.darPorCerrada() }
    }

    /// Cualquier aviso de estado de days cancela la espera (`recibirEstado`).
    private func esperar(_ segundos: TimeInterval, siNoResponde: @escaping (ControladorTeclado) -> Void) {
        espera?.cancel()
        espera = Task { [weak self] in
            try? await Task.sleep(for: .seconds(segundos))
            guard !Task.isCancelled, let self else { return }
            siNoResponde(self)
        }
    }

    private func darPorCerrada() {
        guard estadoCompartido == .escuchando || estadoCompartido == .transcribiendo else { return }
        defaults.set(EstadoDictado.sinSesion.rawValue, forKey: Compartido.claveEstado)
        actualizar()
    }

    // MARK: - Resultados

    /// El último dictado, si es de este teclado, es reciente y no se ha escrito ya.
    private var resultadoPendiente: ResultadoDictado? {
        guard hasFullAccess,
              let resultado = canal.leer(ResultadoDictado.self, clave: Compartido.claveResultado) else { return nil }
        // days lo borra a los 2 minutos, salvo si iOS la ha dormido.
        guard resultado.vigente(ahora: Date()) else {
            canal.borrar(clave: Compartido.claveResultado)
            return nil
        }
        guard resultado.pendiente(
            peticion: canal.leer(PeticionDictado.self, clave: Compartido.clavePeticion),
            orden: canal.leer(OrdenDictado.self, clave: Compartido.claveOrden),
            usado: defaults.string(forKey: Compartido.claveResultadoUsado), ahora: Date()
        ) else { return nil }
        return resultado
    }

    private func procesarResultado() {
        if tecladoVisible, let resultadoPendiente { insertar(resultadoPendiente) } else { actualizar() }
    }

    private func insertar(_ resultado: ResultadoDictado) {
        defaults.set(resultado.id.uuidString, forKey: Compartido.claveResultadoUsado)
        canal.borrar(clave: Compartido.claveResultado)
        if !resultado.completo { faltaFinalHasta = Date().addingTimeInterval(4) }
        textDocumentProxy.insertText(
            Escritura.separado(resultado.texto, antes: textDocumentProxy.documentContextBeforeInput)
        )
        actualizarMayusculas()
        actualizar()
        guard !resultado.completo else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.1) { [weak self] in self?.actualizar() }
    }

    // MARK: - URL

    /// Un teclado no tiene `UIApplication.shared`: se llega a ella por la cadena de responders.
    /// Tiene que ser `open(_:options:)`; desde iOS 18, `openURL:` no hace nada.
    private func abrir(_ url: URL) {
        var responder: UIResponder? = self
        while let actual = responder {
            if let app = actual as? UIApplication {
                app.open(url, options: [:], completionHandler: nil)
                return
            }
            responder = actual.next
        }
    }
}

private final class VistaTeclado: UIInputView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}
#else
import UIKit

/// Stub vacío para la configuración Tienda (el teclado se quitará de esta build al publicar).
final class ControladorTeclado: UIInputViewController {}
#endif
