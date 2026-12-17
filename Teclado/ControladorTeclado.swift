#if !TIENDA
import DesignSystem
import Dictado
import SwiftUI
import UIKit

/// Controlador del teclado de dictado (app-extension, com.apple.keyboard-service).
/// Aloja TecladoDictado (SwiftUI) y coordina el canal compartido con la app.
final class ControladorTeclado: UIInputViewController {

    // MARK: - Estado

    private var canal: CanalCompartido!
    private var defaults: UserDefaults!

    private var aspecto: TecladoDictado.Aspecto = .configurar
    private var hayUltimoDictado = false
    private var tecladoVisible = false
    private var idUltimaOrden: UUID?

    private var observadorEstado: AnyObject?
    private var observadorResultado: AnyObject?

    private var hostController: UIHostingController<TecladoDictado>?

    // MARK: - Ciclo de vida

    override func viewDidLoad() {
        super.viewDidLoad()

        canal = CanalCompartido()
        defaults = UserDefaults(suiteName: Compartido.grupo) ?? .standard

        actualizarAspecto()
        montarVista()

        observadorEstado = canal.observar(Compartido.avisoEstado) { [weak self] in
            DispatchQueue.main.async { [weak self] in
                self?.actualizarAspecto()
                self?.actualizarVista()
            }
        }

        observadorResultado = canal.observar(Compartido.avisoResultado) { [weak self] in
            DispatchQueue.main.async { [weak self] in
                self?.procesarResultado()
            }
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        tecladoVisible = true
        actualizarAspecto()
        comprobarResultadoPendiente()
        actualizarVista()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        tecladoVisible = false
    }

    // MARK: - Estado del dictado

    /// Lee el estado del contenedor compartido y traduce a aspecto del teclado.
    private func actualizarAspecto() {
        guard hasFullAccess else {
            aspecto = .sinAccesoCompleto
            return
        }

        guard let raw = defaults.string(forKey: Compartido.claveEstado),
              let estado = EstadoDictado(rawValue: raw) else {
            aspecto = .configurar
            return
        }

        switch estado {
        case .sinConfigurar, .sinPermisoMicro:
            aspecto = .configurar
        case .sinSesion, .listo:
            aspecto = .listo
        case .escuchando:
            aspecto = .escuchando
        case .transcribiendo:
            aspecto = .transcribiendo
        case .noDisponible:
            aspecto = .noDisponible
        }
    }

    // MARK: - Acciones

    private func accionMicro() {
        switch aspecto {
        case .sinAccesoCompleto, .configurar:
            abrirURL(URL(string: "days://dictado")!)

        case .listo:
            let estado = defaults.string(forKey: Compartido.claveEstado)
                .flatMap(EstadoDictado.init(rawValue:))

            if estado == .sinSesion || estado == nil {
                // Sin sesión: petición nueva y abrir days
                let id = UUID()
                let peticion = PeticionDictado(id: id, hora: Date())
                canal.escribir(peticion, clave: Compartido.clavePeticion)
                abrirURL(URL(string: "days://dictar?id=\(id.uuidString)")!)
            } else {
                // Con sesión: orden de empezar
                let id = UUID()
                idUltimaOrden = id
                let orden = OrdenDictado(tipo: .empezar, id: id)
                canal.escribir(orden, clave: Compartido.claveOrden)
                canal.avisar(Compartido.avisoOrden)
            }

        case .escuchando:
            let id: UUID
            if let orden = idUltimaOrden {
                id = orden
            } else if let orden: OrdenDictado = canal.leer(
                OrdenDictado.self, clave: Compartido.claveOrden
            ) {
                id = orden.id
            } else if let peticion: PeticionDictado = canal.leer(
                PeticionDictado.self, clave: Compartido.clavePeticion
            ) {
                id = peticion.id
            } else {
                return
            }
            let orden = OrdenDictado(tipo: .parar, id: id)
            canal.escribir(orden, clave: Compartido.claveOrden)
            canal.avisar(Compartido.avisoOrden)

        case .transcribiendo, .noDisponible, .faltaFinal:
            break
        }
    }

    // MARK: - Resultados

    private func procesarResultado() {
        guard let resultado: ResultadoDictado = canal.leer(
            ResultadoDictado.self, clave: Compartido.claveResultado
        ) else { return }

        guard !yaUsado(resultado), esRelevante(resultado) else { return }

        if tecladoVisible {
            insertarResultado(resultado)
        } else if resultado.vigente(ahora: Date()) {
            hayUltimoDictado = true
            actualizarVista()
        }
    }

    private func comprobarResultadoPendiente() {
        guard let resultado: ResultadoDictado = canal.leer(
            ResultadoDictado.self, clave: Compartido.claveResultado
        ) else {
            hayUltimoDictado = false
            return
        }

        if !yaUsado(resultado), resultado.vigente(ahora: Date()), esRelevante(resultado) {
            hayUltimoDictado = true
        } else {
            hayUltimoDictado = false
        }
    }

    private func insertarResultado(_ resultado: ResultadoDictado) {
        guard !resultado.texto.isEmpty else {
            defaults.set(resultado.id.uuidString, forKey: Compartido.claveResultadoUsado)
            hayUltimoDictado = false
            actualizarAspecto()
            actualizarVista()
            return
        }

        var texto = resultado.texto
        if let antes = textDocumentProxy.documentContextBeforeInput,
           !antes.isEmpty, !antes.hasSuffix(" ") {
            texto = " " + texto
        }
        textDocumentProxy.insertText(texto)

        defaults.set(resultado.id.uuidString, forKey: Compartido.claveResultadoUsado)
        hayUltimoDictado = false

        if !resultado.completo {
            aspecto = .faltaFinal
            actualizarVista()
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                self?.actualizarAspecto()
                self?.actualizarVista()
            }
        } else {
            actualizarVista()
        }
    }

