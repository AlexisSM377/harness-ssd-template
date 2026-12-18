#!/usr/bin/env bash
# Ventanas observadas y exportaciones administrativas sin cuentas ni red.
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -m 700 "$tmp"/{home,app,bin,inbox}
export HOME="$tmp/home" PATH="$tmp/bin:$PATH"
unset HARNESS_SPEND_POLICY
bash "$repo/apply-template.sh" "$tmp/app" demo >/dev/null
cd "$tmp/app"
git init -q
# También en Bash 3.2, cada unset debe recibir un único nombre de variable.
export OPENAI_API_KEY=simulada ANTHROPIC_BASE_URL=simulada
while read -r key; do unset "$key"; done < <(python3 -I lib/harness/subscriptions.py overrides)
[ -z "${OPENAI_API_KEY+x}${ANTHROPIC_BASE_URL+x}" ] || exit 1
team() { bash scripts/harness team "$@"; }
deny() { if "$@" >"$tmp/output" 2>&1; then echo "Se permitió una lectura inválida"; exit 1; fi; }
cat >"$tmp/bin/codex" <<'PY'
#!/usr/bin/env python3
import sys,json,time,os
if sys.argv[1:] == ['login','status']:
    print('Logged in using ChatGPT')
    sys.exit()
assert sys.argv[1:3] == ['app-server','--stdio']
assert json.loads(input())['method']=='initialize'
print('{"id":1,"result":{}}',flush=True)
assert json.loads(input())['method']=='initialized'
assert json.loads(input())['method']=='account/rateLimits/read'
row=dict(usedPercent=int(os.environ.get('USED','22')),windowDurationMins=10080,resetsAt=int(time.time())+600)
print(json.dumps(dict(id=2,result=dict(accountId='privado',ordinaryUsageAllowed=True,rateLimits=dict(primary=row,secondary=None)))),flush=True)
PY
cat >"$tmp/bin/claude" <<'SH2'
#!/usr/bin/env bash
[ "$1" = auth ] || exit 1
echo '{"loggedIn":true,"authMethod":"claude.ai","apiProvider":"firstParty"}'
SH2
chmod +x "$tmp"/bin/*
guard() { python3 -I lib/harness/subscriptions.py guard "$1"; }
team quota refresh codex >"$tmp/limits"
grep -q 'disponible 78%' "$tmp/limits"
deny guard codex
team quota codex included 10 >/dev/null
guard codex
state="$HOME/.local/state/harness/subscriptions"
if grep -R privado "$state"; then exit 1; fi
USED=100 team quota refresh codex >/dev/null
deny guard codex
USED=101 deny team quota refresh codex
deny guard codex
python3 - "$state/codex.limits.json" <<'PY'
import sys,json
from pathlib import Path
p=Path(sys.argv[1])
d=json.loads(p.read_bytes())
d["at"]-=100
p.write_text(json.dumps(d))
PY
guard codex
reset=$(($(date +%s)+600))
team quota claude included 10 >/dev/null
team quota import claude <<<"{\"rate_limits\":{\"five_hour\":{\"used_percentage\":100,\"resets_at\":$reset}}}"
deny guard claude
deny team quota import claude <<< '{"rate_limits":{}}'
deny guard claude
team quota import claude <<<"{\"rate_limit_info\":{\"status\":\"allowed\",\"isUsingOverage\":false,\"unifiedWindows\":{\"seven_day\":{\"utilization\":0.23,\"resetsAt\":$reset,\"status\":\"allowed\"}}}}"
team quota >"$tmp/limits"
grep -q 'disponible 77%' "$tmp/limits"
guard claude
echo "TEAM_RECEIPT_DIR='$tmp/inbox'" >>init.config.sh
cat >"$tmp/inbox/openai-costs.json" <<'JSON'
{"data":[{"start_time":1704067200,"end_time":1704153600,"results":[{"object":"organization.costs.result","amount":{"currency":"usd","value":1.12345}}]}],"has_more":false}
JSON
cat >"$tmp/inbox/anthropic-costs.json" <<'JSON'
{"data":[{"starting_at":"2024-01-01T00:00:00Z","ending_at":"2024-01-02T00:00:00Z","results":[{"amount":"123.456","currency":"USD"}]}],"has_more":false}
JSON
team report >"$tmp/report"
grep -q 'openai · 1.12345 USD' "$tmp/report"
grep -q 'anthropic · 1.23456 USD' "$tmp/report"
[ ! -f .agent-team/usage/rounds.tsv ]
sed 's/"has_more":false/"has_more":true/' "$tmp/inbox/openai-costs.json" >"$tmp/bad"
mv "$tmp/bad" "$tmp/inbox/openai-costs.json"
deny team report
echo 'PASS: cuotas sin inferencia, caducidad, límites y costes de organización'
