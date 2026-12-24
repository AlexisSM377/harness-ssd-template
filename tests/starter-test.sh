#!/usr/bin/env bash
# harness setup: detecta las órdenes del proyecto, las ejecuta y guarda las que funcionan.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-starter.XXXXXX")"
APP="$TMP_DIR/app"
OUT="$TMP_DIR/salida"
REPORTS="$ROOT_DIR/template/lib/harness/reports.py"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  [ ! -f "$OUT" ] || { echo '--- salida ---'; cat "$OUT"; } >&2
  exit 1
}
has() { grep -Fq -- "$1" "$OUT" || fail "falta: $1"; }
hasnt() { if grep -Fq -- "$1" "$OUT"; then fail "sobra: $1"; fi; }
setup() { bash scripts/harness setup "$@" >"$OUT" 2>&1 </dev/null; }
saved() { grep -Fxq -- "$1" init.config.sh || { cat init.config.sh >"$OUT"; fail "no quedó guardado: $1"; }; }
# Proyecto de ejemplo: detect <nombre> <archivo> <contenido> …
detect() {
  local folder="$TMP_DIR/detectar/$1" file
  shift
  mkdir -p "$folder"
  while [ "$#" -gt 0 ]; do
    file="$folder/$1"
    mkdir -p "${file%/*}"
    printf '%s\n' "$2" >"$file"
    shift 2
  done
  (cd "$folder" && python3 -I "$ROOT_DIR/template/lib/harness/starter.py") | tr '\t' '|' >"$OUT" 2>&1 || fail 'detección'
}

unset HARNESS_WORKER HARNESS_PROFILE HARNESS_TEST_REPORT CI TEST_IMPACT_BASE
export GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t.invalid

# ── Qué detecta en cada lenguaje ───────────────────────────────
detect vacio LEEME hola
[ ! -s "$OUT" ] || fail 'un proyecto vacío no tiene órdenes'
detect vitest package.json '{"scripts":{"build":"vite build","lint":"eslint ."},"devDependencies":{"vitest":"3","typescript":"5"}}' tsconfig.json '{}' pnpm-lock.yaml ''
has 'REQUIRED_TOOLS|node pnpm'
has 'INSTALL_CMD|pnpm install --frozen-lockfile'
has 'BUILD_CMD|pnpm run build'
has 'LINT_CMD|pnpm run lint'
has 'TYPECHECK_CMD|pnpm exec tsc --noEmit'
has 'TEST_REPORT_FORMAT|junit'
has 'TEST_CMD|pnpm exec vitest run --reporter=junit --outputFile="$HARNESS_TEST_REPORT"'
detect jest package.json '{"devDependencies":{"jest":"30"}}' package-lock.json '{}'
has 'INSTALL_CMD|npm ci'
has 'TEST_REPORT_FORMAT|jest'
has 'TEST_CMD|npx --no-install jest --ci --json'
detect tsx package.json '{"scripts":{"test":"tsx --test src/*.test.ts"}}' yarn.lock ''
has 'TEST_CMD|bash scripts/test-node --import tsx src/*.test.ts'
detect raro package.json '{"scripts":{"test":"mi-ejecutor"}}'
has 'NOTA|`mi-ejecutor` no se reconoce'
hasnt 'TEST_CMD|'
detect nativo package.json '{"scripts":{"test":"node --test"}}'
has 'TEST_CMD|bash scripts/test-node'
hasnt pnpm # ninguna orden lo usa: no se exige tenerlo
detect uv pyproject.toml '[dependency-groups]
dev = ["pytest", "ruff"]' uv.lock ''
has 'INSTALL_CMD|uv sync --locked'
has 'LINT_CMD|uv run ruff check .'
has 'TEST_CMD|uv run pytest -q --junitxml="$HARNESS_TEST_REPORT"'
detect unittest requirements.txt 'x==1' tests/test_a.py 'import unittest'
has 'TEST_REPORT_FORMAT|tap'
has 'TEST_CMD|.venv/bin/python -I -B lib/harness/unittest_tap.py --project-root discover -s tests'
detect go go.mod 'module demo'
has 'BUILD_CMD|go build ./...'
has 'TEST_REPORT_FORMAT|go-json'
detect php composer.json '{"require-dev":{"pestphp/pest":"3","laravel/pint":"1"}}'
has 'LINT_CMD|vendor/bin/pint --test'
has 'TEST_CMD|vendor/bin/pest --log-junit "$HARNESS_TEST_REPORT"'
detect java pom.xml '<project/>'
has 'NOTA|Java y Kotlin dejan un informe por clase'
# Front y back en carpetas: un solo informe, y cada parte por separado
detect mixto web/package.json '{"devDependencies":{"jest":"30"}}' web/pnpm-lock.yaml '' api/go.mod 'module demo'
has 'REQUIRED_TOOLS|node pnpm go'
has 'BUILD_CMD|(cd api && go build ./...)'
has 'merge-junit "$HARNESS_TEST_REPORT.1" "$HARNESS_TEST_REPORT.2"'
has 'jest-junit'
has 'go-junit'
has 'FRONTEND_DIRS|web'
has 'BACKEND_DIRS|api'
has 'BACKEND_TEST_FORMAT|junit'
mkdir -p "$TMP_DIR/detectar/roto" && echo '{' >"$TMP_DIR/detectar/roto/package.json"
if (cd "$TMP_DIR/detectar/roto" && python3 -I "$ROOT_DIR/template/lib/harness/starter.py") >"$OUT" 2>&1; then fail 'aceptó un manifiesto roto'; fi
has 'No se pudo leer un manifiesto'

