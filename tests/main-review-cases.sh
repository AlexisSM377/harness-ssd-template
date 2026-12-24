#!/usr/bin/env bash
# Cargado por revision-cases.sh en el entorno aislado de agent-team-test.sh.
: "${state:?}" "${ledger:?}"
two_tasks() {
  features '[{"id":1,"name":"a","status":"spec_ready","files_affected":["src/a"]},{"id":2,"name":"b","status":"spec_ready","files_affected":["src/b"]}]'
  printf 'trabaja\ntrabaja\n' >"$FAKE/plan/a-implementer"
  echo trabaja >"$FAKE/plan/b-implementer"
  budget 200
  team start a claude || fail 'inicio A'
}
case "$1" in
M01)
  two_tasks
  team start b codex || fail 'inicio B'
  team stop a || fail 'pausa A'
  if AGENT_TEAM_CPUS=1 team start a claude; then fail 'A sobrepasó la plaza que ocupa B'; fi
  counts 2 0
  assert_contains "$state" 'stopped=1'
  AGENT_TEAM_CPUS=1 team resources
  assert_contains "$OUTPUT_FILE" 'ocupadas 1 · libres 0'
  assert_contains "$OUTPUT_FILE" 'Admisiones en pausa'
  # Un corte durante una reanudación deja stopped=1 hasta confirmar el panel.
  cp "$state" .agent-team/launch-a
  cp .agent-team/state/b .agent-team/launch-b
  AGENT_TEAM_CPUS=2 team resources
  assert_contains "$OUTPUT_FILE" 'ocupadas 2 · libres 0'
  rm .agent-team/launch-a .agent-team/launch-b
  # Inyectar la lectura de RAM solo en el simulador.
  sed '/^cmd_start() {/i\
free_ram_mib() { echo 1200; }
' scripts/team-delivery >"$TMP_DIR/coordinator"
  cp "$TMP_DIR/coordinator" scripts/team-delivery
  echo TEAM_RAM_PER_AGENT_MIB=1000 >>init.config.sh
  if team start a claude; then fail 'A excedió la reserva de memoria'; fi
  counts 2 0
  [ "$(cat "$FAKE/pane/p2")" = working ] || fail 'se interrumpió B'
  echo TEAM_RAM_PER_AGENT_MIB=600 >>init.config.sh
  team start a claude || fail 'no retomó A con dos plazas'
  counts 3 0
  [ "$(grep -cx 'a implementer claude' "$FAKE/turnos")" = 2 ] || fail 'reinicio duplicado' ;;
