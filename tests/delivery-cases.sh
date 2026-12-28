#!/usr/bin/env bash
: "${state:?}" "${ledger:?}"
case "$1" in
E21)
  # Kilo por OmniRoute implementa y OpenCode Go revisa, en modo de suscripción.
  fake_subscriptions
  printf '#!/bin/sh\nexit 0\n' >"$TMP_DIR/bin/kilo"
  # OpenCode 2: la interfaz ya no acepta --model.
  printf '#!/bin/sh\necho "  --prompt string"\n' >"$TMP_DIR/bin/opencode"
  chmod +x "$TMP_DIR/bin/kilo" "$TMP_DIR/bin/opencode"
  sed 's/| \[ \] | opencode |/| [x] | opencode |/; s/| \[x\] | \(claude\) |/| [ ] | \1 |/; s/| \[x\] | \(codex\) |/| [ ] | \1 |/' "$PROFILE" |
    awk '{print} /\| opencode \|/ {print "| [x] | kilo | prueba |"}' >"$TMP_DIR/f"
  cat "$TMP_DIR/f" >"$PROFILE"
  # Kilo no necesita modelos: sin elegirlos, reparte OmniRoute.
  cat >docs/team-models.json <<'JSON'
{"opencode":{"light":"opencode-go/mini","standard":"opencode-go/base","complex":"openai/de-pago"}}
JSON
  cat >>init.config.sh <<'CONFIG'
TEAM_MODEL_ROUTING=1
HARNESS_PROFILE=eco
TEAM_TRACK_USAGE=1
TEST_CMD='printf "1..1\nok 1 - demo\n" >"$HARNESS_TEST_REPORT"'
CONFIG
  git add -A && git commit -qm equipo
  sin_turno() { [ ! -s "$ledger" ] && [ ! -e "$FAKE/turnos" ] || { cat "$ledger"; fail "$1"; }; }
  # OmniRoute es opcional. Apagado, el equipo es el mismo sin Kilo.
  team quota kilo included 15 && team quota opencode included 15 || fail 'cuota'
  if team start a kilo; then fail 'Kilo empezó con OmniRoute desactivado'; fi
  assert_contains "$OUTPUT_FILE" 'harness omniroute on'
  team doctor || true
  assert_contains "$OUTPUT_FILE" 'equipo aprobado: opencode ·'
  assert_contains "$OUTPUT_FILE" 'OmniRoute está desactivado: no participa'
  team model a implementer auto || fail 'el resto del equipo no pudo trabajar sin OmniRoute'
  assert_contains "$OUTPUT_FILE" 'opencode-go/'
  sin_turno 'se reservó un turno con OmniRoute desactivado'
  team quota kilo exhausted || fail 'cuota'
  bash scripts/harness omniroute on >/dev/null || fail 'no se activó OmniRoute'
  git commit -qam omniroute
  if team start a kilo; then fail 'empezó sin cuota declarada'; fi
  team quota kilo included 15 || fail 'cuota'
  if team start a kilo; then fail 'empezó sin la clave de OmniRoute'; fi
  assert_contains "$OUTPUT_FILE" 'harness omniroute key'
  sin_turno 'se reservó un turno sin clave'
  printf 'clave-secreta-1' | team omniroute key || fail 'no guardó la clave'
  key="$HOME/.local/state/harness/omniroute.key"
  [ "$(cat "$key")" = clave-secreta-1 ] || fail 'clave distinta'
  chmod 644 "$key"
  if team omniroute check; then fail 'aceptó una clave legible por otros'; fi
  chmod 600 "$key"
  export HARNESS_OMNIROUTE_URL=http://127.0.0.1:1/v1
  if team start a kilo; then fail 'empezó sin OmniRoute en marcha'; fi
  assert_contains "$OUTPUT_FILE" 'OmniRoute no responde'
  assert_contains "$OUTPUT_FILE" 'OMNIROUTE_SERVER_HOST=127.0.0.1 REQUIRE_API_KEY=true'
  sin_turno 'se reservó un turno sin OmniRoute'
  python3 "$ROOT_DIR/tests/gateway.py" "$FAKE/puerto" &
  gateway=$!
  trap 'kill "$gateway" 2>/dev/null || true; cleanup' EXIT
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25; do
    [ -s "$FAKE/puerto" ] || sleep 0.2
  done
  HARNESS_OMNIROUTE_URL="http://127.0.0.1:$(cat "$FAKE/puerto")/v1"
  team omniroute check || fail 'check'
  assert_contains "$OUTPUT_FILE" 'OK OmniRoute responde'
  refute_contains "$OUTPUT_FILE" 'AVISO'
  team start a kilo || fail 'Kilo no arrancó'
  assert_contains "$FAKE/turnos" 'a implementer kilo'
  assert_contains "$FAKE/log" 'KILO_CONFIG_CONTENT={"model":"omniroute/auto"'
  assert_contains "$FAKE/log" '"git push*":"deny"'
  assert_contains "$FAKE/log" '"x-omniroute-compression":"engine:rtk"'
  assert_contains "$FAKE/log" "\"baseURL\":\"$HARNESS_OMNIROUTE_URL\""
  assert_contains "$FAKE/log" '--model omniroute/auto --prompt'
  # Kilo ya recibe AGENTS.md: ni se le manda leer ni se repiten sus reglas.
  assert_contains "$FAKE/encargo-a-implementer" 'ya está en tu contexto'
  assert_contains "$TMP_COPIES/a/.agent-team/contexto.md" '**R1**: WHEN x THE SYSTEM SHALL y'
  refute_contains "$TMP_COPIES/a/.agent-team/contexto.md" 'Reglas duras'
  team review a opencode || fail 'OpenCode Go no revisó'
  assert_contains "$FAKE/log" 'OPENCODE_CONFIG_CONTENT={"model":"opencode-go/base","permission":{"bash":{"git push*":"deny"'
  assert_contains "$FAKE/log" '-- --standalone --prompt'
  refute_contains "$FAKE/log" '--model opencode-go'
  refute_contains "$FAKE/log" 'clave-secreta-1'
  if grep -rqs 'clave-secreta-1' .agent-team "$TMP_COPIES/a/.agent-team"; then fail 'la clave llegó al proyecto'; fi
  team integrate a --strict || fail 'no se integró'
  [ -f src-a.txt ] && [ ! -d "$TMP_COPIES/a" ] || fail 'quedó la copia sin borrar'
  # El mismo OpenCode con un modelo que puede cobrar aparte se rechaza.
  features '[{"id":1,"name":"a","status":"done"},{"id":2,"name":"b","status":"spec_ready","priority":"P0"}]'
  git add -A && git commit -qm siguiente
  if team start b opencode; then fail 'usó un modelo fuera de la suscripción'; fi
  assert_contains "$OUTPUT_FILE" 'opencode-go/…'
  [ "$(wc -l <"$ledger")" -eq 2 ] || fail 'se reservó un modelo con cargos'
  # Las consultas sueltas siguen yendo solo a Claude o Codex.
  if printf 'hola' | team query b auto; then fail 'consultó a un cliente sin adaptador'; fi
  [ "$(wc -l <"$ledger")" -eq 2 ] || fail 'la consulta gastó una reserva'
  exit 0 ;;
E22)
  # Antigravity por suscripción, dos OpenCode con modelos distintos y salida de main.
  fake_subscriptions
  unset GEMINI_API_KEY GOOGLE_API_KEY AGY_ADC_AUTH
  printf '#!/bin/sh\necho "  --prompt string"\n' >"$TMP_DIR/bin/opencode"
  cat >"$TMP_DIR/bin/agy" <<'MOCK'
#!/bin/sh
[ "$1" = usage ] || exit 0
[ ! -e "$FAKE/agy-sin-sesion" ] || exit 1
echo usage >>"$FAKE/agy-lecturas"
left="$(cat "$FAKE/agy-queda" 2>/dev/null || echo 0.8)"
printf '{"status":"SUCCESS","command":{"name":"usage","data":{"groups":[{"name":"Gemini Models","buckets":[{"window":"weekly","remaining_fraction":1},{"window":"5h","remaining_fraction":%s,"reset_time":"2099-01-01T00:00:00Z"}]},{"name":"Claude and GPT models","buckets":[]}]}}}\n' "$left"
MOCK
  chmod +x "$TMP_DIR/bin/agy" "$TMP_DIR/bin/opencode"
  sed 's/| \[ \] | opencode |/| [x] | opencode |/; s/| \[x\] | \(claude\) |/| [ ] | \1 |/; s/| \[x\] | \(codex\) |/| [ ] | \1 |/' "$PROFILE" |
    grep -v '| opencode[23] |' |
    awk '{print} /\| opencode \|/ {print "| [x] | opencode2 | otro |\n| [x] | agy | prueba |"}' >"$TMP_DIR/f"
  cat "$TMP_DIR/f" >"$PROFILE"
  modelos() {
    printf '{"agy":{"light":"gemini-4-carbon-low","standard":"gemini-4-carbon-medium","complex":"gemini-4-carbon-high"},
 "opencode":{"light":"opencode-go/uno","standard":"opencode-go/uno","complex":"opencode-go/uno"}%s}\n' "$1" >docs/team-models.json
    git add -A && git commit -qm modelos
  }
  segundo() { printf ',"opencode2":{"light":"%s","standard":"%s","complex":"%s"}' "$1" "$1" "$1"; }
  sed '/^PROTECT_MAIN=0$/d' init.config.sh >"$TMP_DIR/f" && cat "$TMP_DIR/f" >init.config.sh
  cat >>init.config.sh <<'CONFIG'
