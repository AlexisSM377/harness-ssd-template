#!/usr/bin/env bash
# Se carga con el proyecto temporal y los dobles de agent-team-test.sh.
features '[{"id":1,"name":"a","status":"spec_ready","files_affected":["src/a"]}]'
state=.agent-team/state/a
ledger=.agent-team/usage/rounds.tsv
budget() {
  printf '\nTEAM_TOKEN_BUDGET=%s\nROUND_TOKEN_RESERVE=50\nMAX_FIX_ROUNDS=1\n' "$1" >>init.config.sh
  git add -A && git commit -qm presupuesto
}
settle() { for dir in .agent-team/usage/round.*; do printf '5\t5\t1\n' >"$dir/usage.tsv"; done; }
counts() {
  [ "$(wc -l <"$FAKE/turnos")" -eq "$1" ] && [ "$(wc -l <"$ledger")" -eq "$1" ] || fail "se esperaban $1 turnos y reservas"
  grep -qx "fixes=$2" "$state" || fail "se esperaba fixes=$2"
}
fake_subscriptions() {
  unset HARNESS_SPEND_POLICY
  export HOME="$TMP_DIR/home"
  mkdir -p "$HOME"
  while read -r key; do unset "$key"; done < <(python3 -I lib/harness/subscriptions.py overrides)
  cat >"$TMP_DIR/bin/claude" <<'MOCK'
#!/bin/sh
echo '{"loggedIn":true,"authMethod":"claude.ai","apiProvider":"firstParty"}'
MOCK
  printf '#!/bin/sh\necho "Logged in using ChatGPT" >&2\n' >"$TMP_DIR/bin/codex"
}
case "$1" in
E*|A[0-9]*|B[0-9]*) source "$ROOT_DIR/tests/delivery-cases.sh" "$1" ;;
C0*) source "$ROOT_DIR/tests/control-cases.sh" "$1" ;;
M0*) source "$ROOT_DIR/tests/main-review-cases.sh" "$1" ;;
F0*) source "$ROOT_DIR/tests/integration-review-cases.sh" "$1" ;;
subscription)
  fake_subscriptions
  git add -A && git commit -qm equipo
  team quota claude exhausted
  team quota codex included 15
  if team start a claude; then fail "se ignoró el cliente fijado"; fi
  [ ! -e "$ledger" ] && [ ! -e "$FAKE/turnos" ] || fail "se gastó una reserva sin cuota"
  team start a || fail 'no usó la alternativa'
  assert_contains "$FAKE/log" 'forced_login_method="chatgpt"'
  assert_contains "$FAKE/turnos" 'a implementer codex'
  if team review a; then fail "el autor no debe revisar"; fi
  counts 1 0
  team quota claude included 10
  team run || fail 'no reanudó tras recuperar cuota'
  assert_contains "$FAKE/turnos" 'a reviewer claude'
  [ "$(wc -l <"$ledger")" -eq 2 ] && [ -f src-a.txt ] || fail "se repitió una reserva"
  grep -q '^ok' ".agent-team/usage/$(cut -f1 "$ledger" | head -1)/outcome.tsv" || fail 'integración sin muestra' ;;
routing)
  cat >docs/team-models.json <<'JSON'
{"claude":{"light":"c-small","standard":"c","complex":"c-big"},
 "codex":{"light":"x-small","standard":"x","complex":"x-big"}}
JSON
  printf '\nTEAM_MODEL_ROUTING=1\nHARNESS_PROFILE=lite\n' >>init.config.sh
  budget 100
  team start a claude || fail 'arranque con modelo'
  team review a codex || fail 'revisión con modelo'
  assert_contains "$FAKE/log" '--model c-small'
  assert_contains "$FAKE/log" '--model x-big'
  assert_contains "$FAKE/log" 'HARNESS_ROUND_ID=round.'
  assert_contains "$state" requested_model=x-big
  counts 2 0 ;;
routing-eco)
  cat >docs/team-models.json <<'JSON'
{"claude":{"light":"c-small","standard":"c","complex":"c-big"},
 "codex":{"light":"x-small","standard":"x","complex":"x-big"}}