M02-legacy)
  # E3 y E5. Cuando hay historial, usar el instalador auténtico. En el
  # checkout superficial de CI reproducir el bloque exacto de f4c60ac.
  mkdir "$TMP_DIR/origen"
  cd "$TMP_DIR/origen" || exit 1
  git init -q
  touch .gitignore
  echo lib/ >>.git/info/exclude
  old=f4c60ac38f3495afdb97171820e687d53d6af56e
  if git -C "$ROOT_DIR" cat-file -e "$old^{commit}" 2>/dev/null; then
    mkdir "$TMP_DIR/old"
    git -C "$ROOT_DIR" archive "$old" | tar -x -C "$TMP_DIR/old"
    bash "$TMP_DIR/old/apply-template.sh" . demo >"$OUTPUT_FILE"
  else
    bash "$ROOT_DIR/apply-template.sh" . demo >"$OUTPUT_FILE"
    {
      printf '\n# Harness SDD: solo los módulos distribuidos\n!/lib/\n/lib/*\n!/lib/harness/\n/lib/harness/*\n'
      for name in artifacts limits providers reports routing statements subscriptions unittest_tap; do
        echo "!/lib/harness/$name.py"
      done
    } >.gitignore
    sed '/TEAM_WORKTREE_LIMIT_MIB=/d; /TEAM_OUTPUT_LIMIT_MIB=/d; /TEAM_ADAPTIVE_ROUTING=/d' init.config.sh >"$TMP_DIR/cfg"
    cp "$TMP_DIR/cfg" init.config.sh
    git add -f lib/harness/*.py
  fi
  echo 'export MIN_FREE_RAM_MIB=1357' >>init.config.sh
  printf '\n/lib/privado/\n' >>.gitignore
  git add -A && git commit -qm anterior
  git clone -q --no-local . "$TMP_DIR/clon"
  cd "$TMP_DIR/clon" || exit 1
  mkdir -p lib/app
  touch lib/app/nuevo.py
  git check-ignore -q lib/app/nuevo.py || fail 'falta la regla heredada'
  upgrade() { bash "$ROOT_DIR/apply-template.sh" --upgrade "$@" . >"$OUTPUT_FILE" 2>&1; }
  upgrade --dry-run
  assert_contains "$OUTPUT_FILE" '--repair-gitignore'
  assert_contains "$OUTPUT_FILE" '-/lib/*'
  for option in TEAM_WORKTREE_LIMIT_MIB TEAM_OUTPUT_LIMIT_MIB TEAM_ADAPTIVE_ROUTING; do
    assert_contains "$OUTPUT_FILE" "$option"
  done
  upgrade --dry-run --repair-gitignore --strict
  git diff --exit-code || fail 'escritura en simulación'
  cp .git/index "$TMP_DIR/index"
  for mode in --dry-run ''; do
    rc=0
    upgrade --strict ${mode:+"$mode"} || rc=$?
    [ "$rc" = 1 ] || fail 'bloque heredado sin resolver'
    assert_contains "$OUTPUT_FILE" 'bloque antiguo /lib/*'
    cmp .git/index "$TMP_DIR/index" || fail 'cambió el índice'
  done
  git diff --exit-code || fail 'falló la reversión'
  cp .gitignore "$TMP_DIR/ignore"
  sed 's|!/lib/harness/limits.py|!/lib/harness/personal.py|' "$TMP_DIR/ignore" >.gitignore
  cp .gitignore "$TMP_DIR/edited"
  if upgrade --repair-gitignore; then fail 'aceptó bloque editado'; fi
  cmp .gitignore "$TMP_DIR/edited"
  cp "$TMP_DIR/ignore" .gitignore
  upgrade --repair-gitignore --strict
  cp init.config.sh "$TMP_DIR/once"
  upgrade --repair-gitignore --strict
  cmp init.config.sh "$TMP_DIR/once"
  for option in TEAM_WORKTREE_LIMIT_MIB TEAM_OUTPUT_LIMIT_MIB TEAM_ADAPTIVE_ROUTING; do
    [ "$(grep -c "^# $option=" init.config.sh)" -eq 1 ] || fail "$option duplicada o ausente"
  done
  assert_contains init.config.sh 'export MIN_FREE_RAM_MIB=1357'
  git add -A
  git ls-files --error-unmatch lib/app/nuevo.py >/dev/null
  git check-ignore -q lib/privado/key || fail 'se perdió una regla propia'
  for file in "$ROOT_DIR"/template/lib/harness/*.py; do
    git ls-files --error-unmatch "lib/harness/${file##*/}" >/dev/null
  done
  # El bloque antiguo también bloquea cuando ya se versionaron los diez módulos.
  cp "$TMP_DIR/ignore" .gitignore
  cp .git/index "$TMP_DIR/index"
  for mode in --dry-run ''; do
    rc=0
    upgrade --strict ${mode:+"$mode"} || rc=$?
    [ "$rc" = 1 ] || fail 'ocultó el bloque antiguo con todos los módulos en el índice'
    assert_contains "$OUTPUT_FILE" 'bloque antiguo /lib/*'
    cmp .git/index "$TMP_DIR/index" && cmp .gitignore "$TMP_DIR/ignore" || fail 'se alteró el proyecto'
  done
  upgrade --dry-run --repair-gitignore --strict
  upgrade --repair-gitignore --strict
  { echo lib/; cat "$TMP_DIR/ignore"; } >.gitignore
  upgrade --repair-gitignore --strict
  git check-ignore -q --no-index lib/app/nuevo.py || fail 'se perdió lib/ del proyecto'
  # La generación posterior también incluía dashboard y supervisor.
  awk '{print}
       $0=="!/lib/harness/artifacts.py" {print "!/lib/harness/dashboard.py"}
       $0=="!/lib/harness/subscriptions.py" {print "!/lib/harness/supervisor.py"}' "$TMP_DIR/ignore" >"$TMP_DIR/ten"
  { echo lib/; cat "$TMP_DIR/ten"; } >.gitignore
  cp .gitignore "$TMP_DIR/intentional"
  upgrade --repair-gitignore --strict
  cmp .gitignore "$TMP_DIR/intentional" ;;