TEAM_MODEL_ROUTING=1
HARNESS_PROFILE=eco
TEAM_TRACK_USAGE=1
TEST_CMD='printf "1..1\nok 1 - demo\n" >"$HARNESS_TEST_REPORT"'
CONFIG
  # Quien no está en la lista de modelos no participa, y se dice
  printf '{"agy":{"light":"gemini-x","standard":"gemini-x","complex":"gemini-x"}}\n' >docs/team-models.json
  team doctor || true
  assert_contains "$OUTPUT_FILE" 'opencode está en el equipo, pero no tiene modelos'
  refute_contains "$OUTPUT_FILE" 'agy está en el equipo, pero'
  modelos ''
  principal="$(git rev-parse main)"
  # Una segunda instancia sin modelo propio no cuenta como otro agente
  team doctor || true
  assert_contains "$OUTPUT_FILE" 'opencode2 está marcado, pero le falta su modelo'
  assert_contains "$OUTPUT_FILE" 'equipo aprobado: opencode agy'
  team quota all included 15 || fail 'cuota de todos'
  assert_contains "$OUTPUT_FILE" 'agy · cuota incluida'
  assert_contains "$OUTPUT_FILE" 'opencode · cuota incluida'

  # Antigravity: sesión, clave de API y cuota agotada
  touch "$FAKE/agy-sin-sesion"
  if team start a agy; then fail 'agy sin sesión'; fi
  rm "$FAKE/agy-sin-sesion"
  if GEMINI_API_KEY=clave team start a agy; then fail 'agy con una clave de API'; fi
  echo 0 >"$FAKE/agy-queda"
  if team start a agy; then fail 'agy sin cuota'; fi
  [ ! -s "$ledger" ] && [ ! -e "$FAKE/turnos" ] || fail 'se reservó un turno de agy sin cuota'
  echo 0.8 >"$FAKE/agy-queda"
  team quota refresh agy || fail 'no leyó la cuota'
  assert_contains "$OUTPUT_FILE" '5 h · disponible 80%'

  # Dos OpenCode: con el mismo modelo no hay revisión independiente
  modelos "$(segundo opencode-go/uno)"
  principal="$(git rev-parse main)"
  team start a opencode || fail 'OpenCode no arrancó'
  case "$(git symbolic-ref --short HEAD)" in prueba/*) ;; *) fail 'el equipo se quedó en main' ;; esac
  assert_contains "$OUTPUT_FILE" 'Rama de prueba creada'
  if team review a opencode2; then fail 'revisó el mismo modelo'; fi
  assert_contains "$OUTPUT_FILE" 'usa el mismo modelo que quien la implementó'
  modelos "$(segundo opencode-go/dos)"
  team review a opencode2 || fail 'no revisó el segundo OpenCode'
  assert_contains "$FAKE/log" 'OPENCODE_CONFIG_CONTENT={"model":"opencode-go/dos"'
  assert_contains "$FAKE/log" 'reviewer: opencode2'
  refute_contains "$FAKE/log" '--kind opencode2'
  team integrate a --strict || fail 'no se integró'
  [ -f src-a.txt ] || fail 'falta el código integrado'
  [ "$(git rev-parse main)" = "$principal" ] || fail 'el equipo cambió main'

  # Antigravity implementa con sus límites de sesión
  features '[{"id":1,"name":"a","status":"done"},{"id":2,"name":"b","status":"spec_ready","files_affected":["src/b"]}]'
  git add -A && git commit -qm siguiente
  mkdir -p "$HOME/.gemini/antigravity-cli"
  printf '{"trustedWorkspaces":["%s"]}\n' "$(pwd -P)" >"$HOME/.gemini/antigravity-cli/settings.json"
  team start b agy || fail 'Antigravity no arrancó'
  assert_contains "$FAKE/log" '--kind agy'
  assert_contains "$FAKE/log" '--mode auto --settings {"useG1Credits":false'
  assert_contains "$FAKE/log" 'command(git push)'
  assert_contains "$FAKE/log" 'command(docker build)'
  assert_contains "$FAKE/log" "\"trustedWorkspaces\":[\"$(pwd -P)\",\"$(cd "$TMP_COPIES/b" && pwd -P)\"]"
  assert_contains "$FAKE/log" '--model gemini-4-carbon-low --prompt-interactive'
  assert_contains "$FAKE/encargo-b-implementer" 'ya está en tu contexto'
  assert_contains "$FAKE/encargo-b-implementer" 'No crees `Dockerfile`'
  exit 0 ;;
E20-fix)
  # Sin MAX_FIX_ROUNDS, eco para tras dos correcciones y avisa al humano
  cat >>init.config.sh <<'CONFIG'
HARNESS_PROFILE=eco
TEST_CMD='printf "1..1\nok 1 - demo\n" >"$HARNESS_TEST_REPORT"'
CONFIG
  git add -A && git commit -qm eco
  printf 'rechaza\nrechaza\nrechaza\n' >"$FAKE/plan/a-reviewer"
  team start a claude && team review a codex || fail 'primera revisión'
  for _ in 1 2; do team fix a claude && team review a codex || fail 'corrección permitida'; done
  if team fix a claude; then fail 'eco lanzó una tercera corrección'; fi
  assert_contains "$OUTPUT_FILE" 'a lleva 2 rondas de corrección'
  exit 0 ;;
E20*)
  # Eco: el revisor aprovecha lo que probó el autor con el mismo código. El
  # coordinador ejecuta todo una vez. Una ruta crítica lo sube a full.
  cat >>init.config.sh <<'CONFIG'
HARNESS_PROFILE=eco
HARNESS_RESOURCE_PROFILE=eco
TEST_CMD='echo completa >>"$FAKE/suites"; printf "1..2\nok 1 - web\nok 2 - api\n" >"$HARNESS_TEST_REPORT"'
FRONTEND_TEST_CMD='echo web >>"$FAKE/suites"; printf "1..1\nok 1 - web\n" >"$HARNESS_TEST_REPORT"'
BACKEND_TEST_CMD='exit 42'
AUDIT_CMD='echo auditoria >>"$FAKE/suites"'
CONFIG
  if [ "$1" = E20-critical ]; then
    cat >>init.config.sh <<'CONFIG'
CRITICAL_PATHS="src/a"
BUILD_CMD=true
LINT_CMD=true
FORMAT_CMD=true
TYPECHECK_CMD=true
CONFIG
  fi
  budget 100
  echo frontend >"$FAKE/plan/a-implementer"
  echo frontend >"$FAKE/plan/a-reviewer"
  team start a claude && team review a codex || fail 'turnos en eco'
  if [ "$1" = E20-critical ]; then
    assert_contains "$state" 'profile=full'
    refute_contains "$FAKE/encargo-a-implementer" 'docs/eco.md'
    # Con -E: el grep de macOS no ancla ^ y $ junto a \| en un patrón básico
    [ "$(grep -cxE 'web|completa' "$FAKE/suites")" = 2 ] || fail 'una ruta crítica no ejecutó las pruebas en cada rol'
    exit 0
  fi
  for role in implementer reviewer; do assert_contains "$FAKE/encargo-a-$role" 'docs/eco.md'; done
  assert_contains "$FAKE/pruebas-implementer" 'Pruebas: frontend'
  assert_contains "$FAKE/pruebas-reviewer" 'pruebas ejecutadas ahora 0'
  (unset CI; team integrate a --strict) || fail 'integración en eco'
  printf 'web\ncompleta\nauditoria\n' >"$FAKE/esperado"
  cmp "$FAKE/esperado" "$FAKE/suites" || fail 'eco repitió u omitió pruebas'
  [ -f web/pagina ] && [ "$(wc -l <"$ledger")" -eq 2 ] || fail 'entrega incorrecta'
  exit 0 ;;
E19)
  cat >>init.config.sh <<'CONFIG'
HARNESS_PROFILE=full
INSTALL_CMD=true
BUILD_CMD=true
LINT_CMD=true
FORMAT_CMD=true
TYPECHECK_CMD=true
AUDIT_CMD=true
TEST_CMD='echo completa >>"$FAKE/suites"; printf "1..2\nok 1 - web\nok 2 - api\n" >"$HARNESS_TEST_REPORT"'
FRONTEND_TEST_CMD='echo web >>"$FAKE/suites"; printf "1..1\nok 1 - web\n" >"$HARNESS_TEST_REPORT"'
BACKEND_TEST_CMD='exit 42'
CONFIG
  budget 100
  echo frontend >"$FAKE/plan/a-implementer"
  echo frontend >"$FAKE/plan/a-reviewer"
  team start a claude && team review a codex || fail 'comprobación por área'
  for role in implementer reviewer; do
    assert_contains "$FAKE/pruebas-$role" 'Pruebas: frontend'
    assert_contains "$FAKE/pruebas-$role" 'Resultado parcial'
  done
  (unset CI; HARNESS_CHECK_AFFECTED=1 team integrate a --strict) || fail 'integración completa'
  printf 'web\nweb\ncompleta\n' >"$FAKE/esperado"
  cmp "$FAKE/esperado" "$FAKE/suites" || fail 'se repitió o se omitió una suite'
  [ -f web/pagina ] && [ "$(wc -l <"$ledger")" -eq 2 ] || fail 'entrega incorrecta'
  exit 0 ;;
  *-sub)
    fake_subscriptions
    team quota claude included 15
    team quota codex included 15 ;;
esac
case "$1" in
A[0-9]*)
  # Full con revisión simulada. Cada ruta arranca en un proyecto nuevo.
  scenario="${1%-run}"
  close_task() {
    if [ "$1" = "$scenario" ]; then team integrate a --strict; else team run; fi
  }
  mkdir cases
  printf 'import unittest\nclass Demo(unittest.TestCase):\n    def test_ok(self): self.assertTrue(True)\n' >cases/test_demo.py
  cat >>init.config.sh <<'CONFIG'
HARNESS_PROFILE=full
TEAM_TRACK_USAGE=1
INSTALL_CMD=true
BUILD_CMD=true
TEST_CMD='touch "$FAKE/probado" && python3 -I lib/harness/unittest_tap.py discover -s cases'
LINT_CMD=true
TYPECHECK_CMD=true
FORMAT_CMD=true
AUDIT_CMD=true
CONFIG
  budget 100
  case "$scenario" in A1) how=negativa ;; A2) how=contradice ;; A3) how=rechaza ;; A5) how=ejemplo ;; A6) how=ejemplo-rechazo ;;
    A7) how=sangria ;; A8) how=comentario ;; A9) how=lista ;;
    A10) how=cita ;; A11) how=numerada ;; A16) how=casilla ;; A17) how=literal ;;
    A18) how=linea ;; A19) how=citado ;; A20) how=elemento ;; *) how=plano ;; esac
  echo "$how" >"$FAKE/plan/a-reviewer"
  team start a claude && team review a codex || fail 'revisión inicial'
  case "$scenario" in
    A12) features '[{"id":1,"name":"a","status":"pending"}]' ;;
    A13) features '[{"id":1,"name":"a","status":"spec_ready","depends_on":["b"]},{"id":2,"name":"b","status":"pending"}]' ;;
    A14) features '[{"id":1,"name":"a","status":"spec_ready"},{"id":2,"name":"b","status":"pending"}]' ;;
    A15) features '[{"id":9,"name":"a","status":"spec_ready"}]' ;;
  esac
  case "$scenario" in A1[2-5]) git commit -qm coordinación -- feature_list.json STATUS.md ;; esac
  base="$(git rev-parse HEAD)"
  tip="$(git -C "$TMP_COPIES/a" rev-parse HEAD)"
  team status || fail 'status'
  cp "$OUTPUT_FILE" "$FAKE/status"
  impl="$(sed -n 's/^implementation_round=//p' "$state")"
  rc=0
  close_task "$1" || rc=$?
  [ "$(wc -l <"$ledger")" -eq 2 ] && [ "$(wc -l <"$FAKE/turnos")" -eq 2 ] || fail 'se duplicó el trabajo'
  if [ "$scenario" = A4 ] || [ "$scenario" = A14 ]; then
    [ "$rc" = 0 ] && [ -f src-a.txt ] || fail 'un veredicto válido sin formato no se integró'
    grep -q '^ok' ".agent-team/usage/$impl/outcome.tsv" || fail 'faltó el éxito de la implementación'
    assert_contains .agent-team/history.tsv "$(printf '\ta\t')"
    if [ "$scenario" = A14 ]; then
      [ "$(bash scripts/feature-list-query first pending name)" = b ] || fail 'se perdió el cambio ajeno'
    fi
    exit 0
  fi
  expected=1
  if [ "$scenario" != "$1" ]; then expected=3; fi
  [ "$rc" = "$expected" ] || fail "$1 debía salir con $expected (salió con $rc)"
  [ ! -e "$FAKE/probado" ] || fail 'se probaron cambios sin autorización de cierre'
  [ "$(git -C "$TMP_COPIES/a" rev-parse HEAD)" = "$tip" ] &&
    git -C "$TMP_COPIES/a" diff --quiet HEAD -- feature_list.json STATUS.md || fail 'se preparó un candidato'
  [ "$(git rev-parse HEAD)" = "$base" ] && [ ! -f src-a.txt ] || fail 'cambió la base'
  [ ! -s .agent-team/history.tsv ] || fail 'se registró una entrega'
  if grep -qs '^ok' ".agent-team/usage/$impl/outcome.tsv"; then fail 'se registró una implementación exitosa'; fi
  counts 2 0
  if [ "$1" = A3 ] || [ "$1" = A6 ] || [ "$1" = A9 ]; then
    assert_contains "$FAKE/status" 'rechazado'
    grep -q '^failed' ".agent-team/usage/$impl/outcome.tsv" || fail 'faltó el rechazo'
    exit 0
  fi
  assert_contains "$FAKE/status" 'problema'
  case "$scenario" in
    A1) assert_contains "$OUTPUT_FILE" '«Veredicto: NO APROBADO»' ;;
    A2|A11|A16|A17|A18|A19|A20) assert_contains "$OUTPUT_FILE" '2 líneas «Veredicto»' ;;
    A10) assert_contains "$OUTPUT_FILE" 'cabecera' ;;
    A12) assert_contains "$OUTPUT_FILE" 'pending' ;;
    A13) assert_contains "$OUTPUT_FILE" 'depende de b' ;;
    A15) assert_contains "$OUTPUT_FILE" 'identidad' ;;
  esac
  assert_contains "$OUTPUT_FILE" 'Se detiene la entrega'
  # Ni éxito ni ronda nueva sin el humano.
  if grep -qs . .agent-team/usage/round.*/outcome.tsv; then fail 'se registró un resultado ambiguo'; fi
  case "$scenario" in
    A10|A11|A16|A17|A18|A19|A20)
      printf '**Veredicto:** APROBADO\n' >"$TMP_COPIES/a/progress/review_a.md"
      git -C "$TMP_COPIES/a" commit -qm aclaración -- progress/review_a.md ;;
    A13)
      features '[{"id":1,"name":"a","status":"spec_ready","depends_on":["b"]},{"id":2,"name":"b","status":"done"}]'
      printf '| R1 | cases/test_demo.py::test_ok | %s |\n' "$base" >specs/b/traceability.md
      git commit -qm dependencia -- feature_list.json STATUS.md specs/b/traceability.md ;;
    *)
      if [ "$scenario" = "$1" ]; then
        rc=0
        team run || rc=$?
        [ "$rc" = 3 ] || fail "run debía esperar al humano (salió con $rc)"
        counts 2 0
        [ "$(git rev-parse HEAD)" = "$base" ] || fail 'run integró una tarea bloqueada'
      fi
      exit 0 ;;
  esac
  close_task "$1" || fail 'no se reanudó el cierre'
  [ -f src-a.txt ] && [ -f "$FAKE/probado" ] && [ "$(wc -l <"$ledger")" -eq 2 ] &&
    [ "$(wc -l <"$FAKE/turnos")" -eq 2 ] && [ "$(wc -l <.agent-team/history.tsv)" -eq 1 ] ||
    fail 'reanudación incompleta o duplicada'
  ;;
