# Mapa v3: navegación y contenido

Para el aspecto (colores, tipografía, componentes, movimiento) manda `DESIGN.md`. Aquí va qué hay en cada sitio.

## La idea que lo ordena todo: tu ritmo
- Una cosa cada vez; el resto está ahí pero calla.
- Tú marcas el paso: el agente propone y nunca empuja; nada se mueve solo sin enseñarlo y sin deshacer.

## 1. Navegación
### Pestañas (iPhone): 5, con icono y texto
| Pestaña | Pregunta |
|---|---|
| **Hoy** | ¿Qué hago ahora? |
| **Plan** | ¿Cuándo? |
| **Ámbitos** | ¿Qué hay en mi vida? |
| **Cuerpo** | ¿Cómo estoy? |
| **Comida** | ¿Qué como? |

- Módulos apagados: sin Cuerpo desaparecen Cuerpo y Comida (3 pestañas); sin Comida queda Cuerpo (4). Implementado en `AppCore.Modules.tabs`.
- iPad: barra lateral con las mismas secciones y las subsecciones de Cuerpo desplegadas.

### Elementos globales
1. **Barra «En curso»:** cristal sobre las pestañas (`tabViewBottomAccessory`). Vacía dice «Empezar algo».
2. **Píldora del agente** («Pregúntame o cuéntame»), con el contexto de la pantalla, **dentro de la barra En curso, a la izquierda**: un solo objeto de cristal.
3. **Captura «+»** a la derecha de la misma barra.
4. **Cabecera:** título, tira de la semana donde aplique (Hoy, Plan, Comida, Cuerpo) y avatar (Tú).

### Captura por intención
Hoja de cristal con 6 intenciones: Tarea o idea · Comida (foto con IA, código de barras, buscar, describir, despensa, varios) · Entreno (empezar, rutina, registrar pasado, generar con IA) · Cómo estoy (ánimo y energía, diario) · Volcado mental · Preguntar. Lo último usado aparece arriba; mantener pulsado «+» repite la última captura.

## 2. Hoy
- El día en tres capas: anclas, lo ordenado y la cola.
- **Eje del día** continuo; los huecos libres dicen cuánto tiempo hay, sin juzgar («2 h 10 libres»); el «ahora» avanza.
- **Lo sin hora** («Cuando puedas») en su panel propio abajo, agrupado por ámbito.
- **Resumen del día** (arranque) con chips: sueño, energía, comida prevista, primer ancla, tiempo, y «Empezar el día».
- Comidas planificadas como anclas suaves. Cierre del día sin contadores ni rachas.

## 3. Plan
Día, semana y mes, con la bandeja «Cuando puedas» y la curva de energía. Entrenos y comidas como anclas suaves. Repetición con alcance: solo esta, las futuras o todas.

## 4. Ámbitos
Ámbitos, elementos, fuentes (GitHub, Obsidian) y plantillas. Listas sueltas (orden por prioridad, Eisenhower o duración). Rutinas reutilizables y biblioteca.
**Sin diseñar en la Fase 1:** se deriva del sistema de `DESIGN.md`.

## 5. Cuerpo
Una sola página, sin selector (decidido por Sito en diciembre de 2026, `DESIGN.md` §9): cada dato abre su detalle. La tabla recoge el contenido de cada detalle.

| Sección | Contenido |
|---|---|
| Resumen | Recuperación, Sueño y Esfuerzo (0-100 con bandas); energía como curva del día; estrés; estado; tarjetas editables |
| Sueño | Puntuación, fases, necesidad, tiempo en dormirse, pulso, alarma inteligente |
| Estrés y energía | Estrés 24 h, reservas y uso de energía |
| Entreno | Plan y rutinas, carga cardio y muscular, VO₂ máx., zonas, fuerza, frescura muscular, biblioteca, entreno en vivo |
| Diario | Entradas fijas, del día y automáticas; ánimo; correlaciones «parece que…» |
| Biología | Edad biológica, biomarcadores, analíticas, monitor de salud |

Detalle de cualquier métrica: gráfica con banda de normalidad (7 d … 1 A), tendencias, «¿Por qué no hay datos?», explicación y «Pregúntale al agente sobre esto».

## 6. Comida
Cuatro vistas: **Hoy** (lo comido en línea de tiempo, energía neta, macros con lo que falta, grupos de alimentos, «Repetir la de ayer») · **Despensa** (alimentos, recetas, comidas guardadas) · **Semana** (plan de comidas y lista de la compra) · **Objetivos** (calorías, macros, nutrientes a cumplir o limitar).
- Sin metas que culpen: «te faltan 40 g de proteína» es información, nunca en rojo.
- Base de alimentos regional (España); código de barras con Open Food Facts (licencia pendiente de verificar).
**Sin diseñar en la Fase 1:** se deriva del sistema de `DESIGN.md`.

## 7. Agente (Chispa)
Píldora global con contexto; chat completo con historial, memoria y modo temporal; volcado mental; desglose de tareas; planes de entreno y comida; registro con deshacer y permisos dato a dato.

## 8. Fuera de la app
- **Live Activity e Isla:** la actividad en curso con anillo, icono, tiempo hacia delante y botones (App Intents). Detalle en `DESIGN.md` §4.
- **Widgets:** Ahora; Hoy; Energía; Comida de hoy; Captura. Controles del Centro de control y del botón de acción.
- **Watch:** Ahora, En curso, foco, complicación de energía, entreno en vivo y alarma inteligente.

## 9. Color con base científica (resumen)
- Sin rojo en la interfaz; nada de «vencido» ni objetivos en rojo.
- Un color por ámbito, como mucho 5 a la vez, siempre con icono.
- Un tono reservado para el agente (violeta), con borde discontinuo en las propuestas.
- La energía se codifica con luminancia, no con tono.
- Saturación baja; el color fuerte solo en lo activo.
