# Teclado de dictado

Copia de trabajo de la spec y del plan del teclado de dictado. La fuente está en el vault, en «DYS Spec - Teclado de dictado» (2026-12-10). Es parte del módulo Fogar.

## Spec

### Para qué
Un teclado de days para dictar en cualquier app del iPhone. Funciona como los teclados de dictado tipo Wispr Flow, pero contra el gateway de Fogar (`/speech/dictation`). days **solo es cliente**: transcribir, corregir y aprender vocabulario es cosa del gateway y del transcriptor. Sin conexión con el gateway, el teclado dice que no está disponible y no hay plan B: el dictado de Apple ya está en el teclado del sistema.

### Cómo funciona
1. En cualquier app, la persona cambia al teclado de days y toca el micro.
2. Si days no tiene una sesión de dictado abierta, se abre un momento (`days://dictar`), enciende el micrófono y enseña «Vuelve a tu app». Desde iOS 26.4 la vuelta es a mano: se desliza por el borde de abajo o se toca «← App».
3. La persona habla y toca otra vez para terminar. days manda el audio al gateway y deja el texto en el contenedor compartido. El teclado lo inserta.
4. Mientras la sesión siga abierta, los siguientes dictados no abren days. La sesión se cierra sola tras 5 minutos sin dictar.

**Por qué así:** Apple no deja que un teclado use el micrófono. Una app en segundo plano puede seguir grabando lo que ya grababa, pero no puede empezar a grabar. Por eso graba la app, el micrófono sigue encendido durante la sesión y el teclado solo hace de botón. Fuera de una toma, el audio no se envía.

### Reglas
- **El teclado nunca tiene la clave ni sale a internet.** La clave del aparato vive en el Llavero de la app y la contraseña no se guarda.
- **Inicio de sesión como aparato personal:** `POST /auth/login` con `client_type: "app"`, `capabilities: ["mic"]` y `scopes: ["conversations:write"]` (protocolo del gateway, §0).
- **Solo HTTPS y WSS**, sin excepciones de App Transport Security.
- **Una toma es una conexión** a `/speech/dictation`:
  - saludo `{"protocol": 5, "token"}`;
  - audio PCM float32 little-endian, mono y a 16 kHz;
  - `{"type": "end"}` al parar;
  - nunca dos tomas a la vez.
- **No se pierde lo dictado.** Si la toma no acaba en `1000`, se inserta lo que haya llegado (las `transcription` más el último `transcription_partial`) y el teclado avisa de que puede faltar el final.
- **Un resultado que llega con el teclado oculto no se inserta solo.** Se guarda 2 minutos y el teclado ofrece «Insertar último dictado».
- **`days://dictar` solo empieza una toma con el id de un solo uso** que dejó el teclado en el contenedor compartido, y con menos de 30 s de antigüedad.
- El dictado es del módulo Fogar: en la app va dentro de `#if !TIENDA`.

### Fuera de alcance
- Corrección con IA y vocabulario (gateway y transcriptor).
- Dictado de Apple, cola sin conexión y texto en directo.
- Grabar dentro del teclado (vista web oculta).
- QWERTY, Watch, widgets y emparejar con código.
- Quitar el teclado de la build de la tienda: se hará al publicar.

## Plan

Cada tarea es una issue con las etiquetas `agente` y `tarea`, en orden, y cada una depende de la anterior.

**Cómo se reparte:**
- El protocolo y el contrato, en `DaysCore` (módulo nuevo `Dictado`, puro).
- El inicio de sesión, en `FogarClient`.
- El componente del teclado, en `DesignSystem`.
- La grabación, el Llavero y las pantallas, en `App/Dictado/`.
- El teclado, en `Teclado/` (target `DaysTeclado`).

### Restricciones globales
- `DaysCore` puro y probado con `./scripts/agentes/test-linux.sh`. Swift Testing en los paquetes; XCTest con SnapshotTesting en `AppTests`.
- `AppCore` no cambia. `DesignSystem` no depende de `DaysCore`.
- Solo tokens de `DESIGN.md`, nada a mano. Sin rojo de estado.
- SF Symbols en `Icono` (ya existe `Icono.dictado = "mic"`) y toda acción con etiqueta de accesibilidad. Dynamic Type hasta AX5 en las pantallas de la app.
- Capturas con `.iPhone13Pro`, `perceptualPrecision: 0.98`, en oscuro, mediante `./scripts/agentes/test-app.sh`.
- Ni direcciones, ni usuarios, ni claves, ni texto dictado en código, tests, capturas o logs. En los tests: `https://fogar.example` y `token-de-prueba`.
- Identificadores:
  - App Group `group.com.fogarhome.days`;
  - bundle del teclado `com.fogarhome.days.teclado`;
  - esquema de URL `days`;
  - servicio del Llavero `com.fogarhome.days.fogar`.
