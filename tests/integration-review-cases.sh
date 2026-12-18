#!/usr/bin/env bash
# Usa los agentes simulados, el estado y el proyecto de revision-cases.sh.
: "${state:?}" "${ledger:?}"
case "$1" in
F01*)
  unset HARNESS_PROFILE
  case "$1" in
    F01-lite) echo HARNESS_PROFILE=lite >>init.config.sh ;;
    F01-full) echo HARNESS_PROFILE=full >>init.config.sh ;;
    F01-critical) echo 'CRITICAL_PATHS="src/a"' >>init.config.sh ;;
    F01-sub)
      fake_subscriptions
      team quota claude included 15 || fail 'cuota simulada de Claude'
      team quota codex included 15 || fail 'cuota simulada de Codex' ;;
  esac
  git add -A && git commit -qm equipo
  case "$1" in
    F01-full) HARNESS_PROFILE=lite team start a claude || fail "arranque de $1" ;;
    F01-critical) team start a claude || fail "arranque de $1" ;;
    *) HARNESS_PROFILE=full team start a claude || fail "arranque de $1" ;;
  esac
  if [ "$1" != F01-sub ]; then
    if team review a claude; then fail 'autorrevisión con Full'; fi
    assert_contains "$OUTPUT_FILE" 'perfil full'
  fi
  team review a codex || fail 'revisión independiente'
  team integrate a || fail 'debía solicitar corrección'
  [ ! -f src-a.txt ] || fail 'integrada sin build'
  assert_contains "$TMP_COPIES/a/.agent-team/init.log" 'perfil full lo exige'
  assert_contains "$state" 'profile=full'
  [ "$(grep -c -- '--env HARNESS_PROFILE=full' "$FAKE/log")" = 3 ] || fail 'perfil de trabajador perdido'
  if [ "$1" = F01-sub ]; then assert_contains "$OUTPUT_FILE" ', full,'; fi ;;
F02*)
  if [ "$1" = F02-cost ]; then
    printf '\nTEAM_COST_BUDGET_MICRO_USD=100\nROUND_COST_RESERVE_MICRO_USD=50\n' >>init.config.sh
    budget 0
  else budget 100; fi
  team start a claude || fail "arranque de $1"
  touch "$FAKE/deny-tab"
  if team review a codex; then fail 'pestaña denegada'; fi
  rm "$FAKE/deny-tab"
  cp "$ledger" "$TMP_DIR/ledger"
  usage=".agent-team/usage/$(head -1 "$ledger" | cut -f1)/usage.tsv"
  printf '70\t20\t90\n' >"$usage"
  if team review a codex; then fail 'reintento sin margen'; fi
  assert_contains "$OUTPUT_FILE" 'Presupuesto de'
  [ "$(wc -l <"$FAKE/turnos")" -eq 1 ] || fail 'envío sin margen'
  printf '30\t20\t50\n' >"$usage"
  team review a codex || fail 'no reanudó con saldo exacto'
  counts 2 0
  cmp "$ledger" "$TMP_DIR/ledger" ;;
F03)
  # Simula una actualización que dejó en el manifiesto módulos ignorados y
  # ausentes del primer commit, y un módulo borrado de forma intencionada.
  mkdir "$TMP_DIR/python"
  cd "$TMP_DIR/python" || exit 1
  git init -q
  echo 'lib/' >.gitignore
  bash "$ROOT_DIR/apply-template.sh" . demo >"$OUTPUT_FILE"
  assert_contains "$OUTPUT_FILE" 'lib/harness/reports.py'
  assert_contains "$OUTPUT_FILE" '.gitignore:1:lib/'
  mkdir -p lib/ajeno
  touch lib/ajeno/datos lib/harness/privado.py
  git add -A
  git commit -qm instalado
  for module in "$ROOT_DIR"/template/lib/harness/*.py; do
    git ls-files --error-unmatch "lib/harness/${module##*/}" >/dev/null || fail 'módulo ignorado'
  done
  [ "$(git ls-files lib | wc -l)" -eq "$(find "$ROOT_DIR/template/lib/harness" -name '*.py' | wc -l)" ] || fail 'se incluyó código ajeno'
  git worktree add -qd "$TMP_DIR/nueva"
  (
    cd "$TMP_DIR/nueva" || exit 1
    printf '<testsuite><testcase name="x"/></testsuite>\n' >result.xml
    [ "$(bash scripts/validate-test-report junit result.xml)" = 1 ]
    HOME="$TMP_DIR" bash scripts/agent-team quota >/dev/null
    bash scripts/agent-team resources >/dev/null
  )
  echo lib/ >.gitignore
  git add .gitignore
  git rm -q lib/harness/limits.py
  git commit -qm borrado
  bash "$ROOT_DIR/apply-template.sh" --upgrade . >"$OUTPUT_FILE"
  [ ! -e lib/harness/limits.py ] || fail 'resucitó un borrado voluntario'
  mkdir "$TMP_DIR/vieja"
  cd "$TMP_DIR/vieja" || exit 1
  git init -q
  echo 'lib/' >.gitignore
  cp -R "$APP/.claude" .
  cp "$APP/init.config.sh" .
  git add -A && git commit -qm legado
  bash "$ROOT_DIR/apply-template.sh" --upgrade --dry-run . >"$OUTPUT_FILE"
  assert_contains "$OUTPUT_FILE" '.gitignore:1:lib/'
  assert_contains "$OUTPUT_FILE" "!/lib/"
  [ -z "$(git status --porcelain)" ] || fail 'la vista previa escribió'
  bash "$ROOT_DIR/apply-template.sh" --upgrade . >"$OUTPUT_FILE"
  git add -A && git commit -qm recuperado
  [ "$(git ls-files lib | wc -l)" -eq "$(find "$ROOT_DIR/template/lib/harness" -name '*.py' | wc -l)" ] || fail 'faltan módulos en la actualización'
  bash "$ROOT_DIR/apply-template.sh" --upgrade . >"$OUTPUT_FILE"
  git diff --exit-code -- .gitignore ;;
