# days

App de iPhone y Watch, local-first, en Swift 6 y SwiftUI (iOS 26, watchOS 26). Este repo es **público**.

## Lee primero
1. `docs/specs/README.md` y lo que te toque de `docs/specs/`.
2. `DESIGN.md` antes de tocar cualquier vista. Los tokens viven en `Packages/DaysApple/Sources/DesignSystem`; nunca pongas colores, radios ni tamaños a mano en una vista.
3. La issue que estás resolviendo: es tu alcance. Lo que veas fuera, apúntalo en el PR como seguimiento; no lo arregles.

## Estructura
```
project.yml                 XcodeGen (el .xcodeproj no se versiona: `xcodegen generate`)
App/                        app de iPhone (pestañas y pantallas)
Watch/                      app de Watch
Widgets/                    widgets y Live Activity
AppTests/                   arranque por combinación de módulos y capturas (SnapshotTesting)
Packages/DaysCore/          lógica pura, compila en Linux: AppCore, PlanKit, HealthScores, FogarClient
Packages/DaysApple/         solo Apple: DesignSystem, HealthKitBridge
scripts/agentes/            bucle de agentes del servidor
```

## Reglas
- **Nada de SwiftUI, UIKit, HealthKit ni otros marcos de Apple en `DaysCore`.** Tiene que pasar `swift test` en Linux. Para red, `#if canImport(FoundationNetworking)`.
- Los módulos hablan solo por contratos en `AppCore`. Cambiar un contrato es una decisión: dilo en el PR.
- Configuraciones: `Debug` e `Interna` llevan todos los módulos; `Tienda` compila con `TIENDA` y oculta Cuerpo, Comida y Fogar. **Ojo:** hoy `Tienda` todavía enlaza `HealthKitBridge`; antes de la primera subida a la tienda hay que quitarlo (target aparte o dependencia condicional).
- Sin rojo de estado, sin cuentas atrás, sin metas que culpen (`DESIGN.md` §1 y §7).
- Toda acción con SF Symbol y etiqueta de accesibilidad; Dynamic Type hasta AX5.
- Tests con Swift Testing en los paquetes; en `AppTests`, XCTest + SnapshotTesting. Lógica nueva = test nuevo.
- Si cambias una vista a propósito, regraba su captura (borra el PNG en `AppTests/__Snapshots__` y pasa los tests) y explica el cambio en el PR.
- **Repo público:** ni claves, ni tokens, ni URLs privadas, ni datos personales en código, tests, capturas o logs. Los secretos van en GitHub Actions.
- Español de España en textos, comentarios y PR. Identificadores de código como estén.

## Comprobar antes del PR
```bash
(cd Packages/DaysCore && swift test)
xcodegen generate
xcodebuild -scheme Days -destination 'platform=iOS Simulator,name=iPhone 17 Pro' CODE_SIGNING_ALLOWED=NO test
```
En el servidor (Linux) solo se puede el primero; la CI de macOS hace el resto.

## Flujo
Una issue → una rama `agente/<n>-<slug>` en un worktree → un PR que cierra la issue (`Closes #n`) → CI en verde → revisión de otro agente → merge. Nunca te apruebes a ti mismo.

<!-- BEGIN:fogar-skills -->
Shared agent skills and when to use them:
@AGENTS.md
<!-- END:fogar-skills -->
