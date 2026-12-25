# DESIGN · days

Contrato de diseño para desarrollar days en SwiftUI (iOS 26, Liquid Glass). Sale de `bucle/SISTEMA.md`, la hoja de Componentes de Pen, `bucle/DEFINITIVO.md`, `bucle/PANTALLAS.md`, `bucle/FASE1-CIERRE.md`, el final de `bucle/BRIEF.md` y los marcos de notas de cada pantalla. Si algo choca, manda el BRIEF. Lo que no está decidido aparece como **abierto** y lo que no tiene valor en las fuentes, como **por definir**.

## 1. Principios
1. **Oscuro primero.** Se diseña, se prueba y se enseña en oscuro. El claro tiene que estar bien, pero va después. El tema lo elige la persona y no cambia solo con la hora.
2. **Evitar al máximo la presión y la ansiedad.** Nada de rojo de estado, cuentas atrás, metas que culpen, rachas rotas ni tiempo «perdido». Parar nunca penaliza: siempre se puede pausar y seguir, o pausar y terminar.
3. **Primero lo importante.** Lo esencial se entiende en 3 s. Las frases largas van más abajo, más pequeñas o detrás de un toque.
4. **Un solo objeto protagonista por pantalla.** El resto usa neutros y, como mucho, un color de ámbito por elemento (4 o 5 colores a la vez como máximo).
5. **Rangos antes que metas.** «~45» es una referencia, no una meta. El progreso avanza hacia delante y nunca muestra más tiempo del real.
6. **Iconos antes que palabras.** Toda acción lleva un SF Symbol. El texto de apoyo es opcional en tamaños normales y obligatorio en AX. La etiqueta de accesibilidad es obligatoria siempre.
7. **El agente propone y nunca empuja.** Nada cambia sin enseñarlo y sin poder deshacerlo.
8. **Cristal solo en navegación y controles,** en una capa, con tinte solo en lo activo. Los fondos son lisos.

## 2. Tokens

### 2.1 Color (oscuro / claro / alto contraste)
Los tokens de alto contraste (`ac-*`) llevan oscuro y claro. Se aplican con `colorSchemeContrast == .increased`.

| Token | Oscuro | Claro | AC oscuro | AC claro |
|---|---|---|---|---|
| `ha-bg` fondo | #0E1116 | #F5F5F1 | #0E1116 | #FFFFFF |
| `ha-tx` texto | #F2F3F5 | #121416 | #FFFFFF | #000000 |
| `ha-tx2` texto 2 | #A4A9B1 | #595D62 | #D0D4DA | #3A3D41 |
| `he-hora` hora secundaria | #737A85 | #868A8F | #B4BAC3 | #4A4E53 |
| `ha-eje` eje | #30353E | #D3D3CC | #6B7380 | #73766F |
| `hd-punto` punto | #5A616C | #9A9C98 | por definir | por definir |
| `h2-panel` panel opaco | #161B22 | #EAEAE3 | por definir | por definir |
| `ha-glass` cristal | #1E232B al C7 | #FFFFFF al C7 | #1E232BFA | #FFFFFFFA |
| `ha-glass-borde` | #FFFFFF1F | #1214161A | #FFFFFF66 | #00000059 |
| `ha-sel` selección | #F2F3F51F | #12141612 | por definir | por definir |
| Interruptor apagado | por definir | por definir | #6B7380 | #73766F |

Medidos en las notas: texto 2 en AC da 12,7:1 y 10,9:1, y la hora en AC da 9,7:1 y 8,4:1. El `he-hora` normal da 4,4:1 en oscuro y 3,2:1 en claro, **por debajo de 4,5:1**: para horas pequeñas hay que corregirlo (**abierto**). Los ejes e interruptores de AC dan 3,4:1 o más.

**Ámbitos** (el color nunca va solo: siempre con icono o etiqueta):

