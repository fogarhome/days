# Teclado de dictado

Copia de trabajo de la spec y del plan del teclado de dictado. La fuente está en el vault, en «DYS Spec - Teclado de dictado» (2026-12-10; revisada el mismo día: proveedor intercambiable y sin iniciar sesión; y el 2026-12-23: teclado completo). Es parte del módulo Fogar.

## Spec

### Para qué
Un teclado de days para dictar en cualquier app del iPhone. Funciona como los teclados de dictado tipo Wispr Flow, contra un **proveedor de transcripción intercambiable**. El primero y único por ahora es el gateway de Fogar (`/speech/dictation`).

days **solo es cliente**: transcribir, corregir y aprender vocabulario es cosa del proveedor. Sin conexión con el proveedor, el teclado dice que no está disponible y no hay plan B: el dictado de Apple ya está en el teclado del sistema.

> **Revisión del 2026-12-23**, tras probarlo en el iPhone. Manda sobre el plan de abajo donde no coincidan:
> - El teclado es **completo**: letras en español con ñ, acentos al mantener pulsado, números y símbolos, como los de Apple y Wispr Flow. Así no hay que cambiar de teclado para corregir una palabra.
> - Barra superior con aire y botones redondos de Liquid Glass: ajustes a la izquierda y micro a la derecha. El fondo es el del sistema.
> - Al escuchar, las teclas dejan paso a un panel con ✕ (descarta), ✓ (termina), ondas con el volumen y «Escuchando…».
> - La toma empieza al abrirse days, sin un segundo toque. El audio se guarda mientras conecta.
> - Hay una orden `cancelar` y límites de espera: si days no responde en 1 s, el teclado lo abre; si el texto no llega en 30 s, vuelve a las letras.
> - Una toma dura como mucho 10 minutos: después se entrega lo dicho y se apaga el micrófono. Conectar tiene 10 s, y el texto, 20 s desde que se para.
> - Si el servidor corta a media toma, se escribe lo llegado y se avisa. Lo descartado con ✕ corta la conexión.
> - El texto dictado se borra del contenedor compartido al escribirlo o a los 2 minutos.
> - `TecladoDictado` recibe `Estado` y devuelve `Accion`; sustituye a `Aspecto` y a la lista de cierres de la tarea 4.

### Cómo funciona
1. En cualquier app, la persona cambia al teclado de days y toca el micro.
2. Si days no tiene una sesión de dictado abierta, se abre un momento (`days://dictar`), enciende el micrófono, empieza a escuchar y enseña «Vuelve a tu app». Desde iOS 26.4 la vuelta es a mano: se desliza por el borde de abajo o se toca «← App».
3. La persona habla y toca otra vez para terminar. days manda el audio al proveedor y deja el texto en el contenedor compartido. El teclado lo inserta.
4. Mientras la sesión siga abierta, los siguientes dictados no abren days. La sesión se cierra sola tras 5 minutos sin dictar.

**Por qué así:** Apple no deja que un teclado use el micrófono. Una app en segundo plano puede seguir grabando lo que ya grababa, pero no puede empezar a grabar. Por eso graba la app, el micrófono sigue encendido durante la sesión y el teclado solo hace de botón. Fuera de una toma, el audio no se envía.

### Proveedor intercambiable (puertos y adaptadores)
- **El puerto** es `ProveedorDictado`, en `DaysCore`. Abre una toma, recibe audio float32 mono a 16 kHz y, al terminar, devuelve texto y motivo de cierre.
- **Nada fuera del adaptador** sabe qué hay detrás: ni el servicio de dictado, ni el teclado, ni la pantalla.
- **Un adaptador** son dos piezas: la lógica de su protocolo, pura y probada en `DaysCore`, y su transporte, en la app. Cada adaptador declara sus campos de configuración.
- **Adaptador de hoy: el gateway de Fogar.**
  - Pide dirección y clave de aparato.
  - La clave la crea el administrador con `fogar-gw clients add --name "days" --type app` (por defecto con el permiso `conversations:write`) y se pega en days. **No se inicia sesión.**