# ── Jest y Go traducidos a JUnit, para unirlos con otros ───────
cd "$TMP_DIR"
printf '%s' '{"success":true,"wasInterrupted":false,"numTotalTests":2,"numPassedTests":1,"numFailedTests":0,"numPendingTests":1,"numTodoTests":0,"numFailedTestSuites":0,"numRuntimeErrorTestSuites":0,"numTotalTestSuites":1,"numPassedTestSuites":1,"testResults":[{"name":"a.test.js","status":"passed","assertionResults":[{"fullName":"a <b>","status":"passed"},{"fullName":"c","status":"pending"}]}]}' >jest.json
printf '%s\n' '{"Action":"start","Package":"p"}' '{"Action":"run","Package":"p","Test":"TestA"}' '{"Action":"pass","Package":"p","Test":"TestA"}' '{"Action":"pass","Package":"p"}' >go.json
for kind in jest go; do
  HARNESS_TEST_REPORT="$TMP_DIR/$kind.xml" python3 -I "$REPORTS" "$kind-junit" "$kind.json" >"$OUT" 2>&1 || fail "$kind a JUnit"
done
HARNESS_TEST_REPORT="$TMP_DIR/todo.xml" python3 -I "$REPORTS" merge-junit jest.xml go.xml >"$OUT" 2>&1 || fail 'unir los dos'
[ "$(bash "$ROOT_DIR/template/scripts/validate-test-report" junit todo.xml)" = 2 ] || fail 'deben contar dos aprobadas'

# ── La orden, sobre un proyecto instalado ──────────────────────
mkdir -p "$APP"
bash "$ROOT_DIR/apply-template.sh" "$APP" demo >"$OUT" 2>&1 || fail 'instalar'
cd "$APP"
git init -q
setup || fail 'sin código no debe fallar'
has 'Todavía no hay código'
bash init.sh --harness-only >"$OUT" 2>&1 || true
hasnt 'Comandos sin configurar'
if setup --otra; then fail 'aceptó una opción desconocida'; fi

if ! command -v node >/dev/null 2>&1 || ! node -e 'process.exit(process.versions.node.split(".")[0] < 20 ? 1 : 0)'; then
  echo 'SKIP: Node 20 no está instalado; no se prueban test-node ni el guardado'
  exit 0
fi
printf '{"name":"demo","type":"module","scripts":{"test":"node --test"}}\n' >package.json
cat >suma.test.js <<'JS'
import { describe, it, test } from "node:test";
import assert from "node:assert/strict";
import { existsSync } from "node:fs";
describe("R1: suma", () => {
  describe("enteros", () => it("dos y dos", () => assert.equal(2 + 2, 4)));
  it("cero", () => assert.equal(0 + 0, 0));
});
test("R2: resta", async (t) => {
  await t.test("tres menos uno", () => assert.equal(3 - 1, 2));
});
test("sin roto", () => assert.equal(existsSync("roto"), false));
JS
bash init.sh --harness-only >"$OUT" 2>&1 || true
has 'Comandos sin configurar: bash scripts/harness setup'