F04)
  (
    source scripts/team-control
    max_parallel() { echo 3; }
    cpu_count() { echo 1; }
    config_value() { if [ "$1" = TEAM_RAM_PER_AGENT_MIB ]; then echo 512; else echo 0; fi; }
    free_ram_mib() { echo "$RAM"; }
    export AGENT_TEAM_MIN_FREE_RAM_MIB=1024 SPEND_POLICY=external
    for pair in 1200:0 1536:1 2048:2; do
      RAM="${pair%:*}"
      [ "$(admission_limit)" = "${pair#*:}" ] || fail "límite incorrecto con $RAM MiB"
    done
  )
  echo 'TEAM_RAM_PER_AGENT_MIB=99999999' >>init.config.sh
  budget 100
  team resources
  assert_contains "$OUTPUT_FILE" 'Admisiones en pausa'
  assert_contains "$OUTPUT_FILE" TEAM_RAM_PER_AGENT_MIB
  if team start a; then fail 'arranque sin reserva de RAM'; fi
  rc=0
  team run || rc=$?
  [ "$rc" = 3 ] && [ ! -e "$TMP_COPIES/a" ] && [ ! -e "$ledger" ] && [ ! -e "$FAKE/turnos" ] || fail 'admisión sin RAM'
  echo TEAM_RAM_PER_AGENT_MIB=1 >>init.config.sh
  team start a claude || fail 'no recuperó la plaza' ;;
F05)
  for name in api api/v1; do
    for result in skip pass; do
      cat >report <<JSON
{"Action":"start","Package":"demo"}
{"Action":"run","Package":"demo","Test":"TestA"}
{"Action":"run","Package":"demo","Test":"TestA/$name"}
{"Action":"$result","Package":"demo","Test":"TestA/$name"}
{"Action":"pass","Package":"demo","Test":"TestA"}
{"Action":"pass","Package":"demo"}
JSON
      if count="$(bash scripts/validate-test-report go-json report 2>/dev/null)"; then
        [ "$result" = pass ] && [ "$count" = 1 ] || fail "Go $name $result contó $count"
      else [ "$result" = skip ] || fail 'hoja aprobada no acreditada'; fi
    done
  done
  if command -v go >/dev/null && version="$(go version </dev/null 2>/dev/null)" &&
     [[ "$version" == "go version go"[0-9]* || "$version" == "go version devel "* ]]; then
    cat >demo_test.go <<'GO'
package demo
import ("testing"; "os")
func TestA(t *testing.T) {
    t.Run("api/v1", func(t *testing.T) {
        if os.Getenv("OMIT") == "1" { t.Skip("omitido") }
    })
}
GO
    OMIT=1 go test -json demo_test.go >report
    if bash scripts/validate-test-report go-json report; then fail 'Go real sin aprobados'; fi
    OMIT=0 go test -json demo_test.go >report
    [ "$(bash scripts/validate-test-report go-json report)" = 1 ]
  elif [ "${HARNESS_REQUIRE_GO:-0}" = 1 ]; then
    fail 'F05 requiere la herramienta Go. Comprueba go version y PATH'
  else
    echo 'SKIP: Go ausente o ejecutable homónimo. Se validó el JSON de ejemplo.'
  fi ;;
F06)
  export HARNESS_TEST_REPORT="$TMP_DIR/report"
  mkdir -p tests
  echo 'x = 1' >mimodulo.py
  cat >tests/test_demo.py <<'PY'