- Textos en `TextosDictado` (provisionales hasta su pasada propia). Español de España.

### Foco de revisión
1. **Toma cortada** (`4901` tras `end`, `1011`, `1006`): se inserta lo llegado más el último parcial, con `completo == false`. → tarea 1.
2. **Toma sin habla** (`1000` sin ninguna `transcription`): no se inserta nada y el teclado vuelve a «listo». → tareas 1 y 5.
3. **`days://dictar` sin id, con un id viejo o con uno repetido:** no se enciende el micro. → tareas 1 y 4.
4. **Dirección escrita de cualquier forma** (`host`, `host:8004`, `https://host/`, `http://host`, con espacios): se normaliza o se rechaza `http`. → tarea 2.
5. **Llamada o Siri a mitad de toma:** la toma termina como con `end` y lo llegado se guarda. → tarea 4 (prueba a mano).

### Tarea 1: módulo `Dictado` (contrato y protocolo)
**Archivos:**
- `Packages/DaysCore/Sources/Dictado/Contrato.swift`
- `Packages/DaysCore/Sources/Dictado/Toma.swift`
- `Packages/DaysCore/Tests/DictadoTests/TomaTests.swift`
- `Packages/DaysCore/Tests/DictadoTests/ContratoTests.swift`
- `Packages/DaysCore/Package.swift`: producto, target y test target `Dictado`, sin dependencias.

**Produce:**
```swift
public enum EstadoDictado: String, Codable, Sendable {
    case sinConfigurar, sinSesion, listo, escuchando, transcribiendo, noDisponible, sinPermisoMicro
}
public struct PeticionDictado: Codable, Sendable, Equatable {
    public let id: UUID
    public let hora: Date
    public func valida(id: UUID, ahora: Date) -> Bool       // mismo id y menos de 30 s
}
public struct ResultadoDictado: Codable, Sendable, Equatable {
    public let id: UUID            // el de la PeticionDictado o la OrdenDictado que empezó la toma
    public let texto: String
    public let completo: Bool
    public let hora: Date
    public func vigente(ahora: Date) -> Bool                 // menos de 120 s
}
public struct OrdenDictado: Codable, Sendable, Equatable {
    public enum Tipo: String, Codable, Sendable { case empezar, parar }
    public let tipo: Tipo
    public let id: UUID            // nuevo en cada empezar; parar repite el de su toma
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

public enum MotivoCierre: Sendable, Equatable { case terminado, noDisponible, claveCaducada, sinPermiso, error }
public struct CierreToma: Sendable, Equatable {
    public let texto: String
    public let completo: Bool      // solo con .terminado
    public let motivo: MotivoCierre
}
public struct Toma: Sendable {
    public init()
    public static func saludo(token: String) -> String       // {"protocol":5,"token":"…"}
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
  - `4901` → `.noDisponible`;
  - `4010` y `4200` → `.claveCaducada`;
  - `4011` → `.sinPermiso`;
  - cualquier otro → `.error`.
- Con un motivo distinto de `.terminado`, el texto de `CierreToma` es `texto` más el último `transcription_partial` que llegó después de la última `transcription`, si lo hay.
- Un JSON mal formado o de un tipo desconocido no rompe nada.

**Tests:**
- `saludo` y `fin` exactos, comparados como JSON.
- `empaquetar([1.0, -0.5])` da los 8 bytes `00 00 80 3F 00 00 00 BF`.
- Dos `transcription` («Hola.» y « qué tal ») → «Hola. qué tal».
- `1000` sin mensajes → texto vacío, `completo == true`.
- `4901` con una final y un parcial posterior → los dos, `completo == false`.
- El parcial anterior a la última final no se añade.
- Cada código de la tabla da su motivo; `1006` da `.error`.
- Basura y tipos desconocidos se ignoran.
- `valida`: mismo id a los 29 s sí; a los 31 s no; otro id no.
- `vigente`: a los 119 s sí y a los 121 s no.
- `EstadoDictado`, `PeticionDictado`, `OrdenDictado` y `ResultadoDictado` sobreviven a una vuelta de `JSONEncoder` y `JSONDecoder`.

### Tarea 2: iniciar y cerrar sesión en `FogarClient`
**Archivos:**
- `Packages/DaysCore/Sources/FogarClient/Sesion.swift`
- `Packages/DaysCore/Tests/FogarClientTests/SesionTests.swift`

**Produce:**
```swift
extension FogarClient {
    public static func base(desde texto: String) -> URL?   // ver reglas
    public func peticionLogin(usuario: String, contrasena: String, nombreAparato: String) -> URLRequest
    public func peticionLogout(token: String) -> URLRequest
    public var urlDictado: URL { get }                     // wss://…/speech/dictation
}
public struct SesionFogar: Decodable, Sendable, Equatable {
    public let clientId: String      // "client_id"
    public let token: String
    public let scopes: [String]
}
public enum ErrorLogin: Error, Sendable, Equatable {
    case credenciales                       // 401
    case transporteInseguro                 // 403
    case demasiadosIntentos(segundos: Int?) // 429 + Retry-After
    case servidor(codigo: Int)              // el resto
}
public func respuestaLogin(codigo: Int, cuerpo: Data, retryAfter: String?) -> Result<SesionFogar, ErrorLogin>
```

**Reglas de `base(desde:)`:**
- Quita los espacios de los extremos.
- `https://host[:puerto][/]` se acepta tal cual, sin la barra final.
- Sin esquema, `https://` delante; sin puerto, el `8004`.
- `http://`, `ws://` y cualquier otro esquema → `nil`. Una ruta distinta de `/` → `nil`.

