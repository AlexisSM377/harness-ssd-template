#!/usr/bin/env bash
# scripts/format y .claude/hooks/format con formateadores falsos (sin red):
# reparto por lenguaje, exclusiones del harness, --check, avisos y el hook.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-format-test.XXXXXX")"
OUTPUT_FILE="$TMP_DIR/output.log"
FAKE_BIN="$TMP_DIR/bin"
APP="$TMP_DIR/app"
export FMT_LOG="$TMP_DIR/fmt.log"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  if [ -f "$OUTPUT_FILE" ]; then
    printf '%s\n' '--- salida ---' >&2
    cat "$OUTPUT_FILE" >&2
  fi
  exit 1
}
assert_contains() { grep -Fq -- "$2" "$1" || fail "$1 no contiene: $2"; }
refute_contains() { if grep -Fq -- "$2" "$1"; then fail "$1 no debía contener: $2"; fi; }

command -v node >/dev/null 2>&1 || command -v python3 >/dev/null 2>&1 || {
  printf 'SKIP: format-test necesita node o python3 para el hook\n'
  exit 0
}
# PATH aislado: las utilidades del sistema enlazadas una a una, sin ningún
# formateador real (aunque esté instalado en /usr/bin), más node o python3 y
# los formateadores falsos. Así la prueba no depende de lo que tenga la máquina.
SYS_BIN="$TMP_DIR/sysbin"
mkdir -p "$SYS_BIN"
for dir in /bin /usr/bin; do
  [ -d "$dir" ] || continue
  find "$dir" -maxdepth 1 \( -type f -o -type l \) -perm -u+x -exec ln -sf {} "$SYS_BIN/" \; 2>/dev/null || true
done
for real in bash node python3; do
  path="$(command -v "$real" 2>/dev/null || true)"
  case "$path" in /*) ln -sf "$path" "$SYS_BIN/$real" ;; esac
done
# Los formateadores que conoce scripts/format (sus líneas TOOLS=…), para que
# uno nuevo no se cuele en la prueba desde el sistema.
FORMATTERS="$(sed -n 's/.*TOOLS="\{0,1\}\([a-z][a-z -]*[a-z]\)"\{0,1\} ;;.*/\1/p' "$ROOT_DIR/template/scripts/format")"
case " $(printf '%s ' $FORMATTERS)" in
  *" oxfmt "*" shfmt "*) ;;
  *) printf 'FAIL: no se pudo leer la lista de formateadores de scripts/format\n' >&2; exit 1 ;;
esac
for real in $FORMATTERS; do
  rm -f "$SYS_BIN/$real"
done
SAFE_PATH="$FAKE_BIN:$SYS_BIN"

# Formateador falso: "MAL" es código sin formato y "ROTO", un error de sintaxis.
# Escribe cambia MAL por BIEN; --check / -l lo detectan.
mkdir -p "$FAKE_BIN" "$APP"
cat >"$TMP_DIR/fake-formatter" <<'SH'
#!/bin/sh
name="$(basename "$0")"
printf '%s %s\n' "$name" "$*" >>"$FMT_LOG"
check=false list=false quiet=false status=0
files=""
for a in "$@"; do
  case "$a" in
    --check) check=true ;;
    -l) list=true ;;
    --quiet) quiet=true ;;
    -*|format) ;;
    *) files="$files
$a" ;;
  esac
done
IFS='
'
for f in $files; do
  [ -n "$f" ] || continue
  if grep -q ROTO "$f"; then
    # Como ruff real: --quiet se calla el error
    if [ "$quiet" = true ] && [ "$name" = ruff ]; then status=2; continue; fi
    echo "x $f: Unexpected token" >&2; status=2; continue
  fi
  if [ "$check" = true ] || [ "$list" = true ]; then
    # gofmt -l sale con 0 aunque liste archivos; shfmt -l, con 1
    if grep -q MAL "$f"; then echo "$f"; [ "$list" = true ] && [ "$name" != shfmt ] || status=1; fi
  else
    sed 's/MAL/BIEN/g' "$f" >"$f.tmp" && mv "$f.tmp" "$f"
  fi
done
exit "$status"
SH
chmod +x "$TMP_DIR/fake-formatter"
cp "$TMP_DIR/fake-formatter" "$FAKE_BIN/ruff"
cp "$TMP_DIR/fake-formatter" "$FAKE_BIN/gofmt"