- **Adaptadores futuros** (ElevenLabs u otros) se añaden sin tocar el puerto, solo si se pueden hacer sin meter lógica de corrección en el cliente.

### Reglas
- **El teclado nunca tiene la clave ni sale a internet.** La clave vive en el Llavero de la app.
- **Solo HTTPS y WSS**, sin excepciones de App Transport Security.
- **Gateway:** una toma es una conexión a `/speech/dictation`:
  - saludo `{"protocol": 5, "token"}`;
  - audio PCM float32 little-endian, mono y a 16 kHz;
  - `{"type": "end"}` al parar;
  - nunca dos tomas a la vez.
- **No se pierde lo dictado.** Si la toma no acaba bien, se inserta lo que haya llegado y el teclado avisa de que puede faltar el final.
- **Un resultado que llega con el teclado oculto no se inserta solo.** Se guarda 2 minutos y el teclado ofrece «Insertar último dictado».
- **`days://dictar` solo empieza una toma con el id de un solo uso** que dejó el teclado en el contenedor compartido, y con menos de 30 s de antigüedad.
- El dictado es del módulo Fogar: en la app va dentro de `#if !TIENDA`.

### Fuera de alcance
- Más adaptadores que el del gateway.
- Iniciar sesión o emparejar con código.
- Corrección con IA y vocabulario (son del proveedor).
- Dictado de Apple, cola sin conexión y texto en directo.
- Grabar dentro del teclado (vista web oculta).
- Predicción, autocorrección y deslizar para escribir. Watch y widgets.
- Quitar el teclado de la build de la tienda: se hará al publicar.

## Plan

Cada tarea es una issue con las etiquetas `agente` y `tarea`, en orden, y cada una depende de la anterior.

**Cómo se reparte:**
- El puerto, el contrato entre la app y el teclado, y la lógica del protocolo del gateway, en `DaysCore` (módulo nuevo `Dictado`, puro).
- El componente del teclado, en `DesignSystem`.
- El transporte del gateway, la grabación, el Llavero y las pantallas, en `App/Dictado/`.
- El teclado, en `Teclado/` (target `DaysTeclado`).
- `FogarClient` no cambia.

### Restricciones globales
- `DaysCore` puro y probado con `./scripts/agentes/test-linux.sh`. Swift Testing en los paquetes; XCTest con SnapshotTesting en `AppTests`.
- `AppCore` no cambia. `DesignSystem` no depende de `DaysCore`.
- Fuera de los adaptadores, nada nombra el gateway: se habla con `any ProveedorDictado`.
- Solo tokens de `DESIGN.md`, nada a mano. Sin rojo de estado.
- SF Symbols en `Icono` (ya existe `Icono.dictado = "mic"`) y toda acción con etiqueta de accesibilidad. Dynamic Type hasta AX5 en las pantallas de la app.
- Capturas con `.iPhone13Pro`, `perceptualPrecision: 0.98`, en oscuro, mediante `./scripts/agentes/test-app.sh`.
- Ni direcciones, ni claves, ni texto dictado en código, tests, capturas o logs. En los tests: `https://fogar.example` y `clave-de-prueba`.
- Identificadores:
  - App Group `group.com.fogarhome.days`;
  - bundle del teclado `com.fogarhome.days.teclado`;
  - esquema de URL `days`;
  - servicio del Llavero `com.fogarhome.days.dictado`.
- Textos en `TextosDictado` (provisionales hasta su pasada propia). Español de España.

### Foco de revisión
1. **Toma cortada** (`4901` tras `end`, `1011`, `1006`): se devuelve lo llegado más el último parcial, con `completo == false`. → tarea 1.
2. **Toma sin habla** (`1000` sin ninguna `transcription`): no se inserta nada y el teclado vuelve a «listo». → tareas 1 y 4.
3. **`days://dictar` sin id, con un id viejo o con uno repetido:** no se enciende el micro. → tareas 1 y 3.
4. **Dirección escrita de cualquier forma** (`host`, `host:8004`, `https://host/`, `http://host`, con espacios): se normaliza o se rechaza `http`. → tarea 1.
5. **Llamada o Siri a mitad de toma:** la toma termina como al parar y lo llegado se guarda. → tarea 3 (prueba a mano).

