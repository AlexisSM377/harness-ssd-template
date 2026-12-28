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
jest_cases() {
  local pair
  {
    echo "FAIL tests/demo.test.js${duration:-}"
    if [ -n "${with_console:-}" ]; then
      printf '  ● Console\n\n    console.log\n      debug\n    console.error\n      FAIL falso\n      ● otro\n'
    fi
    for pair in "$@"; do
      printf '  ● total %s\n    Expected: 42\n    Received: %s\n' "${pair%:*}" "${pair#*:}"
    done
    if [ -n "${footer:-}" ]; then printf 'Test Suites: 1 failed, 1 total\nTests: 2 failed, 2 total\n'; fi
  } | failure_signature 19 - raw
}
cases="$(jest_cases A:41 B:43)"
[ "$cases" = "$(jest_cases B:43 A:41)" ]
[ "$cases" = "$(with_console=1 jest_cases B:43 A:41)" ]
[ "$cases" != "$(jest_cases B:41 A:43)" ]
[ "$cases" != "$(jest_cases A:41 B:43 B:43)" ]
[ "$(footer=1 jest_cases A:41 B:43)" = "$(footer=1 duration=' (6.25 s)' jest_cases B:43 A:41)" ]
rust_assert() {
  printf "thread 'total' panicked at src/lib.rs:32:8:\nassertion left == right failed\n  left: %s\n right: %s\n" "$1" "$2" | failure_signature 19 - raw
}
rust="$(rust_assert 41 42)"
[ "$rust" = "$(rust_assert 41 42)" ]
[ "$rust" != "$(rust_assert 43 42)" ]
[ "$rust" != "$(rust_assert 41 44)" ]
panic_signature() {
  printf 'thread total (%s) panicked at src/lib.rs:9:5:\ncalled `Result::unwrap()` on an `Err` value: %s\n' "$1" "$2" |
    failure_signature 19 - raw
}
timeout="$(panic_signature 1 Timeout)"
[ "$timeout" = "$(panic_signature 2 Timeout)" ]
[ "$timeout" != "$(panic_signature 1 NotFound)" ]
panic_lines() {
  printf 'thread total panicked at src/lib.rs:9:5:\nrequest failed:\n  reason: %s\n  peer: %s\nnote: %s\nstack backtrace:\n  0: error at %s\n' "$1" "$2" "$3" "$3" |
    failure_signature 19 - raw
}
request="$(panic_lines Timeout db 1)"
[ "$request" = "$(panic_lines Timeout db 2)" ]
[ "$request" != "$(panic_lines NotFound db 1)" ]
[ "$request" != "$(panic_lines Timeout api 1)" ]
if printf 'thread total panicked at src/lib.rs:9:5:\nrequest failed:\nnote: debug\n' | failure_signature 19 - raw >/dev/null; then exit 1; fi
if printf 'thread total panicked at src/lib.rs:9:5:\nrequest failed:\n  reason: %09000d\n' 1 | failure_signature 19 - raw >/dev/null; then exit 1; fi
single_value() {
  printf 'FAIL demo.test.js\n  ● activo\n    expect(received).%s()\n    Received: %s\n' "$1" "$2" |
    failure_signature 19 - raw
}
truthy="$(single_value toBeTruthy 0)"
[ "$truthy" = "$(single_value toBeTruthy 0)" ]
[ "$truthy" != "$(single_value toBeTruthy false)" ]
[ "$truthy" != "$(single_value not.toBeTruthy 0)" ]
for method in toBeFalsy toBeDefined toBeUndefined toBeNull toBeNaN; do
  single_value "$method" 1 >/dev/null
done
if single_value toEqual 0 >/dev/null; then exit 1; fi
if single_value toBeTruthy '' >/dev/null; then exit 1; fi
for broken in 'FAIL demo.js\n  ● Console' 'FAIL demo.js\n  ● Console\n    console.log\n      debug\n  ● total' \
  'thread total panicked at src/lib.rs:9:5:' 'thread total panicked at src/lib.rs:9:5:\nnote: run with RUST_BACKTRACE=1'; do
  if printf '%b\n' "$broken" | failure_signature 19 - raw >/dev/null; then exit 1; fi
done
console_case() {
  printf 'FAIL demo.js\n  ● Console\n    Expected: 1\n    Received: %s\n' "$1" | failure_signature 19 - raw
}
[ "$(console_case 2)" != "$(console_case 3)" ]
for broken in '● total A\nExpected: 42\nReceived: 41' 'FAIL demo.js\n● total A\n● total B' 'FAIL demo.js\n● total A\nReceived: 41' 'assertion failed\nleft: 41' 'left: 41\nright: 42'; do
  if printf '%b\n' "$broken" | failure_signature 19 - raw >/dev/null; then exit 1; fi
done
grouped() {
  local test
  {
    echo '  test falló (exit 19)'
    for test in "$@"; do
      printf '    FAIL tests/%s.test.js > total\n    Expected: 42\n    Received: wrong-%s\n' "$test" "$test"
    done
  } | failure_signature 19 -
}
ab="$(grouped A B)"
[ "$ab" = "$(grouped B A)" ]
[ "$ab" != "$(grouped B A A)" ]
[ "$(comparison 'FAIL test' 42 "$(printf '%0220d-alpha' 1)")" != \
  "$(comparison 'FAIL test' 42 "$(printf '%0220d-beta' 1)")" ]
multiline() {
  printf 'FAIL tests/demo.test.js\n- Expected\n+ Received\n-   "amount": 42\n+   "amount": %s\n' "$1" | failure_signature 19 - raw
}
[ "$(multiline 43)" != "$(multiline 44)" ]
[ "$(multiline 44)" = "$(multiline 44)" ]
indented() {
  printf 'FAIL test\nExpected:\n  amount: 42\nReceived:\n  amount: %s\n' "$1" | failure_signature 19 - raw
}
[ "$(indented 1)" != "$(indented 2)" ]
if printf 'FAIL test\n- Expected\n' | failure_signature 19 - raw >/dev/null; then exit 1; fi
if printf 'FAIL test\n- Expected\n+ Received\n' | failure_signature 19 - raw >/dev/null; then exit 1; fi
if printf 'FAIL test\nExpected: 1\nReceived:\n' | failure_signature 19 - raw >/dev/null; then exit 1; fi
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
  # Aísla los límites manuales del tamaño del equipo que ejecuta CI.
  export HARNESS_RESOURCE_PROFILE=off HARNESS_WORKER=1 WORKER_JOBS=2 WORKER_CPU_SECONDS=30
  if [ "$(uname -s)" = Linux ]; then export WORKER_VMEM_MIB=512; fi
  worker_limits
  [ "$HARNESS_BUILD_JOBS" = 2 ] && [ "$CARGO_BUILD_JOBS" = 2 ] && [ "$CMAKE_BUILD_PARALLEL_LEVEL" = 2 ] || exit 1
  [ "$(ulimit -t)" = 30 ]
  if [ "$(uname -s)" = Linux ]; then [ "$(ulimit -v)" = 524288 ]; fi
)
if HARNESS_WORKER=1 WORKER_JOBS=invalid worker_limits 2>/dev/null; then exit 1; fi
printf 'PASS: informes por caso y límites por proceso verificados\n'
