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
    private var idToma: UUID?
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
                DispatchQueue.main.async { self?.actualizar() }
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
        if estado.aspecto == .transcribiendo {
            esperar(Compartido.esperaTexto, sigue: .transcribiendo) { $0.darPorCerrada() }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        tecladoVisible = false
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

    private func repintar() { host?.rootView = crearVista() }

    private func aspectoActual() -> TecladoDictado.Aspecto {
        guard hasFullAccess else { return .sinAccesoCompleto }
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
        let id = UUID()
        idToma = id
        canal.escribir(OrdenDictado(tipo: .empezar, id: id), clave: Compartido.claveOrden)
        canal.avisar(Compartido.avisoOrden)
        // iOS pudo cerrar days sin que se enterara nadie: si no contesta, se abre.
        esperar(Compartido.esperaRespuesta, sigue: compartido) { $0.abrirSesion() }
    }

    /// Un teclado no puede usar el micrófono: lo enciende days, que se abre un momento.
    private func abrirSesion() {
        let id = UUID()
        idToma = id
        canal.escribir(PeticionDictado(id: id, hora: Date()), clave: Compartido.clavePeticion)
        abrir(URL(string: "days://dictar?id=\(id.uuidString)")!)
    }

    private func ordenarATomaActual(_ tipo: OrdenDictado.Tipo) {
        // iOS puede volver a crear el teclado al regresar de days: entonces el id está en el canal.
        let id = idToma ?? canal.leer(PeticionDictado.self, clave: Compartido.clavePeticion)?.id ?? UUID()
        canal.escribir(OrdenDictado(tipo: tipo, id: id), clave: Compartido.claveOrden)
        canal.avisar(Compartido.avisoOrden)
        esperar(Compartido.esperaRespuesta, sigue: .escuchando) { $0.darPorCerrada() }
    }

    /// Si pasado `segundos` el estado compartido sigue igual, days no ha contestado.
    private func esperar(
        _ segundos: TimeInterval, sigue: EstadoDictado, si noResponde: @escaping (ControladorTeclado) -> Void
    ) {
        espera?.cancel()
        espera = Task { [weak self] in
            try? await Task.sleep(for: .seconds(segundos))
            guard !Task.isCancelled, let self else { return }
            if self.estadoCompartido == sigue {
                noResponde(self)
            } else if self.estadoCompartido == .transcribiendo {
                self.esperar(Compartido.esperaTexto, sigue: .transcribiendo) { $0.darPorCerrada() }
            }
        }
    }

    private func darPorCerrada() {
        defaults.set(EstadoDictado.sinSesion.rawValue, forKey: Compartido.claveEstado)
        actualizar()
    }

    // MARK: - Resultados

    /// El último dictado, si es de este teclado, es reciente y no se ha escrito ya.
    private var resultadoPendiente: ResultadoDictado? {
        guard hasFullAccess,
              let resultado = canal.leer(ResultadoDictado.self, clave: Compartido.claveResultado),
              !resultado.texto.isEmpty, resultado.vigente(ahora: Date()),
              defaults.string(forKey: Compartido.claveResultadoUsado) != resultado.id.uuidString,
              resultado.id == canal.leer(PeticionDictado.self, clave: Compartido.clavePeticion)?.id
                || resultado.id == canal.leer(OrdenDictado.self, clave: Compartido.claveOrden)?.id
        else { return nil }
        return resultado
    }

    private func procesarResultado() {
        if tecladoVisible, let resultadoPendiente { insertar(resultadoPendiente) } else { actualizar() }
    }

    private func insertar(_ resultado: ResultadoDictado) {
        defaults.set(resultado.id.uuidString, forKey: Compartido.claveResultadoUsado)
        textDocumentProxy.insertText(
            Escritura.separado(resultado.texto, antes: textDocumentProxy.documentContextBeforeInput)
        )
        actualizarMayusculas()
        actualizar()
        guard !resultado.completo else { return }
        estado.aspecto = .faltaFinal
        repintar()
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.actualizar() }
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