### Tarea 1: módulo `Dictado` (puerto, contrato y protocolo del gateway)
**Archivos:**
- `Packages/DaysCore/Sources/Dictado/Puerto.swift`
- `Packages/DaysCore/Sources/Dictado/Contrato.swift`
- `Packages/DaysCore/Sources/Dictado/Gateway/ProtocoloGateway.swift`
- `Packages/DaysCore/Sources/Dictado/Gateway/ConfigGateway.swift`
- `Packages/DaysCore/Tests/DictadoTests/` (`ProtocoloGatewayTests`, `ConfigGatewayTests`, `ContratoTests`)
- `Packages/DaysCore/Package.swift`: producto, target y test target `Dictado`, sin dependencias.

**Produce:**
```swift
// Puerto.swift
public enum MotivoCierre: Sendable, Equatable { case terminado, noDisponible, credencial }
public struct CierreToma: Sendable, Equatable {
    public let texto: String
    public let completo: Bool      // solo con .terminado
    public let motivo: MotivoCierre
}
public protocol TomaDictado: AnyObject, Sendable {
    func enviar(_ muestras: [Float]) async           // float32, mono, 16 kHz
    func terminar() async -> CierreToma              // cierra la toma y espera al texto
}
public protocol ProveedorDictado: Sendable {
    func empezarToma() async throws -> any TomaDictado  // si lanza, la toma no empezó
}
public enum TipoProveedor: String, Codable, Sendable, CaseIterable { case gateway }

// Contrato.swift (entre la app y el teclado)
public enum EstadoDictado: String, Codable, Sendable {
    case sinConfigurar, sinSesion, listo, escuchando, transcribiendo, noDisponible, sinPermisoMicro
}
public struct PeticionDictado: Codable, Sendable, Equatable {
    public let id: UUID
    public let hora: Date
    public func valida(id: UUID, ahora: Date) -> Bool       // mismo id y menos de 30 s
}
public struct OrdenDictado: Codable, Sendable, Equatable {
    public enum Tipo: String, Codable, Sendable { case empezar, parar }
    public let tipo: Tipo
    public let id: UUID            // nuevo en cada empezar; parar repite el de su toma
}
public struct ResultadoDictado: Codable, Sendable, Equatable {
    public let id: UUID            // el de la PeticionDictado o la OrdenDictado que empezó la toma
    public let texto: String
    public let completo: Bool
    public let hora: Date
    public func vigente(ahora: Date) -> Bool                 // menos de 120 s
}
public enum Compartido {
    public static let grupo = "group.com.fogarhome.days"
    public static let claveEstado = "dictado.estado"
    public static let clavePeticion = "dictado.peticion"
    public static let claveOrden = "dictado.orden"
    public static let claveResultado = "dictado.resultado"
    public static let claveResultadoUsado = "dictado.resultado.usado"   // UUID ya insertado
    public static let avisoEstado = "com.fogarhome.days.dictado.estado"
    public static let avisoOrden = "com.fogarhome.days.dictado.orden"
    public static let avisoResultado = "com.fogarhome.days.dictado.resultado"
    public static let sesionInactivaMax: TimeInterval = 300
}

// Gateway/ConfigGateway.swift
public struct ConfigGateway: Codable, Sendable, Equatable {
    public let base: URL
    public static func base(desde texto: String) -> URL?   // ver reglas
    public var urlDictado: URL { get }                     // wss://…/speech/dictation
}

// Gateway/ProtocoloGateway.swift (lógica pura de una toma de /speech/dictation)
public struct ProtocoloGateway: Sendable {
    public init()
    public static func saludo(clave: String) -> String       // {"protocol":5,"token":"…"}
    public static let fin: String                             // {"type":"end"}
    public static func empaquetar(_ muestras: [Float]) -> Data   // float32 little-endian
    public mutating func recibir(_ mensaje: String)            // transcription_partial y transcription; lo demás se ignora
    public var texto: String { get }                          // las transcription, sin espacios sobrantes, unidas por un espacio
    public func cerrar(codigo: Int) -> CierreToma
}
```

