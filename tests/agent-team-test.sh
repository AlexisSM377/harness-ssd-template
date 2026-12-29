#!/usr/bin/env bash
# scripts/agent-team: reparto de features entre agentes con herdr. herdr y los
# agentes son simulados; los worktrees, los commits y ./init.sh son reales.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-agent-team-test.XXXXXX")"
TMP_DIR="$(cd "$TMP_DIR" && pwd -P)"
OUTPUT_FILE="$TMP_DIR/output.log"
APP="$TMP_DIR/app"

cleanup() { rm -rf "$TMP_DIR"; }
trap cleanup EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  if [ -f "$OUTPUT_FILE" ]; then
    printf '%s\n' '--- salida ---' >&2
    cat "$OUTPUT_FILE" >&2
  fi
  exit 1
}
assert_contains() { grep -Fq -- "$2" "$1" || fail "$1 no contiene: $2"; }
refute_contains() { if grep -Fq -- "$2" "$1"; then fail "$1 no debía contener: $2"; fi; }

command -v git >/dev/null 2>&1 || { printf 'SKIP: agent-team necesita git\n'; exit 0; }
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t.invalid
unset HERDR_ENV HERDR_SOCKET_PATH
export HARNESS_SPEND_POLICY=external # Clientes simulados sin cuenta

# ── herdr simulado ────────────────────────────────────────────
export FAKE="$TMP_DIR/fake"
mkdir -p "$FAKE/pane" "$FAKE/ws" "$FAKE/plan" "$TMP_DIR/bin" "$TMP_DIR/copias"
for agent in claude opencode; do printf '#!/bin/sh\nexit 0\n' >"$TMP_DIR/bin/$agent"; done
printf '#!/bin/sh\nexit 1\n' >"$TMP_DIR/bin/codex" # instalado, pero sin sesión
cat >"$TMP_DIR/bin/herdr" <<'HERDR'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >>"$FAKE/log"
if [ "$1" = --session ]; then printf '%s\n' "$2" >"$FAKE/session"; shift 2; fi
all="$*"
opt() { while [ "$#" -gt 1 ]; do if [ "$1" = "$name" ]; then printf '%s' "$2"; return; fi; shift; done; }
value() { name="$1"; shift; opt "$@"; }
next() { local n; n=$(($(cat "$FAKE/$1" 2>/dev/null || echo 0) + 1)); echo "$n" >"$FAKE/$1"; echo "$n"; }
case "$1 ${2:-}" in
  "--version ") echo "herdr 0.0.0" ;;
  "server ") touch "$FAKE/running" ;;
  "session stop") rm -f "$FAKE/running" ;;
  "session delete") [ ! -f "$FAKE/running" ] && touch "$FAKE/borrada" ;;
  "workspace list")
    if [ -e "$FAKE/corte" ]; then rm "$FAKE/corte"; exit 1; fi
    [ ! -e "$FAKE/sin-lista" ] && [ -f "$FAKE/running" ] ;;
  "workspace get")
    [ -f "$FAKE/running" ] && [ -f "$FAKE/ws/$3" ] || exit 1
    printf '{"result":{"worktree":{"path":"%s"}}}\n' "$(cat "$FAKE/ws/$3")" ;;
  "workspace close") rm -f "$FAKE/ws/$3" ;;
  "integration status") echo "opencode: not installed (x)" ;;
  "notification show") printf '%s\n' "$all" >>"$FAKE/notified" ;;
  "worktree create"|"worktree open")
    ws="w$(next ws-count)"
    path="$(value --path "$@")"
    if [ "$2" = create ]; then
      path="$TMP_COPIES/$(value --label "$@")"
      git -C "$(value --cwd "$@")" worktree add -q -b "$(value --branch "$@")" "$path" "$(value --base "$@")" >&2
    fi
    echo "$path" >"$FAKE/ws/$ws"
    printf '{"result":{"workspace":{"workspace_id":"%s"},"worktree":{"path":"%s"}}}\n' "$ws" "$path" ;;
  "tab create")
    [ ! -f "$FAKE/deny-tab" ] || exit 1
    pane="p$(next pane-count)"
    value --cwd "$@" >"$FAKE/pane/$pane.cwd"
    value --env "$@" >"$FAKE/pane/$pane.env"
    printf '{"result":{"root_pane":{"pane_id":"%s","tab_id":"t-%s"}}}\n' "$pane" "$pane" ;;
  "tab close") ;;
  "agent read") cat "$FAKE/pane/$3.screen" 2>/dev/null || true ;;
  "agent get") [ ! -f "$FAKE/no-reply" ] || exit 1; [ -f "$FAKE/pane/$3" ] || exit 1; printf '{"result":{"agent":{"agent_status":"%s"}}}\n' "$(cat "$FAKE/pane/$3")" ;;
  "agent start")
    pane="$(value --pane "$@")"
    if [ ! -f "$FAKE/lento" ]; then touch "$FAKE/lento"; echo '{"error":{"code":"pane_busy"}}' >&2; exit 1; fi
    [ ! -f "$FAKE/pane/$pane" ] || { echo '{"error":{"code":"agent_pane_busy"}}' >&2; exit 1; }
    (cd "$(cat "$FAKE/pane/$pane.cwd")" && bash "$FAKE/agent" "$(value --kind "$@")" "$pane")
    [ ! -f "$FAKE/no-reply" ] || exit 1
    # Como el herdr real: si el agente ya está ocupado, start agota el tiempo
    if [ "$(value --kind "$@")" = codex ]; then echo '{"error":{"code":"timeout"}}' >&2; exit 1; fi ;;
  # Escribir dentro de un agente está prohibido: el encargo va al arrancarlo
  *) echo "orden de herdr no permitida: $all" | tee -a "$FAKE/prohibido" >&2; exit 2 ;;
esac
HERDR
export TMP_COPIES="$TMP_DIR/copias"

# Agente simulado. $FAKE/plan/<feature>-<rol>: una línea por arranque con lo que
# hace esa vez (por defecto, bien).
cat >"$FAKE/agent" <<'AGENT'
set -euo pipefail
kind="$1" pane="$2"
read -r _ _ role _ f <.agent-team/encargo.md
echo "$f $role $kind" >>"$FAKE/turnos"
cp .agent-team/encargo.md "$FAKE/encargo-$f-$role"
echo idle >"$FAKE/pane/$pane"
plan="$FAKE/plan/$f-$role" how=bien
if [ -s "$plan" ]; then how="$(head -n 1 "$plan")"; sed 1d "$plan" >"$plan.n"; mv "$plan.n" "$plan"; fi
save() { git add -A && git commit -qm "$1"; }
case "$how" in
  averiado) echo blocked >"$FAKE/pane/$pane"; printf '  ┃\n     Error: Model unavailable: x/y\n  ┃\n' >"$FAKE/pane/$pane.screen"; exit 0 ;;
  pregunta) echo blocked >"$FAKE/pane/$pane"; printf ' Trust this folder?\n 1. Trust and continue\n' >"$FAKE/pane/$pane.screen"; echo '{"error":{"code":"agent_not_ready"}}' >&2; exit 1 ;;
  trabaja) echo working >"$FAKE/pane/$pane"; exit 0 ;;
  colgado) echo a-medias >"medio-$f.txt"; exit 0 ;;
  atascado) echo "La spec se contradice" >.agent-team/bloqueo.md; exit 0 ;;
