#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/../template" && pwd)"
command -v python3 >/dev/null || { echo 'SKIP: adaptadores requieren Python 3'; exit 0; }
tmp="$(mktemp -d)"
foreign=""
trap '[ -z "$foreign" ] || kill "$foreign" 2>/dev/null || true; rm -rf "$tmp"' EXIT
cd "$tmp"
export HARNESS_TEST_REPORT="$tmp/report"
validate() { bash "$root/scripts/validate-test-report" "$1" "$HARNESS_TEST_REPORT"; }
accept() { printf '%s\n' "$2" >report; [ "$(validate "$1")" = 1 ]; }
reject() {
  printf '%s\n' "$2" >report
  if validate "$1" >/dev/null 2>&1; then echo "FAIL: se aceptó $1 inválido"; exit 1; fi
}
xml='<testsuites tests="2"><testsuite tests="2" skipped="1" failures="0"><testcase name="a"/><testcase name="b"><skipped/></testcase></testsuite></testsuites>'
accept junit "$xml"
reject junit "${xml/tests=\"2\"/tests=\"3\"}"
reject junit "${xml/skipped\//error\/}"
reject junit '<testsuite><testcase name="a"><skipped/></testcase></testsuite>'
reject junit '<testsuite><testcase name="a"><failure/></testcase></testsuite>'
reject junit '<!DOCTYPE test><testsuite><testcase name="a"/></testsuite>'
reject junit '<testsuite><testcase name="a"/>'
printf '%s\n' "$xml" >api.xml
printf '%s\n' "$xml" >web.xml
merge() { python3 -I "$root/lib/harness/reports.py" merge-junit "$@"; }
rm report
if merge api.xml ausente.xml 2>/dev/null || merge web.xml web.xml 2>/dev/null || [ -f report ]; then exit 1; fi
merge api.xml web.xml
[ "$(validate junit)" = 2 ]
(
  export TEST_REPORT_MAX_KIB=1 HARNESS_TEST_REPORT="$tmp/limit.xml"
  check_limit() {
    if merge api.xml web.xml 2>limit.log || [ -e limit.xml ]; then exit 1; fi
    grep -F "$1: se superó TEST_REPORT_MAX_KIB" limit.log >/dev/null
  }
  pair() {
    python3 - "$1" <<'PY'
from pathlib import Path
import sys
template = b'<testsuite><testcase name="%s"/></testsuite>'
data = template % (b'x' * (int(sys.argv[1]) - len(template % b'')))
for name in ('api.xml', 'web.xml'):
    Path(name).write_bytes(data)
PY
  }
  pair 72
  merge api.xml web.xml
  [ "$(validate junit)" = 2 ]
  overhead=$(( $(wc -c <limit.xml) - 144 ))
  rm limit.xml
  pair 642
  check_limit 'Entradas JUnit'
  pair 1025
  check_limit 'Entradas JUnit'
  pair $(((1024 - overhead) / 2))
  merge api.xml web.xml
  [ "$(wc -c <limit.xml)" -eq 1024 ]
  rm limit.xml
  # Aumentar en un byte el valor dentro del XML.
  sed 's/name="x/name="xx/' web.xml >web.tmp && mv web.tmp web.xml
  check_limit 'JUnit combinado'
)
echo 'PASS: entradas y resultado JUnit acotados, incluido el límite exacto'
trx='<TestRun xmlns="urn:trx"><Results><UnitTestResult testName="a" executionId="1" outcome="Passed"/><UnitTestResult testName="b" executionId="2" outcome="NotExecuted"/></Results><ResultSummary outcome="Completed"><Counters total="2" executed="1" passed="1" failed="0" notExecuted="1"/></ResultSummary></TestRun>'
accept trx "$trx"
reject trx "${trx/Completed/Aborted}"
reject trx "${trx/NotExecuted/Failed}"
reject trx "${trx/total=\"2\"/total=\"4\"}"
reject trx "${trx/executionId=\"2\"/executionId=\"1\"}"
events='{"Action":"start","Package":"demo"}
{"Action":"run","Package":"demo","Test":"A"}
{"Action":"run","Package":"demo","Test":"A/B"}
{"Action":"pass","Package":"demo","Test":"A/B"}
{"Action":"pass","Package":"demo","Test":"A"}
{"Action":"pass","Package":"demo"}'
accept go-json "$events"
reject go-json "${events/pass/fail}"
reject go-json "${events%$'\n'*}"
reject go-json "${events//pass/skip}"
reject go-json "${events/run/output}"
cat >test_demo.py <<'PY'
import unittest
class Demo(unittest.TestCase):
    def test_suma(self):
        self.assertEqual(2 + 2, 4)
    @unittest.skip('omitido')
    def test_omitido(self):
        self.fail()