bash "$ROOT_DIR/apply-template.sh" "$APP" app >/dev/null 2>&1
mkdir -p "$APP/node_modules/.bin" "$APP/src" "$APP/legacy" "$APP/tools" "$APP/db" "$APP/specs/login"
cp "$TMP_DIR/fake-formatter" "$APP/node_modules/.bin/oxfmt"
printf 'const x = MAL;\n' >"$APP/src/app.ts"
printf '{"a": "MAL"}\n' >"$APP/src/data.json"
printf 'x = "MAL"\n' >"$APP/src/util.py"
printf 'package main // MAL\n' >"$APP/main.go"
printf '# Proyecto MAL\n' >"$APP/README.md"
printf 'echo MAL\n' >"$APP/tools/run.sh"
printf 'select MAL from t;\n' >"$APP/db/query.sql"
printf 'const old = MAL;\n' >"$APP/legacy/old.ts"
printf 'lockfileVersion: MAL\n' >"$APP/pnpm-lock.yaml"
printf 'MAL\n' >"$APP/notas.txt"
printf '# Requisitos MAL\n' >"$APP/specs/login/requirements.md"
printf 'module.exports = MAL;\n' >"$APP/node_modules/pkg.js"
printf '\nFORMAT_EXCLUDE="legacy/*"\n' >>"$APP/init.config.sh"
cp "$APP/AGENTS.md" "$TMP_DIR/AGENTS.before"

fmt() { (cd "$APP" && PATH="$SAFE_PATH" bash scripts/format "$@") >"$OUTPUT_FILE" 2>&1; }

# ── --tools
fmt --tools || fail "--tools falló"
assert_contains "$OUTPUT_FILE" 'OK JS/TS y web: oxfmt (node_modules/.bin/oxfmt)'
assert_contains "$OUTPUT_FILE" "OK Python: ruff ($FAKE_BIN/ruff)"
assert_contains "$OUTPUT_FILE" '-- Shell: shfmt no instalado'

# ── --check: detecta, reparte por lenguaje y respeta las exclusiones (sin git)
if fmt --check; then fail "--check debía fallar con código sin formato"; fi
assert_contains "$OUTPUT_FILE" '→ oxfmt (JS/TS y web): 3 archivo(s)'
assert_contains "$OUTPUT_FILE" '→ ruff (Python): 1 archivo(s)'
assert_contains "$OUTPUT_FILE" '→ gofmt (Go): 1 archivo(s)'
assert_contains "$OUTPUT_FILE" '✗ oxfmt: hay archivos sin formato. Ejecuta: bash scripts/format'
assert_contains "$OUTPUT_FILE" '✗ gofmt: hay archivos sin formato'
assert_contains "$OUTPUT_FILE" 'AVISO Shell: 1 archivo(s) sin formateador instalado. Instálalo con: bash scripts/setup-tools --install shfmt'
assert_contains "$OUTPUT_FILE" 'AVISO sin formateador automático: SQL (1). Los formatea el agente con la skill harness-code-format'
refute_contains "$OUTPUT_FILE" 'más de 100 caracteres'
# Sin formateador, al menos dice qué líneas son largas (las tildes cuentan una vez)
{
  printf -- '-- %s\n' "$(printf 'á%.0s' $(seq 1 90))"
  printf 'select %s;\n' "$(printf 'x%.0s' $(seq 1 120))"
} >"$APP/larga.sql"
fmt --check larga.sql || fail "un aviso de líneas largas no debe hacer fallar --check"
assert_contains "$OUTPUT_FILE" '  larga.sql (líneas 2)'
rm "$APP/larga.sql"
if fmt --check; then fail "--check debía seguir fallando"; fi
assert_contains "$FMT_LOG" 'oxfmt --check --no-error-on-unmatched-pattern'
assert_contains "$FMT_LOG" 'ruff format --check src/util.py'
assert_contains "$FMT_LOG" 'gofmt -l main.go'
for never in AGENTS.md feature_list.json CHECKPOINTS.md docs/ specs/ .claude/ legacy/ pnpm-lock.yaml node_modules .github/; do
  refute_contains "$FMT_LOG" "$never"
done