M02|M02-clone)
  mkdir "$TMP_DIR/origen"
  cd "$TMP_DIR/origen" || exit 1
  git init -q
  touch .gitignore
  echo lib/ >>.git/info/exclude
  bash "$ROOT_DIR/apply-template.sh" . demo >"$OUTPUT_FILE"
  if [ "$1" = M02 ]; then
    [ ! -s .gitignore ] || fail 'exclusión privada publicada'
    assert_contains "$OUTPUT_FILE" 'git add -f -- lib/harness/reports.py'
    echo lib/ >"$TMP_DIR/global"
    git config core.excludesFile "$TMP_DIR/global"
    : >.git/info/exclude
    bash "$ROOT_DIR/apply-template.sh" --upgrade . >"$OUTPUT_FILE"
    refute_contains .gitignore '/lib/'
    assert_contains "$OUTPUT_FILE" 'git add -f -- lib/harness/reports.py'
    for file in "$ROOT_DIR"/template/lib/harness/*.py; do git add -f -- "lib/harness/${file##*/}"; done
  else
    # Estado legado: solo viaja el manifiesto. La regla es local al origen.
    : >.gitignore
  fi
  git add -A && git commit -qm plantilla
  git clone -q --no-local . "$TMP_DIR/clon"
  cd "$TMP_DIR/clon" || exit 1
  if [ "$1" = M02-clone ]; then
    [ ! -e lib/harness/reports.py ] || fail 'el clon debía estar incompleto'
    bash "$ROOT_DIR/apply-template.sh" --upgrade . >"$OUTPUT_FILE"
    assert_contains "$OUTPUT_FILE" 'instalación incompleta'
    assert_contains "$OUTPUT_FILE" '--repair-modules'
    bash "$ROOT_DIR/apply-template.sh" --upgrade --repair-modules --dry-run . >"$OUTPUT_FILE"
    [ ! -e lib/harness/reports.py ] || fail 'la vista previa escribió'
    bash "$ROOT_DIR/apply-template.sh" --upgrade --repair-modules . >"$OUTPUT_FILE"
    git add -A && git commit -qm reparado
  fi
  mkdir -p lib/app
  touch lib/app/nuevo.py
  git add -A
  git ls-files --error-unmatch lib/app/nuevo.py >/dev/null || fail 'se ocultó código ajeno'
  git worktree add -qd "$TMP_DIR/copia"
  cd "$TMP_DIR/copia" || exit 1
  [ "$(git ls-files lib/harness | wc -l)" -eq "$(find "$ROOT_DIR/template/lib/harness" -name '*.py' | wc -l)" ] || fail 'faltan módulos en Git'
  echo '<testsuite><testcase name="x"/></testsuite>' >result.xml
  [ "$(bash scripts/validate-test-report junit result.xml)" = 1 ]
  git rm -q lib/harness/reports.py && git commit -qm eliminado
  bash "$ROOT_DIR/apply-template.sh" --upgrade --repair-modules . >"$OUTPUT_FILE"
  [ ! -e lib/harness/reports.py ] || fail 'se restauró una eliminación versionada' ;;
