# Producto

«days» es el nombre de trabajo; el comercial se decide al publicar.

## Qué es
Una app de iPhone y Watch (y iPad con diseño adaptable; el Mac queda fuera por ahora) para llevar toda tu vida: estudio, trabajo, salud, entrenos, rutinas y casa, con un agente que propone y deja decidir. Referencias: Tiimo (planificación visual) y Bevel (salud); hay que inspirarse sin copiarlas.

## Principios
- **Núcleo y módulos opcionales:** Plan (núcleo), **Cuerpo** (sobre HealthKit; incluye Comida) y **Fogar** (agente y casa). Los módulos se pueden apagar.
- **Gratis y sin servidores propios:** local-first en el iPhone. La IA es local (Foundation Models), con la clave del usuario (en el llavero) o con el gateway de Fogar del usuario.
- **Transparencia total:** el agente pide permiso dato a dato. Toda acción lleva «Aplicar», «Ahora no» y deshacer.
- **Sin culpa:** no existe «vencido» ni la racha rota. Sin rojo ni cuentas atrás (ver `DESIGN.md`).
- **Pensada para cerebros neurodivergentes y días flexibles:** el horario es opcional y por día (planificado, ordenado o en flujo), con varias cosas en curso a la vez.
- **Ámbitos flexibles:** estudios, trabajo, proyectos… con propiedades que el agente monta desde archivos, texto o la web.

## Agente en tres niveles
1. Local: reglas y Foundation Models. Las reglas de planificación no dependen de ningún modelo.
2. Modelo propio: clave del usuario.
3. Gateway de Fogar: el único proactivo.

## Datos
- El iPhone recoge y calcula; solo salen resúmenes, con consentimiento dato a dato.
- Modelo del día en SwiftData con CloudKit privado. **Nada de salud en CloudKit.**

## Arquitectura
- Swift 6, SwiftUI, iOS 26+ y watchOS 26.
- Paquetes: `AppCore`, `PlanKit`, `HealthScores`, `FogarClient` (lógica pura, Linux) y `DesignSystem`, `HealthKitBridge` (solo Apple).
- Targets: app de iPhone, app de Watch y extensión de widgets/Live Activity.
- Los módulos solo hablan por contratos (`EnergyProfile`, `DaySummary`, eventos de contexto). Los contratos se cierran antes de paralelizar.

## Salida escalonada
- **Tienda:** Plan primero y sin HealthKit (configuración `Tienda`; hoy solo oculta las pestañas y aún enlaza HealthKitBridge).
- **Interna (TestFlight):** todos los módulos (configuración `Interna`).
- Cuerpo y Fogar llegan como actualizaciones. Si App Review objeta salud + IA de un particular, Cuerpo puede salir como app aparte con los mismos paquetes.

## Watch
Referencia: Series 10 (tiene temperatura de muñeca). Ahora, En curso, foco, complicación de energía, entreno en vivo y alarma inteligente.

## Nota sobre versiones anteriores
La spec original hablaba de 4 pestañas (Hoy, Plan, Cuerpo, Agente) y de una paleta «papel, tinta y luz» con índigo. **Ya no vale:** mandan las 5 pestañas de `mapa-v3.md` y los tokens de `DESIGN.md`; el agente es la píldora global, no una pestaña.