**Reglas:**
- Códigos de cierre:
  - `1000` → `.terminado`;
  - `4010`, `4200` y `4011` → `.credencial`;
  - cualquier otro (`4901`, `1011`, `1006`…) → `.noDisponible`.
- Con un motivo distinto de `.terminado`, el texto de `CierreToma` es `texto` más el último `transcription_partial` que llegó después de la última `transcription`, si lo hay.
- Un JSON mal formado o de un tipo desconocido no rompe nada.
- `ConfigGateway.base(desde:)`:
  - quita los espacios de los extremos;
  - `https://host[:puerto][/]` se acepta, sin la barra final;
  - sin esquema, `https://` delante; sin puerto, el `8004`;
  - `http://`, `ws://` u otro esquema → `nil`; una ruta distinta de `/` → `nil`.
- `urlDictado` cambia `https` por `wss`, con el mismo host y puerto.

**Tests:**
- `ProtocoloGateway`:
  - `saludo` y `fin` exactos, comparados como JSON;
  - `empaquetar([1.0, -0.5])` da los 8 bytes `00 00 80 3F 00 00 00 BF`;
  - dos `transcription` («Hola.» y « qué tal ») → «Hola. qué tal»;
  - `1000` sin mensajes → texto vacío, `completo == true`;
  - `4901` con una final y un parcial posterior → los dos, `completo == false`, `.noDisponible`;
  - el parcial anterior a la última final no se añade;
  - cada código de la tabla da su motivo;
  - basura y tipos desconocidos se ignoran.
- `ConfigGateway`:
  - `"host"` → `https://host:8004`;
  - `" https://host.example/ "` → `https://host.example`;
  - `"host:9000"` → puerto 9000;
  - `"http://host"` → `nil`;
  - `"https://host/x"` → `nil`;
  - `urlDictado` de `https://fogar.example:8004` → `wss://fogar.example:8004/speech/dictation`.
- Contrato:
  - `valida`: mismo id a los 29 s sí; a los 31 s no; otro id no;
  - `vigente`: a los 119 s sí y a los 121 s no;
  - los tipos `Codable` sobreviven a una vuelta de `JSONEncoder` y `JSONDecoder`.

### Tarea 2: pantalla «Dictado» y Llavero
**Archivos:**
- `App/Dictado/Llavero.swift`
- `App/Dictado/AjustesDictado.swift`
- `App/Dictado/PantallaDictado.swift`
- `App/Dictado/TextosDictado.swift`
- `App/DaysApp.swift`: `.onOpenURL`.
- `project.yml`: `Dictado` en las dependencias de `Days` y el esquema `days` en `CFBundleURLTypes`.
- `AppTests/DictadoTests.swift` y sus capturas.

**Produce:**
```swift
enum Llavero {   // kSecClassGenericPassword, servicio com.fogarhome.days.dictado, kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    static func guardar(_ valor: String, cuenta: String) throws
    static func leer(cuenta: String) -> String?
    static func borrar(cuenta: String)
}
@MainActor @Observable final class AjustesDictado {
    var tipo: TipoProveedor            // UserDefaults de la app; hoy solo .gateway
    var gateway: ConfigGateway?        // UserDefaults de la app
    var configurado: Bool { get }      // hay configuración y clave en el Llavero (cuenta = tipo.rawValue)
    func guardarGateway(direccion: String, clave: String) -> Bool   // false si la dirección no vale
    func olvidar()                                                   // borra configuración y clave
    func publicarEstado(_ estado: EstadoDictado)                     // contenedor compartido + avisoEstado
}
struct PantallaDictado: View
```

**Reglas:**
- `days://dictado` abre `PantallaDictado` en una hoja.
- La pantalla tiene:
  - el proveedor (hoy solo «Gateway de Fogar»);
  - los campos de ese proveedor: dirección y clave de aparato (campo seguro);
  - una línea de ayuda: «Crea la clave en el servidor con `fogar-gw clients add --name "days" --type app`»;
  - «Guardar», y un mensaje si la dirección no vale;
  - configurado: dirección, «Cambiar» y «Olvidar»;
  - los pasos para activar el teclado, con «Permitir acceso completo».
