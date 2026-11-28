# Fase 2 · Andamiaje y bucle de agentes

Objetivo: repo, CI, esqueleto de pestañas, DesignSystem, contratos y el bucle de agentes, listos para trabajar solos.

## Hecho cuando
- Repo público con XcodeGen y los paquetes AppCore, PlanKit, HealthScores, HealthKitBridge, FogarClient y DesignSystem.
- CI en verde: `swift test`, `xcodebuild` de iPhone y Watch, snapshots, arranque por combinación de módulos, presupuestos y las dos configuraciones (Tienda e Interna).
- Primera build en TestFlight instalada en el iPhone.
- `CLAUDE.md`, `docs/specs` y plantillas de issue y PR.
- Bucle en el servidor: coge una issue, trabaja en un worktree, abre un PR, la CI pasa y otro agente lo revisa.
- Issues de las fases 3 (Plan) y 4 (Cuerpo) creadas desde las specs.

## Claves
- El servidor es Linux: allí se prueban los paquetes de lógica pura; la UI se valida en la CI de macOS.
- Ningún secreto en el repo; la clave de App Store Connect va en los secretos de GitHub.