| Ámbito | Oscuro | Claro | AC oscuro | AC claro |
|---|---|---|---|---|
| Programación `ha-prog` | #3CCFB8 | #157A6B (texto `ha-prog-tx` #0F6A5C) | #5CE6CF | #0B5A4E |
| UNED `ha-uned` | #7EA2F5 | #2F5FD0 | #A6C0FF | #1D47B0 |
| Cuerpo `ha-cuerpo` | #F0935A | #B8561C | #FFB083 | #8F3F0E |
| Comida `ha-comida` | #E0B04A | #B07A12 | #F2CB6E | #6E4B06 |
| Chispa `ha-chispa` (solo Chispa y el agente) | #A995FF | #6B4FD8 | #C6B8FF | #4F33C4 |

- Todos los de AC dan 7:1 o más sobre el fondo.
- **Tinte de lo en marcha** (`ha-prog-tinte`): el ámbito al 11 % en oscuro y al 8 % en claro. Otros tintes (`ha-uned-tinte`…) siguen la misma regla.
- **Pista del anillo** (`ha-prog-pista`): los mismos valores que `ha-eje`. Propuesta de K4, a validar en las capturas.
- **Cuerpo `cu-m1`…`cu-m6`:** `ha-cuerpo` con alfa creciente, para la luz del anillo: 0,35 · 0,48 · 0,61 · 0,74 · 0,87 · 1. Propuesta de K4, a validar en las capturas.
- Contraste mínimo del texto: **4,5:1 en el peor píxel**, también sobre cristal. Los contrastes no se han medido con herramienta (**pendiente**).

### 2.2 Tipografía
En el lienzo se usa Geist porque Pen no tiene SF Pro. La app usa **SF Pro** con la misma escala, a través de estilos de Dynamic Type para que escale. La correspondencia con los estilos de texto es una propuesta.

| Uso (lienzo) | Geist | SF Pro en la app | Estilo propuesto |
|---|---|---|---|
| Título de página («Jueves 26») | 32 Bold | 32 Bold | `.largeTitle` adaptado |
| Cifra de progreso («32») | 22 SemiBold | 22 SemiBold, cifras monoespaciadas | `.title2` |
| Paso actual de Foco | 22 SemiBold | 22 SemiBold | `.title2` |
| Resumen («2 h 50») · bloques que quedan | 17 SemiBold · 17 Medium | igual | `.headline` · `.body` |
| Título de lo en marcha | 16 SemiBold | igual | `.callout` |
| Hecho, tareas del panel, «libres» · cabecera del panel | 15 Regular · 15 SemiBold | igual | `.subheadline` |
| Horas · hora del ahora · subtítulos · huecos | 13 Medium · 13 Bold · 13 Regular · 13 SemiBold | igual | `.footnote` |
| «de ~45» | 12 Regular | igual | `.caption` |
| Tab bar | 10 Medium/SemiBold | la del sistema | sistema |
| Voz de Chispa | Source Serif 4 cursiva 15 | **Source Serif 4 cursiva 15** (se empaqueta) | escalada con `relativeTo: .subheadline` |

- Nada por debajo de 10 pt.
- La serifa es la firma de Chispa: solo la usa ella.

### 2.3 Iconos: Lucide → SF Symbols
Trazo fino. En filas van de 13 a 16 pt y en la tab bar, a 22 pt. La tabla es una **propuesta que hay que validar en el dispositivo**.

| Uso | Lucide (lienzo) | SF Symbol |
|---|---|---|
| Hoy | sun | `sun.max` |
| Plan | calendar-days | `calendar` |
| Ámbitos | shapes | `square.on.circle` |
| Cuerpo | activity | `waveform.path.ecg` |
| Comida | utensils | `fork.knife` |
| Chispa, agente | sparkle(s) | `sparkle` / `sparkles` |
| Añadir, captura | plus | `plus` |
| Seguir, empezar | play | `play.fill` |
| Pausa | pause | `pause.fill` |
| Paso hecho, hecho | check | `checkmark` |
| Aparcar, Aparcadas | archive | `archivebox` |
| Dictado | mic | `mic` |
| Cerrar, quitar, «Ahora no» | x | `xmark` |
| Editar | pencil | `pencil` |
| Deshacer | undo-2 | `arrow.uturn.backward` |
| Ancla fija · ancla suave | lock · lock-open | `lock.fill` · `lock.open` |
| Pico de energía · curva | zap · activity | `bolt` · `waveform.path` |
| Fecha límite | flag | `flag` |
| Primer paso | corner-down-right | `arrow.turn.down.right` |
| Programación | code | `chevron.left.forwardslash.chevron.right` |
| UNED | graduation-cap | `graduationcap` |
| Informe · lectura | file-text · book-open | `doc.text` · `book` |
| Llamar · ubicación | phone · map-pin | `phone` · `mappin` |
| En 1 h · esta tarde · sin fecha | timer · sunset · calendar-x | `timer` · `sunset` · `calendar.badge.minus` |
| Sin hora | circle-dashed | `circle.dashed` |
| Modo temporal | burbuja discontinua | `bubble.left` con trazo discontinuo (**por definir**) |

