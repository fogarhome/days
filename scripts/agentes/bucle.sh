#!/usr/bin/env bash
# Bucle de agentes de days. Corre en el servidor (Linux) dentro de tmux o como servicio.
# Coge una issue con la etiqueta `agente`, trabaja en un worktree, abre un PR,
# espera la CI, pide la revisión a otro agente y aplica las reglas de merge.
#
# Configuración solo por entorno (nada privado en el repo):
#   DAYS_REPO      repo de GitHub (por defecto fogarhome/days)
#   DAYS_DIR       clon local (por defecto ~/proyectos/days)
#   DAYS_ESPERA    segundos entre vueltas sin trabajo (por defecto 600)
#   DAYS_UNA_VEZ   si vale 1, hace una sola vuelta y sale
#   DAYS_LIMITE    segundos máximos del agente que trabaja (por defecto 14400, 4 h)
#   DAYS_LIMITE_REVISOR  segundos máximos del revisor (por defecto 3600, 1 h)
set -euo pipefail
export PATH="$HOME/.local/bin:$PATH" # claude se instala ahí y tmux/systemd no lo cargan

REPO="${DAYS_REPO:-fogarhome/days}"
DIR="${DAYS_DIR:-$HOME/proyectos/days}"
ESPERA="${DAYS_ESPERA:-600}"
LIMITE="${DAYS_LIMITE:-14400}"
LIMITE_REVISOR="${DAYS_LIMITE_REVISOR:-3600}"
AQUI="$(cd "$(dirname "$0")" && pwd)"
LOG="$DIR/../days-bucle.log"

log() { echo "$(date '+%F %T') $*" | tee -a "$LOG"; }

# Rutas que nunca se mezclan solas: contratos, CI, diseño y el propio bucle.
PROTEGIDAS='^(Packages/DaysCore/Sources/AppCore/|\.github/|project\.yml|DESIGN\.md|CLAUDE\.md|scripts/agentes/)'

# El trabajador no puede mezclar ni empujar a main: solo a su rama (se añade en trabajar()).
HERRAMIENTAS='Read Edit Write Glob Grep Bash(git add:*) Bash(git commit:*) Bash(git status:*) Bash(git diff:*) Bash(git log:*) Bash(git mv:*) Bash(git rm:*) Bash(gh issue view:*) Bash(gh issue comment:*) Bash(gh pr create:*) Bash(gh pr view:*) Bash(./scripts/agentes/test-linux.sh:*) Bash(./scripts/agentes/test-app.sh:*) Bash(ls:*) Bash(mkdir:*)'

# Corta un comando que pasa de $1 segundos; macOS no trae `timeout`. Devuelve 124 si lo corta.
# El 2026-12-07 un agente se quedó colgado 26 h sin error y paró la cola entera.
con_limite() {
  local limite="$1" pid vigia r=0
  shift
  "$@" &
  pid=$!
  # Se mira la hora real cada 30 s: un `sleep "$limite"` no cuenta el tiempo con el Mac dormido.
  # Primero se apuntan los hijos y se corta al padre, para que no siga con la línea siguiente.
  ( fin=$(( $(date +%s) + limite ))
    while [ "$(date +%s)" -lt "$fin" ]; do sleep 30; done
    hijos="$(pgrep -P "$pid")"; kill -TERM "$pid" 2>/dev/null; [ -z "$hijos" ] || kill -TERM $hijos 2>/dev/null ) &
  vigia=$!
  wait "$pid" || r=$?
  pkill -P "$vigia" 2>/dev/null || true
  kill "$vigia" 2>/dev/null || true
  wait "$vigia" 2>/dev/null || true
  if [ "$r" -eq 143 ]; then return 124; fi
  return "$r"
}

agente_trabajo() {
  local n="$1" rama="$2" wt="$3"
  cd "$wt" && claude -p "$(sed "s/{{ISSUE}}/$n/g; s#{{REPO}}#$REPO#g; s#{{RAMA}}#$rama#g" "$AQUI/prompt-trabajo.md")" \
      --allowedTools "$HERRAMIENTAS Bash(git push -u origin $rama) Bash($(pwd)/scripts/agentes/test-app.sh) Bash($(pwd)/scripts/agentes/test-linux.sh)" --permission-mode acceptEdits >>"$LOG" 2>&1
}