# ── Escribir: formatea, y después --check queda limpio
fmt || fail "format falló"
assert_contains "$OUTPUT_FILE" 'OK formato aplicado'
assert_contains "$APP/src/app.ts" 'BIEN'
assert_contains "$APP/src/util.py" 'BIEN'
assert_contains "$APP/main.go" 'BIEN'
assert_contains "$APP/README.md" 'BIEN'
assert_contains "$APP/legacy/old.ts" 'MAL'
assert_contains "$APP/specs/login/requirements.md" 'MAL'
cmp -s "$TMP_DIR/AGENTS.before" "$APP/AGENTS.md" || fail "format modificó AGENTS.md (archivo del harness)"
fmt --check || fail "tras formatear, --check debía pasar"
assert_contains "$OUTPUT_FILE" 'OK formato al día'

# ── Rutas concretas: solo esas
printf 'const y = MAL;\n' >"$APP/src/b.ts"
printf 'z = "MAL"\n' >"$APP/src/c.py"
: >"$FMT_LOG"
fmt src/b.ts || fail "format de un archivo falló"
assert_contains "$APP/src/b.ts" 'BIEN'
assert_contains "$APP/src/c.py" 'MAL'
refute_contains "$FMT_LOG" 'ruff'

# ── Desde una subcarpeta: rutas relativas a ella; sin rutas, todo el proyecto
printf 'const s = MAL;\n' >"$APP/src/sub.ts"
printf 'const t = MAL;\n' >"$APP/top.ts"
(cd "$APP/src" && PATH="$SAFE_PATH" bash ../scripts/format sub.ts) >"$OUTPUT_FILE" 2>&1 || fail "format desde src/ falló"
assert_contains "$APP/src/sub.ts" 'BIEN'
assert_contains "$APP/top.ts" 'MAL'
if (cd "$APP/src" && PATH="$SAFE_PATH" bash ../scripts/format --check) >"$OUTPUT_FILE" 2>&1; then
  fail "--check sin rutas desde src/ debía revisar todo el proyecto (top.ts sin formato)"
fi
fmt top.ts || fail "format de top.ts falló"

# ── Error de sintaxis: falla y muestra el error
printf 'const z = ROTO;\n' >"$APP/src/roto.ts"
if fmt src/roto.ts; then fail "un error de sintaxis debía hacer fallar format"; fi
assert_contains "$OUTPUT_FILE" 'oxfmt no pudo formatear (¿error de sintaxis?)'
assert_contains "$OUTPUT_FILE" 'Unexpected token'
mv "$APP/src/roto.ts" "$TMP_DIR/"
fmt src || fail "format de src/ falló"

# ── Con git: respeta .gitignore (y sigue sin tocar el harness)
if command -v git >/dev/null 2>&1; then
  (cd "$APP" && git init -q) || fail "git init falló"
  printf 'generated/\n' >>"$APP/.gitignore"
  mkdir -p "$APP/generated"
  printf 'const g = MAL;\n' >"$APP/generated/out.ts"
  printf 'const n = MAL;\n' >"$APP/src/nuevo.ts"
  : >"$FMT_LOG"
  fmt || fail "format con git falló"
  assert_contains "$APP/src/nuevo.ts" 'BIEN'
  assert_contains "$APP/generated/out.ts" 'MAL'
  refute_contains "$FMT_LOG" 'AGENTS.md'
  rm -rf "$APP/.git"
  mv "$APP/generated" "$TMP_DIR/"
fi

# ── Hook PostToolUse
hook() {
  local file="$1" session="${2:-s1}"
  if command -v node >/dev/null 2>&1; then
    node -e 'process.stdout.write(JSON.stringify({hook_event_name: "PostToolUse", tool_name: "Write", session_id: process.argv[2], tool_input: {file_path: process.argv[1]}}))' "$file" "$session"
  else
    python3 -I -c 'import json, sys; sys.stdout.write(json.dumps({"hook_event_name": "PostToolUse", "tool_name": "Write", "session_id": sys.argv[2], "tool_input": {"file_path": sys.argv[1]}}))' "$file" "$session"
  fi | CLAUDE_PROJECT_DIR="$APP" PATH="$SAFE_PATH" TMPDIR="$TMP_DIR" bash "$APP/.claude/hooks/format" >"$OUTPUT_FILE" 2>&1
}