### 2.4 Espaciado y radios
- **Espaciado:** margen lateral de 16, huecos internos de 2 a 7, separación entre grupos de 20 y filas hechas de 34 pt. En la barra En curso, padding de 10 y hueco de 6.
- **Toques:** 44×44 pt como mínimo.
- **Radios:** asa 3, fondo de lo en marcha 14, panel 26, pestaña activa 27 y tab bar 31. Los de hojas, campos y tarjetas de propuesta están **por definir** (usar los del sistema).
- **Lo en marcha:** 386×60 pt con radio 14. Va en el tercio superior y nunca ocupa más de media pantalla.
- **Lienzo de referencia:** iPhone 16 Pro, 402×874 pt.

## 3. Componentes y estados
Todos están dibujados en oscuro, claro y alto contraste en la página «Componentes» (`rondas/pantallas/png/Comp-*.png`).

**Bloque de la línea de tiempo.** Un solo eje continuo de 1 pt (`ha-eje`), sin cortes ni topes. La duración tiñe el eje a 2 pt desde el nodo hasta el siguiente bloque, y los huecos quedan en neutro. Lo que queda va a escala de 60 pt/h.
| Estado | Aspecto |
|---|---|
| Hecho | Punto lleno de 8 pt del ámbito, check a la derecha y fila de 34 pt |
| En marcha | Anillo de progreso de 22 pt sobre el eje, fondo tintado de radio 14, hora del ahora en 13 Bold y «32 min de ~45» |
| Por venir | Aro de 11 pt (relleno `ha-bg`, borde del ámbito), hora, título, icono del ámbito, duración y «se cruza 5 min» |
| Hueco libre | Eje neutro, «1 h 20 libre» en 13 SemiBold y sugerencia de Chispa en serifa |
| Sin hora | Nunca en la línea: va a su panel propio abajo |

**Anillo de Marcas.** Es el objeto de progreso único.
- **Dial de Foco:** una marca por minuto en el color del ámbito, «~45» en el bisel y la cifra en el centro.
- **A 44, 22 y 20 pt:** anillo continuo, con la pista y el arco de progreso del ámbito. A 20 pt, 24 marcas parecían el indicador de carga de iOS.
- **Estados:** en marcha (ámbito), en pausa (gris, cifra congelada) y pasado de «~45» (anillo completo, la cifra sigue, sin rojo).
- **Abierto:** cuánto vale una vuelta en los tamaños pequeños. La hoja de Componentes dice 45 min; las notas de Isla dicen una hora, con marcas de 3 o 5 min. Hay que unificarlo.

**Barra En curso.** Cristal sobre las pestañas (`tabViewBottomAccessory`). La píldora del agente va a la izquierda, lo en marcha en el centro y «+» a la derecha. Es un solo objeto.
| Estado | Aspecto |
|---|---|
| En marcha | Anillo de 20 + «32 min» en el tinte del ámbito. Al tocarlo, abre Foco |
| En pausa (reposo) | Anillo y fondo neutros, icono de pausa, sin «min» |
| Vacía | Icono play sobre «Empezar algo» en 13 Regular. A 15 pt no cabe junto a la píldora, que necesita 211 pt |
| Tras aceptar una propuesta | Muestra «Deshacer» |

**Tab bar.** Cinco pestañas con texto: Hoy, Plan, Ámbitos, Cuerpo y Comida. Iconos de 22 y etiquetas de 10. Lleva `tabBarMinimizeBehavior(.onScrollDown)`.