PY
run_cases() { python3 -I "$root/lib/harness/unittest_tap.py" discover -s .; }
rm report
run_cases
[ "$(validate tap)" = 1 ]
grep -q '# SKIP' report
rm report
echo '    def test_falla(self): self.fail()' >>test_demo.py
if run_cases 2>/dev/null || [ -e report ]; then exit 1; fi
echo 'PASS: unittest, JUnit, TRX y Go JSON'

# Dobles sin red. La conversión y la validación son las del proyecto instalado.
mkdir bin
export PATH="$tmp/bin:$PATH"
cat >bin/cargo <<'BASH'
#!/usr/bin/env bash
[ "$*" = "test --locked --manifest-path api/Cargo.toml --color never -- --format pretty --color never" ] || exit 2
cat rust.log
exit "${CARGO_EXIT:-0}"
BASH
cat >bin/pnpm <<'BASH'
#!/usr/bin/env bash
[ "$1 $2 $3 $4" = "--dir web test --reporter=junit" ] || exit 2
touch web-ran
if [ "${NO_XML:-0}" != 1 ]; then cat web.xml >"${5#--outputFile=}"; fi
exit "${VITEST_EXIT:-0}"
BASH
chmod +x bin/cargo bin/pnpm
cat >valid.log <<'LOG'
running 0 tests
test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s

running 2 tests
test demo::suma ... ok
test demo::pendiente ... ignored, falta servicio
test result: ok. 1 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out; finished in 0.01s
all doctests ran in 0.18s; merged doctests compilation took 0.17s
LOG
mixed() { bash "$root/scripts/test-cargo-vitest" api/Cargo.toml web >output 2>&1; }
reject_mixed() {
  if mixed || [ -f report ]; then echo 'FAIL: suite incompleta o fallida acreditada'; exit 1; fi
}
cp valid.log rust.log
mixed
[ "$(validate junit)" = 2 ]
grep -q 'demo::pendiente' report
rm report web-ran
CARGO_EXIT=23 bash "$root/scripts/test-cargo-vitest" --frontend api/Cargo.toml web >output
[ "$(validate junit)" = 1 ] && [ -f web-ran ] || exit 1
rm report web-ran
VITEST_EXIT=19 bash "$root/scripts/test-cargo-vitest" --backend api/Cargo.toml web >output
[ "$(validate junit)" = 1 ] && [ ! -e web-ran ] || exit 1
rm report
bash "$root/scripts/test-cargo-vitest" cargo test --locked --manifest-path api/Cargo.toml -- pnpm --dir web test >output
[ "$(validate junit)" = 2 ]
rm report web-ran
if bash "$root/scripts/test-cargo-vitest" cargo test --locked --manifest-path api/Cargo.toml -- pnpm --dir web build 2>/dev/null; then exit 1; fi
[ ! -e report ]
(
  unset CI HARNESS_WORKER HARNESS_TEST_REPORT
  git init -q proyecto
  bash "$root/../apply-template.sh" proyecto demo >/dev/null
  cd proyecto
  echo '[]' >feature_list.json
  mkdir api web
  cp ../rust.log ../web.xml .
  cat >>init.config.sh <<'CONFIG'
HARNESS_PROFILE=lite
TEST_REPORT_FORMAT=junit
TEST_CMD='bash scripts/test-cargo-vitest api/Cargo.toml web'
CONFIG
  git add -A
  git -c user.name=t -c user.email=t@example.invalid commit -qm base
  touch web/pagina
  CARGO_EXIT=23 bash scripts/harness check --brief >../seleccion
  grep -q 'Pruebas: frontend' ../seleccion
  grep -q 'Pruebas acreditadas: 1' ../seleccion
  rm web/pagina web-ran
  echo "TEST_CMD='bash scripts/test-cargo-vitest cargo test --locked --manifest-path api/Cargo.toml -- pnpm --dir web test'" >>init.config.sh
  git -c user.name=t -c user.email=t@example.invalid commit -qam largo
  touch api/codigo
  VITEST_EXIT=19 bash scripts/harness check --affected --fresh --brief >../seleccion
  grep -q 'Pruebas: backend' ../seleccion
  [ ! -e web-ran ]
  rc=0
  CARGO_EXIT=23 bash scripts/harness check --brief >../seleccion || rc=$?
  [ "$rc" = 23 ] && [ ! -e web-ran ] || exit 1
  bash scripts/harness check --fresh --brief >../seleccion
  grep -q 'Pruebas acreditadas: 2' ../seleccion
  [ -e web-ran ]
  echo 'PASS: Cargo y Vitest independientes al desarrollar y juntos en el cierre'
)
CARGO_EXIT=23 reject_mixed
[ ! -f web-ran ]
VITEST_EXIT=19 reject_mixed
NO_XML=1 reject_mixed
for change in '/1 passed/d' 's/running 2/running 3/' 's/1 passed/2 passed/' 's/0 filtered/1 filtered/' \
    's/demo::pendiente/demo::suma/' 's/suma \.\.\. ok/suma ... FAILED/'; do
  sed "$change" valid.log >rust.log
  reject_mixed
