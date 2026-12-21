#!/usr/bin/env bash
# Pruebas del coordinador sobre las sesiones simuladas de agent-team-test.sh.
: "${ledger:?}" "${state:?}"
case "$1" in
C01)
  features '[{"id":1,"name":"a","status":"spec_ready","files_affected":["src/a"]},{"id":2,"name":"b","status":"spec_ready","files_affected":["src/b"]}]'
  echo solo >"$FAKE/plan/a-implementer"
  echo solo >"$FAKE/plan/b-implementer"
  budget 200
  team start a claude && team start b claude || fail 'arranque paralelo'
  team review a codex && team review b codex || fail 'revisiones'
  # Dos revisores ya inactivos. Cada integración se puede cerrar por separado.
  AGENT_TEAM_CPUS=1 team run || fail 'las dos tareas aprobadas se bloquearon entre sí'
  [ -f src-a.txt ] && [ -f src-b.txt ] || fail 'faltan entregas'
  [ "$(wc -l <"$ledger")" -eq 4 ] || fail 'se pidieron rondas de más' ;;
C02)
  mkdir -m 700 "$FAKE/receipts"
  printf '\nTEAM_RECEIPT_DIR="%s/receipts"\n' "$FAKE" >>init.config.sh
  budget 100
  touch "$FAKE/no-reply"
  if team start a claude; then fail 'se esperaba una respuesta incierta'; fi
  if team reconcile a; then fail 'se aceptó un panel sin respuesta'; fi
  rm "$FAKE/no-reply"
  cp "$state" "$FAKE/original"
  sed 's|^gitdir=.*|gitdir=/otra/copia|' "$FAKE/original" >"$state"
  if team reconcile a; then fail 'se aceptó un panel de otra copia'; fi
  [ -f .agent-team/launch-a ] || fail 'se perdió el envío pendiente'
  mv "$FAKE/original" "$state"
  team reconcile a || fail 'conciliación de panel'
  counts 1 0
  team reconcile a || fail 'conciliación idempotente'
  counts 1 0
  team review a codex || fail 'revisión independiente'
  # Recibos publicados tras el último arranque, sin pedir un informe.
  awk -F '\t' '{printf "{\"round_id\":\"%s\",\"client\":\"%s\",\"provider\":\"demo\",\"model\":\"x\",\"input_tokens\":1,\"output_tokens\":1,\"basis\":\"included\",\"cost_micro_usd\":0,\"receipt_id\":\"%s\"}\n",$1,$5,$1}' "$ledger" >"$FAKE/receipts/receipts.jsonl"
  if team integrate a --strct; then fail 'se ignoró una opción desconocida'; fi
  team integrate a --strict || fail 'entrega confirmada'
  [ "$(find .agent-team/usage -name billed.json | wc -l)" -eq 2 ] || fail 'faltó la conciliación automática'
  [ -f src-a.txt ] || fail 'no integró' ;;
C03|C05)
  if [ "$1" = C03 ]; then echo "TEST_CMD='echo FAIL demo; exit 1'" >>init.config.sh
  else echo "TEST_CMD=false" >>init.config.sh; fi
  budget 150
  team start a claude && team review a codex || fail 'revisión inicial'
  rc=0
  team integrate a --strict || rc=$?
  if [ "$1" = C05 ]; then
    [ "$rc" = 1 ] && [ ! -f src-a.txt ] || fail 'reintento sin diagnóstico'
    assert_contains "$OUTPUT_FILE" 'Diagnóstico insuficiente'
    counts 2 0
    exit 0
  fi
  [ "$rc" = 3 ] && [ ! -f src-a.txt ] || fail 'cierre falso en modo estricto'
  counts 3 1 ;;
C04)
  echo "BUILD_CMD='dd if=/dev/zero of=\"\$HARNESS_RUN_DIR/out\" bs=1048576 count=2 2>/dev/null; sleep 5'" >>init.config.sh
  echo 'TEAM_OUTPUT_LIMIT_MIB=1' >>init.config.sh
  budget 150
  team start a claude && team review a codex || fail 'revisión inicial'
  if team integrate a; then fail 'se ignoró el límite de escritura'; fi
  assert_contains "$OUTPUT_FILE" 'recursos'
  counts 2 0
  log="$TMP_COPIES/a/.agent-team/init.log"
  if ! LC_ALL=C grep -Fq TEAM_OUTPUT_LIMIT_MIB "$log"; then
    LC_ALL=C grep -F 'Pausa por recursos' "$log" >&2 || true
    fail 'falta el diagnóstico de TEAM_OUTPUT_LIMIT_MIB en el registro'
  fi
  [ -s ".agent-team/runs/$(sed -n 's/^run=//p' .agent-team/state/a)/output/out" ] || fail 'se borraron datos'
  [ ! -f src-a.txt ] || fail 'integración bajo presión' ;;
esac
