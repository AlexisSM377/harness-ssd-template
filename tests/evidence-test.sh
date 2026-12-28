#!/usr/bin/env bash
# Referencias, decisiones, resultados y candidato con un repositorio real.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/harness-evidence.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
unset CI HARNESS_EVIDENCE HARNESS_FRESH HARNESS_PROFILE
git init -q "$tmp/app"
bash "$root/apply-template.sh" "$tmp/app" example >"$tmp/installation"
cd "$tmp/app"
out="$tmp/output"
save() {
  git add -A
  git -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false commit -qm "$1"
}
fail() { cat "$out" >&2; echo "FAIL: $*" >&2; exit 1; }
reject() {
  local why="$1"
  shift
  if "$@" >"$out" 2>&1; then fail "se esperaba rechazo: $why"; fi
  grep -Fq "$why" "$out" || fail "falta el diagnóstico: $why"
}
gate() { bash scripts/validate-feature-gates cobros "$1"; }
evidence() { python3 -I lib/harness/evidence.py "$@"; }
req=specs/cobros/requirements.md
trace=specs/cobros/traceability.md
mkdir -p specs/cobros tests
printf '%s\n' '[{"id":1,"name":"cobros","status":"done"}]' >feature_list.json
cat >"$req" <<'EOF'
---
status: approved
---

- **R1**: WHEN se repite el pedido THE SYSTEM SHALL cobrar solo una vez.
- [x] Aprobado por humano (fecha: 2026-12-27)
EOF
printf 'def test_R1(): pass\n' >tests/cobro.py
save base
hash="$(git rev-parse --short=10 HEAD)"
row() { printf '| R1 | %s | %s |\n' "$1" "$2" >"$trace"; }
valid() { row 'tests/cobro.py::test_R1' "$hash"; }
valid
gate "done" >"$out" 2>&1
grep -Fq 'histórico sin evidencia importada' "$out" || fail 'faltó avisar de evidencia antigua'
row 'tests/no_existe.py::test_R1' "$hash"
reject 'no_existe.py' gate "done"
row 'tests/cobro.py::test_R1' 1234abcd
reject '1234abcd' gate "done"
valid
printf '| R1 | tests/cobro.py::test_R1 | %s |\n' "$hash" >>"$trace"
reject 'R1 repetido en líneas 1 y 2' gate "done"
valid
printf -- '- **R1**: duplicado\n' >>"$req"
reject 'R1 repetido' gate "done"
git restore "$req"
printf -- '- [ ] D1 (R1) | ¿Clave? | pendiente | pendiente\n' >>"$req"
sed 's/2026-12-27/2026-12-28/' "$req" >"$tmp/new"
cp "$tmp/new" "$req"
reject 'decisión D1 pendiente' gate "done"
git restore "$req"
sed -e '/^status:/a\
evidence: strict
' -e 's/2026-12-27/2026-12-28/' "$req" >"$tmp/new"
cp "$tmp/new" "$req"
printf -- '- [x] D1 (R1) | ¿Clave? | Id del pedido | Regla aprobada 2\n' >>"$req"
save aprobado
gate spec_ready
sed 's/Id del pedido/Id del cliente/' "$req" >"$tmp/new"
cp "$tmp/new" "$req"
reject 'después de la aprobación' gate spec_ready
reject 'después de la aprobación' gate "done"
git restore "$req"
sed '/^evidence:/d' "$req" >"$tmp/new"
cp "$tmp/new" "$req"
reject 'después de la aprobación' gate in_progress
reject 'después de la aprobación' gate "done"
sed '/D1/d' "$req" >"$tmp/new"
cp "$tmp/new" "$req"
reject 'después de la aprobación' gate "done"
git restore "$req"
row 'tests/cobro.py::test_R1' abc123
reject 'hash del commit' gate "done"
valid
tree="$(evidence begin)"
[ "$tree" = "$(git rev-parse 'HEAD^{tree}')" ] || fail 'el árbol no coincide'
report="$tmp/results"
printf '1..1\nok 1 - test_R1\n' >"$report"
evidence verify "$tree" tap "$report" >"$out" || fail 'TAP'
grep -Fq "cobros/R1" "$out" || fail 'sin vínculo a R1'
printf '1..2\nok 1 - otro\nok 2 - test_R1 # SKIP\n' >"$report"
reject 'sin aprobar' evidence verify "$tree" tap "$report"
printf '1..2\nok 1 - test_R1\nok 2 - test_R1\n' >"$report"
reject 'ambiguo' evidence verify "$tree" tap "$report"
printf '<testsuite><testcase name="test_R1" file="otro.py"/></testsuite>\n' >"$report"
reject 'ausente' evidence verify "$tree" junit "$report"
row 'tests/cobro.py::test_R1; tests/cobro.py::otro' "$hash"
reject 'cambió durante' evidence verify "$tree" junit "$report"
tree="$(evidence begin)"
printf '<testsuite><testcase name="test_R1" file="tests/cobro.py"/></testsuite>\n' >"$report"
reject 'otro ausente' evidence verify "$tree" junit "$report"
printf '<testsuite><testcase name="test_R1"/><testcase name="otro"/></testsuite>\n' >"$report"
evidence verify "$tree" junit "$report" >"$out" || fail 'varios casos por requisito'
valid
tree="$(evidence begin)"
printf '%s\n' '{"success":true,"wasInterrupted":false,"numFailedTests":0,"numFailedTestSuites":0,"numPassedTests":1,"testResults":[{"name":"tests/cobro.py","assertionResults":[{"status":"passed","title":"test_R1"}]}]}' >"$report"
evidence verify "$tree" jest "$report" >"$out" || fail 'Jest'
printf '%s\n' '<TestRun><ResultSummary outcome="Passed"><Counters total="1" passed="1" failed="0"/></ResultSummary><Results><UnitTestResult executionId="a" testName="test_R1" outcome="Passed"/></Results></TestRun>' >"$report"
evidence verify "$tree" trx "$report" >"$out" || fail 'TRX'
printf '%s\n' '{"Action":"start","Package":"p"}' '{"Action":"run","Package":"p","Test":"test_R1"}' '{"Action":"pass","Package":"p","Test":"test_R1"}' '{"Action":"pass","Package":"p"}' >"$report"
evidence verify "$tree" go-json "$report" >"$out" || fail 'Go'
# init.sh exige informes nuevos para el cierre y no acredita otra prueba.
cat >> init.config.sh <<'EOF'
HARNESS_PROFILE=eco
TEST_CMD='printf "1..1\nok 1 - %s\n" "$CASE_NAME" >"$HARNESS_TEST_REPORT"'
EOF
sed 's/0\/0/1\/1/' STATUS.md >"$tmp/new"; cp "$tmp/new" STATUS.md
save config
export CASE_NAME=test_R1
bash init.sh >"$out" 2>&1 || fail 'cierre real'
grep -Fq "árbol $(git rev-parse 'HEAD^{tree}')" "$out" || fail 'no se identificó el candidato'
export CASE_NAME=otro
reject 'test_R1 ausente' bash init.sh
# Contrato crítico con un ejecutor real en esta copia desechable. Primero
# se observa la regresión y después se restaura la comprobación de reintentos.
cat >tests/cobro.py <<'PYTEST'
import unittest