done
head -2 valid.log >rust.log
reject_mixed
cp valid.log rust.log
printf '<testsuite tests="0"/>\n' >web.xml
reject_mixed
echo 'PASS: Cargo + Vitest'

# Informes largos, interrupción y presupuesto independiente del log.
printf '<testsuite tests="1"><testcase name="web"/></testsuite>\n' >web.xml
python3 - <<'PY' >rust.log
print('running 1024 tests')
for n in range(1024):
    print('test', 'caso_' + str(n) + '_' + 'a'*970, '... ok')
print('test result: ok. 1024 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.00s')
PY
TEST_REPORT_MAX_KIB=4096 mixed
[ "$(validate junit)" = 1025 ]
rm report web-ran
# Cada entrada cabe por separado en 1000 KiB, la suma en JUnit no.
TEST_REPORT_MAX_KIB=1000 reject_mixed
grep -Fq 'JUnit combinado: se superó TEST_REPORT_MAX_KIB' output
rm web-ran
TEST_REPORT_MAX_KIB=8 reject_mixed
grep -Fq 'Cargo: se superó TEST_REPORT_MAX_KIB' output
[ ! -f web-ran ]
sed '$d' rust.log >truncated
mv truncated rust.log
reject_mixed
cp valid.log rust.log
python3 -c 'print("<testsuite><testcase name=\""+"a"*16384+"\"/></testsuite>")' > web.xml
TEST_REPORT_MAX_KIB=8 reject_mixed
grep -Fq 'Vitest: se superó TEST_REPORT_MAX_KIB' output
printf '<testsuite><testcase name="interrumpido"/>' >web.xml
reject_mixed
echo 'PASS: 1025 casos, informes truncados y exceso de Cargo y Vitest'

# C. Al fallar, ningún proceso de la prueba sigue escribiendo. Un proceso
# ajeno de control, lanzado fuera del adaptador, sigue vivo.
export LATE="$tmp/tardio"
mkdir "$LATE"
cat >bin/pnpm <<'BASH'
#!/usr/bin/env bash
[ "$1 $2 $3 $4" = "--dir web test --reporter=junit" ] || exit 2
# El hijo ignora SIGTERM: obliga a llegar a SIGKILL.
(trap '' TERM; sleep 1; head -c 4096 /dev/zero >"$LATE/${PNPM_MODE:-exceso}") &
# Aviso fuera de $LATE: el hijo que escribe tarde ya está en marcha.
: >"$LATE.iniciado"
case "${PNPM_MODE:-exceso}" in
  exceso) python3 -c 'print("<testsuite><testcase name=\""+"a"*17000+"\"/></testsuite>")' >"${5#--outputFile=}"; wait ;;
  error) exit 19 ;;
  senal) sleep 30 ;;
esac
BASH
sleep 60 &
foreign=$!
cp valid.log rust.log
late_write() {
  sleep 1.5
  if [ -n "$(ls -A "$LATE")" ]; then echo "FAIL: escritura tardía tras $1: $(ls "$LATE")"; exit 1; fi
  kill -0 "$foreign" || { echo "FAIL: $1 detuvo un proceso ajeno"; exit 1; }
}
TEST_REPORT_MAX_KIB=8 reject_mixed
grep -Fq 'Vitest: se superó TEST_REPORT_MAX_KIB. Informe descartado.' output
late_write 'el exceso de Vitest'
PNPM_MODE=error reject_mixed
late_write 'la salida 19 de Vitest'
rm -f report
mkdir "$tmp/privado"
rm -f "$LATE.iniciado"
PNPM_MODE=senal TMPDIR="$tmp/privado" bash "$root/scripts/test-cargo-vitest" api/Cargo.toml web >output 2>&1 &
adapter=$!
# La señal llega con el hijo de pnpm ya en marcha, nunca durante Cargo.
for _ in $(seq 100); do [ -e "$LATE.iniciado" ] && break; sleep 0.1; done
[ -e "$LATE.iniciado" ] || { kill -KILL "$adapter" 2>/dev/null || true; echo 'FAIL: pnpm no llegó a arrancar'; exit 1; }
kill -TERM "$adapter"
rc=0
wait "$adapter" || rc=$?
[ "$rc" = 143 ] && [ ! -f report ] || { echo "FAIL: interrupción con salida $rc"; exit 1; }
late_write 'SIGTERM'
[ -z "$(ls -A "$tmp/privado")" ] || { echo 'FAIL: quedó el temporal del adaptador'; exit 1; }
echo 'PASS: C, sin escrituras tardías tras exceso, error o interrupción'