M03)
  two_tasks
  rm "$FAKE/running" "$FAKE/pane/p1" "$FAKE/ws/w1" "$FAKE/ws-count" "$FAKE/pane-count"
  team start b codex || fail 'inicio B en otra generación'
  [ "$(cat "$FAKE/ws/w1")" = "$TMP_COPIES/b" ] || fail 'no se reutilizó w1'
  : >"$FAKE/log"
  team stop a || fail 'no se registró la pausa local'
  [ -e "$FAKE/ws/w1" ] || fail 'stop A cerró B'
  assert_contains "$OUTPUT_FILE" 'otra sesión'
  refute_contains "$FAKE/log" 'workspace close w1'
  team start a claude || fail 'no abrió otro espacio'
  [ "$(cat "$FAKE/ws/w2")" = "$TMP_COPIES/a" ] || fail 'reutilizó el espacio de B'
  refute_contains "$FAKE/log" 'tab close t-p1'
  echo "$TMP_COPIES/b" >"$FAKE/ws/w2"
  if team stop a; then fail 'aceptó un espacio de otra ruta'; fi
  refute_contains "$FAKE/log" 'workspace close w2'
  # Un retiro pendiente anterior tampoco puede cerrar un espacio reutilizado.
  git merge -q --ff-only equipo/a
  mkdir -p .agent-team/cleanup
  sed 's/^generation=.*/generation=anterior/' "$state" >.agent-team/cleanup/a
  rm "$state"
  echo idle >"$FAKE/pane/p2"
  : >"$FAKE/log"
  if team cleanup; then fail 'retiró una copia de otra sesión'; fi
  touch .agent-team/closed-a
  if team cleanup; then fail 'retiró una copia ya cerrada de otra sesión'; fi
  refute_contains "$FAKE/log" 'agent get p2'
  refute_contains "$FAKE/log" 'workspace close w2'
  [ -d "$TMP_COPIES/a" ] || fail 'borró A sin confirmar la sesión' ;;
M04)
  fake_subscriptions
  # Revisión Full con controles del simulador y prueba nativa de Python.
  mkdir cases
  cat >cases/test_delivery.py <<'PYTEST'
import unittest
from pathlib import Path
class Delivery(unittest.TestCase):
    def test_output(self): self.assertTrue(Path('src-a.txt').is_file())
PYTEST
  cat >>init.config.sh <<'CONFIG'
HARNESS_PROFILE=full
BUILD_CMD=true
TEST_CMD='python3 -I lib/harness/unittest_tap.py discover -s cases'
LINT_CMD=true
TYPECHECK_CMD=true
FORMAT_CMD=true
AUDIT_CMD=true
CONFIG
  budget 150
  team quota claude included 15
  team quota codex included 15
  team start a claude || fail 'implementación'
  echo trabaja >"$FAKE/plan/a-reviewer"
  team review a codex || fail 'primera revisión'
  rm "$FAKE/running" "$FAKE/pane/p2" "$FAKE/ws/w1"
  team quota codex exhausted
  if team run; then fail 'reinició sin cuota'; fi
  counts 2 0
  team quota codex included 15
  echo TEAM_TOKEN_BUDGET=100 >>init.config.sh
  if team run; then fail 'reinició sin margen'; fi
  counts 2 0
  git restore init.config.sh
  team run || fail 'no recuperó al revisor independiente'
  [ -f src-a.txt ] && [ "$(wc -l <"$ledger")" -eq 3 ] || fail 'entrega o reservas'
  [ "$(grep -cx 'a reviewer codex' "$FAKE/turnos")" = 2 ] || fail 'revisor equivocado'
  refute_contains "$FAKE/turnos" 'a reviewer claude' ;;
M05)
  export HARNESS_TEST_REPORT="$TMP_DIR/result.tap"
  cat >test_demo.py <<'PY'
import unittest
class Demo(unittest.TestCase):
    def test_ok(self): self.assertTrue(True)
    def test_metodo(self): self.skipTest('sin red')
    def test_opcional(self):
        with self.subTest(db="externa"): self.skipTest("sin DB")