# Sin terminal solo enseña lo que haría
cp init.config.sh "$TMP_DIR/antes"
setup || fail 'enseñar el plan'
has 'No se ha guardado nada'
cmp -s init.config.sh "$TMP_DIR/antes" || fail 'cambió la configuración sin permiso'
if HARNESS_WORKER=x setup --apply; then fail 'un agente del equipo no configura el proyecto'; fi

# Una prueba que falla no se guarda
touch roto
if setup --apply; then fail 'debía avisar de que las pruebas fallan'; fi
has '✗ TEST_CMD falla y no se guarda'
if grep -q '^TEST_CMD=.*test-node' init.config.sh; then fail 'guardó unas pruebas que fallan'; fi
rm roto
setup --apply || fail 'guardar lo que funciona'
has 'pruebas aprobadas: 4'
saved 'TEST_REPORT_FORMAT="junit"'
saved 'TEST_CMD="bash scripts/test-node"'
bash scripts/harness check >"$OUT" 2>&1 || fail 'harness check con lo guardado, sin perfil elegido'
has 'Pruebas acreditadas: 4'

# Un comando que no usa la ruta directamente también la recibe sin perfil elegido
sed -i.bak 's/^TEST_CMD=.*/TEST_CMD='"'"'printf "1..1\\nok 1 - x\\n" >"$HARNESS_TEST_REPORT.1" \&\& mv "$HARNESS_TEST_REPORT.1" "$HARNESS_TEST_REPORT"'"'"'/; s/^TEST_REPORT_FORMAT=.*/TEST_REPORT_FORMAT="tap"/' init.config.sh
bash scripts/harness check >"$OUT" 2>&1 || fail 'pruebas opcionales con informe'
has 'Pruebas acreditadas: 1'
[ ! -e .1 ] || fail 'dejó el informe dentro del proyecto'
mv init.config.sh.bak init.config.sh

# Falla sin escribir nada: tampoco se guarda
printf '{"name":"demo","type":"module","scripts":{"test":"node --test","lint":"exit 1"}}\n' >package.json
if setup --apply; then fail 'guardó un lint que falla en silencio'; fi
has '✗ LINT_CMD falla y no se guarda'
printf '{"name":"demo","type":"module","scripts":{"test":"node --test"}}\n' >package.json

# Repetirla respeta lo que ya hay
cp init.config.sh "$TMP_DIR/antes"
setup --apply || fail 'repetir'
has 'ya lo configuraste, se respeta'
# oxfmt se busca en el proyecto y en el PATH: solo avisa si falta de verdad
if [ -n "$(bash scripts/format --missing)" ]; then has 'Falta el formateador oxfmt'; fi
cmp -s init.config.sh "$TMP_DIR/antes" || fail 'cambió lo que ya estaba configurado'

# El informe TAP de Node rechaza los grupos, y dice cómo resolverlo
node --test --test-reporter=tap >"$TMP_DIR/node.tap" 2>/dev/null || fail 'node --test'
if bash scripts/validate-test-report tap "$TMP_DIR/node.tap" >"$OUT" 2>&1; then fail 'contó grupos como pruebas'; fi
has 'scripts/test-node'

# test-node en una carpeta: una prueba que falla sale con error y no se acredita
mkdir -p api && cp suma.test.js api/ && touch api/roto
if HARNESS_TEST_REPORT="$TMP_DIR/node.xml" bash scripts/test-node -C api >"$OUT" 2>&1; then fail 'test-node ocultó un fallo'; fi
if bash scripts/validate-test-report junit "$TMP_DIR/node.xml" >"$OUT" 2>&1; then fail 'acreditó un informe con fallos'; fi
rm api/roto
HARNESS_TEST_REPORT="$TMP_DIR/node.xml" bash scripts/test-node -C api >"$OUT" 2>&1 || fail 'test-node -C'
[ "$(bash scripts/validate-test-report junit "$TMP_DIR/node.xml")" = 4 ] || fail 'test-node -C debe contar cuatro'

echo 'PASS: detección, prueba y guardado de las órdenes del proyecto'
