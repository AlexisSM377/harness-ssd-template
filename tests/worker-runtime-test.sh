#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../template"
source scripts/worker-runtime
check_context() {
  printf '%s\n' "$2" | awk -v expected="$1" "$(failure_filter)"'
    {s=plain($0); if ((!quiet(s) && failing(s)) != expected) {print "FAIL: " s; exit 1}}
  '
}
check_context 0 '100% tests passed, 0 tests failed out of 12'
check_context 1 '92% tests passed, 1 tests failed out of 12'
check_context 1 '17% tests passed, 10 tests failed out of 12'
check_context 0 'Passed! - Failed: 0, Passed: 12, Skipped: 0'
comparison() {
  failure_signature 19 <(printf '  test falló (exit 19)\n    %s\n    Expected: %s\n    Received: %s\n' "$1" "$2" "$3")
}
alpha="$(comparison 'FAIL test' 42 alpha)"
[ "$alpha" = "$(comparison 'FAIL test' 42 alpha)" ]
[ "$alpha" != "$(comparison 'FAIL test' 42 beta)" ]
[ "$alpha" != "$(comparison 'FAIL test' 43 alpha)" ]
if comparison 'PASS test' 42 alpha >/dev/null; then exit 1; fi
tmp="$(mktemp -d "${TMPDIR:-/tmp}/harness-runtime.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
report="$tmp/report"
check_report() { bash scripts/validate-test-report "$1" "$report"; }
reject() {
  if check_report "$1" >/dev/null 2>&1; then echo "Se aceptó un informe inválido: $(cat "$report")" >&2; exit 1; fi
}
for bad in 'ok 1\n1..1\n# tests 2' 'ok 1\n1..1\n# skipped 1' 'ok 1\n1..1\n# todo 1' '1' '1..0' '1..1\nok 1 # SKIP' 'ok 1\nnot ok 2\n1..2' 'ok 1\n1..2' 'ok 1\n1..1\nBail out!' 'ok 1\n1..1\n# cancelled 1'; do
  printf '%b\n' "$bad" >"$report"
  reject tap
done
printf 'TAP version 13\nok 1 - correcto\nok 2 - pendiente # SKIP\n1..2\n' >"$report"
[ "$(check_report tap)" = 1 ]
if command -v node >/dev/null; then
  printf '%s\n' '{"success":true,"wasInterrupted":false,"numFailedTests":0,"numFailedTestSuites":0,"numPassedTests":1,"testResults":[{"assertionResults":[{"status":"passed","title":"demo"}]}]}' >"$report"
  [ "$(check_report jest)" = 1 ]
  sed 's/"numPassedTests":1/"numPassedTests":2/' "$report" >"$report.tmp"
  mv "$report.tmp" "$report"
  reject jest
  cat >"$report" <<'JSON'
{"success":true,"wasInterrupted":false,"numFailedTests":0,"numFailedTestSuites":0,"numPassedTests":1,"numPendingTests":1,"numTodoTests":1,"numTotalTests":3,"numTotalTestSuites":2,"numPassedTestSuites":1,"numPendingTestSuites":1,"testResults":[{"status":"passed","assertionResults":[{"status":"passed","title":"ok"},{"status":"todo"}]},{"status":"skipped","assertionResults":[{"status":"pending"}]}]}
JSON
  [ "$(check_report jest)" = 1 ]
  cp "$report" "$report.valid"
  for field in numTotalTests numTotalTestSuites numPendingTests numTodoTests numPassedTestSuites numPendingTestSuites; do
    sed "s/$field\":./$field\":9/" "$report.valid" >"$report"
    reject jest
  done
  if node -e 'require("node:test")' >/dev/null 2>&1; then
    echo "require('node:test')('demo', () => {})" >"$tmp/demo.test.js"
    node --test --test-reporter=tap "$tmp/demo.test.js" >"$report"
    [ "$(check_report tap)" = 1 ]
  fi
fi

(
  export HARNESS_WORKER=1 WORKER_JOBS=2 WORKER_CPU_SECONDS=30
  if [ "$(uname -s)" = Linux ]; then export WORKER_VMEM_MIB=512; fi
  worker_limits
  [ "$HARNESS_BUILD_JOBS" = 2 ] && [ "$CARGO_BUILD_JOBS" = 2 ] && [ "$CMAKE_BUILD_PARALLEL_LEVEL" = 2 ] || exit 1
  [ "$(ulimit -t)" = 30 ]
  if [ "$(uname -s)" = Linux ]; then [ "$(ulimit -v)" = 524288 ]; fi
)
if HARNESS_WORKER=1 WORKER_JOBS=invalid worker_limits 2>/dev/null; then exit 1; fi
printf 'PASS: informes por caso y límites por proceso verificados\n'
