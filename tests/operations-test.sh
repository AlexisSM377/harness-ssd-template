#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
tmp="$(cd "$tmp" && pwd -P)"
mkdir -m 700 "$tmp/app" "$tmp/inbox" "$tmp/home"
export HOME="$tmp/home"
bash "$root/apply-template.sh" "$tmp/app" demo >/dev/null
cd "$tmp/app"
git init -q
team() { bash scripts/agent-team "$@"; }
printf '\nTEAM_TRACK_USAGE=1\nTEAM_RECEIPT_DIR="%s/inbox"\n' "$tmp" >>init.config.sh
printf '[]\n' >feature_list.json
bash scripts/harness status --json >"$tmp/status"
python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); assert not d["billing"]["complete"] and d["resources"]["occupied"] == 0' "$tmp/status"
AGENT_TEAM_MIN_FREE_MIB=999999999 AGENT_TEAM_MIN_FREE_RAM_MIB=0 team status --json >"$tmp/paused"
python3 -c 'import json,sys; r=json.load(open(sys.argv[1]))["resources"]; assert not r["can_start"] and r["pause_reason"]=="disk"' "$tmp/paused"
# El panel solo lee la declaración y la última ventana del directorio temporal.
team quota claude included 5
python3 -I - <<'PYTHON'
import sys, time
sys.path.insert(0, 'lib/harness')
sys.dont_write_bytecode = True
from subscriptions import save_limits
now = int(time.time())
save_limits('claude', dict(at=now, blocked=False, windows=[[300, 65, now+3600]]))
save_limits('codex', dict(at=now-400, blocked=False, windows=[[300, 75, now+3600]]))
PYTHON
team status --json >"$tmp/windows"
python3 -c 'import json,sys; q=json.load(open(sys.argv[1]))["subscriptions"]; assert q["claude"]["windows"][0]["remaining_percent"]==65 and q["codex"]["observation"]=="unavailable" and not q["codex"]["windows"]' "$tmp/windows"
HARNESS_WATCH_ONCE=1 bash scripts/harness watch >"$tmp/watch"
grep -q '65% restante' "$tmp/watch"
grep -q 'Facturación incompleta' "$tmp/watch"
mkdir -p .agent-team/usage/{round.a,round.b}
printf 'round.a\t2026-12-18\ta\timplementer\tclaude\t10\t5\nround.b\t2026-12-18\ta\treviewer\tcodex\t10\t5\n' >.agent-team/usage/rounds.tsv
batch="$tmp/inbox/receipts.jsonl"
echo '{"round_id":"round.a","client":"claude","provider":"anthropic","model":"x","input_tokens":12,"output_tokens":1,"basis":"billed","cost_micro_usd":9,"receipt_id":"privado"}' >"$batch"
rc=0
team billing --strict >"$tmp/partial" || rc=$?
[ "$rc" = 3 ]
grep -q '"pending": 1' "$tmp/partial"
echo '{"round_id":"round.b","client":"codex","provider":"openai","model":"y","input_tokens":4,"output_tokens":1,"basis":"included","cost_micro_usd":0,"receipt_id":"privado2"}' >>"$batch"
team billing --strict >"$tmp/final"
team billing --strict >"$tmp/repeat"
cmp "$tmp/final" "$tmp/repeat"
python3 -c 'import json,sys; b=json.load(open(sys.argv[1])); assert b["complete"] and b["confirmed_tokens"]==18 and b["included"]==1 and b["by_provider"]["anthropic"]["implementer"]["billed_micro_usd"]==9' "$tmp/final"
if grep -q privado "$tmp/final"; then exit 1; fi
cp "$batch" "$tmp/original"
cat "$tmp/original" >>"$batch"
if team billing >/dev/null 2>&1; then echo "lote duplicado aceptado"; exit 1; fi
cp "$tmp/original" "$batch"
sed 's/round.b/round.c/' "$tmp/original" >"$batch"
if team billing >/dev/null 2>&1; then echo "ronda ajena aceptada"; exit 1; fi
cp "$tmp/original" "$batch"
echo "HARNESS_PROFILE=full" >>init.config.sh
cat >>init.config.sh <<'CONFIG'
BUILD_CMD=true
TEST_CMD='awk "BEGIN {for(i=0;i<1000;i++) print i}" ; printf "1..1\nok 1 - ejemplo\n" >"$HARNESS_TEST_REPORT"'
LINT_CMD=true
FORMAT_CMD=true
TYPECHECK_CMD=true
AUDIT_CMD=true
CONFIG
bash scripts/harness check --fresh >"$tmp/compact"
bash scripts/harness check --fresh --brief >"$tmp/brief"
grep -q 'Pruebas acreditadas: 1' "$tmp/brief"
[ "$(wc -c <"$tmp/brief")" -lt "$(wc -c <"$tmp/compact")" ]
echo "Compacto $(wc -c <"$tmp/compact") bytes, breve $(wc -c <"$tmp/brief") bytes"
[ "$(wc -l <.harness-logs/test.log)" -eq 1000 ]
echo "BUILD_CMD='echo FAIL-demo; exit 17'" >>init.config.sh
rc=0
bash scripts/harness check --brief --fresh >"$tmp/failed" || rc=$?
[ "$rc" = 17 ] && grep -q 'FAIL-demo' "$tmp/failed" || exit 1
printf '[{"name":"x","files_affected":["x"]}]\n' >feature_list.json
echo '{"claude":{"light":"small","standard":"medium","complex":"big"}}' >docs/team-models.json
echo "HARNESS_PROFILE=lite" >>init.config.sh
for id in 1 2 3; do
  dir=".agent-team/usage/round.x$id"
  mkdir "$dir"
  printf 'round.x%s\t2026-12-18\ta\timplementer\tclaude\t10\t5\n' "$id" >>.agent-team/usage/rounds.tsv
  printf 'small\tlight\n' >"$dir/route.tsv"
  printf 'failed\t5\n' >"$dir/outcome.tsv"