    private func esRelevante(_ resultado: ResultadoDictado) -> Bool {
        if let peticion: PeticionDictado = canal.leer(
            PeticionDictado.self, clave: Compartido.clavePeticion
        ), peticion.id == resultado.id {
            return true
        }
        if let orden: OrdenDictado = canal.leer(
            OrdenDictado.self, clave: Compartido.claveOrden
        ), orden.id == resultado.id {
            return true
        }
        return false
    }

    private func yaUsado(_ resultado: ResultadoDictado) -> Bool {
        defaults.string(forKey: Compartido.claveResultadoUsado) == resultado.id.uuidString
    }

    // MARK: - Vista

    private func montarVista() {
        let host = UIHostingController(rootView: crearVista())
        host.view.translatesAutoresizingMaskIntoConstraints = false
        host.view.backgroundColor = .clear

        addChild(host)
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)
        hostController = host
    }

    private func actualizarVista() {
        hostController?.rootView = crearVista()
    }

    private func crearVista() -> TecladoDictado {
        TecladoDictado(
            aspecto: aspecto,
            globo: needsInputModeSwitchKey,
            ultimoDictado: hayUltimoDictado,
            micro: { [weak self] in self?.accionMicro() },
            globoAccion: { [weak self] in
                // shortcut: advanceToNextInputMode en vez de handleInputModeList, que necesita un UIButton superpuesto
                self?.advanceToNextInputMode()
            },
            espacio: { [weak self] in self?.textDocumentProxy.insertText(" ") },
            borrar: { [weak self] in self?.textDocumentProxy.deleteBackward() },
            intro: { [weak self] in self?.textDocumentProxy.insertText("\n") },
            ajustes: { [weak self] in
                self?.abrirURL(URL(string: "days://dictado")!)
            },
            insertarUltimo: { [weak self] in
                guard let self,
                      let resultado: ResultadoDictado = self.canal.leer(
                          ResultadoDictado.self, clave: Compartido.claveResultado
                      ) else { return }
                self.insertarResultado(resultado)
            }
        )
    }

    // MARK: - URL

    /// Abre una URL recorriendo la cadena de responders hasta UIApplication.
    private func abrirURL(_ url: URL) {
        var responder: UIResponder? = self
        let selector = NSSelectorFromString("openURL:")
        while let r = responder {
            if r.responds(to: selector) {
                r.perform(selector, with: url)
                return
            }
            responder = r.next
        }
    }
}
#else
import UIKit

/// Stub vacío para la configuración Tienda (el teclado se quitará de esta build al publicar).
final class ControladorTeclado: UIInputViewController {}
#endif