**Botón principal.**
- Nunca una píldora blanca, ni a todo el ancho con relleno sólido, ni un CTA morado.
- **Varias acciones:** barra de cristal como en Foco, con la principal sobre `ha-sel`. Icono de 22 + etiqueta de 10.
- **Una acción sin ámbito:** `ha-sel` + icono + texto en 15 SemiBold. La secundaria va al lado y sin fondo.
- **Con ámbito:** tinte del ámbito y texto en su tinta, como en Aparcar.
- **Pulsado:** escala a 0,97.

**Interruptor de consentimiento.** Es neutro y nunca violeta. Encendido: pista `ha-tx` y botón `ha-bg`. Apagado: pista gris y botón blanco. Se distingue por la luminosidad y la posición del botón. Las notas de Agente decían violeta; manda la hoja de Componentes.

**Propuesta del agente.**
| Estado | Aspecto |
|---|---|
| Propuesta | Borde violeta discontinuo de 1 pt (4/4; en AC, 1,5 pt). Se edita o se quita |
| Aceptada | Sin borde, con el tinte del ámbito e icono de deshacer |
| Con alcance | Argumento en serifa y selector «Solo esta / Las futuras / Todas». Acciones «Mover» y «Dejarlo así» |

**Chip de energía.** Leyenda de la curva y rayo con «pico» junto a la hora. En Semana: rayo + alta, media o baja.

**Hoja de cristal** (como Aparcar). Asa, título con lo en marcha (anillo pequeño), botón de cerrar, campo con micrófono, tres opciones iguales y la acción con ámbito.

**Fila del panel de lo sin hora.**
- Plegado: carrusel de icono y nombre (toques de 44).
- Desplegado: título, contexto («llevas 3 h 10 · vas por Conclusiones», «cabe a las 19:30») y acción (play, llamar, ubicación).

## 4. Reglas por pantalla

### Hoy (base «Hoy · H2»)
- La línea es la protagonista. En reposo ocupa 545 de 681 pt útiles: los 7 bloques del día se ven sin scroll.
- Lo en marcha va en el tercio superior y mide 60 pt. Justo debajo va lo siguiente con hora, sin nada en medio.
- **Panel de lo sin hora:**
  - En reposo mide 98 pt y asoma sobre la tab bar con asa, «Sin hora 4» y un carrusel que se funde a la derecha.
  - Desplegado sube a 400 pt (al deslizar o tocar el asa). Lleva contexto y acción por tarea, y «Aparcadas 2» al final. No hay velo detrás.
- Al desplazar, la cabecera se pliega y el panel se queda fijo.
- El fondo nunca cambia por encima ni por debajo del ahora.

### Foco · dial (por defecto)
- **Arriba:** el paso actual en 22 SemiBold. Encima, pequeños, la tarea y «paso 2 de 4». Debajo, el siguiente paso en una línea.
- **Centro:** el dial de Marcas, con la cifra y «desde las 15:20». Nunca cuenta atrás.
- **Debajo:** lo siguiente con hora, lo justo para no sorprender y sin protagonismo.
- **Acciones:** Pausa, Aparcar y Paso hecho, grandes y al mismo nivel, en la barra de cristal. Chispa solo como icono arriba a la derecha.
- **Estados:**
  - Pausa: la cifra se congela y la acción pasa a Seguir.
  - Pasado (68 min): anillo completo, la cifra sigue y «Vas a tu ritmo».
  - XXL: el paso crece y el dial cede altura.

### Foco · línea (opcional)
- Es Hoy con zoom: el tramo en marcha se amplía y lleva las marcas de minuto encima.
- Lo anterior y lo siguiente se ven pequeños.
- Pausa y pasado funcionan igual que en el dial.
- En XXL solo quedan el tramo, el paso y lo siguiente, con las acciones debajo.

### Plan («¿cuándo?»)
- **Vistas:** Día, Semana y Mes, con selector o pellizco. Se desliza de lado para el día o la semana siguiente.
- **Energía:** una curva fina y neutra pegada al eje, nunca una banda de fondo. El rayo marca el pico.
- **Anclas:**
  - Candado cerrado: ancla fija, que nunca se mueve, tampoco el agente.
  - Candado abierto: ancla suave (entrenos y comidas), que se mueve con un toque largo.