PY
  run_tap() { python3 -I lib/harness/unittest_tap.py discover -s . 2>"$OUTPUT_FILE"; }
  run_tap || fail 'subcaso omitido con otro método aprobado'
  assert_contains "$OUTPUT_FILE" 'sin DB'
  [ "$(bash scripts/validate-test-report tap "$HARNESS_TEST_REPORT")" = 1 ]
  rm "$HARNESS_TEST_REPORT"
  cat >>test_demo.py <<'PY'
    def test_mixto(self):
        for n in range(3):
            with self.subTest(n=n):
                if n == 1: self.skipTest('opcional')
                self.assertGreaterEqual(n, 0)
PY
  run_tap || fail 'método mixto'
  [ "$(bash scripts/validate-test-report tap "$HARNESS_TEST_REPORT")" = 2 ]
  rm "$HARNESS_TEST_REPORT"
  echo '    def test_error(self): self.fail()' >>test_demo.py
  if run_tap; then fail 'aserción fallida'; fi
  sed '/def test_ok/d; /def test_mixto/,$d' test_demo.py >"$TMP_DIR/solo"
  cp "$TMP_DIR/solo" test_demo.py
  if run_tap; then fail 'solo omisiones'; fi
  [ ! -e "$HARNESS_TEST_REPORT" ] || fail 'informe inválido' ;;