class Cobros(unittest.TestCase):
    def test_R1_reintento(self):
        cargos = []
        for clave in ['pedido-1', 'pedido-1']:
            cargos.append(clave)
        self.assertEqual(len(cargos), 1)
PYTEST
if HARNESS_TEST_REPORT="$tmp/red" python3 -I lib/harness/unittest_tap.py discover -s tests -p cobro.py >"$out" 2>&1; then
  fail 'el cobro duplicado debía ser detectado por unittest'
fi
grep -Fq 'AssertionError: 2 != 1' "$out" || fail 'la prueba falló por un motivo distinto'
sed 's/^            cargos.append(clave)/            if clave not in cargos: cargos.append(clave)/' tests/cobro.py >"$tmp/green"
cp "$tmp/green" tests/cobro.py
echo "TEST_CMD='python3 -I lib/harness/unittest_tap.py discover -s tests -p cobro.py'" >>init.config.sh
save deduplicacion
row 'tests/cobro.py::cobro.Cobros.test_R1_reintento' "$(git rev-parse HEAD)"
save traza
bash init.sh >"$out" 2>&1 || fail 'el caso real no quedó vinculado'
grep -Fq 'tests/cobro.py::cobro.Cobros.test_R1_reintento' "$out" || fail 'no se registró el caso real'
# Los cierres ya confirmados y sin política se conservan hasta migrar.
sed '/^evidence:/d; /D1/d; s/2026-12-28/2026-12-29/' "$req" >"$tmp/new"
cp "$tmp/new" "$req"
row 'tests/antigua.py::previa' "$hash"
save historico
gate "done" >"$out" 2>&1 || fail 'histórico sin migrar'
grep -Fq 'histórico sin evidencia importada' "$out" || fail 'advertencia de migración'
HARNESS_EVIDENCE=strict reject 'antigua.py' gate "done"
echo 'PASS: decisiones, referencias de Git, identidad del candidato y evidencia por caso'