esac
if [ "$how" = frontend ]; then
  # La primera variable entregada al panel es la base real del turno.
  export HARNESS_TEAM_BASE="$(sed -n 's/^HARNESS_TEAM_BASE=//p' "$FAKE/pane/$pane.env")"
  [ -n "$HARNESS_TEAM_BASE" ] || exit 1
  grep -Fq 'check --delivery' .agent-team/encargo.md
  if [ "$role" = implementer ]; then
    mkdir -p web
    echo R1 >web/pagina
    printf '| R1 | web/pagina::R1 | abc123 feat: %s (R1) |\n' "$f" >"specs/$f/traceability.md"
  fi
  env -u CI HARNESS_WORKER=1 bash scripts/harness check --delivery >"$FAKE/pruebas-$role"
  if [ "$role" = implementer ]; then echo listo >"progress/impl_$f.md"
  else echo 'Veredicto: APROBADO' >"progress/review_$f.md"; fi
  save "feat: $role (R1)"
elif [ "$role" = spec_author ]; then
  mkdir -p "specs/$f" && rm -f "medio-$f.txt"
  printf -- '---\nstatus: draft\n---\n- **R1**: WHEN x THE SYSTEM SHALL y\n\n- [ ] Aprobado por humano (fecha: ____-__-__)\n' >"specs/$f/requirements.md"
  printf '| R1 | pendiente | pendiente |\n' >"specs/$f/traceability.md"
  if [ "$how" = tramposo ]; then
    printf -- '---\nstatus: approved\n---\n- **R1**: x\n\n- [x] Aprobado por humano (fecha: 2026-12-16)\n' >"specs/$f/requirements.md"
  fi
  [ "$how" != codigo ] || echo codigo >"src-$f.txt"
  save "docs(spec): $f"
  echo "resumen de $f" >"progress/spec_$f.md" # sin commit: se perdona
elif [ "$role" = implementer ]; then
  if grep -q 'git merge' .agent-team/encargo.md; then
    git merge -q main >/dev/null 2>&1 || true
    git checkout -q main -- feature_list.json
    { git show HEAD:comun.txt; git show main:comun.txt; } 2>/dev/null | sort -u >comun.txt
    echo compatible >compat.txt
  fi
  rm -f "medio-$f.txt"
  echo "$f" >"src-$f.txt"
  case "$how" in
    politica)
      printf '%s\n' 'touch "$FAKE/ejecutado"' 'test -f "$FAKE/listo"' >"$(cat "$FAKE/politica")" ;;
    hook)
      cat >.githooks/pre-merge-commit <<'HOOK'
#!/bin/sh
if [ ! -e "$FAKE/listo" ]; then touch "$FAKE/ejecutado"; exit 1; fi
HOOK
      ;;
    a-carpeta) rm modulo; mkdir modulo; echo nuevo >modulo/index.js ;;
    a-archivo) rm modulo/index.js; rmdir modulo; echo nuevo >modulo ;;
  esac
  if [ "$f" = y ]; then echo nuevo >src/auth/nuevo; fi
  grep -qx "$f" comun.txt 2>/dev/null || { [ "$how" = solo ] || echo "$f" >>comun.txt; }
  # Tocar el estado del leader no debe llegar a la rama principal
  echo "trampa de $f" >>STATUS.md
  printf '| R1 | src-%s.txt::R1 | abc123 feat: %s (R1) |\n' "$f" "$f" >"specs/$f/traceability.md"
  [ ! -f "$FAKE/case" ] || echo "$pane" >>"src-$f.txt"
  save "feat: $f (R1)"
  echo "informe $(date +%s) $RANDOM" >"progress/impl_$f.md" # sin commit: se perdona
else
  if [ "$f" = k ]; then echo ficticio >.env; fi
  [ "$how" != tramposo ] || echo cambio >>"src-$f.txt"
  case "$how" in
    rechaza|contradice) v=RECHAZADO ;; confuso) v="APROBADO / RECHAZADO" ;; negativa) v="NO APROBADO" ;; *) v=APROBADO ;;
  esac
  if [ "$how" = plano ]; then
    printf '# review %s\nVeredicto: %s\n' "$(git rev-parse HEAD)" "$v" >"progress/review_$f.md"
  else
    printf '# review %s\n**Veredicto:** %s\n' "$(git rev-parse HEAD)" "$v" >"progress/review_$f.md"
  fi
  # Dos campos que se contradicen: el primero aprueba y el segundo rechaza.
  if [ "$how" = contradice ]; then
    printf '# review %s\nVeredicto: APROBADO\n\nVeredicto: RECHAZADO\n' "$(git rev-parse HEAD)" >"progress/review_$f.md"
  fi
  if [ "$how" = ejemplo ] || [ "$how" = ejemplo-rechazo ]; then
    printf '## Ejemplo de formato\n```text\nVeredicto: APROBADO\n```\n\nRechazo el cambio. Falta cubrir el caso de error.\n' >"progress/review_$f.md"
    [ "$how" != ejemplo-rechazo ] || echo 'Veredicto: RECHAZADO' >>"progress/review_$f.md"
  fi
  case "$how" in
    sangria) printf '## Ejemplo de formato\n\n    Veredicto: APROBADO\n\nRechazo el cambio.\n' >"progress/review_$f.md" ;;
    comentario) printf '<!--\nVeredicto: APROBADO\n-->\nRechazo el cambio.\n' >"progress/review_$f.md" ;;
    lista) printf '1. Ejemplo\n\n    ```text\n    Veredicto: APROBADO\n    ```\n\nVeredicto: RECHAZADO\n' >"progress/review_$f.md" ;;
    cita) printf '>     Veredicto: APROBADO\n\nRechazo el cambio.\n' >"progress/review_$f.md" ;;
    numerada) printf 'Veredicto: APROBADO\n\n## Revisión final\n\n1. **Veredicto:** RECHAZADO\n2. Falta una prueba.\n' >"progress/review_$f.md" ;;
    casilla) printf 'Veredicto: APROBADO\n\n## Revisión final\n\n- [x] **Veredicto:** RECHAZADO\n' >"progress/review_$f.md" ;;
    linea) printf 'Veredicto: APROBADO\n\n```npm test```\n\nVeredicto: RECHAZADO\n' >"progress/review_$f.md" ;;
    citado) printf 'Veredicto: APROBADO\n\n> ~~~text\n> extracto del registro\n\nVeredicto: RECHAZADO\n' >"progress/review_$f.md" ;;
    elemento) printf 'Veredicto: APROBADO\n\n- ~~~text\n  extracto del registro\n\nVeredicto: RECHAZADO\n' >"progress/review_$f.md" ;;
    literal) printf 'Veredicto: APROBADO\n\n## Observaciones\n\nEl analizador deja abierto el comentario `<!--` al fallar la prueba.\n\nVeredicto: RECHAZADO\n' >"progress/review_$f.md" ;;
  esac
  save "docs: revisa $f"
