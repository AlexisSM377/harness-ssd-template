#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
tmp="$(cd "$tmp" && pwd -P)"
mkdir "$tmp/home" "$tmp/graph" "$tmp/bin"
unset CI HARNESS_FRESH HARNESS_PROFILE HARNESS_WORKER HARNESS_TEAM_BASE TEST_IMPACT_BASE
export HOME="$tmp/home" GRAPHIFY_OUT="$tmp/graph" COUNTER="$tmp/cases"
export PATH="$tmp/bin:$PATH" TEST_MODULES=1
git init -q "$tmp/app"
bash "$root/apply-template.sh" "$tmp/app" demo >/dev/null
cd "$tmp/app"
mkdir -p src/{lib,api,web,extra,solo} tests
for name in lib api web extra solo; do
  touch "src/$name/input" "tests/$name"
done
cat >docs/test-modules.json <<'JSON'
{
  "lib": {"paths":["src/lib"],"tests":["tests/lib"],"depends_on":[]},
  "api": {"paths":["src/api"],"tests":["tests/api"],"depends_on":["lib"]},
  "web": {"paths":["src/web"],"tests":["tests/web","tests/api"],"depends_on":["api"]},
  "extra": {"paths":["src/extra"],"tests":["tests/extra"],"depends_on":[]},
  "solo": {"paths":["src/solo"],"tests":["tests/solo"],"depends_on":[]}
}
JSON
echo '[]' >feature_list.json
echo '.toolchain' >>.gitignore
echo 'v1' >.toolchain
cat >>init.config.sh <<'CONFIG'
HARNESS_PROFILE=eco
HARNESS_RESOURCE_PROFILE=eco
TEST_MODULES=1
RECEIPT_FILES=".toolchain"
RECEIPT_TOOLS="demo-compiler"
TEST_CMD='bash run-cases.sh total'
IMPACT_TEST_CMD='bash run-cases.sh'
CONFIG
cat >run-cases.sh <<'RUN'
printf '%s\n' "$*" >>"$COUNTER"
printf '1..1\nok 1 - caso\n' >"$HARNESS_TEST_REPORT"
RUN
printf '#!/bin/sh\ntouch "%s/ejecutado"\n' "$tmp" >"$tmp/bin/demo-compiler"
chmod +x "$tmp/bin/demo-compiler"
commit() { git add -A; git -c user.name=test -c user.email=test@localhost commit -qm fixture; }
commit
impact() { bash scripts/test-impact; }
fallback() { if impact >"$tmp/error"; then echo 'Se esperaba suite completa'; cat "$tmp/error"; exit 1; fi; }
check() {
  local expected="$1"
  shift
  : >"$COUNTER"
  bash scripts/harness check --brief "$@" >"$tmp/out" || { cat "$tmp/out"; exit 1; }
  [ "$(cat "$COUNTER")" = "$expected" ] || { cat "$COUNTER" "$tmp/out"; exit 1; }
}
echo edit >src/lib/input
[ "$(impact)" = $'tests/api\ntests/lib\ntests/web' ]
CRITICAL_PATHS='src/lib/*' fallback
TEST_IMPACT_BASE=sin-base fallback
git branch alcance
git tag alcance
TEST_IMPACT_BASE=alcance fallback
mkdir "$tmp/privado"
TMPDIR="$tmp/privado" impact >"$tmp/out"
TMPDIR="$tmp/privado" CRITICAL_PATHS='src/lib/*' fallback
[ -z "$(ls -A "$tmp/privado")" ]
echo 'PASS: una base inexistente o ambigua impide filtrar y se retiran los temporales'
cat >"$GRAPHIFY_OUT/graph.json" <<JSON
{"built_at_commit":"$(git rev-parse HEAD)","nodes":[{"id":1,"source_file":"src/lib/input"},{"id":2,"source_file":"src/extra/input"}],"links":[{"source":2,"target":1}]}
JSON
[ "$(impact)" = $'tests/api\ntests/extra\ntests/lib\ntests/web' ]
check 'tests/api tests/extra tests/lib tests/web'
check ''
grep -q 'pruebas ejecutadas ahora 0' "$tmp/out"
echo 'v2' >.toolchain
check 'tests/api tests/extra tests/lib tests/web'
echo '# nueva versión' >>"$tmp/bin/demo-compiler"
check 'tests/api tests/extra tests/lib tests/web'
[ ! -e "$tmp/ejecutado" ]
check total --fresh
CI=true check total
echo 'PASS: cierre transitivo, ampliación con Graphify, recibos por herramienta y entradas, CI y verificación fresca'
cp "$GRAPHIFY_OUT/graph.json" "$tmp/graph-original"
sed 's/"links":/"edges":/' "$tmp/graph-original" >"$GRAPHIFY_OUT/graph.json"
[ "$(impact)" = $'tests/api\ntests/extra\ntests/lib\ntests/web' ]
sed "s/$(git rev-parse HEAD)/$(git rev-parse --short=12 HEAD)/;s/\"links\":/\"directed\":false,\"links\":/;s/\"source\":2,\"target\":1/\"source\":1,\"target\":2/" \
  "$tmp/graph-original" >"$GRAPHIFY_OUT/graph.json"
[ "$(impact)" = $'tests/api\ntests/extra\ntests/lib\ntests/web' ]
for replacement in \
  's|"id":2|"id":1,"source_file":"src/web/input"},{"id":2|' \
  's/"id":2/"id":3,"id":2/' \
  's/"source":2/"source":true/' \
  's/"source":2/"source":99/' \
  's/"links":/"directed":0,"links":/' \
  's/"source_file":"src\/extra\/input"/"source_file":null/' \
  's/"source_file":"src\/lib\/input"/"source_file":"src\/web\/input"/' \
  's/,"links":.*/}/' \
  's/"links":.*/"links":{}}/' \
  's/"links":/"edges":[],"links":/'; do
  sed "$replacement" "$tmp/graph-original" >"$GRAPHIFY_OUT/graph.json"
  fallback
done
echo 'PASS: un grafo ambiguo o mal formado no excluye consumidores'
sed "s/$(git rev-parse HEAD)/0000000000000000000000000000000000000000/" "$tmp/graph-original" >"$GRAPHIFY_OUT/graph.json"
fallback
check total
echo '{' >"$GRAPHIFY_OUT/graph.json"
fallback
rm "$GRAPHIFY_OUT/graph.json"
touch src/lib/tool.toml
fallback
check total
rm src/lib/tool.toml
touch sin-mapa
fallback
rm sin-mapa
echo cambio >>docs/test-modules.json
fallback
git restore docs/test-modules.json src/lib/input
sed 's/\["lib"\]/["ausente"]/' docs/test-modules.json >"$tmp/changed"
cp "$tmp/changed" docs/test-modules.json
commit
echo edit >src/lib/input
fallback
echo 'PASS: mapa incierto, grafo antiguo, configuración compartida y rutas ajenas amplían la prueba'