JSON
  printf '\nTEAM_MODEL_ROUTING=1\nHARNESS_PROFILE=eco\n' >>init.config.sh
  budget 100
  tier() { team model "$@" >/dev/null || fail "modelo de $*"; cat "$OUTPUT_FILE"; }
  tier a implementer claude | grep -q 'c-small' || fail 'eco no usó el modelo pequeño'
  tier a reviewer codex | grep -q 'revision-eco' || fail 'eco no bajó el modelo del revisor'
  # El entorno puede exigir más, nunca menos. Una prioridad alta sube el nivel.
  HARNESS_PROFILE=full tier a reviewer codex | grep -q 'x-big' || fail 'full no mandó sobre eco'
  features '[{"id":1,"name":"a","status":"spec_ready","priority":"P0","files_affected":["src/a"]}]'
  tier a reviewer codex | grep -q 'prioridad-o-alcance' || fail 'P0 se revisó con un modelo menor' ;;
R01)
  cat >>init.config.sh <<'CONFIG'
HARNESS_PROFILE=full
INSTALL_CMD=true
BUILD_CMD=true
TEST_CMD='printf "1..1\nok 1 - demo\n" >"$HARNESS_TEST_REPORT"'
LINT_CMD=true
TYPECHECK_CMD=true
FORMAT_CMD=true
AUDIT_CMD=true
CONFIG
  for key in FORMAT_CMD AUDIT_CMD; do
    for command in 'false; echo fin' 'echo inicio; false' 'true; echo fin'; do
      echo "$key='$command'" >>init.config.sh
      for mode in 'bash init.sh' 'bash scripts/harness check --fresh' 'env CI=true bash init.sh'; do
        rc=0
        $mode >"$OUTPUT_FILE" 2>&1 || rc=$?
        case "$command" in
          true*) [ "$rc" = 0 ] || fail "$key $mode válido" ;;
          *) [ "$rc" = 1 ] || fail "$key $mode ocultó $command"
             case "$key" in
               FORMAT_CMD) assert_contains "$OUTPUT_FILE" 'bash scripts/format' ;;
               AUDIT_CMD) assert_contains "$OUTPUT_FILE" 'security-vuln-patch' ;;
             esac ;;
        esac
      done
    done
  done ;;
R02)
  budget 100
  echo rechaza >"$FAKE/plan/a-reviewer"
  if team run; then fail 'faltaba saldo'; fi
  assert_contains "$OUTPUT_FILE" 'Presupuesto de tokens'
  counts 2 0
  settle
  touch "$FAKE/deny-tab"
  if team fix a; then fail 'pestaña denegada'; fi
  [ "$(wc -l <"$ledger")" -eq 3 ] && grep -qx fixes=0 "$state" || fail 'reserva interrumpida'
  rm "$FAKE/deny-tab"
  touch "$FAKE/no-reply"
  if team fix a; then fail 'arranque incierto'; fi
  counts 3 0
  if team fix a; then fail 'se repitió el lanzamiento incierto'; fi
  counts 3 0
  rm "$FAKE/no-reply"
  if team run; then fail 'faltaba saldo para revisar'; fi
  counts 3 1
  settle
  team run || fail 'no se completó la entrega tras conciliar el saldo'
  [ -f src-a.txt ] && [ "$(wc -l <"$ledger")" -eq 4 ] || fail 'entrega duplicada o ausente'
  team report
  assert_contains "$OUTPUT_FILE" 'a / implementer: 2 de 2 rondas medidas, 10 entrada, 10 salida, 2 micro-USD'
  assert_contains "$OUTPUT_FILE" 'a / reviewer: 1 de 2 rondas medidas, 5 entrada, 5 salida, 1 micro-USD · incompleto'
  settle
  team report
  refute_contains "$OUTPUT_FILE" 'incompleto'
  assert_contains "$OUTPUT_FILE" 'a / reviewer: 2 de 2 rondas medidas, 10 entrada, 10 salida, 2 micro-USD'
  assert_contains "$OUTPUT_FILE" '40 tokens y 4 micro-USD registrados, 0 pendientes' ;;