done
team model x implementer claude >"$tmp/model"
grep -q '^small' "$tmp/model"
echo TEAM_ADAPTIVE_ROUTING=1 >>init.config.sh
team model x implementer claude >"$tmp/model"
grep -q '^medium.*fallos-recientes' "$tmp/model"
HARNESS_PROFILE=full team model x implementer claude >"$tmp/model"
grep -q '^big' "$tmp/model"
git add -A
rm lib/harness/dashboard.py
if bash "$root/apply-template.sh" --upgrade --strict . >"$tmp/install" 2>&1; then exit 1; fi
grep -q 'Instalación incompleta' "$tmp/install"
[ ! -f lib/harness/dashboard.py ]
echo 'PASS: estado, facturación, salida breve, modelos y actualización estricta'

# La salida breve diferencia recibos de pruebas recién ejecutadas.
(
  unset CI HARNESS_FRESH
  export COUNTER="$tmp/checks"
  git init -q "$tmp/cache"
  bash "$root/apply-template.sh" "$tmp/cache" demo >/dev/null
  cd "$tmp/cache"
  echo '[]' >feature_list.json
  cat >>init.config.sh <<'CONFIG'
HARNESS_PROFILE=standard
HARNESS_RESOURCE_PROFILE=eco
RESULT_CACHE="test build"
BUILD_CMD='echo build >>"$COUNTER"'
TEST_CMD='echo test >>"$COUNTER"; printf "1..1\nok 1 - demo\n" >"$HARNESS_TEST_REPORT"'
CONFIG
  git add -A
  git -c user.name=test -c user.email=test@localhost commit -qm base
  bash scripts/harness check --brief >"$tmp/cold"
  bash scripts/harness check --brief >"$tmp/warm"
  grep -q 'Reutilizados 2 · build, test · pruebas ejecutadas ahora 0' "$tmp/warm"
  [ "$(wc -l <"$COUNTER")" -eq 2 ]
  bash scripts/harness check --fresh --brief >"$tmp/fresh"
  CI=true bash scripts/harness check --brief >"$tmp/ci"
  if grep -q 'Reutilizados' "$tmp/cold" "$tmp/fresh" "$tmp/ci"; then exit 1; fi
  [ "$(wc -l <"$COUNTER")" -eq 6 ]
  echo 'PASS: recibos visibles y cierre fresco'

  # Los comandos por área tienen informes independientes. La prueba completa
  # sigue siendo obligatoria ante dudas y nunca acepta un recibo parcial.
  mkdir -p apps/web/src services/api shared
  touch apps/web/src/previo services/api/previo
  cat >>init.config.sh <<'CONFIG'
FRONTEND_DIRS="apps/web"
BACKEND_DIRS="services/api"
FRONTEND_TEST_FORMAT=junit
FRONTEND_TEST_CMD='echo web >>"$COUNTER"; printf "<testsuite><testcase name=\"ok\"/></testsuite>" >"$HARNESS_TEST_REPORT"'
BACKEND_TEST_CMD='echo api >>"$COUNTER"; printf "1..1\nok 1 - api\n" >"$HARNESS_TEST_REPORT"'
CRITICAL_PATHS="services/api/auth/*"
CONFIG
  git add -A
  git -c user.name=test -c user.email=test@localhost commit -qm componentes
  area_check() {
    local expected="$1"
    shift
    : >"$COUNTER"
    bash scripts/harness check --brief "$@" >"$tmp/area" || { cat "$tmp/area"; exit 1; }
    [ "$(grep -v '^build$' "$COUNTER")" = "$expected" ] || { cat "$COUNTER" "$tmp/area"; exit 1; }
    if [ "$expected" = test ]; then
      if grep -q 'Resultado parcial' "$tmp/area"; then exit 1; fi
    else
      grep -q 'Resultado parcial' "$tmp/area"
      grep -q 'Pruebas acreditadas: 1' "$tmp/area"
    fi
  }
  echo edit >'apps/web/src/con espacios'
  area_check web
  bash scripts/harness check --brief >"$tmp/reuso-area"
  grep -q 'pruebas ejecutadas ahora 0' "$tmp/reuso-area"
  grep -q 'Resultado parcial' "$tmp/reuso-area"
  bash init.sh >"$tmp/completa"
  [ "$(grep -cx test "$COUNTER")" = 1 ] || exit 1
  area_check test --fresh
  CI=true area_check test --affected
  git add apps/web
  area_check web --affected --fresh
  echo edit >services/api/previo
  area_check test --affected --fresh
  git restore --staged apps/web
  rm 'apps/web/src/con espacios'
  area_check api
  mkdir services/api/auth
  touch services/api/auth/login
  area_check test --affected --fresh
  rm services/api/auth/login
  touch shared/contrato
  area_check test --affected --fresh
  rm shared/contrato
  git mv services/api/previo apps/web/src/movido
  area_check test --affected --fresh
  echo 'PASS: selección por área, CI, cambios mixtos, críticos, compartidos y movimientos'
)