**Reglas de las peticiones:**
- `peticionLogin`: `POST <base>/auth/login`, JSON con `username`, `password`, `device_name`, `client_type: "app"`, `capabilities: ["mic"]` y `scopes: ["conversations:write"]`.
- `peticionLogout`: `POST <base>/auth/logout` con `Authorization: Bearer`.
- `urlDictado` cambia `https` por `wss`, con el mismo host y puerto.

**Tests:**
- `base`:
  - `"host"` → `https://host:8004`;
  - `" https://host.example/ "` → `https://host.example`;
  - `"host:9000"` → puerto 9000;
  - `"http://host"` → `nil`;
  - `"https://host/x"` → `nil`.
- El cuerpo del login, decodificado, tiene los seis campos con esos valores.
- El logout lleva la cabecera.
- `urlDictado` de `https://fogar.example:8004` es `wss://fogar.example:8004/speech/dictation`.
- `respuestaLogin`:
  - `201` con `client_id`, `token` y `scopes` → `.success`;
  - `401`, `403` y `500` → su error;
  - `429` con `Retry-After: 30` → `.demasiadosIntentos(segundos: 30)`.

### Tarea 3: pantalla «Dictado» y Llavero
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
enum Llavero {   // kSecClassGenericPassword, servicio com.fogarhome.days.fogar, kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    static func guardar(_ token: String, cuenta: String) throws
    static func leer(cuenta: String) -> String?
    static func borrar(cuenta: String)
}
@MainActor @Observable final class AjustesDictado {
    var base: URL?            // UserDefaults de la app
    var usuario: String?
    var nombreAparato: String // por defecto "days en iPhone"
    var conectado: Bool { get } // hay token en el Llavero para la cuenta actual
    func iniciarSesion(contrasena: String) async -> ErrorLogin?   // usa FogarClient y guarda el token
    func cerrarSesion() async                                      // logout (si falla, igual borra) y borra el token
    func publicarEstado(_ estado: EstadoDictado)                   // contenedor compartido + avisoEstado
}
struct PantallaDictado: View
```

**Reglas:**
- `days://dictado` abre `PantallaDictado` en una hoja.
- La pantalla tiene:
  - campos de dirección, usuario, contraseña y nombre del aparato;
  - «Iniciar sesión», y un mensaje por cada `ErrorLogin`;
  - conectado: gateway, usuario y aparato, y «Cerrar sesión»;
  - los pasos para activar el teclado, con «Permitir acceso completo».
