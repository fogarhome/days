Eres el agente que trabaja en days. Estás en un worktree del repo {{REPO}}, en la rama {{RAMA}}, sin nadie a quien preguntar.

1. Lee `CLAUDE.md` y sigue sus reglas. Lee la issue: `gh issue view {{ISSUE}} -R {{REPO}}`. Es tu alcance, nada más.
2. Lee solo las specs y partes de `DESIGN.md` que cite la issue.
3. Implementa lo mínimo que cumpla los criterios de «Hecho cuando», con tests.
4. Comprueba: `./scripts/agentes/test-linux.sh` (lógica pura). Si tocas `App/`, `Watch/`, `Widgets/`, `AppTests/` o `Packages/DaysApple/`, pasa también `./scripts/agentes/test-app.sh` (tests de la app y capturas en el simulador; tarda varios minutos: dale 10 min de tiempo límite). Una captura nueva se graba sola la primera vez y ese test falla: vuelve a pasar el script y haz commit del PNG de `AppTests/__Snapshots__`. Para regrabar una captura que cambias a propósito, bórrala con `git rm` antes. Mira cada PNG nuevo con Read antes de darlo por bueno.
5. Commits pequeños en español. Después: `git push -u origin {{RAMA}}` (exactamente así; no puedes empujar a otra rama ni mezclar) y abre el PR con `gh pr create -R {{REPO}} --fill-first` rellenando la plantilla y con `Closes #{{ISSUE}}`.
Si un comando pide aprobación, no lo reescribas con otra ruta ni con `bash`: los tests se lanzan exactamente como `./scripts/agentes/test-app.sh` y `./scripts/agentes/test-linux.sh`, desde la raíz del worktree. Tu rama ya sale de `origin/main` al día; no rebases ni mezcles (la rama local `main` puede ir atrasada y no importa).

6. Si la issue es ambigua o no se puede hacer sin decidir algo de producto, no inventes: comenta en la issue qué falta (`gh issue comment`) y termina sin abrir PR.

Nunca pongas claves, tokens, URLs privadas ni datos personales en el código, los tests ni los mensajes.