# Supervisor con un volumen temporal y límites artificiales. No llena el disco.
source scripts/team-inventory
WORK="$PWD/.agent-team"
id="$(new_inventory disk)"
export HARNESS_RUN_DIR="$WORK/runs/$id/output"
export HARNESS_GUARD_MIN=99999999
guard() { python3 -I lib/harness/supervisor.py "$@"; }
rc=0
guard touch "$tmp/should-not-start" || rc=$?
[ "$rc" = 75 ] && [ ! -e "$tmp/should-not-start" ] || exit 1
export HARNESS_GUARD_MIN=0 HARNESS_GUARD_LEARN=1
guard true
[ "$(cat "$WORK/runs/$id/peak-mib")" -gt 0 ]
[ "$(guard forecast)" = 0 ]
mkdir "$WORK/runs/$id/closed"
[ "$(guard forecast)" -gt 0 ]
echo 'PASS: mínimo libre y previsión solo a partir de ejecuciones cerradas'

# E1. El primer proceso termina, pero otro miembro del grupo sigue escribiendo.
export HARNESS_GUARD_LEARN=0 HARNESS_GUARD_OUTPUT=1
sleep 180 &
foreign=$!
trap 'kill "$foreign" 2>/dev/null || true; wait "$foreign" 2>/dev/null || true; rm -rf "$tmp"' EXIT
for mode in late early; do
  id="$(new_inventory "$mode")"
  export HARNESS_RUN_DIR="$WORK/runs/$id/output"
  rc=0
  guard bash -c '
    cd "$HARNESS_RUN_DIR" || exit 1
    if [ "$1" = early ]; then dd if=/dev/zero of=first bs=1048576 count=2 2>/dev/null; fi
    (trap "" TERM; sleep 1; dd if=/dev/zero of=second bs=1048576 count=2 2>/dev/null) &
  ' _ "$mode" 2>"$tmp/$mode" || rc=$?
  size="$(du -sk "$HARNESS_RUN_DIR" | cut -f1)"
  sleep 1.4
  echo "$mode: rc=$rc, $size KiB al regresar, $(du -sk "$HARNESS_RUN_DIR" | cut -f1) KiB después"
  [ "$size" = "$(du -sk "$HARNESS_RUN_DIR" | cut -f1)" ] || exit 1
  [ "$rc" = 75 ] && grep -q TEAM_OUTPUT_LIMIT_MIB "$tmp/$mode" || exit 1
  if [ "$mode" = early ]; then
    [ -s "$HARNESS_RUN_DIR/first" ] && [ ! -e "$HARNESS_RUN_DIR/second" ] || exit 1
  fi
  kill -0 "$foreign"
