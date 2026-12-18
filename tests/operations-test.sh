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