- Al guardar publica `.sinSesion`, y al olvidar, `.sinConfigurar`.
- La clave no se enseña una vez guardada ni se escribe en los logs.
- Todo dentro de `#if !TIENDA`.

**Tests (capturas):** `PantallaDictado` sin configurar, configurada, con dirección no válida y en AX5.

### Tarea 3: servicio de dictado y adaptador del gateway
**Archivos:**
- `App/Dictado/ProveedorGateway.swift`
- `App/Dictado/Grabadora.swift`
- `App/Dictado/CanalCompartido.swift`
- `App/Dictado/ServicioDictado.swift`
- `App/Dictado/VuelveATuApp.swift`
- `App/DaysApp.swift`
- `App/Days.entitlements` (App Group)
- `project.yml`: `UIBackgroundModes: [audio]`, `NSMicrophoneUsageDescription` y la referencia a los entitlements.
- `AppTests/DictadoTests.swift`

**Produce:**
```swift
struct ProveedorGateway: ProveedorDictado {   // el único sitio de la app que conoce el gateway
    init(config: ConfigGateway, clave: String)
    func empezarToma() async throws -> any TomaDictado   // URLSessionWebSocketTask a urlDictado, manda el saludo
}
final class CanalCompartido: Sendable {   // UserDefaults(suiteName: Compartido.grupo) + CFNotificationCenterGetDarwinNotifyCenter
    func escribir<T: Codable>(_ valor: T, clave: String)
    func leer<T: Codable>(_ tipo: T.Type, clave: String) -> T?
    func avisar(_ nombre: String)
    func observar(_ nombre: String, _ alRecibir: @escaping @Sendable () -> Void) -> AnyObject   // soltar el token deja de observar
}
@MainActor final class Grabadora {
    init(alRecibir: @escaping @Sendable ([Float]) -> Void)   // trozos a 16 kHz, mono
    func encender() throws    // AVAudioSession .playAndRecord con .mixWithOthers; AVAudioEngine + AVAudioConverter
    func apagar()
    var capturando: Bool      // solo se entregan trozos con true
}
@MainActor @Observable final class ServicioDictado {
    init(ajustes: AjustesDictado, canal: CanalCompartido, proveedor: @escaping @MainActor () -> (any ProveedorDictado)?)
    var estado: EstadoDictado { get }
    func abrir(url: URL) async          // days://dictar?id=<uuid>
    func empezarToma() async
    func pararToma() async
    func cerrarSesion()
}
struct VuelveATuApp: View
```

**Reglas:**
- `ServicioDictado` solo conoce `any ProveedorDictado`. `DaysApp` le pasa una función que construye un `ProveedorGateway` con `ajustes.gateway` y la clave del Llavero, o `nil` si no hay configuración.
- `ProveedorGateway`:
  - `enviar` manda `.data(ProtocoloGateway.empaquetar(_:))`;
  - `terminar` manda `ProtocoloGateway.fin`, lee mensajes hasta el cierre y devuelve `cerrar(codigo:)` con el `closeCode` (o `1006` si se corta);
  - si no conecta, `empezarToma` lanza.
- `abrir(url:)`:
  - lee la `PeticionDictado` del canal y comprueba `valida(id:ahora:)`;
  - si no vale, no hace nada;
  - si vale, pide el permiso de micro si hace falta (sin permiso, publica `.sinPermisoMicro`), enciende la grabadora, empieza la toma y enseña `VuelveATuApp`.
- La orden `empezar` o `parar` llega por `avisoOrden` y se lee de `claveOrden`.
- Toma:
  - `empezarToma()` del proveedor;
  - con `capturando = true`, cada trozo va a `enviar`;
  - al parar, `terminar()`;
  - escribe un `ResultadoDictado` con el id de la orden y avisa con `avisoResultado`.
- Estados que publica:
  - `.escuchando` al empezar, `.transcribiendo` al parar y `.listo` al acabar;
  - `.credencial`: borra la clave y publica `.sinConfigurar`;
  - `.noDisponible`, o `empezarToma` lanza: publica `.noDisponible` hasta la siguiente toma. El teclado dice «No disponible ahora» y nada más.