B[0-9]*)
  # Claude y Codex aprobados. OpenCode está instalado, pero desmarcado.
  refute_contains "$PROFILE" '| [x] | opencode |'
  budget 200
  echo rechaza >"$FAKE/plan/a-reviewer"
  if team start a opencode; then fail 'empezó con un agente fuera del equipo'; fi
  team start a claude && team review a codex || fail 'revisión inicial'
  counts 2 0
  cp "$state" "$FAKE/before"
  : >"$FAKE/log"
  if [ "$1" = B1 ]; then
    if team fix a opencode; then fail 'corrigió con un agente fuera del equipo'; fi
    assert_contains "$OUTPUT_FILE" "'opencode' no está en el equipo aprobado"
    cmp "$FAKE/before" "$state" || fail 'cambió el turno o el panel'
  else
    # El autor anterior salió del equipo: ni la corrección ni el relevo lo usan.
    cp "$PROFILE" "$FAKE/perfil"
    sed 's/| \[x\] | claude |/| [ ] | claude |/' "$FAKE/perfil" >"$PROFILE"
    if team fix a; then fail 'corrigió con un autor que ya no está en el equipo'; fi
    assert_contains "$OUTPUT_FILE" "'claude' no está en el equipo aprobado"
    cp "$FAKE/perfil" "$PROFILE"
  fi
  counts 2 0
  refute_contains "$FAKE/log" 'tab create'
  [ "$(awk '{n+=$6} END{print n}' "$ledger")" = 100 ] || fail 'reserva de más'
  team fix a claude || fail 'la corrección con claude debía arrancar'
  counts 3 1 ;;
E11*)
  # Una sola actualización externa durante TEST_CMD o en el hook de cierre.
  export MAIN_COPY="$PWD" RACE_MODE="$1"
  cat >"$FAKE/advance" <<'SH'
set -eu
mkdir "$FAKE/once" 2>/dev/null || exit 0
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX
if [ "$RACE_MODE" != E11-empty ]; then
  echo independiente >"$MAIN_COPY/notes.txt"
  git -C "$MAIN_COPY" add notes.txt
fi
git -C "$MAIN_COPY" -c core.hooksPath=/dev/null commit --allow-empty -qm externo
if [ "$RACE_MODE" = E11-manual ]; then echo manual >>src-a.txt; fi
if [ "$RACE_MODE" = E11-amend ]; then git -c core.hooksPath=/dev/null commit --amend -qm manual; fi
SH
  cat >"$FAKE/test-base" <<'SH'
set -eu
git rev-parse HEAD >>"$FAKE/test-runs"
case "$RACE_MODE" in E11|E11-run|E11-empty) bash "$FAKE/advance" ;; esac
if [ "$(wc -l <"$FAKE/test-runs")" -gt 1 ] && [ "$RACE_MODE" != E11-empty ]; then
  grep -qx independiente notes.txt
fi
SH
  cat >>init.config.sh <<'CONFIG'
TEST_CMD='bash "$FAKE/test-base"'
CONFIG
  budget 300
  team start a claude && team review a codex || fail 'revisión inicial'
  reviewed="$(git -C "$TMP_COPIES/a" rev-parse HEAD)"
  case "$1" in
    E11-hook|E11-manual|E11-amend)
      git commit -qm anterior --allow-empty
      mkdir "$FAKE/hooks"
      printf '%s\n' '#!/bin/sh' 'bash "$FAKE/advance"' >"$FAKE/hooks/post-commit"
      chmod +x "$FAKE/hooks/post-commit"
      git config core.hooksPath "$FAKE/hooks" ;;
  esac
  rc=0 expected=1
  retry=(integrate a --strict)
  if [ "$1" = E11-run ]; then retry=(run); expected=3; fi
  team "${retry[@]}" || rc=$?
  [ "$rc" = "$expected" ] && [ ! -e src-a.txt ] && [ ! -s .agent-team/history.tsv ] || fail 'cierre sobre la base anterior'
  counts 2 0
  if [ "$1" = E11-amend ]; then
    assert_contains "$OUTPUT_FILE" 'no se pudo confirmar el commit'
    [ "$(git -C "$TMP_COPIES/a" log -1 --format=%s)" = manual ] || fail 'se deshizo la enmienda manual'
    exit 0
  fi
  if [ "$1" = E11-manual ]; then
    assert_contains "$TMP_COPIES/a/src-a.txt" manual
    if team integrate a --strict; then fail 'se integró un cambio manual'; fi
    assert_contains "$TMP_COPIES/a/src-a.txt" manual
    counts 2 0
    exit 0
  fi
  assert_contains "$OUTPUT_FILE" 'avanzó'
  [ "$(git -C "$TMP_COPIES/a" rev-parse HEAD)" = "$reviewed" ] || fail 'quedó el cierre del coordinador'
  assert_contains "$OUTPUT_FILE" "Repite bash scripts/agent-team ${retry[*]}"
  team "${retry[@]}" || fail 'no se pudo repetir la prueba sobre la base nueva'
  [ "$1" = E11-empty ] || assert_contains notes.txt independiente
  [ -f src-a.txt ] && [ "$(wc -l <"$FAKE/test-runs")" -eq 2 ] &&
    [ "$(wc -l <.agent-team/history.tsv)" -eq 1 ] && [ "$(wc -l <"$ledger")" -eq 2 ] || fail 'reintento incorrecto' ;;
