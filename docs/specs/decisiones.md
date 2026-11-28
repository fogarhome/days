# Decisiones

## Arquitectura local-first en Swift nativo (aceptada)
- Todo en Swift 6 y SwiftUI, iOS 26+. Los datos viven en el iPhone; integraciones por marcos de Apple (HealthKit, EventKit, App Intents) y, para la casa, por la API de Home Assistant o Fogar del usuario.
- La IA la conecta cada usuario con su propia clave, en el llavero.
- La lógica de dominio va en paquetes Swift puros para probarla en Linux.
- Descartado: núcleo en Rust compartido; cliente fino de un servidor (no habrá servidores propios).

## Estructura de la app (aceptada, pestañas actualizadas)
- Una sola app con un núcleo y módulos que se pueden apagar: Plan, Cuerpo y Fogar.
- Los módulos solo hablan por contratos (`EnergyProfile`, `DaySummary`, eventos de contexto). **Son la pieza más delicada: se cierran antes de paralelizar.**
- Salida escalonada: Plan primero y sin HealthKit; después Cuerpo y Fogar.
- Pestañas: las 5 de `mapa-v3.md` sustituyen a las 4 originales.

## Flujo de agentes y CI (aceptada)
- **Cola de trabajo:** issues de GitHub generadas desde las specs de cada fase.
- **Bucle en el servidor:** Claude Code headless coge una issue, trabaja en un worktree, abre un PR; la CI pasa y otro agente lo revisa; si todo está en verde, merge.
- **Compilación:** lógica en paquetes puros (Linux); la UI se valida en los runners macOS de GitHub Actions con snapshot tests; subida a TestFlight desde la CI.
- **Repo público** (runners macOS gratis): ninguna clave ni dato personal en el código, los tests o los logs.
- **Orden:** fases casi en serie hasta el Plan; un agente por módulo a partir de Cuerpo.
- Cada cambio del modelo de dominio a partir de la fase de Cuerpo necesita una decisión registrada.
