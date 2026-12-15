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
#   DAYS_RONDAS    rondas de corrección si la CI falla o el revisor pide cambios (por defecto 2)
set -euo pipefail
export PATH="$HOME/.local/bin:$PATH" # claude se instala ahí y tmux/systemd no lo cargan

REPO="${DAYS_REPO:-fogarhome/days}"
DIR="${DAYS_DIR:-$HOME/proyectos/days}"
ESPERA="${DAYS_ESPERA:-600}"
LIMITE="${DAYS_LIMITE:-14400}"
LIMITE_REVISOR="${DAYS_LIMITE_REVISOR:-3600}"
RONDAS="${DAYS_RONDAS:-2}"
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

# Ronda de corrección sobre un PR ya abierto: el mismo tipo de agente, con el motivo delante.
agente_corregir() {
  local n="$1" rama="$2" wt="$3" pr="$4" motivo="$5"
  cd "$wt" && claude -p "$(sed "s/{{ISSUE}}/$n/g; s/{{PR}}/$pr/g; s#{{REPO}}#$REPO#g; s#{{RAMA}}#$rama#g; s#{{MOTIVO}}#$motivo#g" "$AQUI/prompt-corregir.md")" \
      --allowedTools "$HERRAMIENTAS Bash(gh pr comment:*) Bash(git push origin $rama) Bash($(pwd)/scripts/agentes/test-app.sh) Bash($(pwd)/scripts/agentes/test-linux.sh)" --permission-mode acceptEdits >>"$LOG" 2>&1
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

# PR abierto de esa rama en el propio repo: el repo es público y un fork puede usar el mismo nombre.
pr_propio() {
  gh pr list -R "$REPO" --head "$1" --json number,isCrossRepository \
    --jq '[.[] | select(.isCrossRepository | not)][0].number // empty'
}

# Lo hecho se guarda en una rama local aparte (sin push: el repo es público), porque
# al reintentar la issue el worktree se borra y su rama vuelve a origin/main.
guardar_rescate() {
  local n="$1" wt="$2" motivo="$3" base="${4:-origin/main}" rescate
  [ -d "$wt" ] || return 0
  if [ -n "$(git -C "$wt" status --porcelain)" ] || [ "$(git -C "$wt" rev-list --count "$base..HEAD" 2>/dev/null || echo 0)" -gt 0 ]; then
    rescate="rescate/$n-$(date +%Y%m%d%H%M)"
    git -C "$wt" add -A && git -C "$wt" commit -qm "Trabajo a medias de la issue #$n ($motivo)" || true
    git -C "$wt" branch "$rescate" \
      && log "issue #$n: trabajo a medias guardado en la rama local $rescate" || log "issue #$n: no pude guardar el trabajo a medias"
  fi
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

  # Si ya hay PR de esta rama (el bucle se reinició a mitad), se sigue desde él en vez de rehacerla.
  local pr
  pr="$(pr_propio "$rama")"
  if [ -n "$pr" ]; then
    log "issue #$n: ya tiene el PR #$pr; sigo desde ahí"
    git -C "$DIR" fetch -q origin "$rama" || true
    guardar_rescate "$n" "$wt" "antes de retomar el PR" "origin/$rama"
    rm -rf "$wt"
    git -C "$DIR" worktree prune
    git -C "$DIR" worktree add -B "$rama" "$wt" "origin/$rama" >/dev/null
    revisar_y_mezclar "$pr" "$n" "$wt" "$rama"
    return
  fi

  guardar_rescate "$n" "$wt" "antes de rehacerla"
  rm -rf "$wt"
  git -C "$DIR" worktree prune
  # Si el agente llegó a empujar la rama pero no abrió el PR, se parte de ella: si no, su push se rechazaría.
  local base=origin/main
  git -C "$DIR" rev-parse -q --verify "refs/remotes/origin/$rama" >/dev/null && base="origin/$rama"
  git -C "$DIR" worktree add -B "$rama" "$wt" "$base" >/dev/null

  # 1. El agente que trabaja: implementa, prueba en Linux, empuja y abre el PR.
  local r=0
  con_limite "$LIMITE" agente_trabajo "$n" "$rama" "$wt" || r=$?
  if [ "$r" -eq 124 ]; then
    log "issue #$n: el agente pasó de $LIMITE s; lo corto"
    guardar_rescate "$n" "$wt" "cortado por tiempo"
  elif [ "$r" -ne 0 ]; then
    log "issue #$n: el agente terminó con error"
  fi

  pr="$(pr_propio "$rama")"
  if [ -z "$pr" ]; then
    log "issue #$n: sin PR; la marco como bloqueada"
    gh issue edit "$n" -R "$REPO" --remove-label en-curso --add-label bloqueada >/dev/null
    gh issue comment "$n" -R "$REPO" --body "El bucle no consiguió abrir un PR. Hace falta revisarla a mano." >/dev/null
    return
  fi

  revisar_y_mezclar "$pr" "$n" "$wt" "$rama"
}

# Verde solo si todas las comprobaciones pasan. `gh pr checks --watch` da por buena una cancelación,
# y GitHub cancela (o da por fallida) la de macOS cuando no tiene máquinas libres: entonces se relanza, hasta 5 veces.
ci_verde() {
  local pr="$1" intento estados oid run
  for intento in 1 2 3 4 5; do
    gh pr checks "$pr" -R "$REPO" --watch >/dev/null 2>&1 || true
    estados=",$(gh pr checks "$pr" -R "$REPO" --json bucket --jq '[.[].bucket] | unique | join(",")' 2>/dev/null || true),"
    [ "$estados" = ",pass," ] && return 0
    # Sin respuesta de GitHub (corte de red): no es rojo, se espera. El 2026-12-14 esto dejó
    # la #115 bloqueada toda la noche con la CI en verde.
    if [ "$estados" = ",," ]; then sleep 300; continue; fi
    # Aún en curso (un corte de red puede cortar el --watch antes de tiempo): se vuelve a esperar.
    if [[ "$estados" == *,pending,* && "$estados" != *,fail,* ]]; then sleep 60; continue; fi
    # Por el commit del PR, no por la rama: un fork puede llamarse igual.
    oid="$(gh pr view "$pr" -R "$REPO" --json headRefOid --jq .headRefOid)"
    run="$(gh run list -R "$REPO" --commit "$oid" --limit 1 --json databaseId --jq '.[0].databaseId // empty')"
    [ -n "$oid" ] && [ -n "$run" ] || return 1
    # Sin máquina: GitHub cancela o da por fallido un job que no llegó a arrancar (2026-12-10, macOS
    # «capacity constraints»). Si ningún job fallido ejecutó un paso, no es el código: se relanza.
    if [[ "$estados" == *,fail,* ]] && [ "$(gh run view "$run" -R "$REPO" --json jobs \
         --jq '[.jobs[] | select(.conclusion == "failure" or .conclusion == "cancelled") | (.steps | length)] | (length > 0 and all(. == 0))')" != true ]; then
      return 1
    fi
    log "PR #$pr: GitHub no llegó a pasar la CI (cancelada o sin máquina); la relanzo ($intento/5)"
    gh run rerun "$run" -R "$REPO" --failed >/dev/null || return 1
    sleep 60
  done
  return 1
}

# Las líneas útiles del último fallo de la CI, para la ronda de corrección (no se suben: .git/info/exclude).
# Se busca la ejecución por el commit del PR, no por la rama (un fork puede llamarse igual).
# Devuelve 1 si no hay líneas de fallo (CI sin checks o cancelada): entonces no se gasta ronda.
guardar_fallo_ci() {
  local pr="$1" wt="$2" oid run
  oid="$(gh pr view "$pr" -R "$REPO" --json headRefOid --jq .headRefOid)"
  [ -n "$oid" ] || return 1
  run="$(gh run list -R "$REPO" --commit "$oid" --limit 1 --json databaseId --jq '.[0].databaseId // empty')"
  [ -n "$run" ] || return 1
  gh run view "$run" -R "$REPO" --log-failed 2>/dev/null | sed 's/^.*Z //' \
    | grep -E "error|Error|fail|FAIL|does not match|✘" | tail -n 80 >"$wt/.fallo-ci.txt" || true
  [ -s "$wt/.fallo-ci.txt" ]
}

# El último comentario del revisor, solo de la cuenta del bucle: el corrector no lee comentarios de terceros.
guardar_revision() {
  local pr="$1" wt="$2" yo
  yo="$(gh api user --jq .login)"
  gh pr view "$pr" -R "$REPO" --json comments \
    --jq "[.comments[] | select(.author.login == \"$yo\" and (.body | startswith(\"## Revisión\")))] | last | .body // empty" \
    >"$wt/.revision.txt"
  [ -s "$wt/.revision.txt" ]
}

# «CAMBIOS» si la última revisión del bucle es posterior al último commit del PR y acaba en esa línea.
# Solo CAMBIOS: uno viejo cuesta una ronda de corrección; APROBADO siempre sale de una revisión nueva.
# El 2026-12-14, al retomar la #111, un segundo revisor aprobó el mismo código que el primero
# había rechazado, y se mezcló sin los arreglos.
veredicto_previo() {
  local pr="$1" yo
  yo="$(gh api user --jq .login)"
  gh pr view "$pr" -R "$REPO" --json comments,commits --jq "
    (.commits | last | .committedDate) as \$c
    | [.comments[] | select(.author.login == \"$yo\" and (.body | startswith(\"## Revisión\")) and .createdAt > \$c)]
    | last | (.body // \"\") | split(\"\n\") | map(select(test(\"\\\\S\"))) | last // \"\" | select(test(\"^VEREDICTO: CAMBIOS\\\\s*$\")) | sub(\"\\\\s+$\"; \"\")"
}

# Una ronda de corrección. Devuelve 1 si el agente no empujó nada nuevo.
corregir() {
  local pr="$1" n="$2" wt="$3" rama="$4" motivo="$5" antes despues r=0
  antes="$(git -C "$wt" ls-remote origin "refs/heads/$rama" | cut -f1)"
  log "PR #$pr: ronda de corrección ($motivo)"
  con_limite "$LIMITE" agente_corregir "$n" "$rama" "$wt" "$pr" "$motivo" || r=$?
  [ "$r" -eq 0 ] || log "PR #$pr: la corrección terminó con código $r"
  rm -f "$wt/.fallo-ci.txt" "$wt/.revision.txt"
  despues="$(git -C "$wt" ls-remote origin "refs/heads/$rama" | cut -f1)"
  if [ "$antes" = "$despues" ]; then
    log "PR #$pr: la corrección no subió nada"
    return 1
  fi
  sleep 30 # que la CI nueva arranque antes de mirarla
}

# Tres intentos (ahora, a los 2 min y a los 5 min más): el 2026-12-10 un corte con GitHub
# dejó un PR para Sito sin ronda de corrección.
reintentar() {
  "$@" || { sleep 120; "$@"; } || { sleep 300; "$@"; }
}

dejar_para_sito() {
  local pr="$1" n="$2"
  gh pr edit "$pr" -R "$REPO" --add-label revisar-sito >/dev/null
  # Sin esto la issue sigue abierta y la vuelta siguiente la rehace.
  gh issue edit "$n" -R "$REPO" --remove-label en-curso --add-label bloqueada >/dev/null
  log "PR #$pr: queda para Sito"
}

revisar_y_mezclar() {
  local pr="$1" n="$2" wt="$3" rama="$4" ronda=0 veredicto tocadas
  local f
  for f in .fallo-ci.txt .revision.txt; do
    grep -qxF "$f" "$DIR/.git/info/exclude" 2>/dev/null || echo "$f" >>"$DIR/.git/info/exclude"
  done
  log "PR #$pr: espero la CI"
  sleep 30
  while true; do
    if ! ci_verde "$pr"; then
      log "PR #$pr: CI en rojo"
      if [ "$ronda" -lt "$RONDAS" ]; then
        ronda=$((ronda + 1))
        if reintentar guardar_fallo_ci "$pr" "$wt"; then
          corregir "$pr" "$n" "$wt" "$rama" "la CI está en rojo; las líneas del fallo están en .fallo-ci.txt." && continue
        elif ci_verde "$pr"; then
          continue # sin líneas de fallo y ahora en verde: era la red, no el código
        fi
      fi
      dejar_para_sito "$pr" "$n"
      return
    fi

    # 2. Otro agente, sin el contexto del primero, revisa el diff contra las specs.
    veredicto="$(veredicto_previo "$pr" 2>>"$LOG" || true)"
    if [ -n "$veredicto" ]; then
      log "PR #$pr: CI en verde; ya hay revisión de este código"
    else
      log "PR #$pr: CI en verde; pido revisión"
      # Con límite: el 2026-12-09 un revisor tardó 6 h y volvió vacío.
      veredicto="$(con_limite "$LIMITE_REVISOR" agente_revisor "$pr" "$wt" 2>>"$LOG" | tail -n 1)" || veredicto="" # si el revisor falla, el PR queda para Sito; antes tumbaba el bucle
    fi
    # Llaves: con locale UTF-8, el bash 3.2 de macOS lee «» como parte del nombre y set -u tumba el bucle.
    log "PR #$pr: veredicto «${veredicto}»"

    if [ "$veredicto" = "VEREDICTO: CAMBIOS" ] && [ "$ronda" -lt "$RONDAS" ]; then
      ronda=$((ronda + 1))
      reintentar guardar_revision "$pr" "$wt" \
        && corregir "$pr" "$n" "$wt" "$rama" "el revisor pidió cambios; su revisión está en .revision.txt." && continue
      dejar_para_sito "$pr" "$n"
      return
    fi
    break
  done

  tocadas="$(gh pr diff "$pr" -R "$REPO" --name-only | grep -E "$PROTEGIDAS" || true)"

  # --admin: la regla de main pide aprobación extra; Sito decidió (2026-12-05) que el bucle
  # mezcle solo con CI verde, revisor APROBADO y sin rutas protegidas.
  if [ "$veredicto" = "VEREDICTO: APROBADO" ] && [ -z "$tocadas" ] \
     && gh pr merge "$pr" -R "$REPO" --squash --delete-branch --admin >/dev/null; then
    log "PR #$pr: mezclado"
  else
    [ -n "$tocadas" ] && gh pr comment "$pr" -R "$REPO" --body "Toca rutas protegidas, así que no se mezcla solo:
$tocadas" >/dev/null
    dejar_para_sito "$pr" "$n"
    return
  fi
  gh issue edit "$n" -R "$REPO" --remove-label en-curso >/dev/null || true
}

# Un corte de red con GitHub tumba el script (set -e) a mitad de tarea y launchd lo relanza.
# Lo que quedó «en-curso» no lo trabaja nadie, y saltárselo rompe la cadena: se bloquea y se espera a Sito.
# Sin `|| true`: si GitHub falla aquí, el script sale y launchd lo relanza, en vez de saltarse la limpieza.
# Ahora se reintenta (trabajar() sigue desde el PR si ya existe); solo se bloquea al tercer reinicio.
a_medias="$(gh issue list -R "$REPO" --state open --label agente --label en-curso --json number --jq '.[].number')"
for n in $a_medias; do
  # Solo cuentan los de la cuenta del bucle (repo público) y desde el último bloqueo (si Sito la desbloquea, vuelve a cero).
  yo="$(gh api user --jq .login)"
  reinicios="$(gh issue view "$n" -R "$REPO" --json comments --jq "[.comments[] | select(.author.login == \"$yo\") | .body] | (map(startswith(\"El bucle se reinició a mitad de esta tarea por tercera vez\")) | rindex(true) // -1) as \$b | .[\$b+1:] | map(select(startswith(\"El bucle retoma\"))) | length")"
  if [ "$reinicios" -ge 2 ]; then
    log "issue #$n: el bucle se reinició a mitad por tercera vez; la marco como bloqueada"
    gh issue edit "$n" -R "$REPO" --remove-label en-curso --add-label bloqueada >/dev/null
    gh issue comment "$n" -R "$REPO" --body "El bucle se reinició a mitad de esta tarea por tercera vez. Hace falta revisarla a mano." >/dev/null || true
  else
    log "issue #$n: el bucle se reinició a mitad de la tarea; la retomo"
    gh issue edit "$n" -R "$REPO" --remove-label en-curso >/dev/null
    gh issue comment "$n" -R "$REPO" --body "El bucle retoma esta tarea: se reinició a mitad." >/dev/null || true
  fi
done
# `siguiente_issue` busca por el índice, que tarda en ver que ya no tiene `en-curso`:
# sin esperar, cogería la issue siguiente de la cadena antes que la retomada.
[ -z "$a_medias" ] || sleep 60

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