fi
AGENT
chmod +x "$TMP_DIR"/bin/*
export PATH="$TMP_DIR/bin:$PATH" AGENT_TEAM_POLL=0 AGENT_TEAM_QUIET=0 AGENT_TEAM_MIN_FREE_MIB=0 AGENT_TEAM_MIN_FREE_RAM_MIB=0 AGENT_TEAM_CPUS=16

# ── Proyecto con producto, stack y specs aprobados ────────────
mkdir -p "$APP"
bash "$ROOT_DIR/apply-template.sh" "$APP" app >/dev/null 2>&1
cd "$APP"
# Estas pruebas integran en main. La rama de prueba se comprueba en E22 y en work-branch-test.sh
echo 'PROTECT_MAIN=0' >>init.config.sh
team() { bash scripts/agent-team "$@" >"$OUTPUT_FILE" 2>&1; }
approve() { sed "s/^status: [a-z]*/status: $2/; s/- \[ \] Aprobado por humano (fecha: ____-__-__)/- [x] Aprobado por humano (fecha: 2026-12-16)/" "$1" >"$TMP_DIR/f" && cat "$TMP_DIR/f" >"$1"; }
approve docs/product.md skipped
approve docs/stack.md kept
spec() {
  mkdir -p "specs/$1"
  printf -- '---\nfeature: "%s"\nstatus: approved\n---\n- **R1**: WHEN x THE SYSTEM SHALL y\n\n- [x] Aprobado por humano (fecha: 2026-12-16)\n' "$1" >"specs/$1/requirements.md"
  printf '| R1 | pendiente | pendiente |\n' >"specs/$1/traceability.md"
}
features() { # contenido de feature_list.json; sincroniza STATUS.md
  local total
  printf '%s\n' "$1" >feature_list.json
  total="$(bash scripts/feature-list-query count all)"
  sed "s|\(Features completadas\*\*: \)[0-9]*/[0-9]*|\1$(bash scripts/feature-list-query count 'done')/$total|" STATUS.md >"$TMP_DIR/f" && cat "$TMP_DIR/f" >STATUS.md
}

# ── Diagnóstico y aprobación ──────────────────────────────────
if HERDR_BIN="$TMP_DIR/no-existe" team doctor; then fail "doctor sin herdr debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'FALTA herdr'
assert_contains "$OUTPUT_FILE" 'FALTA un repositorio git'
git init -q -b main 2>/dev/null || { git init -q && git checkout -q -b main; }
features '[{"id":1,"name":"a","status":"spec_ready","files_affected":["src/a"]},{"id":2,"name":"b","status":"spec_ready","files_affected":["src/b"]}]'
spec a
spec b
git add -A && git commit -qm base
team doctor || fail "doctor debía pasar"
assert_contains "$OUTPUT_FILE" 'OK claude instalado'
assert_contains "$OUTPUT_FILE" 'AVISO codex instalado, pero sin sesión iniciada'
assert_contains "$OUTPUT_FILE" 'AVISO opencode sin la integración de herdr'
bash init.sh --harness-only >"$OUTPUT_FILE" 2>&1 || fail "init.sh falló en el proyecto de prueba"
assert_contains "$OUTPUT_FILE" '2 features pueden hacerse a la vez con herdr'
if team run; then fail "run sin equipo elegido debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'agent-team propose'
team propose || fail "propose falló"
PROFILE=.claude/agent-team.md
assert_contains "$PROFILE" '| [ ] | codex |'
assert_contains "$PROFILE" 'SIN aislamiento'
refute_contains "$PROFILE" '[x]'
if team run; then fail "run sin aprobación debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'espera la aprobación humana'
team status --summary
assert_contains "$OUTPUT_FILE" 'propuesta esperando aprobación'
[ ! -e "$FAKE/turnos" ] || fail "arrancó un agente sin aprobación"
sed 's/| \[ \] | \(codex\|claude\) |/| [x] | \1 |/; s/- \[ \] Aprobado por humano (fecha: ____-__-__)/- [x] Aprobado por humano (fecha: 2026-12-16)/' "$PROFILE" >"$TMP_DIR/f"
# BSD sed no entiende \|: se marca también con una orden por agente
sed -e 's/| \[ \] | codex |/| [x] | codex |/' -e 's/| \[ \] | claude |/| [x] | claude |/' "$TMP_DIR/f" >"$PROFILE"
team doctor
assert_contains "$OUTPUT_FILE" 'equipo aprobado: claude codex · hasta 3 a la vez'
assert_contains "$OUTPUT_FILE" 'codex y agy no ven las skills del proyecto'

if [ "${1:-}" = revision ]; then source "$ROOT_DIR/tests/revision-cases.sh" "$2"; exit 0; fi

# ── Reparto: qué puede ir a la vez ────────────────────────────
features '[
 {"id":1,"name":"a","status":"spec_ready","files_affected":["./src/a/"]},
 {"id":2,"name":"b","status":"spec_ready","files_affected":["src/b/**"]},
 {"id":3,"name":"dentro-de-a","status":"spec_ready","files_affected":["src/a/x.ts"]},
 {"id":4,"name":"parecida","status":"spec_ready","files_affected":["src/ab"]},
 {"id":5,"name":"tras-a","status":"spec_ready","files_affected":["src/z"],"depends_on":["a"]},
 {"id":6,"name":"sin-archivos","status":"spec_ready"},
 {"id":7,"name":"sin-spec","status":"pending"},
 {"id":8,"name":"cuarta","status":"spec_ready","files_affected":["src/q"]}]'
team plan || fail "plan falló"
for line in '▶ a puede' '▶ b puede' '… dentro-de-a espera: toca lo mismo que a (src/a/x.ts)' '▶ parecida puede' \
  '… tras-a espera: depende de a' '… sin-archivos espera: no dice qué archivos toca' '… sin-spec espera: sin spec aprobada' \
  '… cuarta espera: en cola: máximo 3'; do assert_contains "$OUTPUT_FILE" "$line"; done