printf 'const h = MAL;\n' >"$APP/src/hook.ts"
hook "$APP/src/hook.ts" || fail "el hook no debe fallar"
assert_contains "$APP/src/hook.ts" 'BIEN'
[ ! -s "$OUTPUT_FILE" ] || fail "un archivo formateado sin problemas no debe generar avisos"

# La misma ruta escrita de otra forma sigue siendo del proyecto: // (el TMPDIR
# de macOS termina en /) y una carpeta enlazada.
printf 'const h = MAL;\n' >"$APP/src/hook-barras.ts"
hook "${APP%/*}//${APP##*/}/src//hook-barras.ts" || fail "el hook no debe fallar con //"
assert_contains "$APP/src/hook-barras.ts" 'BIEN'
[ ! -s "$OUTPUT_FILE" ] || fail "una ruta con // no debe generar avisos"
ln -s "$APP" "$TMP_DIR/app-enlace"
printf 'const h = MAL;\n' >"$APP/src/hook-enlace.ts"
hook "$TMP_DIR/app-enlace/src/hook-enlace.ts" || fail "el hook no debe fallar con un enlace"
assert_contains "$APP/src/hook-enlace.ts" 'BIEN'
rm -f "$TMP_DIR/app-enlace" "$APP/src/hook-barras.ts" "$APP/src/hook-enlace.ts"

printf 'const h = ROTO;\n' >"$APP/src/hook-roto.ts"
hook "$APP/src/hook-roto.ts" || fail "el hook no debe fallar con un error de sintaxis"
assert_contains "$OUTPUT_FILE" '"hookEventName":"PostToolUse"'
assert_contains "$OUTPUT_FILE" 'oxfmt no pudo formatear src/hook-roto.ts'
assert_contains "$OUTPUT_FILE" 'Unexpected token'
mv "$APP/src/hook-roto.ts" "$TMP_DIR/"

hook "$APP/db/query.sql" s1
assert_contains "$OUTPUT_FILE" 'SQL no tiene formateador automático'
assert_contains "$OUTPUT_FILE" 'harness-code-format'
hook "$APP/db/query.sql" s1
[ ! -s "$OUTPUT_FILE" ] || fail "el aviso de un lenguaje sin formateador sale una vez por sesión"
hook "$APP/db/query.sql" s2
assert_contains "$OUTPUT_FILE" 'SQL no tiene formateador automático'

hook "$APP/tools/run.sh" s1
assert_contains "$OUTPUT_FILE" 'No hay formateador instalado para Shell'
assert_contains "$OUTPUT_FILE" 'Instálalo ahora con `bash scripts/setup-tools --install shfmt`'

printf 'x = ROTO\n' >"$APP/src/hook-roto.py"
hook "$APP/src/hook-roto.py"
assert_contains "$OUTPUT_FILE" 'ruff no pudo formatear src/hook-roto.py'
assert_contains "$OUTPUT_FILE" 'Unexpected token'
mv "$APP/src/hook-roto.py" "$TMP_DIR/"

# Proyecto sin Node: no se propone instalar oxfmt, lo formatea el agente
mv "$APP/node_modules/.bin/oxfmt" "$TMP_DIR/oxfmt"
printf '# Notas\n' >"$APP/NOTAS.md"
hook "$APP/NOTAS.md" s3
assert_contains "$OUTPUT_FILE" 'El proyecto no usa Node'
refute_contains "$OUTPUT_FILE" 'setup-tools --install oxfmt'
mv "$TMP_DIR/oxfmt" "$APP/node_modules/.bin/oxfmt"
rm "$APP/NOTAS.md"

hook "$APP/AGENTS.md"
[ ! -s "$OUTPUT_FILE" ] || fail "el hook no debe tocar ni comentar archivos del harness"
cmp -s "$TMP_DIR/AGENTS.before" "$APP/AGENTS.md" || fail "el hook modificó AGENTS.md"
hook "$APP/notas.txt"
[ ! -s "$OUTPUT_FILE" ] || fail "un archivo que no es código no genera avisos"
hook "/etc/hosts"
[ ! -s "$OUTPUT_FILE" ] || fail "un archivo fuera del proyecto no genera avisos"
printf 'no es json' | CLAUDE_PROJECT_DIR="$APP" PATH="$SAFE_PATH" bash "$APP/.claude/hooks/format" >"$OUTPUT_FILE" 2>&1 ||
  fail "una entrada ilegible no debe hacer fallar el hook"