E12*)
  budget 300
  team start a claude || fail inicio
  rounds=1 reason=pending
  if [ "$1" = E12-reject ]; then
    echo rechaza >"$FAKE/plan/a-reviewer"
    team review a codex || fail revisión
    rounds=2
  fi
  if [ "$1" = E12-resume ]; then team stop a || fail pausa; fi
  case "$1" in
    E12-id) features '[{"id":9,"name":"a","status":"spec_ready"}]'; reason=identidad ;;
    E12-dep) features '[{"id":1,"name":"a","status":"spec_ready","depends_on":["b"]},{"id":2,"name":"b","status":"pending"}]'; reason='depende de b' ;;
    *) features '[{"id":1,"name":"a","status":"pending"}]' ;;
  esac
  git commit -qm retirada -- feature_list.json STATUS.md
  rc=0
  if [ "$1" = E12-resume ]; then
    team start a claude || rc=$?
    [ "$rc" = 1 ] || fail 'se reanudó una tarea retirada'
  else
    team run || rc=$?
    [ "$rc" = 3 ] || fail 'run debía esperar'
  fi
  assert_contains "$OUTPUT_FILE" "$reason"
  counts "$rounds" 0
  [ "$(awk '{n+=$6} END{print n}' "$ledger")" -eq "$((rounds * 50))" ] || fail 'reserva adicional'
  [ ! -s .agent-team/history.tsv ] && [ ! -e src-a.txt ] || fail 'entrega indebida' ;;
E18-*)
  mode="${1%-run}"
  retry=(integrate a --strict)
  if [[ "$1" = *-run ]]; then retry=(run); fi
  case "$mode" in
    E18-helper|E18-outside)
      policy=.githooks/politica.sh
      if [ "$mode" = E18-outside ]; then policy='reglas locales/politica.sh'; fi
      mkdir -p "$(dirname "$policy")"
      printf 'exit 0\n' >"$policy"
      printf '%s\n' "$policy" >"$FAKE/politica"
      printf '%s\n' '#!/bin/sh' 'exec sh "$(dirname "$0")/../$(cat "$FAKE/politica")"' >.githooks/pre-merge-commit
      chmod +x .githooks/pre-merge-commit
      echo politica >"$FAKE/plan/a-implementer"
      echo "TEST_CMD='touch \"\$FAKE/probado\"'" >>init.config.sh ;;
    E18-patch) echo TEAM_HOOK_OUTPUT_LIMIT_MIB=1 >>init.config.sh ;;
    E18-change)
      printf '#!/bin/sh\nexit 0\n' >.githooks/pre-merge-commit
      chmod +x .githooks/pre-merge-commit
      echo hook >"$FAKE/plan/a-implementer" ;;
    E18-limit) echo TEAM_HOOK_OUTPUT_LIMIT_MIB=3 >>init.config.sh ;;
  esac
  budget 200
  team start a claude && team review a codex || fail preparación
  reviewed="$(git -C "$TMP_COPIES/a" rev-parse HEAD)"
  base="$(git rev-parse HEAD)"
  index="$(git write-tree)"
  mkdir "$FAKE/hooks"
  git config core.hooksPath "$FAKE/hooks"
  case "$mode" in
    E18-change|E18-helper|E18-outside)
      git config core.hooksPath .githooks
      if [ "$mode" = E18-outside ]; then
        git config --local --add harness.mergeHookPath "./$policy"
        team doctor || fail 'doctor rechazó el prefijo ./'
        git config --local harness.mergeHookPath ./../externa
        if team doctor; then fail 'doctor aceptó una ruta externa'; fi
        assert_contains "$OUTPUT_FILE" 'harness.mergeHookPath'
        git config --local harness.mergeHookPath "./$policy"
      fi ;;
    E18-worktree)
      git config extensions.worktreeConfig true
      git config --local --add harness.mergeConfigKey proyecto.exigir
      git config --local proyecto.exigir false
      git config --worktree proyecto.exigir true
      cat >"$FAKE/hooks/commit-msg" <<'SH'
#!/bin/sh
[ -n "$HARNESS_MERGE_BASE" ] || exit 0
set -eu
git diff --cached --name-only | grep -x src-a.txt >/dev/null
shared=$(git config --local --bool --get proyecto.exigir)
private=$(git config --worktree --bool --get proyecto.exigir)
effective=$(git config --bool --get proyecto.exigir)
echo "$shared $private $effective" >>"$FAKE/valores"
[ "$effective" = false ]
SH
      chmod +x "$FAKE/hooks/commit-msg" ;;
    E18-bool)
      git config --local --add harness.mergeConfigKey proyecto.exigir
      printf '\n[proyecto]\n    exigir\n' >>.git/config
      cat >"$FAKE/hooks/commit-msg" <<'SH'
#!/bin/sh
[ -n "$HARNESS_MERGE_BASE" ] || exit 0
set -eu
git diff --cached --name-only | grep -x src-a.txt >/dev/null
v=$(git config --bool --get proyecto.exigir)
echo "$v" >>"$FAKE/valores"
[ "$v" = false ]
SH
      chmod +x "$FAKE/hooks/commit-msg" ;;
    E18-config)
      git config --local --add harness.mergeConfigKey proyecto.exigir
      git config --local proyecto.exigir regla-privada
      cat >"$FAKE/hooks/commit-msg" <<'SH'
#!/bin/sh
[ -z "$HARNESS_MERGE_BASE" ] && exit 0
[ "$(git config --local --get proyecto.exigir)" = "$(git config --get proyecto.exigir)" ] || exit 2
if [ "$(git config --get proyecto.exigir)" = regla-privada ]; then touch "$FAKE/veto"; exit 1; fi
SH
      chmod +x "$FAKE/hooks/commit-msg" ;;
    E18-empty)
      cat >"$FAKE/hooks/commit-msg" <<'SH'
#!/bin/sh
if [ -n "$HARNESS_MERGE_BASE" ] && [ ! -e "$FAKE/listo" ]; then printf '   \t\n' >"$1"; fi
SH
      chmod +x "$FAKE/hooks/commit-msg" ;;
    E18-patch)
      echo A >"$FAKE/version"
      cat >"$FAKE/hooks/pre-merge-commit" <<'SH'
#!/bin/sh
set -eu
echo intento >>"$FAKE/intentos"
case "$(cat "$FAKE/version")" in
  A) echo ajuste-A >>src-a.txt ;;
  B) echo ajuste-B >>src-a.txt; git add src-a.txt; echo extra >>src-a.txt ;;
  C) python3 -c 'print("x" * 2097152)' >>src-a.txt ;;
esac
SH
      chmod +x "$FAKE/hooks/pre-merge-commit" ;;
    E18-limit)
      cat >"$FAKE/hooks/pre-merge-commit" <<'SH'