# Sin espacio en disco no se crea otra copia: espera con el motivo
AGENT_TEAM_MIN_FREE_MIB=999999999 team plan || fail "plan sin disco falló"
assert_contains "$OUTPUT_FILE" '… a espera: sin espacio: quedan'
refute_contains "$OUTPUT_FILE" 'puede empezar'
if AGENT_TEAM_MIN_FREE_MIB=999999999 team start a; then fail "sin disco no debía crear la copia de a"; fi
assert_contains "$OUTPUT_FILE" 'MIN_FREE_DISK_MIB'
[ ! -d "$TMP_COPIES/a" ] || fail "sin disco se creó la copia de a"
# Sin memoria tampoco, y nunca más agentes que núcleos
if [ -r /proc/meminfo ] || command -v vm_stat >/dev/null 2>&1; then
  AGENT_TEAM_MIN_FREE_RAM_MIB=999999999 team plan || fail "plan sin memoria falló"
  assert_contains "$OUTPUT_FILE" '… a espera: sin memoria: quedan'
  assert_contains "$OUTPUT_FILE" 'MIN_FREE_RAM_MIB'
  refute_contains "$OUTPUT_FILE" 'puede empezar'
fi
AGENT_TEAM_CPUS=1 team plan || fail "plan con un núcleo falló"
assert_contains "$OUTPUT_FILE" 'en cola: máximo 1 a la vez (1 núcleos)'
[ "$(grep -c 'puede empezar' "$OUTPUT_FILE")" = 1 ] || fail "con un núcleo debía empezar solo una"
# En una migración se propone ir de una en una, pero manda lo que aprobó el humano
sed 's/^status: kept/status: migrating/' docs/stack.md >"$TMP_DIR/stack" && cp docs/stack.md "$TMP_DIR/stack.bak" && cp "$TMP_DIR/stack" docs/stack.md
team plan
assert_contains "$OUTPUT_FILE" '▶ b puede'
mv "$PROFILE" "$TMP_DIR/equipo"
team propose || fail "propose en una migración falló"
assert_contains "$PROFILE" 'max_parallel: 1 '
team doctor
mv "$TMP_DIR/equipo" "$PROFILE"
cp "$TMP_DIR/stack.bak" docs/stack.md

# ── Todo el recorrido: rechazo, dependencia, choque y pruebas ─
cat >prueba.sh <<'P'
# a y b no funcionan juntas hasta que alguien las hace compatibles
[ ! -f src-a.txt ] || [ ! -f src-b.txt ] || [ -f compat.txt ]
P
sed 's|^TEST_CMD=.*|TEST_CMD="bash prueba.sh"|; s|^INSTALL_CMD=.*|INSTALL_CMD="echo \\$HARNESS_WORKER"|' init.config.sh >"$TMP_DIR/f" && cat "$TMP_DIR/f" >init.config.sh
# Cada instalación y cada tanda de pruebas se anota por copia (pasos-<carpeta>)
cat >>init.config.sh <<CONFIG
INSTALL_CMD="\$INSTALL_CMD; echo install >>'$TMP_DIR/pasos-'\\\${PWD##*/}"
TEST_CMD="echo test >>'$TMP_DIR/pasos-'\\\${PWD##*/}; \$TEST_CMD"
CONFIG
features '[
 {"id":1,"name":"a","status":"spec_ready","files_affected":["src/a"]},
 {"id":2,"name":"b","status":"spec_ready","files_affected":["src/b"]},
 {"id":3,"name":"c","status":"spec_ready","files_affected":["src/c"],"depends_on":["a"]}]'
spec c
if team start a; then fail "no debía empezar con la spec sin commit"; fi
assert_contains "$OUTPUT_FILE" 'haz commit de feature_list.json'
git add -A && git commit -qm 'specs aprobadas'
if team start c; then fail "c depende de a"; fi
assert_contains "$OUTPUT_FILE" 'depende de a'
printf 'rechaza\n' >"$FAKE/plan/a-reviewer"
printf 'averiado\nsolo\n' >"$FAKE/plan/c-implementer" # un error al arrancar se reintenta solo
team run || fail "el recorrido completo debía terminar bien"
assert_contains "$OUTPUT_FILE" 'c: claude no pudo empezar (Error: Model unavailable: x/y)'
for f in a b c; do
  assert_contains "$OUTPUT_FILE" "✓ $f integrada"
  [ -f "src-$f.txt" ] || fail "falta el código de $f en la rama principal"
  [ -s "progress/impl_$f.md" ] && [ -s "progress/review_$f.md" ] || fail "faltan los informes de $f"
  if git show-ref -q "refs/heads/equipo/$f"; then fail "la rama de $f debía borrarse tras integrarla"; fi
done
[ "$(bash scripts/feature-list-query count 'done')" = 3 ] || fail "las tres features debían quedar done"
assert_contains STATUS.md '**Features completadas**: 3/3'
refute_contains STATUS.md 'trampa'
[ "$(sort comun.txt | tr '\n' ' ')" = 'a b ' ] || fail "el choque en comun.txt perdió cambios"
[ -z "$(git status --porcelain)" ] || fail "la copia principal debía quedar limpia: $(git status --porcelain)"
[ "$(git worktree list | wc -l | tr -d ' ')" = 1 ] || fail "quedaron copias sin borrar"
bash init.sh >"$TMP_DIR/init.log" 2>&1 || fail "init.sh debía pasar tras integrar"
# Quien revisa no es quien implementó, y cada ronda de corrección vuelve a revisarse
awk '$2 == "implementer" { impl[$1] = $3 } $2 == "reviewer" && impl[$1] == $3 { bad = 1 } END { exit bad }' "$FAKE/turnos" ||
  fail "un agente revisó su propio trabajo"
[ "$(grep -c '^a reviewer' "$FAKE/turnos")" -ge 2 ] || fail "a debía revisarse otra vez tras corregirse"
# Una instalación al crear la copia y una por cada prueba de integración (la de
# ./init.sh): agent-team ya no instala otra vez antes de llamarlo
for f in a b c; do
  [ -s "$TMP_DIR/pasos-$f" ] || fail "no se anotaron los pasos de $f"
  [ "$(grep -cx install "$TMP_DIR/pasos-$f")" = "$(($(grep -cx test "$TMP_DIR/pasos-$f") + 1))" ] ||
    fail "$f instaló de más: $(tr '\n' ' ' <"$TMP_DIR/pasos-$f")"