# ── init.sh: FORMAT_CMD opcional; si está, exige formato
(cd "$APP" && PATH="$SAFE_PATH" bash ./init.sh) >"$OUTPUT_FILE" 2>&1 || fail "init.sh sin FORMAT_CMD no debe fallar"
assert_contains "$OUTPUT_FILE" 'FORMAT_CMD vacío'
printf '\nFORMAT_CMD="bash scripts/format --check"\n' >>"$APP/init.config.sh"
printf 'const sucio = MAL;\n' >"$APP/src/sucio.ts"
if (cd "$APP" && PATH="$SAFE_PATH" bash ./init.sh) >"$OUTPUT_FILE" 2>&1; then
  fail "init.sh con FORMAT_CMD debía fallar con código sin formato"
fi
assert_contains "$OUTPUT_FILE" 'Hay código sin formato'
fmt src/sucio.ts || fail "format falló"
(cd "$APP" && PATH="$SAFE_PATH" bash ./init.sh) >"$OUTPUT_FILE" 2>&1 || fail "init.sh debía pasar con el código formateado"
assert_contains "$OUTPUT_FILE" 'Código con formato'

# ── Configuración instalada
assert_contains "$APP/.claude/settings.json" '"PostToolUse"'
assert_contains "$APP/.claude/settings.json" '.claude/hooks/format'
[ -x "$APP/.claude/hooks/format" ] || fail "el hook de formato debe quedar ejecutable"
[ -x "$APP/scripts/format" ] || fail "scripts/format debe quedar ejecutable"
for pattern in '".claude/**"' '"docs/**"' '"specs/**"' '"feature_list.json"' '"AGENTS.md"'; do
  assert_contains "$APP/.oxfmtrc.json" "$pattern"
done
assert_contains "$APP/.editorconfig" 'indent_size = 2'
(cd "$APP" && bash scripts/skills-lock verify) >"$OUTPUT_FILE" 2>&1 || fail "la skill harness-code-format debe estar registrada"

# ── shfmt real sale con 1 al listar archivos: aun así se ven en la salida
cp "$TMP_DIR/fake-formatter" "$FAKE_BIN/shfmt"
printf 'echo MAL\n' >"$APP/tools/run.sh"
if fmt --check tools; then fail "--check con shfmt debía fallar"; fi
assert_contains "$OUTPUT_FILE" '✗ shfmt: hay archivos sin formato'
assert_contains "$OUTPUT_FILE" '    tools/run.sh'
fmt tools || fail "format con shfmt falló"
fmt --check tools || fail "--check con shfmt debía pasar tras formatear"

# ── --upgrade no toca la configuración de formato del proyecto, aunque la
# plantilla haya cambiado desde que se instaló (hash antiguo en el manifiesto)
awk -F '\t' 'BEGIN { OFS = "\t" } $1 == ".editorconfig" || $1 == ".oxfmtrc.json" { $2 = "0000" } { print }' \
  "$APP/.claude/harness-manifest.tsv" >"$TMP_DIR/manifest.tsv"
mv "$TMP_DIR/manifest.tsv" "$APP/.claude/harness-manifest.tsv"
printf '[*]\nindent_size = 8\n' >"$APP/.editorconfig"
printf '{"printWidth": 120}\n' >"$APP/.oxfmtrc.json"
bash "$ROOT_DIR/apply-template.sh" --upgrade "$APP" >"$OUTPUT_FILE" 2>&1 || fail "apply-template --upgrade falló"
refute_contains "$OUTPUT_FILE" 'CONFLICTO: .editorconfig'
refute_contains "$OUTPUT_FILE" 'CONFLICTO: .oxfmtrc.json'
assert_contains "$APP/.editorconfig" 'indent_size = 8'
assert_contains "$APP/.oxfmtrc.json" '"printWidth": 120'
[ ! -e "$APP/.editorconfig.harness-new" ] || fail "--upgrade no debe proponer otro .editorconfig"

printf 'PASS: formato (oxfmt y formateadores por lenguaje), exclusiones del harness, --check, hook e init.sh verificados\n'