- **Bandeja «Cuando pueda»:** se arrastra con el asa. La fila destino se marca con selección neutra, aparece la hora de encaje y la capacidad se recalcula antes de soltar. «Ordénalo» se lo deja al agente.
- **Agente:** argumenta con la energía. Si algo se repite, pide el alcance.
- **Mes:** horizonte sin cuenta atrás. Hitos con aro e icono, sin «faltan N días». Los puntos de cada día dicen qué ámbitos hay.

### Cuerpo
Manda §9. Los detalles (Recuperación, Sueño, Esfuerzo, Energía y estrés) siguen con el diseño anterior hasta su turno.

### Agente (Chispa)
- **Píldora:** al tocarla crece a una hoja de cristal con el contexto de la pantalla y tres sugerencias. Deslizar hacia arriba abre el chat completo.
- Toda propuesta lleva el borde discontinuo y no cambia nada hasta que se acepta. Al aceptarla, va a «Lo que ha hecho» con Deshacer. Lo que recuerda se dice en una línea con Olvidar.
- **Volcado mental:** la transcripción es la protagonista. «Listo» lleva a Revisar: cada actividad con tamaño, cuándo y primer paso, editable en su sitio. Nada se añade hasta «Añadir las 5». «Repartir» deja que Chispa las coloque.
- **Desglose:** los pasos van sobre el eje de Hoy, con aros violetas mientras son propuesta. El primer paso se marca como fácil. La hora se propone con su porqué.
- **Permisos dato a dato:** un interruptor por fuente. Primero el modelo local; la clave de IA, apagada y preguntando.
- **Chispa:** dos ojos en un disco violeta tenue, sin boca. Su voz va en serifa. El modo temporal no guarda la conversación ni alimenta la memoria.

### Onboarding (60 s)
- **Recorrido:** Bienvenida → «¿Qué tienes en la cabeza?» (voz o texto) → Revisar (de 3 a 7 actividades) → calendario, opcional → primer Hoy.
- «Prefiero empezar con el día vacío» salta a un Hoy vacío.
- Las pantallas 1 a 4 son modales, sin pestañas ni barra En curso.
- Reutiliza el volcado y la vista previa del agente, con una sola salida: «Armar mi día».
- «Es un minuto» es una frase, nunca un contador ni una barra.
- **Calendario:**
  - Primero una hoja propia de la app; la alerta del sistema va después de «Permitir». «Ahora no» pesa lo mismo.
  - **EventKit da acceso total o ninguno.** «Asistentes y lugar» es un filtro de la app sobre lo que lee, no un permiso parcial.
- **Primer Hoy:** empieza en lo que queda, sin checks.
- **Permisos en contexto:** notificaciones al poner la primera hora, Salud al abrir Cuerpo, la clave de IA si el modelo local no llega y GitHub al añadir la fuente.

### Aparcar («¿Dónde lo dejas?»)
- Es una hoja a media altura que se abre desde Foco. El dial queda velado detrás, sin moverse. Es la misma hoja desde la línea.
- Guarda el paso, la nota y los minutos reales. No dice «no terminaste».
- La nota es opcional. Al dictar, el botón pasa a detener (relleno del ámbito).
- **Tres opciones iguales,** con la hora real: en 1 h, esta tarde (el primer hueco libre) y sin fecha (por defecto).
- **En Hoy:** queda una fila comprimida con el icono de Aparcadas en lugar del check. Aparcadas muestra la última arriba. Play la retoma donde se dejó.

### Paso hecho
- **Pulsar:** un toque, sin confirmación. El botón se tiñe y llega el háptico `.impact(.light)`.
- **Cierre (~1 s):**
  - Las marcas encendidas se quedan y las que faltaban se apagan al 30 %. Nunca se encienden de golpe.
  - En el centro, check y «32 min · de 15:20 a 15:52». «~45» sigue en el bisel.
  - Háptico `.success` una sola vez. Sin confeti, sin sonido y sin barra de acciones.