#!/bin/sh
echo intento >>"$FAKE/intentos"
if [ -f "$FAKE/listo" ]; then echo ok >"$HARNESS_HOOK_OUTPUT/ok"; exit 0; fi
dd if=/dev/zero of="$HARNESS_HOOK_OUTPUT/informe" bs=1048576 count=2 2>/dev/null || exit 2
if [ -f "$FAKE/segundo" ]; then sleep 3; touch "$FAKE/tarde"; fi
exit 1
SH
      chmod +x "$FAKE/hooks/pre-merge-commit" ;;
  esac
  veto() {
    if team "${retry[@]}"; then fail 'entrega sin veto'; fi
    [ "$(git rev-parse HEAD)" = "$base" ] && [ "$(git write-tree)" = "$index" ] &&
      [ ! -s .agent-team/history.tsv ] && [ ! -e src-a.txt ] &&
      [ "$(git -C "$TMP_COPIES/a" rev-parse HEAD)" = "$reviewed" ] || fail 'se perdió el estado revisado'
    counts 2 0
  }
  veto
  case "$mode" in
    E18-worktree)
      grep -qx 'false true true' "$FAKE/valores" || fail 'el hook perdió la regla del worktree'
      git config --local proyecto.exigir true
      git config --worktree proyecto.exigir false ;;
    E18-bool)
      grep -qx true "$FAKE/valores" || fail 'se perdió el booleano implícito'
      git config --local proyecto.exigir true
      veto
      [ "$(cat "$FAKE/valores")" = "$(printf 'true\ntrue')" ] || fail 'faltó el veto explícito'
      git config --local proyecto.exigir "" ;;
    E18-helper|E18-outside)
      assert_contains "$OUTPUT_FILE" "$policy"
      [ ! -e "$FAKE/probado" ] && [ ! -e "$FAKE/ejecutado" ] || fail 'ejecutó el candidato sin revisar la política'
      git checkout "$reviewed" -- "$policy"
      git commit -qm 'auxiliar revisado' ;;
    E18-change)
      assert_contains "$OUTPUT_FILE" '.githooks/pre-merge-commit'
      [ ! -e "$FAKE/ejecutado" ] || fail 'se ejecutó el hook nuevo'
      # El humano revisó y aplicó el hook por separado.
      git checkout "$reviewed" -- .githooks/pre-merge-commit
      git commit -qm 'política revisada' ;;
    E18-config)
      [ -e "$FAKE/veto" ] || fail 'se perdió la clave local'
      refute_contains "$OUTPUT_FILE" regla-privada
      git config --unset proyecto.exigir
      veto
      assert_contains "$OUTPUT_FILE" proyecto.exigir
      git config proyecto.exigir permitido ;;
    E18-empty) assert_contains "$OUTPUT_FILE" 'mensaje de fusión vacío' ;;
    E18-patch)
      veto
      assert_contains "$OUTPUT_FILE" 'parche pendiente'
      copies=(.agent-team/hooks.*/archivos.patch)
      [ "${#copies[@]}" -eq 1 ] && grep -qx '+ajuste-A' "${copies[0]}" || fail 'parche duplicado o perdido'
      echo B >"$FAKE/version"
      veto
      grep -qx '+ajuste-A' "${copies[0]}" && grep -qx '+ajuste-B' .agent-team/hooks.*/indice.patch &&
        grep -qx '+extra' .agent-team/hooks.*/archivos.patch || fail 'se perdió la versión distinta'
      echo C >"$FAKE/version"
      veto
      veto
      assert_contains "$OUTPUT_FILE" TEAM_HOOK_OUTPUT_LIMIT_MIB
      [ "$(wc -l <"$FAKE/intentos")" -eq 4 ] || fail 'repitió sin espacio'
      team cleanup --dry-run
      assert_contains "$OUTPUT_FILE" archivos.patch
      assert_contains "$OUTPUT_FILE" indice.patch
      for patch in .agent-team/hooks.*/archivos.patch; do
        if [ "$(wc -c <"$patch")" -gt 1048576 ]; then mv "$patch" "$FAKE/respaldo"; fi
      done
      [ -s "$FAKE/respaldo" ] || fail 'parche grande perdido'
      echo listo >"$FAKE/version" ;;
    E18-limit)
      first=(.agent-team/hooks.*/informes/pre-merge-commit/informe)
      touch "$FAKE/segundo"
      veto
      assert_contains "$OUTPUT_FILE" TEAM_HOOK_OUTPUT_LIMIT_MIB
      [ ! -e "$FAKE/tarde" ] && [ "$(wc -c <"${first[0]}")" -eq 2097152 ] || fail 'presupuesto ignorado'
      veto
      assert_contains "$OUTPUT_FILE" pre-merge-commit
      [ "$(wc -l <"$FAKE/intentos")" -eq 2 ] || fail 'repitió con el límite agotado'
      mv "${first[0]}" "$FAKE/archivado" ;;
  esac
  touch "$FAKE/listo"
  team "${retry[@]}" || fail 'no se pudo reintentar'
  [ "$(wc -l <.agent-team/history.tsv)" -eq 1 ] && [ "$(wc -l <"$ledger")" -eq 2 ] &&
    [ -f src-a.txt ] && git diff --quiet HEAD || fail 'entrega incorrecta'
  if [ "$mode" = E18-worktree ]; then
    grep -qx 'true false false' "$FAKE/valores" || fail 'no respetó la configuración inversa'
  elif [ "$mode" = E18-bool ]; then
    [ "$(tail -1 "$FAKE/valores")" = false ] || fail 'cadena vacía convertida a verdadera'
  elif [ "$mode" = E18-helper ] || [ "$mode" = E18-outside ]; then
    [ -e "$FAKE/probado" ] && [ -e "$FAKE/ejecutado" ] || fail 'faltó probar la política revisada'
  fi
  if [ "$mode" = E18-limit ]; then
    team cleanup --dry-run
    assert_contains "$OUTPUT_FILE" 'pre-merge-commit'
    refute_contains "$OUTPUT_FILE" 'commit-msg'
    [ -s "$FAKE/archivado" ] && grep -qx ok .agent-team/hooks.*/informes/pre-merge-commit/ok || fail 'informe perdido'
  fi ;;
E17-file|E17-dir)
  if [ "$1" = E17-dir ]; then
    echo original >modulo
    echo a-carpeta >"$FAKE/plan/a-implementer"
  else
    mkdir modulo
    echo original >modulo/index.js
    echo a-archivo >"$FAKE/plan/a-implementer"
  fi
  budget 100
  team start a claude && team review a codex || fail preparación
  base="$(git rev-parse HEAD)"
  blocked_path() {
    if team integrate a --strict; then fail 'desplazó datos locales'; fi
    assert_contains "$OUTPUT_FILE" 'colisión'
    [ "$(git rev-parse HEAD)" = "$base" ] && [ ! -s .agent-team/history.tsv ] || fail 'cambió la base'
    counts 2 0
  }
  if [ "$1" = E17-file ]; then
    echo local >modulo/notas
    blocked_path
    echo /modulo/notas >>.git/info/exclude
    blocked_path
    grep -qx local modulo/notas || fail 'se perdió el archivo ignorado'
    mv modulo/notas respaldo
    echo cambio >>modulo/index.js
    blocked_path
    grep -qx cambio modulo/index.js || fail 'se perdió la edición'
    git restore modulo/index.js
  else
    mv modulo respaldo
    ln -s "$FAKE" modulo
    blocked_path
    [ -L modulo ] && [ ! -e "$FAKE/index.js" ] || fail 'siguió el enlace'
    rm modulo
    cp respaldo modulo
  fi
  team integrate a --strict || fail 'conversión limpia bloqueada'
  if [ "$1" = E17-file ]; then grep -qx nuevo modulo; else grep -qx nuevo modulo/index.js; fi
  [ -e respaldo ] && [ "$(wc -l <"$ledger")" -eq 2 ] && [ "$(wc -l <.agent-team/history.tsv)" -eq 1 ] || fail 'entrega incorrecta' ;;
E15*|E16*)
  export PRINCIPAL="$PWD" MOMENTO="$1"
  cat >"$FAKE/stage" <<'SH'
set -eu
cd "$PRINCIPAL"
echo externo >notes.txt
git add notes.txt
git write-tree >"$FAKE/indice"
SH
  cat >>init.config.sh <<'CONFIG'
TEST_CMD='git write-tree >>"$FAKE/arboles" && (test ! -f notes.txt || test -e "$FAKE/admitido") && if [ "$MOMENTO" = E16-during ] && [ ! -f "$FAKE/indice" ]; then bash "$FAKE/stage"; fi'
CONFIG
  budget 200
  team start a claude && team review a codex || fail preparación
  base="$(git rev-parse HEAD)"
  reviewed="$(git -C "$TMP_COPIES/a" rev-parse HEAD)"
  case "$1" in
    E16|E16-stop) bash "$FAKE/stage" ;;
    E16-veto|E16-msg|E16-prepare|E16-format|E16-add|E16-bookkeeping|E16-branch|E16-head|E16-retained)
      mkdir "$FAKE/hooks"
      for hook in pre-merge-commit prepare-commit-msg commit-msg; do
        cat >"$FAKE/hooks/$hook" <<'SH'
#!/bin/sh
set -eu
# Los commits internos del agente se hacen en su propia rama.
if [ "$PWD" = "$TMP_COPIES/a" ]; then
  if [ "$MOMENTO" = E16-bookkeeping ] && [ ! -e "$FAKE/admitido" ]; then exit 1; fi
  exit 0
fi
[ "$PWD" != "$PRINCIPAL" ] && test -f src-a.txt || exit 2
git diff --cached --name-only >"$FAKE/vistos"
grep -qx src-a.txt "$FAKE/vistos" || exit 2
test "$(git branch --show-current)" = "$HARNESS_MERGE_BRANCH"
test "$(git rev-parse HEAD)" = "$HARNESS_MERGE_BASE"
test "$(git rev-parse MERGE_HEAD)" = "$HARNESS_MERGE_HEAD"
test "$(git rev-parse 'MERGE_HEAD^{tree}')" = "$(git write-tree)"
git write-tree >>"$FAKE/arbol-hooks"
echo "${0##*/}" >>"$FAKE/orden"
case "${0##*/}" in
  prepare-commit-msg) test "$2" = merge; echo verificado >>"$1" ;;
  commit-msg) grep -qx verificado "$1" ;;
esac
if [ ! -e "$FAKE/admitido" ]; then
  case "$MOMENTO:${0##*/}" in
    E16-veto:pre-merge-commit|E16-prepare:prepare-commit-msg|E16-msg:commit-msg) exit 1 ;;
    E16-branch:commit-msg) if [ "$(git branch --show-current)" = main ]; then touch "$FAKE/veto"; exit 1; fi ;;
    E16-head:commit-msg) if git rev-parse --verify MERGE_HEAD >/dev/null; then touch "$FAKE/veto"; exit 1; fi ;;
    E16-retained:pre-merge-commit) echo propio >reporte-hook.txt ;;
    E16-format:pre-merge-commit|E16-add:pre-merge-commit)
      echo formato >>src-a.txt
      if [ "$MOMENTO" = E16-add ]; then git add src-a.txt; fi ;;
  esac
fi
if [ "$MOMENTO" = E16-retained ]; then echo informe >"$HARNESS_HOOK_OUTPUT/resultado"; fi
SH
        chmod +x "$FAKE/hooks/$hook"
      done
      git config core.hooksPath "$FAKE/hooks"
      echo externo >notes.txt ;;
    E16-during) ;;
    *)
      real_git="$(command -v git)"
      export real_git
      cat >"$TMP_DIR/bin/git" <<'SH'
#!/bin/sh
set -eu
if { [ "$1" = merge ] || [ "$1" = update-ref ]; } && [ "$PWD" = "$PRINCIPAL" ] &&
   mkdir "$FAKE/una" 2>/dev/null; then
  bash "$FAKE/stage"
  if [ "$MOMENTO" != E16-late ]; then "$real_git" commit -qm cambio-externo; fi