agente_revisor() {
  local pr="$1" wt="$2"
  cd "$wt" && claude -p "$(sed "s/{{PR}}/$pr/g; s#{{REPO}}#$REPO#g" "$AQUI/prompt-revisor.md")" \
      --allowedTools 'Read Glob Grep Bash(gh pr view:*) Bash(gh pr diff:*) Bash(gh pr comment:*) Bash(gh issue view:*) Bash(git show:*) Bash(git fetch:*)' </dev/null
}

preparar_clon() {
  [ -d "$DIR/.git" ] || gh repo clone "$REPO" "$DIR"
  git -C "$DIR" fetch --prune origin
}

siguiente_issue() {
  gh issue list -R "$REPO" --state open --label agente \
    --search '-label:en-curso -label:bloqueada sort:created-asc' \
    --json number,title --limit 1 --jq '.[0] | "\(.number)\t\(.title)"'
}

trabajar() {
  local n="$1" titulo="$2"
  local slug rama wt
  # El iconv de macOS sale con 1 ante «ñ» o tildes; con pipefail eso tumbaba el bucle.
  slug="$(echo "$titulo" | { iconv -f utf-8 -t ascii//TRANSLIT 2>/dev/null || true; } | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | cut -c1-40 | sed 's/-$//')"
  rama="agente/$n-$slug"
  wt="$DIR/../days-wt/$n"

  gh issue edit "$n" -R "$REPO" --add-label en-curso >/dev/null
  log "issue #$n: empiezo en $rama"

  rm -rf "$wt"
  git -C "$DIR" worktree prune
  git -C "$DIR" worktree add -B "$rama" "$wt" origin/main >/dev/null

  # 1. El agente que trabaja: implementa, prueba en Linux, empuja y abre el PR.
  local r=0
  con_limite "$LIMITE" agente_trabajo "$n" "$rama" "$wt" || r=$?
  if [ "$r" -eq 124 ]; then
    log "issue #$n: el agente pasó de $LIMITE s; lo corto"
    # Lo hecho se guarda en una rama local aparte (sin push: el repo es público), porque
    # al reintentar la issue el worktree se borra y su rama vuelve a origin/main.
    if [ -n "$(git -C "$wt" status --porcelain)" ] || [ "$(git -C "$wt" rev-list --count origin/main..HEAD)" -gt 0 ]; then
      local rescate="rescate/$n-$(date +%Y%m%d%H%M)"
      git -C "$wt" add -A && git -C "$wt" commit -qm "Trabajo a medias de la issue #$n (cortado por tiempo)" || true
      git -C "$wt" branch "$rescate" \
        && log "issue #$n: trabajo a medias guardado en la rama local $rescate" || log "issue #$n: no pude guardar el trabajo a medias"
    fi
  elif [ "$r" -ne 0 ]; then
    log "issue #$n: el agente terminó con error"
  fi

  local pr
  pr="$(gh pr list -R "$REPO" --head "$rama" --json number --jq '.[0].number // empty')"
  if [ -z "$pr" ]; then
    log "issue #$n: sin PR; la marco como bloqueada"
    gh issue edit "$n" -R "$REPO" --remove-label en-curso --add-label bloqueada >/dev/null
    gh issue comment "$n" -R "$REPO" --body "El bucle no consiguió abrir un PR. Hace falta revisarla a mano." >/dev/null
    return
  fi

  revisar_y_mezclar "$pr" "$n" "$wt"
}

# Verde solo si todas las comprobaciones pasan. `gh pr checks --watch` da por buena una cancelación,
# y GitHub cancela la de macOS cuando no tiene máquinas libres: entonces se relanza, hasta 3 veces.
ci_verde() {
  local pr="$1" intento estados rama run
  for intento in 1 2 3; do
    gh pr checks "$pr" -R "$REPO" --watch >/dev/null 2>&1 || true
    estados=",$(gh pr checks "$pr" -R "$REPO" --json bucket --jq '[.[].bucket] | unique | join(",")' 2>/dev/null || true),"
    case "$estados" in
      ,pass,) return 0 ;;
      *,fail,*|,,) return 1 ;;
      *,cancel,*)
        log "PR #$pr: CI cancelada por GitHub; la relanzo ($intento/3)"
        rama="$(gh pr view "$pr" -R "$REPO" --json headRefName --jq .headRefName)"
        run="$(gh run list -R "$REPO" --branch "$rama" --limit 1 --json databaseId --jq '.[0].databaseId')"
        gh run rerun "$run" -R "$REPO" --failed >/dev/null || return 1
        sleep 30 ;;
    esac
  done
  return 1
}

