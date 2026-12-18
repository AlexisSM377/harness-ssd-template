#!/usr/bin/env bash
# Los clientes de prueba fallan si reciben una consulta con credenciales de API.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
temp="$(mktemp -d)"
trap 'rm -rf "$temp"' EXIT
mkdir "$temp/app" "$temp/bin" "$temp/home"
bash "$root/apply-template.sh" "$temp/app" demo >/dev/null
cd "$temp/app"
git init -q
export PATH="$temp/bin:$PATH" HOME="$temp/home" CALLS="$temp/calls"
unset HARNESS_SPEND_POLICY HARNESS_PROFILE
while read -r key; do unset "$key"; done < <(python3 -I lib/harness/subscriptions.py overrides)
cat >"$temp/bin/claude" <<'MOCK'
#!/usr/bin/env bash
if [ "$1" = auth ]; then
  printf '{"loggedIn":true,"authMethod":"%s","apiProvider":"firstParty"}\n' "${METHOD:-claude.ai}"
  exit
fi
echo claude >> "$CALLS"
if [ -n "${LIMIT:-}" ]; then echo "Usage limit reached" >&2; exit 1; fi
[ -z "${BREAK:-}" ] || exit 9
echo '{"type":"result","subtype":"success","is_error":false,"result":"OK","usage":{"input_tokens":5,"output_tokens":1},"total_cost_usd":0.01,"modelUsage":{"mini":{"provider":"firstParty","costBasis":"list"}}}'
MOCK
cat >"$temp/bin/codex" <<'MOCK'
#!/usr/bin/env bash
if [ "$1" = login ]; then echo 'Logged in using ChatGPT' >&2; exit; fi
echo codex >> "$CALLS"
[[ "$*" == *'forced_login_method="chatgpt"'* ]] || exit 8
echo '{"type":"turn.started"}'
echo '{"type":"item.completed","item":{"type":"agent_message","text":"OK"}}'
echo '{"type":"turn.completed","usage":{"input_tokens":10,"cached_input_tokens":4,"output_tokens":2}}'
MOCK
chmod +x "$temp/bin/claude" "$temp/bin/codex"
cat >docs/team-models.json <<'JSON'
{"claude":{"light":"mini","standard":"base","complex":"large"},
"codex":{"light":"tiny","standard":"base","complex":"large"}}
JSON
echo '[{"name":"demo","files_affected":["src/demo.js"]}]' >feature_list.json
cat >.claude/agent-team.md <<'TEAM'
| [x] | claude |
| [x] | codex |
- [x] Aprobado por humano (fecha: 2026-12-18)
TEAM
team() { bash scripts/agent-team "$@"; }
denied() { if team "$@" >"$temp/reject" 2>&1; then echo "FAIL $*"; exit 1; fi; }
ask() { team query demo "$1" <<< 'pregunta-privada' >"$temp/reply"; grep -qx OK "$temp/reply"; }
denied query demo auto <<< pregunta
team quota >"$temp/quota"
grep -q 'claude · cuota sin verificar' "$temp/quota"
[ ! -e "$HOME/.local/state/harness/subscriptions" ]
denied quota claude included 0
denied quota claude included 1441
team quota claude included 10 >/dev/null
team quota codex included 10 >/dev/null
denied omniroute
denied query demo openrouter <<< pregunta
denied query demo omniroute <<< pregunta
METHOD=api_key denied query demo claude <<< pregunta
OPENAI_API_KEY=api-privada denied query demo auto <<< pregunta
ANTHROPIC_BASE_URL=http://example.invalid denied query demo claude <<< pregunta
[ ! -e "$CALLS" ] && [ ! -e .agent-team/usage/rounds.tsv ] || exit 1
ask auto
grep -qx claude "$CALLS"
team quota claude exhausted >/dev/null
denied query demo claude <<< pregunta
ask auto
[ "$(tail -1 "$CALLS")" = codex ]
team quota codex exhausted >/dev/null
denied query demo auto <<< pregunta
[ "$(wc -l <"$CALLS")" -eq 2 ]
[ "$(wc -l <.agent-team/usage/rounds.tsv)" -eq 2 ]
team quota claude included 10 >/dev/null
team quota codex included 10 >/dev/null
# La misma pregunta no se reenvía después de perder una respuesta.
BREAK=1 denied query demo auto <<< pregunta
[ "$(wc -l <"$CALLS")" -eq 3 ]
[ "$(wc -l <.agent-team/usage/rounds.tsv)" -eq 3 ]
BREAK=1 denied query demo claude <<< pregunta
# Tres muestras de Claude, dos fallidas. Se prefiere Codex.
ask auto
[ "$(tail -1 "$CALLS")" = codex ]
echo '{"codex":{"tiny":{"input":2,"cache_read":1,"output":5}},"reference":{"input":3,"cache_read":1,"output":5}}' >docs/team-rates.json
team report >"$temp/report"
grep -q 'Equivalente estimado · codex / tiny · 2 muestra(s) · 0.000052 USD' "$temp/report"
grep -q 'Pendientes: 5' "$temp/report"
grep -q '30 tokens observados en 3 pendientes' "$temp/report"
grep -q 'Ahorro estimado frente a la tarifa de referencia · 0.000012 USD' "$temp/report"
grep -q 'importe desconocido' "$temp/report"
grep -q 'list 0.01 USD' "$temp/report"
if grep -R -E 'pregunta-privada|api-privada' .agent-team; then exit 1; fi
quota="$HOME/.local/state/harness/subscriptions"
echo '{"state":"included","extra_usage":false,"auto_recharge":false,"valid_until":1}' >"$quota/claude.json"
chmod 644 "$quota/codex.json"
denied query demo auto <<< pregunta
[ "$(wc -l <"$CALLS")" -eq 5 ]
team quota claude included 10 >/dev/null
team model demo query auto >"$temp/model"
grep -q '^claude' "$temp/model"
LIMIT=1 denied query demo claude <<< pregunta
team quota >"$temp/quota"
grep -q 'claude · cuota agotada' "$temp/quota"
denied query demo claude <<< pregunta
[ "$(wc -l <"$CALLS")" -eq 6 ]
# Un recibo de inclusión se exige incluso con la cuota confirmada.
mkdir -m 700 "$temp/receipts"
echo "TEAM_RECEIPT_DIR='$temp/receipts'" >>init.config.sh
id="$(head -1 .agent-team/usage/rounds.tsv | cut -f1)"
printf '{"round_id":"%s","client":"claude","provider":"anthropic","model":"mini","input_tokens":5,"output_tokens":1,"receipt_id":"r-1","basis":"included","cost_micro_usd":2}\n' "$id" >"$temp/receipts/$id.json"
denied report
sed 's/"cost_micro_usd":2/"cost_micro_usd":0/' "$temp/receipts/$id.json" >"$temp/fixed"
mv "$temp/fixed" "$temp/receipts/$id.json"
team report >"$temp/settled"
grep -q 'cubierto por suscripción según recibo' "$temp/settled"
grep -q 'Pendientes: 5' "$temp/settled"
id="$(sed -n '3p' .agent-team/usage/rounds.tsv | cut -f1)"
cat >"$temp/receipts/$id.claude.json" <<'DATA'
{"type":"result","subtype":"success","is_error":false,"result":"privado","usage":{"input_tokens":7,"output_tokens":3},"modelUsage":{"mini":{"provider":"firstParty"}}}
DATA
team report >"$temp/automatic"
grep -q '7 entrada, 3 salida · importe desconocido' "$temp/automatic"
if grep -q privado ".agent-team/usage/$id/observed.json"; then exit 1; fi
(
  source scripts/team-control
  export SPEND_POLICY=subscription
  max_parallel() { echo 4; }
  cpu_count() { echo 4; }
  config_value() { if [ "$1" = TEAM_LOAD_CEILING_PERCENT ]; then echo 0; fi; }
  free_ram_mib() { echo "$RAM"; }
  RAM=2048
  [ "$(admission_limit)" = 2 ]
  RAM=4096
  [ "$(admission_limit)" = 4 ]
)
bash "$root/tests/agent-team-test.sh" revision subscription
echo 'PASS: suscripciones, cuota, historial y relevo sin uso de servicios externos'