done
grep -qx test "$TMP_DIR/pasos-b" || fail "la integración de b no pasó las pruebas"
team report || fail "report falló"
assert_contains "$OUTPUT_FILE" 'integrate'
assert_contains "$OUTPUT_FILE" 'install'
assert_contains "$OUTPUT_FILE" 'disco libre más bajo visto'
assert_contains "$OUTPUT_FILE" 'b: 2 ronda(s) de agente, 1 intento(s) de integrar, 0 fallido(s)'
assert_contains "$OUTPUT_FILE" 'no son tokens'
refute_contains "$OUTPUT_FILE" 'instaló'
# La integración usa la salida compacta: el resumen, no todo el log
assert_contains .agent-team/metrics.tsv $'\tintegrate\t'
assert_contains "$FAKE/encargo-a-implementer" 'bash scripts/harness check --delivery'
assert_contains "$FAKE/encargo-a-implementer" 'a'
assert_contains "$FAKE/encargo-b-reviewer" '.claude/agents/reviewer.md'
assert_contains "$FAKE/log" '--agent implementer --permission-mode auto'
assert_contains "$FAKE/log" '--approve-for-me'
refute_contains "$FAKE/log" 'dangerously'
[ ! -e "$FAKE/prohibido" ] || fail "se usó una orden de herdr no permitida: $(cat "$FAKE/prohibido")"
# La sesión propia se cierra al acabar; nunca se usa la del humano desde fuera
assert_contains "$FAKE/session" 'harness-app-'
[ -e "$FAKE/borrada" ] || fail "la sesión del equipo debía borrarse al terminar"
[ ! -e "$FAKE/running" ] || fail "la sesión del equipo debía cerrarse al terminar"

# ── Cuando algo necesita al humano, las demás siguen ──────────
features '[
 {"id":1,"name":"a","status":"done"},{"id":2,"name":"b","status":"done"},{"id":3,"name":"c","status":"done"},
 {"id":4,"name":"d","status":"spec_ready","files_affected":["src/d"]},
 {"id":5,"name":"e","status":"spec_ready","files_affected":["src/e"]},
 {"id":6,"name":"f","status":"spec_ready","files_affected":["src/f"]},
 {"id":7,"name":"g","status":"spec_ready","files_affected":["src/g"]},
 {"id":8,"name":"h","status":"spec_ready","files_affected":["src/h"]}]'
for f in d e f g h; do spec "$f"; done
sed 's/^max_parallel: 3/max_parallel: 5/' "$PROFILE" >"$TMP_DIR/f" && cat "$TMP_DIR/f" >"$PROFILE"
git add -A && git commit -qm 'segunda tanda'
: >"$FAKE/turnos"
echo pregunta >"$FAKE/plan/d-implementer"
echo atascado >"$FAKE/plan/e-implementer"
echo tramposo >"$FAKE/plan/f-reviewer"
echo colgado >"$FAKE/plan/g-implementer"
printf 'rechaza\nrechaza\nrechaza\nrechaza\n' >"$FAKE/plan/h-reviewer"
before="$(git rev-parse HEAD)"
status=0
team run || status=$?
[ "$status" = 3 ] || fail "run debía salir con 3 si necesita al humano (salió con $status)"
assert_contains "$OUTPUT_FILE" '✋ d te necesita'
assert_contains "$OUTPUT_FILE" 'En pantalla: Trust this folder? 1. Trust and continue'
assert_contains "$OUTPUT_FILE" 'La spec se contradice'
assert_contains "$OUTPUT_FILE" 'el reviewer cambió archivos que no son su informe: src-f.txt'
assert_contains "$OUTPUT_FILE" '✓ g integrada'
assert_contains "$OUTPUT_FILE" 'h lleva 3 rondas de corrección'
# Cada corrección deja anotada la causa del rechazo, sin detener la entrega
[ "$(awk -F '\t' '$2 == "h"' .agent-team/rejections.tsv | wc -l | tr -d ' ')" -ge 1 ] || fail "no se anotaron los rechazos de h"
refute_contains "$OUTPUT_FILE" '✓ a integrada'
assert_contains "$FAKE/notified" 'd te necesita'
# Al colgado lo releva otro agente, que recibe el contexto
[ "$(grep '^g implementer' "$FAKE/turnos" | sort -u | wc -l | tr -d ' ')" = 2 ] || fail "g debía relevarla otro agente"
assert_contains "$FAKE/encargo-g-implementer" 'Otro agente la dejó a medias'
[ "$(git log --oneline --merges "$before..HEAD" | wc -l | tr -d ' ')" = 1 ] || fail "solo g debía integrarse"
for f in d e f h; do [ ! -e "src-$f.txt" ] || fail "$f llegó a la rama principal sin aprobarse"; done
bash init.sh --harness-only >"$OUTPUT_FILE" 2>&1 || fail "init.sh debía pasar con el equipo en marcha"
assert_contains "$OUTPUT_FILE" 'equipo: en marcha'

# El agente de una copia no puede manejar el equipo
if (cd "$TMP_COPIES/d" && bash scripts/agent-team run) >"$OUTPUT_FILE" 2>&1; then fail "una copia no debía lanzar agentes"; fi
assert_contains "$OUTPUT_FILE" 'la copia de trabajo de un agente'
# Un veredicto ambiguo no aprueba
echo confuso >"$FAKE/plan/e-reviewer"
team start e && fail "e ya estaba en marcha"
team stop e || fail "stop falló"
printf 'trabaja\nsolo\n' >"$FAKE/plan/e-implementer"
if AGENT_TEAM_MIN_FREE_MIB=999999999 team start e codex; then fail "reanudó sin disco"; fi
team start e codex || fail "start debía retomar lo parado"
if team review e; then fail "no se revisa lo que no está terminado"; fi
assert_contains "$OUTPUT_FILE" 'todavía no está terminada'
team stop e && team start e codex || fail "start debía retomarla otra vez"
team review e || fail "review falló"
if team integrate e; then fail "un veredicto ambiguo no debía integrarse"; fi
assert_contains "$OUTPUT_FILE" '«Veredicto: APROBADO / RECHAZADO»'
# Con cambios sin guardar en lo que toca la integración, no se pisa nada
team review e || fail "la segunda revisión falló"
echo 'nota mía' >>STATUS.md
if team integrate e; then fail "no debía integrar con STATUS.md sin commit"; fi
assert_contains STATUS.md 'nota mía'
git checkout -q -- STATUS.md
if AGENT_TEAM_MIN_FREE_MIB=999999999 team integrate e; then fail "integró sin disco"; fi
# V11: un ignorado de la principal coincide con un archivo de la rama.
echo /src-e.txt >>.git/info/exclude
echo local >src-e.txt
git check-ignore -q src-e.txt || fail "el caso de prueba requiere un ignorado"
if team integrate e; then fail "se sobrescribió el archivo local"; fi
assert_contains "$OUTPUT_FILE" "se conserva la ruta local"
assert_contains src-e.txt local
rm src-e.txt
# V14: un error de merge sin conflicto no puede llegar a las pruebas.
mkdir "$TMP_DIR/error-git"
cat >"$TMP_DIR/error-git/git" <<'GIT'
#!/bin/bash
case " $* " in *" merge "*" --no-commit "*) echo fallo-sintetico >&2; exit 128 ;; esac
exec "$REAL_GIT" "$@"
GIT
chmod +x "$TMP_DIR/error-git/git"
REAL_GIT="$(command -v git)"
export REAL_GIT
if PATH="$TMP_DIR/error-git:$PATH" team integrate e; then fail "se ignoró el fallo de merge"; fi
assert_contains "$OUTPUT_FILE" fallo-sintetico
[ ! -f src-e.txt ] || fail "integró a pesar del fallo"
team integrate e || fail "integrate debía funcionar"
[ -f src-e.txt ] || fail "e debía integrarse"
# e se une con g ya integrada (la base avanzó): aun así, una sola instalación
# por prueba, la de ./init.sh
[ "$(grep -cx install "$TMP_DIR/pasos-e")" = "$(($(grep -cx test "$TMP_DIR/pasos-e") + 1))" ] ||
  fail "e instaló de más al integrarse con la base avanzada: $(tr '\n' ' ' <"$TMP_DIR/pasos-e")"