- **Después:** «Descansar» y «Siguiente paso» pesan igual, sin avance automático.
- **Tarea terminada:** doble check y el total real. Descansar o Volver a Hoy; no se propone otra tarea.
- **Desde la línea:** el tramo se congela y el anillo pasa a nodo hecho.

### Bloqueo, Live Activity e Isla
- **ActivityKit:**
  - 160 pt de alto como máximo (diseñada a 159).
  - El tiempo es `Text(timerInterval:countsDown: false)` y avanza solo, sin push.
  - El anillo es `ProgressView(timerInterval:)` circular, enmascarado con la forma de las marcas.
  - En pausa se envía una actualización con el tiempo fijo.
  - Acciones con **App Intents:** Pausa/Seguir y Paso hecho («Hecho»). Aparcar abre la app, porque necesita la hoja.
- **Qué se ve en cada sitio:**
  - Bloqueo: tiempo, desde cuándo, paso en dos líneas, lo siguiente y dos acciones grandes al mismo nivel. Lo siguiente choca con «quitar 16:00 Tutoría» (ver §8).
  - Isla expandida: lo mismo, sin lo siguiente.
  - Isla compacta: anillo + 32:07.
  - Isla mínima: el anillo de 20 pt con el icono del ámbito dentro (9 pt). Es idéntica al lado izquierdo de la compacta.
- **Pausa:** todo en gris, «En pausa desde las 15:52» y la acción tintada pasa a Seguir.

## 5. Movimiento y hápticos
| Regla | Valor |
|---|---|
| Curva | ease-out |
| Duración | menos de 300 ms |
| Pulsar | escala 0,97 |
| Momento expresivo | uno por pantalla como máximo (en Foco, el cierre de Paso hecho) |
| Reducir movimiento | fundidos de 200 ms en lugar de deslizamientos y barridos; se mantienen los hápticos de confirmación |
| Bucles | ninguno, salvo el humo de Cuerpo (§9) |
| Celebraciones | ninguna ruidosa: ni confeti ni anillos que estallan |

- Cada animación explica algo: la hoja sube desde su origen y Foco se acerca desde Hoy.
- **Hápticos definidos:** `.impact(.light)` al tocar Paso hecho y `.success` en el cierre.
- **Por definir:** los hápticos de Pausa, Seguir, Aparcar, aceptar una propuesta y arrastrar en Plan.

