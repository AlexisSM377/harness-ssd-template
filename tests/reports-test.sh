#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/../template" && pwd)"
command -v python3 >/dev/null || { echo 'SKIP: adaptadores requieren Python 3'; exit 0; }
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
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