- Al iniciar sesión publica `.sinSesion`, y al cerrarla, `.sinConfigurar`.
- La contraseña nunca se guarda. Nada de esto se escribe en los logs.
- Todo dentro de `#if !TIENDA`.

**Tests (capturas):** `PantallaDictado` sin sesión, con sesión, con el error de credenciales y en AX5.

### Tarea 4: servicio de dictado
**Archivos:**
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
    var estado: EstadoDictado { get }
    func abrir(url: URL) async          // days://dictar?id=<uuid>
    func empezarToma() async
    func pararToma() async
    func cerrarSesion()
}
struct VuelveATuApp: View
```

**Reglas:**
- `abrir(url:)`:
  - lee la `PeticionDictado` del canal y comprueba `valida(id:ahora:)`;
  - si no vale, no hace nada;
  - si vale, pide el permiso de micro si hace falta (sin permiso, publica `.sinPermisoMicro`), enciende la grabadora, empieza la toma y enseña `VuelveATuApp`.
- La orden `empezar` o `parar` llega por `avisoOrden` y se lee de `claveOrden`.
- Toma:
  - abre `URLSessionWebSocketTask` a `urlDictado`;
  - manda `Toma.saludo`;
  - con `capturando = true`, manda cada trozo como `.data(Toma.empaquetar(_:))`;
  - al parar, `Toma.fin`, y espera al cierre;
  - con `Toma.cerrar(codigo:)` escribe un `ResultadoDictado` con el id de la orden y avisa con `avisoResultado`.
- Estados que publica: `.escuchando` al empezar, `.transcribiendo` al parar y `.listo` al cerrar.
- Si el motivo es `.claveCaducada`, borra el token y publica `.sinSesion`.
- Si es `.noDisponible` o `.error` (también si no se puede conectar), publica `.noDisponible` hasta la siguiente toma. El teclado dice «No disponible ahora» y nada más.
- `VuelveATuApp` lleva «Terminar sesión», que llama a `cerrarSesion()`.
- Una interrupción de `AVAudioSession` a mitad de toma hace lo mismo que `parar`.
- Tras `Compartido.sesionInactivaMax` sin tomas: apaga la grabadora y publica `.sinSesion`.
- Nunca hay dos tomas a la vez.
- El texto dictado y el token no se escriben en ningún log.

**Tests:**
- Captura de `VuelveATuApp` (normal y AX5).
- Con un `CanalCompartido` de suite de prueba, `abrir(url:)` con un id que no coincide no cambia `estado`.

**Prueba a mano** (simulador con el micro del Mac): una toma contra un gateway de pruebas y una interrupción. Apunta en el PR qué probaste.

### Tarea 5: el teclado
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
- `.sinConfigurar` o `.sinSesion` sin token → `.configurar`.
- Micro:
  - sin sesión abierta: escribe una `PeticionDictado` nueva y abre `days://dictar?id=<id>`, recorriendo la cadena de responders hasta `UIApplication` y llamando a `open(_:options:completionHandler:)`;
  - con sesión: escribe una `OrdenDictado` (`empezar` con un id nuevo, o `parar` con el de su toma) y avisa.
- Resultado:
  - si el teclado está a la vista y el id es el de la última petición u orden del canal (no el que tenga en memoria: iOS puede volver a crear el teclado al regresar de days) y no está en `claveResultadoUsado`, lo inserta con `textDocumentProxy.insertText`, con un espacio delante si `documentContextBeforeInput` no acaba en espacio ni está vacío, y lo marca en `claveResultadoUsado`;
  - si `completo == false`, enseña `.faltaFinal` un momento;
  - si el teclado no estaba a la vista y el resultado sigue `vigente` y sin usar, `ultimoDictado = true`.
- El globo sale solo si `needsInputModeSwitchKey`, con `handleInputModeList(from:with:)`.
- El teclado no importa `FogarClient` ni hace peticiones de red.

**Tests (capturas):** `TecladoDictado` en cada `Aspecto`, con y sin globo, y con «Insertar último dictado».

**Prueba en el iPhone (en sesión):**
1. Instalar desde Xcode con la cuenta gratuita y comprobar que acepta el App Group.
2. Si no lo acepta, el plan B se apunta como issue: avisos Darwin y el texto por el portapapeles.
3. Dictar en Notas, WhatsApp y Safari, en casa y por Tailscale.