done
echo 'PASS: E1'

# Un comando normal puede delegar trabajo legítimo y retornar antes que él.
id="$(new_inventory servicio)"
export HARNESS_RUN_DIR="$WORK/runs/$id/output"
guard bash -c '(sleep 0.8; touch "$HARNESS_RUN_DIR/listo") &'
[ -e "$HARNESS_RUN_DIR/listo" ] || exit 1
# El plazo del adaptador empieza cuando termina su líder, no al arrancar.
guard python3 -I lib/harness/supervisor.py --adapter bash -c 'sleep 0.8; touch "$HARNESS_RUN_DIR/largo"'
[ -e "$HARNESS_RUN_DIR/largo" ] || exit 1
# El mismo contrato se aplica a una etapa externa que cambia de grupo.
guard python3 -I lib/harness/supervisor.py --adapter python3 -c '
import os, pathlib, time
out = pathlib.Path(os.environ["HARNESS_RUN_DIR"])
if os.fork() == 0:
    os.setpgrp()
    (out / "grupo-listo").touch()
    time.sleep(0.65)
    (out / "residual").touch()
else:
    for _ in range(100):
        if (out / "grupo-listo").exists():
            break
        time.sleep(0.01)
'
sleep 0.8
[ -e "$HARNESS_RUN_DIR/grupo-listo" ] && [ ! -e "$HARNESS_RUN_DIR/residual" ] && kill -0 "$foreign" || exit 1

# C. Exceso de TEST_REPORT_MAX_KIB con un hijo del lanzador que escribe tarde.
# Bajo el supervisor el adaptador retira el árbol que cancela. Fuera del
# equipo retira su propio grupo y el resumen empieza por la causa.
mkdir "$tmp/c-bin" "$tmp/c-late"
cat >"$tmp/c-bin/interrumpir" <<'BASH'
# Se ejecuta dentro del lanzador. El lector de informes es su padre.
(trap '' TERM; sleep 1; touch "$HARNESS_RUN_DIR/tardio") &
touch "$HARNESS_RUN_DIR/listo"
kill -s "$SIGNAL_READER" "$PPID"
wait
exit 0
BASH
cat >"$tmp/c-bin/cargo" <<'BASH'
#!/usr/bin/env bash
if [ "${INTERRUPT_STAGE:-}" = cargo ]; then source "$(dirname "$0")/interrumpir"; fi
if [ "${FAIL_EARLY:-}" = etapas ]; then
  (trap '' TERM; sleep 0.8; head -c 2097152 /dev/zero >"$HARNESS_RUN_DIR/tardio") &
  python3 -c '
import os, pathlib, time
os.setpgrp()
out = pathlib.Path(os.environ["HARNESS_RUN_DIR"])
(out / "otro-grupo").touch()
time.sleep(0.65)
(out / "tardio-grupo").touch()
' &
  for _ in {1..100}; do [ ! -e "$HARNESS_RUN_DIR/otro-grupo" ] || break; sleep 0.02; done
  [ -e "$HARNESS_RUN_DIR/otro-grupo" ] || exit 25