- Una interrupción de `AVAudioSession` a mitad de toma hace lo mismo que parar.
- Tras `Compartido.sesionInactivaMax` sin tomas: apaga la grabadora y publica `.sinSesion`.
- `VuelveATuApp` lleva «Terminar sesión», que llama a `cerrarSesion()`.
- Nunca hay dos tomas a la vez. El texto dictado y la clave no se escriben en ningún log.

**Tests:**
- Captura de `VuelveATuApp` (normal y AX5).
- Con un proveedor falso que devuelve un `CierreToma` fijo y un `CanalCompartido` de suite de prueba:
  - `abrir(url:)` con un id que no coincide no cambia `estado`;
  - una toma completa deja el `ResultadoDictado` con el id de la orden;
  - `.credencial` deja `.sinConfigurar`.

**Prueba a mano** (simulador con el micro del Mac): una toma contra un gateway de pruebas y una interrupción. Apunta en el PR qué probaste.

### Tarea 4: el teclado
**Archivos:**
- `Packages/DaysApple/Sources/DesignSystem/TecladoDictado.swift`
- `Teclado/ControladorTeclado.swift`
- `Teclado/Info.plist`
- `Teclado/DaysTeclado.entitlements`
- `project.yml`: target `DaysTeclado` (app-extension, `com.apple.keyboard-service`, `RequestsOpenAccess: true`, `PrimaryLanguage: es-ES`), con las fuentes `Teclado` y `App/Dictado/CanalCompartido.swift`, las dependencias `Dictado` y `DesignSystem`, e incrustado en `Days`.
- `AppTests/ComponentesTests.swift` y sus capturas.

**Produce:**
```swift
public struct TecladoDictado: View {   // DesignSystem, sin DaysCore
    public enum Aspecto: Sendable { case listo, escuchando, transcribiendo, noDisponible, sinAccesoCompleto, configurar, faltaFinal }
    public init(aspecto: Aspecto, globo: Bool, ultimoDictado: Bool,
                micro: @escaping () -> Void, globoAccion: @escaping () -> Void,
                espacio: @escaping () -> Void, borrar: @escaping () -> Void, intro: @escaping () -> Void,
                ajustes: @escaping () -> Void, insertarUltimo: @escaping () -> Void)
}
final class ControladorTeclado: UIInputViewController
```

**Reglas:**
- Sin `hasFullAccess` → `.sinAccesoCompleto`, y el micro abre `days://dictado`.
- `.sinConfigurar` → `.configurar`, y el micro abre `days://dictado`.
- Micro:
  - sin sesión abierta (`.sinSesion`): escribe una `PeticionDictado` nueva y abre `days://dictar?id=<id>`, recorriendo la cadena de responders hasta `UIApplication` y llamando a `open(_:options:completionHandler:)`;
  - con sesión: escribe una `OrdenDictado` (`empezar` con un id nuevo, o `parar` con el de su toma) y avisa.
- Resultado:
  - si el teclado está a la vista y el id es el de la última petición u orden del canal (no el que tenga en memoria: iOS puede volver a crear el teclado al regresar de days) y no está en `claveResultadoUsado`, lo inserta con `textDocumentProxy.insertText`, con un espacio delante si `documentContextBeforeInput` no acaba en espacio ni está vacío, y lo marca en `claveResultadoUsado`;
  - si `completo == false`, enseña `.faltaFinal` un momento;
  - si el teclado no estaba a la vista y el resultado sigue `vigente` y sin usar, `ultimoDictado = true`.
- El globo sale solo si `needsInputModeSwitchKey`, con `handleInputModeList(from:with:)`.
- El teclado no importa nada de red ni sabe qué proveedor hay detrás.

**Tests (capturas):** `TecladoDictado` en cada `Aspecto`, con y sin globo, y con «Insertar último dictado».

**Prueba en el iPhone (en sesión):**
1. Instalar desde Xcode con la cuenta gratuita y comprobar que acepta el App Group.
2. Si no lo acepta, el plan B se apunta como issue: avisos Darwin y el texto por el portapapeles.
3. Dictar en Notas, WhatsApp y Safari, en casa y por Tailscale.