R03)
  budget 50
  echo trabaja >"$FAKE/plan/a-implementer"
  team start a claude
  team stop a
  if team start a; then fail 'faltaba saldo'; fi
  assert_contains "$state" stopped=1
  counts 1 0
  zero_usage() { for dir in .agent-team/usage/round.*; do printf '0\t0\t0\n' >"$dir/usage.tsv"; done; }
  zero_usage
  team start a claude || fail 'no reanudó'
  counts 2 0
  zero_usage
  echo trabaja >"$FAKE/plan/a-reviewer"
  team review a codex || fail 'primer revisor'
  team stop a
  if team start a codex; then fail 'faltaba saldo para revisar'; fi
  assert_contains "$state" stopped=1
  counts 3 0
  zero_usage
  if AGENT_TEAM_MIN_FREE_RAM_MIB=999999999 team start a codex; then fail 'faltaba RAM'; fi
  assert_contains "$state" stopped=1
  team start a codex || fail 'no reanudó el revisor'
  counts 4 0
  assert_contains "$state" role=reviewer ;;
R04)
  features '[{"id":1,"name":"s1","status":"pending"}]'
  git add -A && git commit -qm spec
  echo trabaja >"$FAKE/plan/s1-spec_author"
  interrupt_specs() {
    local expected="$1" pid
    : >"$OUTPUT_FILE"
    AGENT_TEAM_POLL=1 bash scripts/agent-team specs --all >"$OUTPUT_FILE" 2>&1 &
    pid=$!
    for _ in {1..300}; do
      grep -q "$expected" "$OUTPUT_FILE" && break
      kill -0 "$pid" 2>/dev/null || break
      sleep 0.1
    done
    kill -KILL "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    assert_contains "$OUTPUT_FILE" "$expected"
    sleep 2
  }
  interrupt_specs 'empieza como'
  interrupt_specs 'autor activo'
  [ "$(wc -l <"$FAKE/turnos")" -eq 1 ] || fail 'duplicó al autor activo'
  rm "$FAKE/running" "$FAKE/pane/p1"
  features '[{"id":1,"name":"s1","status":"pending"},{"id":2,"name":"s2","status":"pending"}]'
  git add -A && git commit -qm otra
  echo pregunta >"$FAKE/plan/s2-spec_author"
  if team specs --all; then fail 'autor bloqueado'; fi
  assert_contains "$OUTPUT_FILE" 'espera tu respuesta'
  team stop s2
  if team specs --all; then fail 'autor detenido'; fi
  assert_contains "$OUTPUT_FILE" 'detenida por ti'
  [ "$(grep -c '^s2 ' "$FAKE/turnos")" = 1 ] || fail 'duplicó s2'
  team start s2 || fail 'reanudar autor'
  team specs --all || fail 'no recuperó s1'
  [ -f specs/s1/requirements.md ] || fail 'falso éxito sin borrador' ;;
R05)
  printf '1..1\nok 1 - demo\n# tests 2\n# pass 1\n# fail 0\n' >"$TMP_DIR/report"
  if bash scripts/validate-test-report tap "$TMP_DIR/report"; then fail 'TAP incoherente'; fi
  if command -v node >/dev/null; then
    cat >"$TMP_DIR/report" <<'JSON'
{"success":true,"wasInterrupted":false,"numFailedTests":0,"numFailedTestSuites":0,"numTotalTests":2,"numTotalTestSuites":2,"numPassedTests":1,"numPendingTests":0,"numTodoTests":0,"testResults":[{"status":"passed","assertionResults":[{"status":"passed","title":"demo"}]}]}
JSON
    if bash scripts/validate-test-report jest "$TMP_DIR/report"; then fail 'Jest incoherente'; fi
  fi ;;