M06)
  # D. El proyecto ya tenía /lib/* antes de instalar 8dafd71: el bloque solo
  # abría lib/harness/. Sin historial se reproduce el bloque exacto.
  mkdir "$TMP_DIR/origen"
  cd "$TMP_DIR/origen" || exit 1
  git init -q
  printf '/lib/*\n' >.gitignore
  old=8dafd710b5e52faecf1aadf22d92944624227241
  if git -C "$ROOT_DIR" cat-file -e "$old^{commit}" 2>/dev/null; then
    mkdir "$TMP_DIR/old"
    git -C "$ROOT_DIR" archive "$old" | tar -x -C "$TMP_DIR/old"
    bash "$TMP_DIR/old/apply-template.sh" . demo >"$OUTPUT_FILE"
  else
    bash "$ROOT_DIR/apply-template.sh" . demo >"$OUTPUT_FILE"
    {
      printf '/lib/*\n\n# Harness SDD: solo los módulos distribuidos\n!/lib/harness/\n/lib/harness/*\n'
      for name in artifacts dashboard limits providers reports routing statements subscriptions supervisor unittest_tap; do
        echo "!/lib/harness/$name.py"
      done
    } >.gitignore
  fi
  git add -A && git commit -qm anterior
  git clone -q --no-local . "$TMP_DIR/clon"
  cd "$TMP_DIR/clon" || exit 1
  [ "$(git ls-files lib/harness | wc -l | tr -d ' ')" = 10 ] || fail 'el clon debía tener diez módulos'
  mkdir -p lib/app
  touch lib/app/nuevo.py
  upgrade() { bash "$ROOT_DIR/apply-template.sh" --upgrade "$@" . >"$OUTPUT_FILE" 2>&1; }
  for round in 1 2; do
    upgrade --strict --dry-run || fail "vista previa estricta $round"
    assert_contains "$OUTPUT_FILE" 'solo abre lib/harness/'
    refute_contains "$OUTPUT_FILE" 'Revisión manual'
    [ -z "$(git status --porcelain)" ] || fail 'escritura en simulación'
    upgrade --strict || fail "actualización estricta $round"
    refute_contains "$OUTPUT_FILE" 'Revisión manual'
    git add -A
    git diff --cached --quiet || git commit -qm "actualización $round"
  done
  git check-ignore -q lib/app/nuevo.py || fail 'se perdió la exclusión del proyecto'
  for file in "$ROOT_DIR"/template/lib/harness/*.py; do
    git ls-files --error-unmatch "lib/harness/${file##*/}" >/dev/null || fail "falta ${file##*/} en Git"
  done
  # La misma regla detrás del encabezado vuelve a ocultar lib/harness/.
  echo '/lib/*' >>.gitignore
  if upgrade --strict --dry-run; then fail 'aceptó /lib/* detrás del bloque'; fi
  assert_contains "$OUTPUT_FILE" 'Revisión manual'
  git checkout -q -- .gitignore ;;
M07)
  # E. f4c60ac sobre un proyecto con lib/ en el .gitignore compartido. La
  # vista previa estricta debe evaluar las mismas reglas finales que la
  # actualización. Sin historial se reproduce el bloque de ocho módulos.
  mkdir "$TMP_DIR/origen"
  cd "$TMP_DIR/origen" || exit 1
  git init -q
  printf 'lib/\n' >.gitignore
  old=f4c60ac38f3495afdb97171820e687d53d6af56e
  if git -C "$ROOT_DIR" cat-file -e "$old^{commit}" 2>/dev/null; then
    mkdir "$TMP_DIR/old"
    git -C "$ROOT_DIR" archive "$old" | tar -x -C "$TMP_DIR/old"
    bash "$TMP_DIR/old/apply-template.sh" . demo >"$OUTPUT_FILE"
  else
    bash "$ROOT_DIR/apply-template.sh" . demo >"$OUTPUT_FILE"
    {
      printf 'lib/\n\n# Harness SDD: solo los módulos distribuidos\n!/lib/\n/lib/*\n!/lib/harness/\n/lib/harness/*\n'
      for name in artifacts limits providers reports routing statements subscriptions unittest_tap; do
        echo "!/lib/harness/$name.py"
      done
    } >.gitignore
    # f4c60ac no distribuía estos dos módulos.
    rm lib/harness/dashboard.py lib/harness/supervisor.py
    grep -v -e '^lib/harness/dashboard\.py' -e '^lib/harness/supervisor\.py' .claude/harness-manifest.tsv >"$TMP_DIR/manifest"
    cp "$TMP_DIR/manifest" .claude/harness-manifest.tsv
  fi
  git add -A && git commit -qm anterior
  git clone -q --no-local . "$TMP_DIR/clon"
  cd "$TMP_DIR/clon" || exit 1
  git ls-files lib/harness >"$TMP_DIR/before"
  [ "$(wc -l <"$TMP_DIR/before" | tr -d ' ')" = 8 ] || fail 'el clon debía tener ocho módulos'
  upgrade() { bash "$ROOT_DIR/apply-template.sh" --upgrade --repair-gitignore --strict "$@" . >"$OUTPUT_FILE" 2>&1; }
  # Una exclusión que persiste tras las reglas finales hace fallar las dos modalidades.
  cp -R "$TMP_DIR/clon" "$TMP_DIR/interna"
  (
    cd "$TMP_DIR/interna" || exit 1
    printf 'harness/dashboard.py\n' >lib/.gitignore
    for mode in --dry-run ''; do
      if upgrade ${mode:+"$mode"}; then fail "${mode:-la actualización} ocultó la exclusión"; fi
      assert_contains "$OUTPUT_FILE" 'No se pudo confirmar la inclusión de lib/harness/dashboard.py'
    done
  )
  cp .gitignore "$TMP_DIR/ignore"
  cp .git/index "$TMP_DIR/index"
  upgrade --dry-run || fail 'la vista previa estricta no coincidió con la actualización'
  cp "$OUTPUT_FILE" "$TMP_DIR/preview"
  cmp .gitignore "$TMP_DIR/ignore" && cmp .git/index "$TMP_DIR/index" || fail 'la vista previa escribió'
  [ -z "$(git status --porcelain)" ] || fail 'la vista previa cambió la copia'
  upgrade || fail 'actualización estricta'
  git add -A
  git ls-files lib/harness >"$TMP_DIR/after"
  [ "$(wc -l <"$TMP_DIR/after" | tr -d ' ')" = "$(find "$ROOT_DIR/template/lib/harness" -name '*.py' | wc -l | tr -d ' ')" ] ||
    fail 'faltan módulos en Git'
  # La vista previa anunció exactamente los módulos que pasaron a versionarse.
  while IFS= read -r rel; do
    grep -Fxq -- "!/$rel" "$TMP_DIR/preview" || fail "la vista previa omitió $rel"
  done < <(LC_ALL=C comm -13 "$TMP_DIR/before" "$TMP_DIR/after")
  mkdir -p lib/app
  touch lib/app/nuevo.py
  git check-ignore -q lib/app/nuevo.py || fail 'se perdió lib/ del proyecto' ;;