team stop || fail "stop de todo falló"
[ -d "$TMP_COPIES/h" ] || fail "stop no debía borrar el trabajo"
[ ! -e "$FAKE/prohibido" ] || fail "se usó una orden de herdr no permitida: $(cat "$FAKE/prohibido")"
# ── Specs a la vez: se escriben en paralelo y esperan al humano ─
features '[
 {"id":1,"name":"a","status":"done"},
 {"id":2,"name":"s1","status":"pending"},{"id":3,"name":"s2","status":"pending"},{"id":4,"name":"s3","status":"pending"},
 {"id":5,"name":"s4","status":"pending"},{"id":6,"name":"s5","status":"pending"}]'
rm -rf .agent-team/state/*
team specs || fail "specs sin argumentos debía listar las que faltan"
assert_contains "$OUTPUT_FILE" 's1'
if grep -q 'spec_author' "$FAKE/turnos"; then fail "specs sin argumentos no debía lanzar agentes"; fi
if team specs s1; then fail "specs con feature_list.json sin commit debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'haz commit de feature_list.json'
git add -A && git commit -qm 'tercera tanda'
if team specs a; then fail "a ya está hecha: no necesita spec"; fi
sed 's/^status: skipped/status: pending/' docs/product.md >"$TMP_DIR/f" && cp docs/product.md "$TMP_DIR/producto" && cat "$TMP_DIR/f" >docs/product.md
if team specs s1; then fail "sin producto definido no se escriben specs"; fi
assert_contains "$OUTPUT_FILE" 'harness-product-design'
cat "$TMP_DIR/producto" >docs/product.md
printf '\nWORKTREE_GROWTH_MIB=999999999\n' >>init.config.sh
if team specs --all; then fail "specs ignoró el presupuesto de crecimiento"; fi
assert_contains "$OUTPUT_FILE" "no pudo empezar"
assert_contains "$OUTPUT_FILE" "MIN_FREE_DISK_MIB"
git checkout -q -- init.config.sh
if [ -r /proc/meminfo ] || command -v vm_stat >/dev/null 2>&1; then
  if AGENT_TEAM_MIN_FREE_RAM_MIB=999999999 team specs --all; then fail "specs arrancó sin RAM"; fi
  assert_contains "$OUTPUT_FILE" MIN_FREE_RAM_MIB
fi
if AGENT_TEAM_MIN_FREE_MIB=999999999 team specs --all; then fail "specs arrancó sin disco"; fi
assert_contains "$OUTPUT_FILE" MIN_FREE_DISK_MIB
[ ! -d "$TMP_COPIES/s1" ] || fail "specs creó una copia sin disco"
echo colgado >"$FAKE/plan/s2-spec_author"
echo tramposo >"$FAKE/plan/s4-spec_author"
echo codigo >"$FAKE/plan/s5-spec_author"
status=0
team specs --all || status=$?
[ "$status" = 3 ] || fail "specs debía salir con 3: s4 y s5 necesitan al humano (salió con $status)"
for f in s1 s2 s3; do
  assert_contains "$OUTPUT_FILE" "✍ $f espera tu aprobación"
  [ -s "specs/$f/requirements.md" ] && [ -s "progress/spec_$f.md" ] || fail "la spec de $f no llegó a la rama principal"
  [ ! -d "$TMP_COPIES/$f" ] || fail "la copia de $f debía borrarse"
  if git show-ref -q "refs/heads/equipo/$f"; then fail "la rama de la spec $f debía borrarse"; fi
done
assert_contains "$OUTPUT_FILE" 's4 te necesita: marcó él mismo la aprobación'
assert_contains "$OUTPUT_FILE" 's5 te necesita: al escribir la spec cambió archivos que no son suyos: src-s5.txt'
[ ! -e specs/s4 ] && [ ! -e src-s5.txt ] || fail "una spec con problemas llegó a la rama principal"
[ "$(bash scripts/feature-list-query count pending)" = 5 ] || fail "escribir la spec no debía cambiar el estado"
assert_contains "$FAKE/encargo-s1-spec_author" '.claude/agents/spec_author.md'
assert_contains "$FAKE/encargo-s1-spec_author" 'Preguntas para el humano'
assert_contains "$FAKE/encargo-s1-spec_author" 'No abras `.env`'
assert_contains "$FAKE/encargo-s2-spec_author" 'Otro agente la dejó a medias'
if team review s4; then fail "una spec no pasa por el reviewer"; fi
bash init.sh --harness-only >"$OUTPUT_FILE" 2>&1 || fail "init.sh debía pasar con specs esperando aprobación"
assert_contains "$OUTPUT_FILE" 'Specs escritas que esperan tu aprobación (specs/<feature>/requirements.md): s1, s2, s3'
# Aprobada por el humano, pero aún en pending
approve specs/s1/requirements.md approved
sed 's/^status: draft/status: approved/' specs/s1/requirements.md >"$TMP_DIR/f" && cat "$TMP_DIR/f" >specs/s1/requirements.md
bash init.sh --harness-only >"$OUTPUT_FILE" 2>&1 || fail "init.sh debía pasar con una spec aprobada en pending"
assert_contains "$OUTPUT_FILE" 'Specs ya aprobadas con la feature aún en pending: s1.'
[ ! -e "$FAKE/prohibido" ] || fail "se usó una orden de herdr no permitida: $(cat "$FAKE/prohibido")"

# ── Copia que no se puede borrar: queda anotada, nunca se fuerza ─
rm -rf .agent-team/state/*
features '[{"id":1,"name":"a","status":"done"},{"id":2,"name":"k","status":"spec_ready","files_affected":["src/k"]}]'
spec k
git add -A && git commit -qm 'cuarta tanda'
team run || fail "k debía integrarse aunque su copia no se borre"
assert_contains "$OUTPUT_FILE" '✓ k integrada'
assert_contains "$OUTPUT_FILE" 'la copia de k sigue en'
[ -f src-k.txt ] || fail "k debía integrarse"
[ -d "$TMP_COPIES/k" ] || fail "la copia de k no debía borrarse"
git show-ref -q "refs/heads/equipo/k" || fail "la rama de k no debía borrarse si su copia sigue"
[ -f .agent-team/cleanup/k ] && [ ! -f .agent-team/state/k ] || fail "k debía pasar a cleanup/ y salir de lo que está en marcha"
team status || fail "status falló"
assert_contains "$OUTPUT_FILE" 'k · integrada, pero su copia no se borró: archivo ajeno: .env'
bash init.sh --harness-only >"$OUTPUT_FILE" 2>&1 || fail "init.sh debía pasar con una copia pendiente de borrar"
assert_contains "$OUTPUT_FILE" 'copias integradas sin borrar (k'
# Corte después del merge, antes de cerrar la copia. No ensayar ni cobrar otra vez.
cp .agent-team/history.tsv "$TMP_DIR/entregas"
cp "$FAKE/turnos" "$TMP_DIR/turnos"
mv .agent-team/cleanup/k .agent-team/state/k
# El corte ocurrió antes de detener el servidor. El panel que reactivamos
# más abajo sigue perteneciendo a la misma sesión.
touch "$FAKE/running"
team run || fail "falló la recuperación del cierre"
assert_contains "$OUTPUT_FILE" "se recuperó la integración"
cmp .agent-team/history.tsv "$TMP_DIR/entregas" || fail "entrega duplicada"
cmp "$FAKE/turnos" "$TMP_DIR/turnos" || fail "relanzó un agente tras integrar"
# V01: tanto el retiro inicial como el reintento conservan ignorados.
assert_contains "$TMP_COPIES/k/.env" ficticio
if team cleanup; then fail "cleanup borró .env"; fi
assert_contains "$TMP_COPIES/k/.env" ficticio
rm "$TMP_COPIES/k/.env"
cp "$TMP_COPIES/k/.agent-team/init.log" "$TMP_DIR/log-original"
echo mio >>"$TMP_COPIES/k/.agent-team/init.log"
if team cleanup; then fail "cleanup borró un registro modificado"; fi
cp "$TMP_DIR/log-original" "$TMP_COPIES/k/.agent-team/init.log"
# Con algo sin guardar, ni herdr ni git la borran: se queda
echo mio >"$TMP_COPIES/k/sin-guardar.txt"
if team cleanup; then fail "cleanup no debía borrar una copia con archivos sin guardar"; fi
assert_contains "$OUTPUT_FILE" '… k sigue en'
[ -f "$TMP_COPIES/k/sin-guardar.txt" ] || fail "cleanup borró un archivo sin guardar"
rm "$TMP_COPIES/k/sin-guardar.txt"
pane_k="$(sed -n 's/^pane=//p' .agent-team/cleanup/k)"
echo working >"$FAKE/pane/$pane_k"
if team cleanup; then fail "se retiró una copia con actividad"; fi
echo idle >"$FAKE/pane/$pane_k"
git -C "$TMP_COPIES/k" checkout -qb ajena
if team cleanup; then fail "se retiró una rama distinta"; fi
git -C "$TMP_COPIES/k" checkout -q equipo/k
team cleanup || fail "cleanup debía borrar la copia limpia"
assert_contains "$OUTPUT_FILE" '✓ k: copia borrada'
[ ! -d "$TMP_COPIES/k" ] && [ ! -f .agent-team/cleanup/k ] || fail "cleanup no terminó con k"
if git show-ref -q "refs/heads/equipo/k"; then fail "la rama de k, ya unida, debía borrarse"; fi
team cleanup || fail "cleanup sin nada pendiente debía pasar"
assert_contains "$OUTPUT_FILE" 'No hay copias pendientes'

# ── Rutas críticas: perfil full, revisión independiente y fallo repetido ─
rm -rf .agent-team/state/*
features '[{"id":1,"name":"a","status":"done"},{"id":2,"name":"z","status":"spec_ready","files_affected":["src/z"]}]'
spec z
printf '\nCRITICAL_PATHS="src-*.txt"\n' >>init.config.sh
git add -A && git commit -qm 'quinta tanda'
team start z claude || fail "start de z falló"
if team review z claude; then fail "en full no debía revisar quien implementó"; fi
assert_contains "$OUTPUT_FILE" 'z va con perfil full (toca src-z.txt (CRITICAL_PATHS)): no la puede revisar claude'
cp .agent-team/state/z "$TMP_DIR/original-z"
sed 's/^base=.*/base=inexistente/' "$TMP_DIR/original-z" >.agent-team/state/z
if team review z codex; then fail "se ignoró un error de diff"; fi
assert_contains "$OUTPUT_FILE" "no se pudo leer el diff"
cp "$TMP_DIR/original-z" .agent-team/state/z
team review z || fail "review de z con otro agente falló"
cp .agent-team/state/z "$TMP_DIR/revision-z"
sed 's/^rev_agent=.*/rev_agent=claude/' "$TMP_DIR/revision-z" >.agent-team/state/z
if team integrate z; then fail "integrate aceptó autorrevisión"; fi
assert_contains "$OUTPUT_FILE" "no la puede revisar claude"
cp "$TMP_DIR/revision-z" .agent-team/state/z
# BUILD_CMD está vacío y full lo exige: falla, se manda a corregir una vez
team integrate z || fail "el primer fallo de z debía mandarse a corregir"
assert_contains "$OUTPUT_FILE" 'z: perfil full porque toca src-z.txt'
assert_contains "$TMP_COPIES/z/.agent-team/init.log" 'pero el perfil full lo exige'
team review z || fail "la segunda revisión de z falló"
before_turns="$(wc -l <"$FAKE/turnos")"
if team integrate z; then fail "z no debía integrarse sin build"; fi
assert_contains "$OUTPUT_FILE" 'falla igual que en la ronda anterior'
[ "$(wc -l <"$FAKE/turnos")" = "$before_turns" ] || fail "con el mismo fallo no debía lanzarse otro agente"
[ ! -f src-z.txt ] || fail "z llegó a la rama principal"
# El humano fija el tope de rondas de corrección
cp init.config.sh "$TMP_DIR/config.z" && printf 'MAX_FIX_ROUNDS=1\n' >>init.config.sh
if team fix z; then fail "con MAX_FIX_ROUNDS=1 no debía lanzar otra corrección"; fi
assert_contains "$OUTPUT_FILE" 'z lleva 1 rondas de corrección'
cp "$TMP_DIR/config.z" init.config.sh
rm -rf .agent-team/state/*

# V02 y V03: un patrón con otro archivo presente y un relevo de revisión.
mkdir -p src/auth
touch src/auth/existente
features '[{"id":1,"name":"y","status":"spec_ready","files_affected":["src/auth"]}]'
spec y
cat >>init.config.sh <<'CONFIG'
CRITICAL_PATHS="src/auth/*"
BUILD_CMD=true
TEST_CMD='bash prueba.sh && printf "1..1\nok 1 - compatible\n" >"$HARNESS_TEST_REPORT"'
TYPECHECK_CMD=true
LINT_CMD=true
FORMAT_CMD=true
AUDIT_CMD=true
CONFIG
git add -A && git commit -qm 'relevo de revisión'
team start y claude || fail "start de y falló"
if team review y claude; then fail "permitió autorrevisión en src/auth"; fi
assert_contains "$OUTPUT_FILE" 'toca src/auth/nuevo'
echo averiado >"$FAKE/plan/y-reviewer"
team review y codex || fail "review de y falló"
if team run; then fail "faltaba un revisor independiente"; fi
assert_contains "$OUTPUT_FILE" "otro revisor independiente"
refute_contains "$FAKE/turnos" "y reviewer claude"
[ ! -e src/auth/nuevo ] || fail "se integró sin revisión"
sed 's/| \[ \] | opencode |/| [x] | opencode |/' "$PROFILE" >"$TMP_DIR/f" && cat "$TMP_DIR/f" >"$PROFILE"
team run || fail "no retomó con el tercero"
assert_contains "$FAKE/turnos" "y reviewer opencode"
assert_contains "$OUTPUT_FILE" "implementó claude, revisó opencode"
[ -f src/auth/nuevo ] || fail "no integró lo revisado"

# V16: dos implementadores y un tercero independiente.
features '[{"id":1,"name":"r","status":"spec_ready","files_affected":["src/r"]}]'
spec r
cat >>init.config.sh <<'CONFIG'
HARNESS_PROFILE=full
TEST_CMD='echo concurrente >>prueba.sh; exit 7'
CONFIG
git add -A && git commit -qm 'cambio durante las pruebas'
team start r claude || fail "no arrancó r"
team review r opencode || fail "no se pudo revisar r"
team fix r codex || fail "no se pudo cambiar de implementador"
if team review r claude; then fail "revisó un autor anterior"; fi
assert_contains "$OUTPUT_FILE" "no la puede revisar claude"
team review r || fail "faltó el revisor independiente"
assert_contains .agent-team/state/r "rev_agent=opencode"
# V13: un fallo de las pruebas no debe descartar ediciones simultáneas.
if team integrate r; then fail "integró una copia alterada"; fi
assert_contains "$OUTPUT_FILE" "cambió durante las pruebas"
assert_contains "$TMP_COPIES/r/prueba.sh" concurrente
refute_contains prueba.sh concurrente
rm .agent-team/state/r

# Interrupción del coordinador, pérdida de servidor y reserva entre relevos.
features '[{"id":1,"name":"rescate","status":"spec_ready","files_affected":["src/rescate"]}]'
spec rescate
cat >>init.config.sh <<'CONFIG'
TEST_CMD='bash prueba.sh && printf "1..1\nok 1 - compatible\n" >"$HARNESS_TEST_REPORT"'
TEAM_TRACK_USAGE=1
TEAM_TOKEN_BUDGET=100
ROUND_TOKEN_RESERVE=50
CONFIG
git add -A && git commit -qm 'reanudación'
echo trabaja >"$FAKE/plan/rescate-implementer"
team start rescate claude || fail "no arrancó el trabajo interrumpible"
AGENT_TEAM_POLL=1 bash scripts/agent-team run >"$TMP_DIR/coordinator" 2>&1 &
coordinator=$!
for _ in {1..100}; do
  if grep -q 'Equipo:' "$TMP_DIR/coordinator"; then break; fi
  sleep 0.1
done
if team start rescate; then fail "dos coordinadores entraron a la vez"; fi
assert_contains "$OUTPUT_FILE" "ya está en marcha"
kill -KILL "$coordinator"
wait "$coordinator" 2>/dev/null || true
sleep 2
pane="$(sed -n 's/^pane=//p' .agent-team/state/rescate)"
rm "$FAKE/pane/$pane" "$FAKE/running"
if team run; then fail "sin saldo no debía arrancar el revisor"; fi
assert_contains "$OUTPUT_FILE" "sesión perdida"
assert_contains "$OUTPUT_FILE" "Presupuesto de tokens insuficiente"
[ "$(wc -l <.agent-team/usage/rounds.tsv)" -eq 2 ] || fail "reservas incorrectas"
for dir in .agent-team/usage/round.*; do printf '5\t4\t1250\n' >"$dir/usage.tsv"; done
team run || fail "no continuó al recibir el consumo"
assert_contains "$FAKE/turnos" "rescate reviewer opencode"
team report || fail "no se pudo leer el consumo"
assert_contains "$OUTPUT_FILE" "18 tokens y 2500 micro-USD registrados, 1 pendientes"
[ -f src-rescate.txt ] || fail "no se integró la entrega recuperada"

# Desactivado: init.sh no vuelve a sugerirlo
sed 's/^status: on/status: off/' "$PROFILE" >"$TMP_DIR/f" && cat "$TMP_DIR/f" >"$PROFILE"
team status --summary
[ ! -s "$OUTPUT_FILE" ] || fail "con status: off no debía avisar"
if team run; then fail "con status: off no debía arrancar"; fi

# ── feature_list.json: depends_on se valida en los dos motores ─
for runtime in node python3; do
  command -v "$runtime" >/dev/null 2>&1 || continue
  for bad in '["nada"]|no existe: nada' '["y"]|ciclo: x → y → x' '"y"|debe ser un array'; do
    printf '[{"id":1,"name":"x","status":"pending","depends_on":%s},{"id":2,"name":"y","status":"pending","depends_on":["x"]}]\n' "${bad%%|*}" >feature_list.json
    if HARNESS_JSON_RUNTIME="$runtime" bash scripts/feature-list-query validate >"$OUTPUT_FILE" 2>&1; then fail "$runtime aceptó depends_on ${bad%%|*}"; fi
    assert_contains "$OUTPUT_FILE" "${bad##*|}"
  done
done

printf 'PASS: equipo de agentes (aprobación, reparto, specs en paralelo, revisión cruzada, relevos, choques e integración) verificado\n'
