#!/usr/bin/env bash
: "${state:?}" "${ledger:?}"
case "$1" in
  *-sub)
    fake_subscriptions
    team quota claude included 15
    team quota codex included 15 ;;
esac
case "$1" in
A[0-9]*)
  # Tarea con prueba de Python que pasa. Solo cambia el texto del veredicto.
  mkdir cases
  printf 'import unittest\nclass Demo(unittest.TestCase):\n    def test_ok(self): self.assertTrue(True)\n' >cases/test_demo.py
  cat >>init.config.sh <<'CONFIG'
HARNESS_PROFILE=full
TEAM_TRACK_USAGE=1
INSTALL_CMD=true
BUILD_CMD=true
TEST_CMD='python3 -I lib/harness/unittest_tap.py discover -s cases'
LINT_CMD=true
TYPECHECK_CMD=true
FORMAT_CMD=true
AUDIT_CMD=true
CONFIG
  budget 100
  case "$1" in A1) how=negativa ;; A2) how=contradice ;; A3) how=rechaza ;; A5) how=ejemplo ;; A6) how=ejemplo-rechazo ;; *) how=plano ;; esac
  echo "$how" >"$FAKE/plan/a-reviewer"
  team start a claude && team review a codex || fail 'revisión inicial'
  base="$(git rev-parse HEAD)"
  team status || fail 'status'
  cp "$OUTPUT_FILE" "$FAKE/status"
  impl="$(sed -n 's/^implementation_round=//p' "$state")"
  rc=0
  team integrate a --strict || rc=$?
  if [ "$1" = A4 ]; then
    [ "$rc" = 0 ] && [ -f src-a.txt ] || fail 'un veredicto válido sin formato no se integró'
    grep -q '^ok' ".agent-team/usage/$impl/outcome.tsv" || fail 'faltó el éxito de la implementación'
    assert_contains .agent-team/history.tsv "$(printf '\ta\t')"
    exit 0
  fi
  [ "$rc" = 1 ] || fail "integrate debía salir con 1 (salió con $rc)"
  [ "$(git rev-parse HEAD)" = "$base" ] && [ ! -f src-a.txt ] || fail 'cambió la base'
  [ ! -s .agent-team/history.tsv ] || fail 'se registró una entrega'
  if grep -qs '^ok' ".agent-team/usage/$impl/outcome.tsv"; then fail 'se registró una implementación exitosa'; fi
  counts 2 0
  if [ "$1" = A3 ] || [ "$1" = A6 ]; then
    assert_contains "$FAKE/status" 'rechazado'
    grep -q '^failed' ".agent-team/usage/$impl/outcome.tsv" || fail 'faltó el rechazo'
    exit 0
  fi
  assert_contains "$FAKE/status" 'problema'
  case "$1" in
    A1) assert_contains "$OUTPUT_FILE" '«Veredicto: NO APROBADO»' ;;
    A2) assert_contains "$OUTPUT_FILE" '2 líneas «Veredicto»' ;;
  esac
  assert_contains "$OUTPUT_FILE" 'Se detiene la entrega'
  # Ni éxito ni ronda nueva sin el humano.
  if grep -qs . .agent-team/usage/round.*/outcome.tsv; then fail 'se registró un resultado ambiguo'; fi
  rc=0
  team run || rc=$?
  [ "$rc" = 3 ] || fail "run debía esperar al humano (salió con $rc)"
  counts 2 0
  [ "$(git rev-parse HEAD)" = "$base" ] || fail 'run integró un veredicto ambiguo' ;;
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