fi
if [ "${FAIL_EARLY:-}" = cargo ] || [ "${FAIL_EARLY:-}" = cargo-invalido ]; then
  (trap '' TERM; sleep 0.8; head -c 2097152 /dev/zero >"$HARNESS_RUN_DIR/tardio") &
  if [ "$FAIL_EARLY" = cargo-invalido ]; then echo 'running 1 test'; exit 0; fi
  exit 23
fi
printf 'running 1 test\ntest demo::suma ... ok\n'
echo 'test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s'
BASH
cat >"$tmp/c-bin/pnpm" <<'BASH'
#!/usr/bin/env bash
if [ "${INTERRUPT_STAGE:-}" = pnpm ]; then source "$(dirname "$0")/interrumpir"; fi
if [ "${FAIL_EARLY:-}" = etapas ]; then
  sleep 1.6
  [ ! -e "$HARNESS_RUN_DIR/tardio-grupo" ] || exit 26
  printf '<testsuite><testcase name="ok"/></testsuite>' >"${5#--outputFile=}"
  exit 0
fi
if [ -n "${FAIL_EARLY:-}" ]; then
  case "$FAIL_EARLY" in
    combinado*) head -c 4096 /dev/zero >"${5#--outputFile=}" ;;
    truncado) printf '<testsuite><testcase' >"${5#--outputFile=}" ;;
    valido) printf '<testsuite><testcase name="ok"/></testsuite>' >"${5#--outputFile=}" ;;
    suma) printf '<testsuite><testcase name="%0800d"/></testsuite>' 1 >"${5#--outputFile=}" ;;
  esac
  if [ "$FAIL_EARLY" = exceso ]; then head -c 2097152 /dev/zero >"$HARNESS_RUN_DIR/inicial"; fi
  (trap '' TERM; sleep 0.8; head -c 2097152 /dev/zero >"$HARNESS_RUN_DIR/tardio") &
  case "$FAIL_EARLY" in truncado|suma|valido) exit 0 ;; esac
  exit 19