M09-propuesta)
  # Sin historial de la plantilla: forzar una edición local y una nueva propuesta.
  mkdir -p "$TMP_DIR/dist"
  cp -R "$ROOT_DIR/template" "$ROOT_DIR/apply-template.sh" "$TMP_DIR/dist/"
  module=lib/harness/reports.py
  echo '# edición local' >>"$module"
  echo '# nueva versión' >>"$TMP_DIR/dist/template/$module"
  echo '# anterior' >"$module.harness-new"
  git add -A && git commit -qm pendiente
  cp .git/index "$TMP_DIR/index"
  cp -R . "$TMP_DIR/snapshot"
  for mode in --dry-run ''; do
    rc=0
    bash "$TMP_DIR/dist/apply-template.sh" --upgrade --strict ${mode:+"$mode"} . >"$OUTPUT_FILE" 2>&1 || rc=$?
    [ "$rc" = 1 ] || fail 'ocultó la propuesta pendiente'
    assert_contains "$OUTPUT_FILE" "Se conserva $module.harness-new"
    if [ -n "$mode" ]; then diff -qr . "$TMP_DIR/snapshot" || fail 'simulación con escrituras'; fi
    cmp .git/index "$TMP_DIR/index" || fail 'cambió el índice'
  done
  rm "$module.harness-new"
  for mode in --dry-run ''; do
    bash "$TMP_DIR/dist/apply-template.sh" --upgrade --strict ${mode:+"$mode"} . >"$OUTPUT_FILE" 2>&1 || fail 'propuesta ya resuelta'
  done ;;
M08|M09)
  # Un monorepo conserva el prefijo del índice y las reglas de sus antecesores.
  repo="$TMP_DIR/monorepo"
  mkdir -p "$repo/apps/api"
  git init -q "$repo"
  cd "$repo/apps/api" || exit 1
  bash "$ROOT_DIR/apply-template.sh" . demo >"$OUTPUT_FILE"
  if [ "$1" = M08 ]; then
    module=lib/harness/dashboard.py
    rm "$module"
    grep -v '^lib/harness/dashboard\.py' .claude/harness-manifest.tsv >"$TMP_DIR/manifest"
    cp "$TMP_DIR/manifest" .claude/harness-manifest.tsv
    echo "/apps/api/$module" >"$repo/.git/info/exclude"
    # Un módulo ya versionado no debe verse afectado por la regla superior.
    echo '/api/lib/harness/limits.py' >../.gitignore
    git add -f lib/harness/limits.py
  else
    module=lib/harness/reports.py
    : >"$module"
  fi
  git add -A && git commit -qm anterior
  strict_pair() {
    local mode rc
    cp "$repo/.git/index" "$TMP_DIR/index"
    cp -R . "$TMP_DIR/snapshot"
    for mode in --dry-run ''; do
      rc=0
      bash "$ROOT_DIR/apply-template.sh" --upgrade --strict ${mode:+"$mode"} . >"$OUTPUT_FILE" 2>&1 || rc=$?
      [ "$rc" = "$1" ] || fail "strict $mode devolvió $rc en lugar de $1"
      if [ "$rc" = 1 ]; then assert_contains "$OUTPUT_FILE" "$module"; fi
      if [ -n "$mode" ]; then
        cmp "$repo/.git/index" "$TMP_DIR/index" && diff -qr . "$TMP_DIR/snapshot" || fail 'la vista previa escribió'
        rm -rf "$TMP_DIR/snapshot"
      fi
    done
  }
  strict_pair 1
  if [ "$1" = M08 ]; then
    : >"$repo/.git/info/exclude"
    echo "/api/$module" >>../.gitignore
    strict_pair 1
    echo '/api/lib/harness/limits.py' >../.gitignore
  else
    cp "$ROOT_DIR/template/$module" "$module"
  fi
  strict_pair 0 ;;
*) fail "caso desconocido $1" ;;
esac