fi
exec "$real_git" "$@"
SH
      chmod +x "$TMP_DIR/bin/git" ;;
  esac
  retry=(integrate a --strict)
  if [ "$1" = E15-run ] || [ "$1" = E16-prepare ] || [ "$1" = E16-format ]; then retry=(run); fi
  rc=0
  team "${retry[@]}" || rc=$?
  [ "$rc" -ne 0 ] && [ ! -s .agent-team/history.tsv ] && [ ! -e src-a.txt ] || fail 'entrega indebida'
  grep -qx externo notes.txt || fail 'se perdió el cambio externo'
  counts 2 0
  if grep -q '^delivery=.' "$state"; then fail 'quedó delivery pendiente'; fi
  [ "$(git -C "$TMP_COPIES/a" rev-parse HEAD)" = "$reviewed" ] &&
    git -C "$TMP_COPIES/a" diff --quiet HEAD || fail 'se perdió la revisión'
  case "$1" in
    E16|E16-stop) [ ! -e "$FAKE/arboles" ] || fail 'probó con el índice ocupado' ;;
    *) [ -s "$FAKE/arboles" ] || fail 'no se ejecutó la prueba inicial' ;;
  esac
  if [ -d "$FAKE/hooks" ]; then
    git diff --quiet HEAD && [ "$(git rev-parse HEAD)" = "$base" ] || fail 'cambió la base tras el veto'
    if [ "$1" = E16-bookkeeping ]; then
      assert_contains "$OUTPUT_FILE" 'Git rechazó el cierre'
    else
      case "$1" in
        E16-veto) expected=pre-merge-commit ;;
        E16-prepare) expected=prepare-commit-msg ;;
        E16-msg) expected=commit-msg ;;
        E16-branch|E16-head) expected=commit-msg; [ -e "$FAKE/veto" ] || fail 'se omitió la política de fusión' ;;
        E16-retained)
          expected=pre-merge-commit
          retained=(.agent-team/hooks.*/checkout)
          [ "${#retained[@]}" = 1 ] && grep -qx propio "${retained[0]}/reporte-hook.txt" || fail 'copia perdida'
          team doctor || true
          assert_contains "$OUTPUT_FILE" 'MERGE_HEAD'
          team cleanup --dry-run || fail inventario
          assert_contains "$OUTPUT_FILE" "${retained[0]}"
          assert_contains "$OUTPUT_FILE" 'Checkout retenido'
          assert_contains "$OUTPUT_FILE" 'archivos nuevos'
          assert_contains "$OUTPUT_FILE" 'pre-merge-commit'
          if team integrate a --strict; then fail 'reintentó con una copia sin revisar'; fi
          : >"${retained[0]}/../metadata"
          team inventory
          assert_contains "$OUTPUT_FILE" 'registro anterior o incompleto'
          assert_contains "$OUTPUT_FILE" 'mkdir'
          if team integrate a --strict; then fail 'duplicó la copia sin metadatos'; fi
          mv "${retained[0]}/.git/MERGE_HEAD" "$FAKE/padre"
          if team integrate a --strict; then fail 'duplicó una copia sin identidad'; fi
          retained=(.agent-team/hooks.*/checkout)
          [ "${#retained[@]}" = 1 ] && grep -qx propio "${retained[0]}/reporte-hook.txt" || fail 'se duplicó la copia'
          counts 2 0
          mkdir "${retained[0]}/../revisado" ;;
        E16-format|E16-add)
          expected=pre-merge-commit
          patch=archivos
          if [ "$1" = E16-add ]; then patch=indice; fi
          grep -qx '+formato' .agent-team/hooks.*/"$patch.patch" || fail 'no guardó el cambio del hook' ;;
      esac
      [ "$(tail -1 "$FAKE/orden")" = "$expected" ] &&
        [ "$(sort -u "$FAKE/arbol-hooks")" = "$(cat "$FAKE/arboles")" ] || fail 'hook sin el candidato'
    fi
    : >"$FAKE/orden"
  elif [[ "$1" = E16* ]]; then
    [ "$(git rev-parse HEAD)" = "$base" ] && [ "$(git write-tree)" = "$(cat "$FAKE/indice")" ] || fail 'se modificó el índice'
    if [ "$1" = E16-stop ]; then team stop a || fail pausa; counts 2 0; exit 0; fi
    git restore --staged notes.txt
  else
    [ "$(git log -1 --format=%s)" = cambio-externo ] || fail 'se perdió el commit'
  fi
  touch "$FAKE/admitido"
  team "${retry[@]}" || fail 'no se pudo repetir el cierre'
  if [ "$1" = E16-retained ]; then
    grep -qx propio "${retained[0]}/reporte-hook.txt" || fail 'falta el archivo conservado'
    for hook in pre-merge-commit prepare-commit-msg commit-msg; do
      grep -qx informe .agent-team/hooks.*/informes/"$hook"/resultado || fail "falta el informe de $hook"
    done
  fi
  if [ -d "$FAKE/hooks" ]; then
    [ "$(wc -l <"$FAKE/arboles")" -eq 2 ] || fail 'no repitió las pruebas tras resolver el hook'
    [ "$(cat "$FAKE/orden")" = "$(printf '%s\n' pre-merge-commit prepare-commit-msg commit-msg)" ] &&
      git log -1 --format=%B | grep -x verificado >/dev/null || fail 'orden o mensaje de hooks incorrecto'
  fi
  [ "$(git rev-parse 'HEAD^{tree}')" = "$(tail -1 "$FAKE/arboles")" ] &&
    [ "$(cut -f7 .agent-team/history.tsv)" = "$(git rev-parse HEAD)" ] &&
    [ "$(git write-tree)" = "$(git rev-parse 'HEAD^{tree}')" ] && git diff --quiet &&
    [ "$(wc -l <.agent-team/history.tsv)" -eq 1 ] && [ "$(wc -l <"$ledger")" -eq 2 ] &&
    grep -qx externo notes.txt && [ -e src-a.txt ] || fail 'entrega distinta o repetida' ;;
E13*|E14*)
  export PRINCIPAL="$PWD" MOMENTO="$1"
  cat >"$FAKE/intervenir" <<'SH'
set -eu
mkdir "$FAKE/una" 2>/dev/null || exit 0
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX
cd "$PRINCIPAL"
case "$MOMENTO" in
  E14*) echo local >src-a.txt ;;
  E13-late)
    if bash scripts/agent-team stop a >"$FAKE/stop.log" 2>&1; then touch "$FAKE/confirmada"; fi ;;
  *)
    bash scripts/agent-team stop a >"$FAKE/stop.log"
    grep -qx stopped=1 .agent-team/state/a
    touch "$FAKE/confirmada"
    if [ "$MOMENTO" = E13-fail ]; then echo "FAIL demo"; exit 19; fi ;;
esac
SH
  cat >>init.config.sh <<'CONFIG'
TEST_CMD='echo test >>"$FAKE/tests"; case "$MOMENTO" in *-hook|E13-late|E14-merge|E14-ignored) true ;; *) bash "$FAKE/intervenir" ;; esac'
CONFIG
  budget 200
  team start a claude && team review a codex || fail preparación
  base="$(git rev-parse HEAD)"
  reviewed="$(git -C "$TMP_COPIES/a" rev-parse HEAD)"
  case "$1" in
    E14-merge|E14-ignored)
      # La ruta aparece incluso después de la última comprobación.
      if [ "$1" = E14-ignored ]; then echo /src-a.txt >>.git/info/exclude; fi
      real_git="$(command -v git)"
      export real_git
      cat >"$TMP_DIR/bin/git" <<'SH'
#!/bin/sh
if { [ "$1" = merge ] || [ "$1" = update-ref ]; } && [ "$PWD" = "$PRINCIPAL" ]; then bash "$FAKE/intervenir"; fi
exec "$real_git" "$@"
SH
      chmod +x "$TMP_DIR/bin/git" ;;
    *-hook|E13-late)
      hook=post-commit
      if [ "$1" = E13-late ]; then hook=post-merge; fi
      mkdir "$FAKE/hooks"
      printf '%s\n' '#!/bin/sh' 'bash "$FAKE/intervenir"' >"$FAKE/hooks/$hook"
      chmod +x "$FAKE/hooks/$hook"
      git config core.hooksPath "$FAKE/hooks" ;;
  esac
  rc=0
  if [ "$1" = E13-run ]; then team run || rc=$?; else team integrate a --strict || rc=$?; fi
  if [ "$1" = E13-late ]; then
    [ "$rc" = 0 ] && [ -f src-a.txt ] && [ ! -e "$FAKE/confirmada" ] || fail 'pausa confirmada tras la entrega'
    assert_contains "$FAKE/stop.log" 'entrega'
    exit 0
  fi
  [ "$rc" != 0 ] && [ "$(git rev-parse HEAD)" = "$base" ] && [ ! -s .agent-team/history.tsv ] || fail 'entrega indebida'
  counts 2 0
  [ "$(git -C "$TMP_COPIES/a" rev-parse HEAD)" = "$reviewed" ] &&
    git -C "$TMP_COPIES/a" diff --quiet HEAD || fail 'no se recuperó la copia revisada'
  if [[ "$1" = E13* ]]; then
    [ -f "$FAKE/confirmada" ] && grep -qx stopped=1 "$state" || fail 'pausa perdida'
    if team run || team integrate a --strict || team fix a claude; then fail 'se reanudó sin start'; fi
    [ "$(wc -l <"$FAKE/tests")" -eq 1 ] && [ ! -e src-a.txt ] || fail 'se repitió el trabajo'
    counts 2 0
    if [ "$1" = E13-stop ]; then
      team start a codex || fail 'no se pudo reanudar explícitamente'
      counts 3 0
      team integrate a --strict || fail 'no se entregó tras reanudar'
      [ "$(wc -l <.agent-team/history.tsv)" -eq 1 ] || fail 'entrega duplicada'
    fi
  else
    if [ "$1" = E14-merge ] || [ "$1" = E14-ignored ]; then
      assert_contains "$OUTPUT_FILE" 'no se pudo integrar'
      if grep -q '^delivery=.' "$state"; then fail 'entrega pendiente tras fallar el merge'; fi
    else
      assert_contains "$OUTPUT_FILE" 'colisión'
    fi
    mv src-a.txt respaldo
    team integrate a --strict || fail 'no reintentó tras resolver la colisión'
    assert_contains respaldo local
    [ -f src-a.txt ] && [ "$(wc -l <"$FAKE/tests")" -eq 2 ] && [ "$(wc -l <"$ledger")" -eq 2 ] &&
      [ "$(wc -l <.agent-team/history.tsv)" -eq 1 ] || fail 'reintento incompleto'
  fi ;;