R06)
  touch comun.txt
  echo "TEST_CMD='echo FAIL test \$(cat \"\$FAKE/case\"); exit 1'" >>init.config.sh
  budget 100
  echo MAX_FIX_ROUNDS=2 >>init.config.sh
  team start a claude
  for name in A B B; do
    echo "$name" >"$FAKE/case"
    team review a || fail "revisión de $name"
    if [ "$name" = A ]; then
      if team integrate a; then fail 'sin saldo para corregir'; fi
      counts 2 0
      grep -q '^fail_signature=.' "$state" && fail 'firma adelantada'
      echo TEAM_TOKEN_BUDGET=500 >>init.config.sh
    fi
    if [ "$(wc -l <"$FAKE/turnos")" -eq 6 ]; then
      if team integrate a; then fail 'repitió B'; fi
      assert_contains "$OUTPUT_FILE" 'falla igual'
    else
      team integrate a || fail "no distinguió $name"
    fi
  done ;;
disk)
  features '[{"id":1,"name":"a","status":"spec_ready","files_affected":["src/a"]},{"id":2,"name":"b","status":"spec_ready","files_affected":["src/b"]}]'
  echo /target/ >>.gitignore
  cat >>init.config.sh <<'CONFIG'
INSTALL_CMD='test -d "$HARNESS_RUN_DIR" && echo prueba >"$HARNESS_RUN_DIR/result"'
CONFIG
  git add -A && git commit -qm inventario
  team start a claude || fail 'copia a'
  team start b codex || fail 'copia b'
  team inventory || fail 'vista previa'
  assert_contains "$OUTPUT_FILE" "copia b"
  [ "$(grep -c 'en curso' "$OUTPUT_FILE")" = 2 ] || fail 'dos trabajos'
  team review a codex
  mkdir -p "$TMP_COPIES/a/target"
  echo privado >"$TMP_COPIES/a/target/demo"
  team integrate a || fail 'integración a'
  team cleanup --dry-run || fail 'vista previa sin borrado'
  assert_contains "$OUTPUT_FILE" 'archivo ajeno: target/demo'
  assert_contains "$OUTPUT_FILE" 'KiB'
  [ -s "$TMP_COPIES/a/target/demo" ] || fail 'borró datos'
  rm "$TMP_COPIES/a/target/demo"
  team cleanup || fail 'limpieza de a'
  team inventory
  assert_contains "$OUTPUT_FILE" 'cerrada'
  [ "$(find .agent-team/runs -name result | wc -l)" -eq 2 ] || fail 'borró salidas'
  dir=".agent-team/runs/$(sed -n 's/^run=//p' .agent-team/state/b)"
  mv "$dir/output" "$dir/old"
  ln -s "$TMP_DIR" "$dir/output"
  team inventory
  assert_contains "$OUTPUT_FILE" 'identidad alterada'
  if team review b claude; then fail 'aceptó enlace'; fi ;;
R07)
  budget 50
  export ROOT="$APP" WORK="$APP/.agent-team"
  source scripts/team-budget
  echo TEAM_BUDGET_PERIOD=day >>init.config.sh
  team_budget reserve a reviewer codex >/dev/null
  sed 's/[0-9]*-[0-9]*-[0-9]*/BAD_DATE/' "$ledger" >"$TMP_DIR/bad"
  cp "$TMP_DIR/bad" "$ledger"
  for period in day month; do
    echo "TEAM_BUDGET_PERIOD=$period" >>init.config.sh
    for date in BAD_DATE 2026-02-29 1900-02-29 2024-04-31 2024-13-01 2000-02-29 2001-12-31 2002-01-01; do
      sed "s/BAD_DATE/$date/" "$TMP_DIR/bad" >"$ledger"
      case "$date" in
        200*) team_budget check a || fail "histórico válido $date" ;;
        *) if team_budget check a 2>"$OUTPUT_FILE"; then fail "fecha dañada aceptada $date"; fi
           assert_contains "$OUTPUT_FILE" 'fila 1' ;;
      esac
    done
  done ;;
*) fail "Caso de revisión desconocido: $1" ;;
esac