import unittest
import mimodulo
class Demo(unittest.TestCase):
    def test_ok(self): self.assertEqual(mimodulo.x, 1)
class Otra(unittest.TestCase):
    @classmethod
    def setUpClass(cls): raise unittest.SkipTest("clase omitida")
    def test_nunca(self): self.fail()
PY
  cat >tests/test_otro.py <<'PYTEST'
import unittest
def setUpModule(): raise unittest.SkipTest("módulo omitido")
class Omitida(unittest.TestCase):
    def test_nunca(self): self.fail()
PYTEST
  touch tests/__init__.py
  python3 -I lib/harness/unittest_tap.py discover -s tests -t . 2>"$OUTPUT_FILE" || fail 'omisión de clase'
  [ "$(bash scripts/validate-test-report tap "$HARNESS_TEST_REPORT")" = 1 ]
  assert_contains "$OUTPUT_FILE" 'clase omitida'
  assert_contains "$OUTPUT_FILE" 'módulo omitido'
  rm "$HARNESS_TEST_REPORT" tests/__init__.py
  python3 -I lib/harness/unittest_tap.py --project-root discover -s tests
  [ "$(bash scripts/validate-test-report tap "$HARNESS_TEST_REPORT")" = 1 ]
  rm "$HARNESS_TEST_REPORT" tests/test_demo.py
  if python3 -I lib/harness/unittest_tap.py discover -s tests; then fail 'cero aprobados'; fi ;;
F07)
  fake_subscriptions
  budget 150
  team quota claude included 15
  team quota codex included 15
  echo trabaja >"$FAKE/plan/a-implementer"
  team start a claude || fail "arranque de $1"
  cp .agent-team/session-id "$TMP_DIR/generation"
  touch "$FAKE/no-reply" "$FAKE/corte"
  if team run; then fail 'reinicio tras un corte de comunicación'; fi
  counts 1 0
  cmp .agent-team/session-id "$TMP_DIR/generation"
  [ "$(cat "$FAKE/pane/p1")" = working ] && [ ! -e .agent-team/launch-a ] || fail 'se reemplazó el panel activo'
  if team run; then fail 'reinicio sin confirmar la pérdida de sesión'; fi
  counts 1 0
  touch "$FAKE/sin-lista"
  if team run; then fail 'reinicio con el espacio anterior activo'; fi
  counts 1 0
  cmp .agent-team/session-id "$TMP_DIR/generation"
  rm "$FAKE/sin-lista"
  [ "$(grep -c ' server$' "$FAKE/log")" -eq 1 ] || fail 'se duplicó el servidor'
  cp .agent-team/server-pid "$TMP_DIR/pid"
  printf '%s %s\n' "$(cat .agent-team/session-id)" "$$" >.agent-team/server-pid
  rm "$FAKE/running"
  if team run; then fail 'servidor aún vivo'; fi
  counts 1 0
  cmp .agent-team/session-id "$TMP_DIR/generation"
  cp "$TMP_DIR/pid" .agent-team/server-pid
  rm "$FAKE/no-reply" "$FAKE/pane/p1" "$FAKE/ws/w1"
  touch "$TMP_COPIES/a/pendiente"
  if team run; then fail 'reinicio con cambios sin guardar'; fi
  assert_contains "$OUTPUT_FILE" 'otro cliente para la revisión'
  counts 1 0
  rm "$TMP_COPIES/a/pendiente"
  team quota claude exhausted
  if team run; then fail 'reinicio sin autorización'; fi
  counts 1 0
  team quota claude included 15
  team run || fail 'perdió el único implementador elegible'
  [ "$(grep -cx 'a implementer claude' "$FAKE/turnos")" = 2 ] && [ -f src-a.txt ] || fail 'reinicio equivocado'
  assert_contains "$FAKE/turnos" 'a reviewer codex'
  [ "$(wc -l <"$ledger")" -eq 3 ] || fail 'reservas inesperadas' ;;
F08)
  features '[{"id":1,"name":"a","status":"spec_ready"},{"id":2,"name":"s1","status":"pending"}]'
  budget 100
  rc=0
  AGENT_TEAM_MIN_FREE_MIB=999999999 team run || rc=$?
  [ "$rc" = 3 ] || fail "run sin disco devolvió $rc"
  assert_contains "$OUTPUT_FILE" 'a espera: sin espacio'
  assert_contains "$OUTPUT_FILE" 's1 espera: sin spec aprobada'
  [ ! -e "$TMP_COPIES/a" ] && [ ! -e "$ledger" ] && [ ! -e "$FAKE/turnos" ] || fail 'admisión sin disco' ;;
esac