E10*)
  touch comun.txt
  # Full supervisado. Un hijo retiene stdout hasta que lo retire el supervisor.
  cat >"$TMP_DIR/bin/cargo" <<'SH'
#!/bin/sh
if [ "$CAUSE_MODE" = E10-stages ]; then
  (trap '' TERM; sleep 0.8; touch "$FAKE/late"; head -c 2097152 /dev/zero >"$HARNESS_RUN_DIR/tardio") &
fi
echo 'running 1 test'
echo 'test demo ... ok'
echo 'test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s'
SH
  cat >"$TMP_DIR/bin/pnpm" <<'SH'
#!/bin/sh
if [ "$CAUSE_MODE" != E10-stages ]; then (trap '' TERM; sleep 0.8; touch "$FAKE/late") & fi
case "$CAUSE_MODE" in
  E10-xml) printf '<testsuite><testcase' >"${5#--outputFile=}"; exit 0 ;;
  E10-valid) printf '<testsuite><testcase name="ok"/></testsuite>' >"${5#--outputFile=}"; exit 0 ;;
  E10-stages) sleep 1.6; printf '<testsuite><testcase name="ok"/></testsuite>' >"${5#--outputFile=}"; exit 0 ;;
  E10-cause*) echo 'FAIL demo.test.js > comprobación'; echo "AssertionError: $(cat "$FAKE/case")" ;;
  E10-truthy-same)
    printf 'FAIL demo.test.js\n  ● activo\n    expect(received).toBeTruthy()\n    Received: 0\n' ;;
  E10-multiline)
    error=Timeout
    if [ "$(cat "$FAKE/case")" = beta ]; then error=NotFound; fi
    printf 'thread total panicked at src/lib.rs:9:5:\nrequest failed:\n  reason: %s\nnote: %s\n' "$error" "$$" ;;
  E10-cases*)
    echo 'FAIL tests/demo.test.js'
    if [ ! -e "$FAKE/primero" ]; then printf '  ● Console\n    console.log\n      debug\n'; fi
    pairs='A:41 B:43'
    if [ -e "$FAKE/primero" ]; then
      pairs='B:43 A:41'
      if [ "$CAUSE_MODE" = E10-cases ]; then pairs='B:41 A:43'; fi
    fi
    touch "$FAKE/primero"
    for pair in $pairs; do
      printf '  ● total %s\n    Expected: 42\n    Received: %s\n' "${pair%:*}" "${pair#*:}"
    done
    printf 'Test Suites: 1 failed, 1 total\nTests: 2 failed, 2 total\n' ;;
  E10-unwrap)
    error=Timeout
    if [ "$(cat "$FAKE/case")" = beta ]; then error=NotFound; fi
    printf 'thread total panicked at src/lib.rs:9:5:\ncalled `Result::unwrap()` on an `Err` value: %s\n' "$error" ;;
  E10-rust)
    left=41
    if [ "$(cat "$FAKE/case")" = beta ]; then left=43; fi
    printf "thread 'total' panicked at src/lib.rs:32:8:\nassertion left == right failed\n  left: %s\n right: 42\n" "$left" ;;
  E10-order-same)
    order='A B'
    if [ -e "$FAKE/primero" ]; then order='B A'; fi
    touch "$FAKE/primero"
    for test in $order; do
      printf 'FAIL tests/%s.test.js > total\nExpected: 42\nReceived: wrong-%s\n' "$test" "$test"
    done ;;
  E10-long) printf 'FAIL demo.test.js\nExpected: 42\nReceived: %0220d-%s\n' 1 "$(cat "$FAKE/case")" ;;
  E10-diff) printf 'FAIL demo.test.js\n- Expected\n+ Received\n-   "amount": 42\n+   "amount": %s\n' "$(cat "$FAKE/case")" ;;
  E10-jest*) echo 'FAIL demo.test.js > comprobación'; echo 'Expected: 42'; echo "Received: $(cat "$FAKE/case")"
    awk 'BEGIN {for(i=0;i<20;i++) print "contexto",i}' ;;
  E10-ctest) echo '100% tests passed, 0 tests failed out of 12' ;;
  E10-generic) ;;
  E10-zero) echo 'Tests: 0 failed, 12 passed, 12 total' ;;
  E10-pass) echo 'PASS tests/error-handler.test.ts' ;;
  E10-ansi) printf '\033[32mPASS\033[0m tests/error-handler.test.ts\n' ;;
  E10-pytest) echo 'tests/test_errors.py::test_invalid PASSED [100%]' ;;
  E10-path) echo 'tests/error-handler.test.ts' ;;
  E10-red) printf '\033[31mFAIL\033[0m tests/error-handler.test.ts\n' ;;
  *) [ ! -s "$FAKE/case" ] || echo "FAIL assertion-$(cat "$FAKE/case")" ;;
esac
case "$CAUSE_MODE" in E10-cause*|E10-jest*|E10-ctest|E10-generic|E10-zero|E10-pass|E10-ansi|E10-pytest|E10-red|E10-path) echo 'ELIFECYCLE Test failed. See above for more details.' ;; esac
exit 19
SH
  chmod +x "$TMP_DIR/bin/cargo" "$TMP_DIR/bin/pnpm"
  cat >>init.config.sh <<'CONFIG'
HARNESS_PROFILE=full
TEAM_OUTPUT_LIMIT_MIB=1
INSTALL_CMD=true
BUILD_CMD=true
TEST_CMD='bash scripts/test-cargo-vitest api/Cargo.toml web'
TEST_REPORT_FORMAT=junit
LINT_CMD=true
TYPECHECK_CMD=true
FORMAT_CMD=true
AUDIT_CMD=true
CONFIG
  budget 300
  echo MAX_FIX_ROUNDS=3 >>init.config.sh
  touch "$FAKE/case"
  export CAUSE_MODE="$1"
  team start a claude || fail inicio
  second=beta
  case "$1" in *-same) second=alpha ;; esac
  for name in alpha "$second"; do
    team review a codex || fail revisión
    echo "$name" >"$FAKE/case"
    if [ "$1" = E10-empty ]; then : >"$FAKE/case"; fi
    out="$TMP_COPIES/a/.harness-logs/test.log"
    echo 'FAIL assertion-anterior' >"$out"
    rc=0
    team integrate a --strict || rc=$?
    if [ "$1" = E10-valid ] || [ "$1" = E10-stages ]; then
      [ "$rc" = 0 ] && [ -f src-a.txt ] && [ "$(wc -l <"$ledger")" -eq 2 ] || fail 'informe válido sin entrega'
      break
    fi
    log="$TMP_COPIES/a/.agent-team/init.log"
    refute_contains "$out" 'assertion-anterior'
    refute_contains "$log" 'assertion-anterior'
    if [ "$1" = E10-xml ]; then
      assert_contains "$log" 'Vitest: Informe inválido'
      refute_contains "$log" 'Pausa por recursos'
      [ "$rc" = 3 ] || fail 'fallo de XML sin diagnóstico'
      counts 3 1
      break
    fi
    assert_contains "$log" 'exit 19'
    if [ "$1" = E10-red ]; then
      assert_contains "$out" $'\033[31mFAIL\033[0m'
      [ "$rc" = 3 ] || fail 'se ignoró un fallo con color'
      counts 3 1
      break
    fi
    if [ "$1" = E10-ansi ]; then assert_contains "$out" $'\033[32mPASS\033[0m'; fi
    if [[ "$1" =~ ^E10-(empty|generic|zero|pass|ansi|pytest|path|ctest)$ ]]; then
      [ "$rc" = 1 ] || fail 'no debía corregir sin diagnóstico'
      assert_contains "$OUTPUT_FILE" 'Diagnóstico insuficiente'
      counts 2 0
      break
    fi
    case "$1" in
      E10-cause*) cause="AssertionError: $name" ;;
      E10-truthy-same) cause="Received: 0" ;;
      E10-multiline) cause="reason:" ;;
      E10-jest*) cause="Received: $name" ;;
      E10-cases*) cause="Received: 41" ;;
      E10-unwrap) cause="unwrap()" ;;
      E10-rust) cause="right: 42" ;;
      E10-order-same) cause="Received: wrong-A" ;;
      E10-long) cause="Received: 000"; assert_contains "$out" "-$name" ;;
      E10-diff) cause="amount" ;;
      *) cause="FAIL assertion-$name" ;;
    esac
    assert_contains "$log" "$cause"
    assert_contains "$out" "$cause"
    if [ "$(wc -l <"$ledger")" -eq 4 ]; then
      [[ "$1" = *-same ]] && [ "$rc" = 1 ] || fail 'comparación incorrecta'
      assert_contains "$OUTPUT_FILE" 'falla igual'
      counts 4 1
    else
      [ "$rc" = 3 ] || fail 'faltó una corrección'
    fi
  done
  case "$1" in E10|E10-cause|E10-jest|E10-long|E10-diff|E10-cases|E10-rust|E10-unwrap|E10-multiline) counts 5 2 ;; *-same) counts 4 1 ;; esac
  if [[ "$1" =~ ^E10-(long|diff|unwrap|multiline)$ ]]; then
    team review a codex || fail 'tercera revisión'
    rc=0
    team integrate a --strict || rc=$?
    [ "$rc" = 1 ] || fail 'se repitió la corrección de beta'
    assert_contains "$OUTPUT_FILE" 'falla igual'
    counts 6 2
  fi
  sleep 1
  [ ! -e "$FAKE/late" ] || fail 'escritura tardía' ;;
E8-race)
  export MAIN_REQ="$PWD/specs/a/requirements.md"
  cat >>init.config.sh <<'CONFIG'