revisar_y_mezclar() {
  local pr="$1" n="$2" wt="$3"
  log "PR #$pr: espero la CI"
  sleep 30
  if ! ci_verde "$pr"; then
    log "PR #$pr: CI en rojo"
    gh pr edit "$pr" -R "$REPO" --add-label revisar-sito >/dev/null
    gh issue edit "$n" -R "$REPO" --remove-label en-curso --add-label bloqueada >/dev/null
    return
  fi

  # 2. Otro agente, sin el contexto del primero, revisa el diff contra las specs.
  log "PR #$pr: CI en verde; pido revisión"
  local veredicto
  # Con límite: el 2026-12-09 un revisor tardó 6 h y volvió vacío.
  veredicto="$(con_limite "$LIMITE_REVISOR" agente_revisor "$pr" "$wt" 2>>"$LOG" | tail -n 1)" || veredicto="" # si el revisor falla, el PR queda para Sito; antes tumbaba el bucle
  # Llaves: con locale UTF-8, el bash 3.2 de macOS lee «» como parte del nombre y set -u tumba el bucle.
  log "PR #$pr: veredicto «${veredicto}»"

  local tocadas
  tocadas="$(gh pr diff "$pr" -R "$REPO" --name-only | grep -E "$PROTEGIDAS" || true)"

  # --admin: la regla de main pide aprobación extra; Sito decidió (2026-12-05) que el bucle
  # mezcle solo con CI verde, revisor APROBADO y sin rutas protegidas.
  if [ "$veredicto" = "VEREDICTO: APROBADO" ] && [ -z "$tocadas" ] \
     && gh pr merge "$pr" -R "$REPO" --squash --delete-branch --admin >/dev/null; then
    log "PR #$pr: mezclado"
  else
    gh pr edit "$pr" -R "$REPO" --add-label revisar-sito >/dev/null
    # Sin esto la issue sigue abierta y la vuelta siguiente la rehace.
    gh issue edit "$n" -R "$REPO" --add-label bloqueada >/dev/null
    [ -n "$tocadas" ] && gh pr comment "$pr" -R "$REPO" --body "Toca rutas protegidas, así que no se mezcla solo:
$tocadas" >/dev/null
    log "PR #$pr: queda para Sito"
  fi
  gh issue edit "$n" -R "$REPO" --remove-label en-curso >/dev/null || true
}

# Un corte de red con GitHub tumba el script (set -e) a mitad de tarea y launchd lo relanza.
# Lo que quedó «en-curso» no lo trabaja nadie, y saltárselo rompe la cadena: se bloquea y se espera a Sito.
# Sin `|| true`: si GitHub falla aquí, el script sale y launchd lo relanza, en vez de saltarse la limpieza.
a_medias="$(gh issue list -R "$REPO" --state open --label agente --label en-curso --json number --jq '.[].number')"
for n in $a_medias; do
  log "issue #$n: el bucle se reinició a mitad de la tarea; la marco como bloqueada"
  gh issue edit "$n" -R "$REPO" --remove-label en-curso --add-label bloqueada >/dev/null
  gh issue comment "$n" -R "$REPO" --body "El bucle se reinició a mitad de esta tarea. Hace falta revisarla a mano." >/dev/null || true
done

while true; do
  preparar_clon
  # Las tareas van en cadena: con una bloqueada, las siguientes también se bloquearían. Se espera a Sito.
  # (`--label` no pasa por el índice de búsqueda, que tarda en ver la etiqueta recién puesta.)
  bloqueadas="$(gh issue list -R "$REPO" --state open --label agente --label bloqueada --json number --jq '[.[].number] | join(",")')"
  if [ -n "$bloqueadas" ]; then
    log "issues bloqueadas ($bloqueadas): espero a que Sito las desbloquee"
    [ "${DAYS_UNA_VEZ:-0}" = 1 ] && exit 0
    sleep "$ESPERA"
    continue
  fi
  linea="$(siguiente_issue || true)"
  if [ -n "$linea" ] && [ "$linea" != "null	null" ]; then
    trabajar "${linea%%$'\t'*}" "${linea#*$'\t'}"
    sleep 60 # que GitHub vea la etiqueta `bloqueada` antes de la comprobación de la vuelta siguiente
  else
    log "sin issues con la etiqueta agente"
    [ "${DAYS_UNA_VEZ:-0}" = 1 ] && exit 0
    sleep "$ESPERA"
    continue
  fi
  [ "${DAYS_UNA_VEZ:-0}" = 1 ] && exit 0
done