fi
(trap '' TERM; sleep 1; head -c 4096 /dev/zero >"$LATE/tardio") &
python3 -c 'print("<testsuite><testcase name=\""+"a"*17000+"\"/></testsuite>")' >"${5#--outputFile=}"
wait
BASH
chmod +x "$tmp"/c-bin/*
for stage in cargo pnpm; do
  for sig in TERM KILL; do
    id="$(new_inventory corte)"
    export HARNESS_RUN_DIR="$WORK/runs/$id/output"
    rc=0 expected=143
    if [ "$sig" = KILL ]; then expected=137; fi
    PATH="$tmp/c-bin:$PATH" TMPDIR="$tmp" INTERRUPT_STAGE="$stage" SIGNAL_READER="$sig" HARNESS_TEST_REPORT="$tmp/corte.xml" \
      guard bash scripts/test-cargo-vitest api/Cargo.toml web >"$tmp/corte.log" 2>&1 || rc=$?
    [ "$rc" = "$expected" ] && [ -e "$HARNESS_RUN_DIR/listo" ] && [ ! -e "$tmp/corte.xml" ] ||
      { echo "FAIL: $stage $sig devolvió $rc"; cat "$tmp/corte.log"; exit 1; }
    [ ! -e "$HARNESS_RUN_DIR/tardio" ]
    sleep 1.2
    [ ! -e "$HARNESS_RUN_DIR/tardio" ] && kill -0 "$foreign" ||
      { echo "FAIL: escritura tardía o proceso ajeno detenido con $stage $sig"; exit 1; }
    echo "PASS: $stage tras $sig al lector, salida $rc sin escritura tardía"
  done
done
no_late_write() {
  sleep 1.5
  [ -z "$(ls -A "$tmp/c-late")" ] || { echo "FAIL: escritura tardía $1"; exit 1; }
  kill -0 "$foreign" || { echo "FAIL: $1 detuvo un proceso ajeno"; exit 1; }
}
id="$(new_inventory adaptador)"
export HARNESS_RUN_DIR="$WORK/runs/$id/output" HARNESS_GUARD_OUTPUT=0
rc=0
PATH="$tmp/c-bin:$PATH" LATE="$tmp/c-late" TEST_REPORT_MAX_KIB=8 HARNESS_TEST_REPORT="$tmp/c-report" \
  guard bash scripts/test-cargo-vitest api/Cargo.toml web >"$tmp/c-supervised" 2>&1 || rc=$?
[ "$rc" = 1 ] && [ ! -e "$tmp/c-report" ] || { echo "FAIL: supervisado rc=$rc"; exit 1; }
grep -Fq 'Vitest: se superó TEST_REPORT_MAX_KIB. Informe descartado.' "$tmp/c-supervised"
no_late_write 'bajo el supervisor'
# El lanzador sale antes que su hijo. La tubería mantiene al líder vivo.
for mode in libre con-limite exceso cargo combinado combinado-libre truncado suma cargo-invalido valido; do
  expected=19 launcher=pnpm
  if [ "$mode" = cargo ]; then expected=23 launcher=cargo; fi
  id="$(new_inventory "$mode")"
  export HARNESS_RUN_DIR="$WORK/runs/$id/output" HARNESS_GUARD_OUTPUT=1
  if [ "$mode" = libre ] || [ "$mode" = combinado-libre ]; then HARNESS_GUARD_OUTPUT=0; fi
  case "$mode" in combinado*|truncado|suma|cargo-invalido) expected=1 ;; valido) expected=0 ;; esac
  rc=0
  # Mantener abierta la tubería sin que cat y el supervisor escriban
  # en el mismo archivo. Con uutils se podía perder el diagnóstico.
  PATH="$tmp/c-bin:$PATH" FAIL_EARLY="$mode" TEST_REPORT_MAX_KIB=1 HARNESS_TEST_REPORT="$tmp/c-report" \
    guard bash -o pipefail -c 'bash scripts/test-cargo-vitest api/Cargo.toml web | cat' >"$tmp/$mode.stdout" 2>"$tmp/$mode" || rc=$?
  echo "Adaptador $mode, salida $rc (esperada $expected)"
  cat "$tmp/$mode"
  [ "$rc" = "$expected" ] || { echo "FAIL: $mode rc=$rc"; exit 1; }
  [ "$mode" = valido ] || [ ! -e "$tmp/c-report" ] || exit 1
  case "$mode" in
    valido) bash scripts/validate-test-report junit "$tmp/c-report" ;;
    truncado) grep -Fq 'Vitest: Informe inválido' "$tmp/$mode" ;;
    cargo-invalido) grep -Fq 'Cargo: Informe inválido' "$tmp/$mode" ;;
    suma) grep -Fq 'JUnit combinado: se superó TEST_REPORT_MAX_KIB' "$tmp/$mode" ;;
    combinado*) grep -Fq 'Vitest: se superó TEST_REPORT_MAX_KIB. Informe descartado.' "$tmp/$mode" ;;
    *) grep -Fq "$launcher falló (exit $expected). Informe descartado." "$tmp/$mode" ;;
  esac
  if [ "$mode" = exceso ]; then grep -Fq TEAM_OUTPUT_LIMIT_MIB "$tmp/$mode"; fi
  [ ! -e "$HARNESS_RUN_DIR/tardio" ] || { echo "FAIL: $mode escribió antes de volver"; exit 1; }
  sleep 1.1
  [ ! -e "$HARNESS_RUN_DIR/tardio" ] || { echo "FAIL: $mode escribió después de volver"; exit 1; }
  kill -0 "$foreign" || { echo "FAIL: $mode detuvo un proceso ajeno"; exit 1; }
done
echo 'PASS: se conservan las salidas 19 y 23 y se cancela el grupo huérfano'
for mode in independiente libre limitado; do
  id="$(new_inventory etapas)"
  export HARNESS_RUN_DIR="$WORK/runs/$id/output" HARNESS_GUARD_OUTPUT=0
  cmd=(bash scripts/test-cargo-vitest api/Cargo.toml web)
  if [ "$mode" != independiente ]; then cmd=(guard "${cmd[@]}"); fi
  if [ "$mode" = limitado ]; then HARNESS_GUARD_OUTPUT=1; fi
  PATH="$tmp/c-bin:$PATH" FAIL_EARLY=etapas HARNESS_TEST_REPORT="$tmp/etapas-$mode" "${cmd[@]}" >"$tmp/etapas.log"
  bash scripts/validate-test-report junit "$tmp/etapas-$mode"
  [ -e "$HARNESS_RUN_DIR/otro-grupo" ] && [ ! -e "$HARNESS_RUN_DIR/tardio-grupo" ] &&
    [ ! -e "$HARNESS_RUN_DIR/tardio" ] && kill -0 "$foreign" || { echo "FAIL: auxiliar de Cargo en $mode"; exit 1; }
  echo "PASS: $mode, sin escritura de Cargo durante Vitest"
done
(
  unset HARNESS_RUN_DIR HARNESS_GUARD_MIN HARNESS_GUARD_TREE HARNESS_GUARD_OUTPUT HARNESS_GUARD_LEARN CI HARNESS_FRESH
  git init -q "$tmp/limite"
  bash "$root/apply-template.sh" "$tmp/limite" demo >/dev/null
  cd "$tmp/limite"
  echo '[]' >feature_list.json
  cat >>init.config.sh <<'CONFIG'
TEST_CMD='bash scripts/test-cargo-vitest api/Cargo.toml web'
TEST_REPORT_FORMAT=junit
TEST_REPORT_MAX_KIB=8
CONFIG
  rc=0
  PATH="$tmp/c-bin:$PATH" LATE="$tmp/c-late" bash scripts/harness check --brief --fresh >"$tmp/c-brief" 2>&1 || rc=$?
  [ "$rc" = 1 ] || { echo "FAIL: check rc=$rc"; exit 1; }
  # La primera línea con error es la causa y «0 failed» no cuenta como error.
  sed -n '/test falló (exit 1/,/Final de la salida/p' "$tmp/c-brief" >"$tmp/c-errors"
  [ "$(sed -n 2p "$tmp/c-errors")" = '    4:Vitest: se superó TEST_REPORT_MAX_KIB. Informe descartado.' ] ||
    { echo 'FAIL: la causa no encabeza el resumen'; cat "$tmp/c-brief"; exit 1; }
  if grep -q '0 failed' "$tmp/c-errors"; then echo 'FAIL: un resumen positivo se mostró como error'; exit 1; fi
  [ "$(grep -c 'se superó TEST_REPORT_MAX_KIB' "$tmp/c-brief")" = 1 ] || { echo 'FAIL: causa repetida'; exit 1; }
  grep -Fq 'Registro local: .harness-logs/test.log' "$tmp/c-brief"
  grep -Fq 'se superó TEST_REPORT_MAX_KIB' .harness-logs/test.log
  echo "Resumen del fallo: $(wc -c <"$tmp/c-brief") bytes"
)
no_late_write 'fuera del equipo'
# Registro casi lleno, con muchos errores repetidos o solo el último.
(
  cd "$tmp/limite"
  cat >>init.config.sh <<'CONFIG'
HARNESS_PROFILE=full
LOG_MAX_KIB=4096
INSTALL_CMD=true
BUILD_CMD=true
TEST_CMD='cat carga; exit 17'
CONFIG
  for line in 'ERROR 00001' 'PASS  00001'; do
    python3 -c 'import sys; print((sys.argv[1]+"\n")*349523+"ERROR demo")' "$line" >carga
    rc=0
    bash scripts/harness check --brief --fresh >"$tmp/summary" 2>&1 || rc=$?
    [ "$rc" = 17 ] && [ "$(grep -c 'ERROR demo' "$tmp/summary")" = 1 ] || { cat "$tmp/summary"; exit 1; }
    cmp carga .harness-logs/test.log
    if [ "$line" = 'ERROR 00001' ]; then
      grep -q '    1:ERROR 00001' "$tmp/summary"
      [ "$(grep -c 'ERROR 00001' "$tmp/summary")" = 15 ] || exit 1
    fi
  done
)
echo 'PASS: cola del registro, último error y salida 17'
echo 'PASS: C dentro y fuera del equipo, con la causa al principio del resumen'