TEST_CMD='echo cambio >>"$MAIN_REQ"'
CONFIG
  budget 200
  team start a claude && team review a codex || fail 'revisión de R1'
  base="$(git rev-parse HEAD)"
  rc=0
  team integrate a --strict || rc=$?
  [ "$rc" = 1 ] || fail 'integró un requisito alterado durante las pruebas'
  assert_contains "$OUTPUT_FILE" 'cambiaron los requisitos durante las pruebas'
  [ "$(git rev-parse HEAD)" = "$base" ] && [ ! -e src-a.txt ] && [ ! -s .agent-team/history.tsv ] || fail 'entrega indebida'
  git -C "$TMP_COPIES/a" diff --exit-code HEAD -- feature_list.json || fail 'cierre indebido'
  counts 2 0 ;;
E8)
  budget 200
  team start a claude && team review a codex || fail 'revisión de R1'
  req=specs/a/requirements.md
  cp "$req" "$FAKE/original"
  cp "$state" "$FAKE/before"
  for mode in local caducada renovada; do
    case "$mode" in
      local) sed 's/status: approved/status: draft/' "$FAKE/original" >"$req" ;;
      caducada) sed 's/SHALL y/SHALL z/' "$FAKE/original" >"$req"
        git commit -qm requisitos -- "$req" ;;
      renovada) sed 's/SHALL y/SHALL z/; s/2026-12-16/2026-12-21/' "$FAKE/original" >"$req"
        git commit -qm aprobacion -- "$req"
        bash scripts/validate-feature-gates a spec_ready || fail 'la nueva aprobación debía ser válida' ;;
    esac
    base="$(git rev-parse HEAD)"
    rc=0
    team integrate a --strict || rc=$?
    [ "$rc" = 1 ] || fail "integración de requisitos distintos ($mode)"
    assert_contains "$OUTPUT_FILE" 'versión revisada'
    [ "$(git rev-parse HEAD)" = "$base" ] && [ ! -e src-a.txt ] && [ ! -s .agent-team/history.tsv ] || fail 'entrega indebida'
    cmp "$FAKE/before" "$state" || fail 'se cambió la ronda'
    counts 2 0
  done
  if grep -qs . .agent-team/usage/round.*/outcome.tsv; then fail 'éxito indebido'; fi
  rc=0
  team run || rc=$?
  [ "$rc" = 3 ] || fail 'run debía esperar otra revisión'
  counts 2 0
  git -C "$TMP_COPIES/a" merge -q --no-edit main
  team review a codex || fail 'faltó la nueva revisión explícita'
  counts 3 0
  team integrate a --strict || fail 'no integró la versión revisada'
  [ -f src-a.txt ] && assert_contains "$req" 'SHALL z' || fail 'versión incorrecta' ;;
E9*)
  budget 200
  team start a claude && team review a codex || fail 'revisión inicial'
  impl="$(sed -n 's/^implementation_round=//p' "$state")"
  team fix a claude || fail 'reapertura'
  counts 3 1
  assert_contains "$FAKE/encargo-a-implementer" 'Reapertura manual'
  refute_contains "$FAKE/encargo-a-implementer" 'rechazó'
  assert_contains "$state" 'launch_reason=reapertura'
  [ ! -e ".agent-team/usage/$impl/outcome.tsv" ] || fail 'se imputó un resultado al autor anterior' ;;
E6*)
  features '[{"id":1,"name":"s1","status":"pending"}]'
  state=.agent-team/state/s1
  echo HARNESS_PROFILE=full >>init.config.sh
  budget 200
  echo atascado >"$FAKE/plan/s1-spec_author"
  rc=0
  team specs s1 || rc=$?
  [ "$rc" = 3 ] || fail "specs debía esperar al humano (salió con $rc)"
  cp "$state" "$FAKE/before"
  if team fix s1 claude; then fail 'se convirtió al autor en implementador'; fi
  assert_contains "$OUTPUT_FILE" 'team specs s1'
  cmp "$FAKE/before" "$state" || fail 'cambió la fase'
  counts 1 0
  assert_contains "$state" role=spec_author
  assert_contains "$TMP_COPIES/s1/.agent-team/bloqueo.md" 'La spec se contradice'
  [ ! -e "$TMP_COPIES/s1/src-s1.txt" ] || fail 'implementación sin aprobación'
  rm "$TMP_COPIES/s1/.agent-team/bloqueo.md"
  team specs s1 || fail 'no se pudo retomar el borrador'
  if team start s1 claude; then fail 'se aceptó un borrador'; fi
  approve specs/s1/requirements.md approved
  features '[{"id":1,"name":"s1","status":"spec_ready"}]'
  git add -A && git commit -qm aprobada
  team start s1 claude || fail 'no arrancó tras la aprobación'
  [ -f "$TMP_COPIES/s1/src-s1.txt" ] || fail 'sin implementación' ;;
E7*)
  budget 250
  echo MAX_FIX_ROUNDS=3 >>init.config.sh
  echo rechaza >"$FAKE/plan/a-reviewer"
  team start a claude && team review a codex || fail 'revisión inicial'
  # Si se retira la aprobación entre la revisión y el nuevo turno, se para.
  cp specs/a/requirements.md "$FAKE/approved"
  sed 's/status: approved/status: draft/' "$FAKE/approved" >specs/a/requirements.md
  if team fix a claude; then fail 'se ignoró la autorización retirada'; fi
  counts 2 0
  cp "$FAKE/approved" specs/a/requirements.md
  echo trabaja >"$FAKE/plan/a-implementer"
  team fix a claude || fail 'primera corrección'
  cp "$state" "$FAKE/before"
  : >"$FAKE/log"
  team fix a claude || fail 'repetición'
  assert_contains "$OUTPUT_FILE" p3
  touch "$FAKE/no-reply"
  if team fix a claude; then fail 'se ignoró la incertidumbre'; fi
  rm "$FAKE/no-reply"
  git -C "$TMP_COPIES/a" commit --allow-empty -qm otra-version
  if team fix a claude; then fail 'se ignoró un cambio de versión'; fi
  cmp "$FAKE/before" "$state" || fail 'cambió el turno'
  counts 3 1
  refute_contains "$FAKE/log" 'tab close'
  refute_contains "$FAKE/log" 'tab create'
  [ "$(awk '{n+=$6} END{print n}' "$ledger")" = 150 ] || fail 'saldo duplicado'
  [ ! -e ".agent-team/usage/$(tail -1 "$ledger" | cut -f1)/outcome.tsv" ] || fail 'ronda cerrada' ;;
E2*)
  if [ "$1" = E2-sub ]; then echo HARNESS_PROFILE=full >>init.config.sh; fi
  budget 200
  printf 'trabaja\ntrabaja\n' >"$FAKE/plan/a-reviewer"
  team start a claude && team review a codex || fail 'primera revisión'
  cp "$state" "$FAKE/before"
  : >"$FAKE/log"
  team review a codex || fail 'repetición'
  counts 2 0
  cmp "$FAKE/before" "$state" || fail 'cambió el turno'
  assert_contains "$OUTPUT_FILE" 'p2'
  touch "$FAKE/no-reply"
  if team review a codex; then fail 'se ignoró la incertidumbre'; fi
  rm "$FAKE/no-reply"
  git -C "$TMP_COPIES/a" commit --allow-empty -qm otra-version
  if team review a codex; then fail 'se ignoró un cambio de versión'; fi
  refute_contains "$FAKE/log" 'tab close'
  refute_contains "$FAKE/log" 'tab create'
  [ "$(awk '{n+=$6} END{print n}' "$ledger")" = 100 ] || fail 'saldo duplicado'
  counts 2 0 ;;
E4*)
  cat >docs/team-models.json <<'JSON'
{"claude":{"light":"small","standard":"medium","complex":"big"},
 "codex":{"light":"x-small","standard":"x","complex":"x-big"}}
JSON
  mkdir cases
  printf 'import unittest\nclass Demo(unittest.TestCase):\n    def test_ok(self): self.assertTrue(True)\n' >cases/test_demo.py
  cat >>init.config.sh <<'CONFIG'
TEAM_MODEL_ROUTING=1
TEAM_ADAPTIVE_ROUTING=1
TEAM_TRACK_USAGE=1
HARNESS_PROFILE=lite
TEST_CMD='python3 -I lib/harness/unittest_tap.py discover -s cases'
CONFIG
  if [ "$1" = E4-history ]; then
    for f in b c d; do spec "$f"; done
    features '[{"id":1,"name":"a","status":"spec_ready","files_affected":["a"]},{"id":2,"name":"b","status":"spec_ready","files_affected":["b"]},{"id":3,"name":"c","status":"spec_ready","files_affected":["c"]},{"id":4,"name":"d","status":"spec_ready","files_affected":["d"]}]'
  fi
  budget 600
  if [ "$1" = E4 ]; then
    team run || fail 'cola externa'
  elif [ "$1" = E4-sub ]; then
    team start a claude && team review a codex && team integrate a --strict || fail 'cierre manual'
  else
    for f in a b c; do
      team start "$f" claude || fail 'inicio'
      if [ "$f" != b ]; then
        echo rechaza >"$FAKE/plan/$f-reviewer"
        team review "$f" codex && team fix "$f" claude || fail 'rechazo válido'
      fi
      team review "$f" codex && team integrate "$f" --strict || fail 'integración'
    done
    team model d implementer claude || fail 'selección adaptativa'
    assert_contains "$OUTPUT_FILE" 'medium'
    assert_contains "$OUTPUT_FILE" 'fallos-recientes'
    HARNESS_PROFILE=full team model d implementer claude
    assert_contains "$OUTPUT_FILE" 'big'
  fi
  n="$(wc -l <"$ledger")"
  [ "$1" = E4-history ] || [ "$n" -eq 2 ] || fail 'se esperaban dos rondas'
  [ "$(find .agent-team/usage -name outcome.tsv | wc -l)" -eq "$n" ] || fail 'faltan resultados'
  while read -r rid _ _ role _; do
    result=".agent-team/usage/$rid/outcome.tsv"
    [ "$(wc -l <"$result")" -eq 1 ] || fail 'resultado duplicado'
    if [ "$role" = reviewer ]; then grep -q '^ok' "$result" || fail 'revisor penalizado'; fi
  done <"$ledger"
  [ ! -d "$TMP_COPIES/a" ] || fail 'Python retuvo la copia' ;;
esac