## 6. Accesibilidad
- **Dynamic Type hasta AX5.** Todo el texto escala. En AX se ve el texto de las acciones. En XXL el contenido nunca queda tapado por el accesorio ni la tab bar: el relleno inferior suma accesorio + tab bar + 16. La tab bar se queda a 10 pt, como en iOS, con Large Content Viewer.
- **VoiceOver:** cada icono lleva su etiqueta y el micrófono se anuncia como «dictado». El anillo de Marcas se lee como valor y rango, por ejemplo «32 minutos, suele llevarte unos 45». La redacción exacta está **por definir**. La banda de Cuerpo también se lee.
- **Aumentar contraste:** tokens `ac-*`, borde discontinuo de 1,5 pt y cristal casi opaco.
- **Reducir transparencia:** relleno opaco (`ha-glass` AC #1E232BFA / #FFFFFFFA).
- **Materiales:** Liquid Glass del sistema, `.regular` y nunca `.ultraThin`. Grano del 4 % como máximo y nunca detrás de cifras.
- **Toques y color:** 44×44 pt como mínimo. El color nunca va solo.
- **Inclusión neurodivergente:** empezar, parar y retomar sin culpa. Poca carga mental. Sin cuentas atrás.

## 7. Los «no» de Sito
- El fondo no cambia por encima ni por debajo del ahora. Nada de bandas, sombreados ni energía como fondo.
- La línea no se corta: nada de palitos ni cápsulas sueltas.
- Nada de tarjeta blanca con sombra, píldoras grandes ni CTA morado.
- Nada de emojis, halos, resplandores, bandas de luz, degradados de meditación ni texturas.
- Nada de relieve ni bisel duro, ni barras macizas saturadas.
- Nada de IA slop ni cajitas, ni metáforas que haya que explicar.
- Nada de rojo de estado, cuentas atrás, rachas que castigan ni tono infantil.
- Lo sin hora nunca va entre lo en marcha y lo siguiente.
- El texto largo no va delante de lo importante.
- Que no parezca Tiimo.
- El agua no es la base del progreso. Fuera de Foco, nunca.

## 8. Pendiente de pulir (copiado de DEFINITIVO)
- **Hoy:**
  - Pasada de textos aplicada a medias (`rondas/hoy/textos.md`); nombre del panel sin decidir.
  - Integrar las ideas de G (contexto, «cabe aquí») en el panel de H2.
- **Foco A:**
  - Rotular o quitar el punto azul del dial.
  - Equilibrar el hueco inferior.
  - Bajar el peso de lo próximo (la tutoría), según el principio de no presionar.
- **Foco B:** avisar con honestidad y sin culpa cuando el tramo atraviesa un evento con hora.
- **Isla:** quitar «16:00 Tutoría» de la Live Activity (el anillo pequeño ya es continuo: resuelto en Componentes).
- **Aparcar:**
  - Recalcular «libres».
  - Las opciones no deberían ser recuadros.
  - Falta el marco de la hoja desde la vista de línea.
- **Paso hecho:**
  - Decidir si hay «Deshacer».
  - El paso 4 tiene contenido de relleno.
- **Plan:** la curva de energía vertical sin rótulo se lee mal; en Día se apilan tres capas flotantes (bandeja, En curso, tab bar).
- **Agente y Onboarding:** pasar los botones principales («Añadir las 5», «Empezar», «Permitir») y los interruptores al componente nuevo; faltan el Hoy tras «Ahora no» al calendario y el día vacío.
- **Alto contraste:** los tokens `ac-*` existen, pero ninguna pantalla tiene aún su versión en alto contraste.
- **Global:**
  - Contrastes sin medir con herramienta.
  - En el lienzo, Geist y Lucide sustituyen a SF Pro y SF Symbols.

**Decisiones abiertas de Sito:**
- Foco: dónde se cambia entre dial y línea.
- Live Activity: segundos o solo minutos; cronómetro de la Isla en verde o blanco.
- La chincheta de «Comprar avena»: si abre algo o solo avisa.
- Si la app estima la duración de tareas como «Leer tema 5».
- Pestañas Ámbitos y Comida sin diseñar: la Fase 1 no las pide («el resto lo derivan los agentes con el sistema de diseño»); su contenido está en la spec «Mapa v3».

**Abiertos de este contrato:**
- Vuelta del anillo pequeño (45 min o una hora).
- `he-hora` por debajo de 4,5:1.
- Tokens `ac-*` de panel, selección y punto.
- Pista `ha-prog-pista` y alfas de `cu-m*`: propuestos en K4, pendientes de validar en las capturas.
- Tabla de SF Symbols por validar.
- Hápticos fuera de Paso hecho.

## 9. Cuerpo · Cristal (elegido por Sito el 24-12-2026)
En la pantalla Cuerpo manda esta sección sobre el resto del documento, incluidos los «no» de §7 sobre halos y degradados. Fuera de Cuerpo no cambia nada todavía.

**Orden.** Una sola página, sin selector: flor, leyenda, Fogar, Energía y estrés, Señales de la noche, Movimiento, Últimas dos semanas y «Editar Cuerpo». Cada dato abre su detalle. Arriba a la derecha, tu estado: solo el icono si estás activo; con palabra y fecha («Enfermo, hasta el 1 ene») si no.

**Tu zona normal** es la referencia de todo, siempre en gris: entre qué valores sueles moverte (percentiles 15 a 85 de los 30 días anteriores; 14 días por horas en las curvas). Esfuerzo usa el rango de hoy. Con menos de 7 días no hay zona, y se dice.
- Punto dentro o fuera de la zona. Nunca tics, metas ni rojo.
- Estar fuera se dice con palabras («Por encima»), no solo con color.

**Color.** Un color por dato: Recuperación verde, Sueño azul, Energía amarillo, Estrés turquesa, Esfuerzo naranja. Cuanto más alto el valor, más color; los bajos se van a gris. En Esfuerzo manda lo cerca que está de tu zona. Los iconos no se apagan. El estrés va de 0 a 100 y en él menos es mejor: se va a gris al subir.

**Cada dato, su gráfica.**
| Dato | Gráfica |
|---|---|
| Cambia durante el día | Curva sobre tu zona de cada hora, con huecos si faltan horas |
| Se mide una vez por noche | Hilo vertical con bolita |
| Se va sumando | Carril horizontal |
| Suma o resta puntos | Balanza: desde el centro, a la derecha suma y a la izquierda resta |
| Dos semanas | Tendencia sobre tu zona, con huecos los días sin dato |

**Cristal.** Liquid Glass del sistema, solo en navegación y controles. Las tarjetas son translúcidas con filo de luz, sin desenfoque. Con Reducir transparencia o Aumentar contraste son opacas y no hay humo.

**Humo.** Detrás de la flor y de las tarjetas, con el color de cada dato y tan tenue como bajo sea. Nunca dentro de una gráfica. Solo se mueve el de la flor, entre 19 y 29 s por recorrido. Quieto con Reducir movimiento o ahorro de batería.

**Fogar.** Cuenta cómo estás en uno o dos párrafos; no manda ni propone cambios. Tarjeta propia: noche, hueso, brasa, su F y Figtree 17. Las palabras que nombran un dato llevan su color y negrita. Hoy las frases se escriben en la app; dirán «con IA» cuando las escriba la IA.

**Tu estado.** Si dos o más señales de la noche se salen, Fogar pregunta en su tarjeta: nombra las señales y ofrece Enfermo, Resaca, Cansancio y Estoy bien. Resaca y Cansancio cuentan como Descansando hasta mañana; el motivo no se guarda. Después dice qué ha apuntado, con «Cambiar» y «Deshacer». La hoja «¿Cómo estás?» enseña los cuatro estados, hasta cuándo (siempre con fecha, nunca días que faltan) y qué cambia. Volver a abrirla no alarga el plazo. Lo elegido va en tinta invertida, sin color ni tic.

**Sueño.** Su detalle abre con la flor de cerca: el pétalo de Sueño arriba, con su cifra dentro, y los demás de fondo. Debajo: Fogar, Tu noche (fases en carriles y cuánto de cada una; tocar una atenúa las demás), Cómo ha ido (fichas con hilo) y Últimas dos semanas (Puntos, Horas, Horario). Todo el humo es azul. Las fases son tres tonos del azul de Sueño, siempre con su nombre. Sin datos, la flor se queda vacía y Fogar lo explica.

**Recuperación.** Mismo molde: su pétalo de cerca, Fogar, Qué la mueve hoy y Últimas dos semanas (Puntos, Variabilidad, Pulso). Todo el humo es verde. «Qué la mueve hoy» es una cuenta que se puede leer: 70, lo que sale con todo como siempre, más o menos los puntos de cada señal, hasta la cifra del pétalo. Tiene que cuadrar siempre. Las señales van de la que más mueve a la que menos, con su valor y dónde cae, y cada una abre su detalle. Sumar va en verde y restar en gris, con su signo; un 0 es lo normal. 70 no es una meta ni tu zona, y no se pinta como tal. Mientras te conoce se ven las señales, sin cuenta.

**Movimiento.**
| Qué | Cómo |
|---|---|
| Cargando | Un esqueleto con las piezas en su sitio: anillo vacío, nombres a la vista y barras donde irán los números y lo que dirá Fogar. Una sombra suave lo cruza en 1,6 s |
| Abrir la pantalla | Los pétalos salen del centro uno tras otro: muelle de 0,7 s, 50 ms entre ellos. Es el momento expresivo |
| Hilos y carriles | Al verse por primera vez, la marca va a su sitio: muelle de 0,45 s sin rebote |
| Curvas | Se trazan de izquierda a derecha en 0,6 s, una vez |
| Elegir un dato | Los demás bajan al 30 % en 200 ms, con háptico de selección |
| Reducir movimiento | Todo aparece en su sitio; el esqueleto no se mueve |

**Letra grande.** Desde XXL, los datos de la flor pasan a una lista debajo. En AX, las fichas van en una columna.
