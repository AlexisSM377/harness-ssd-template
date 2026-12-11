#!/usr/bin/env bash
# scripts/setup-tools con gestores de paquetes falsos (sin red ni permisos
# reales): qué falta, cómo se instala en Linux, macOS y Windows, y cómo pide
# los permisos de administrador (ventana de pkexec, osascript o UAC).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-setup-tools-test.XXXXXX")"
OUTPUT_FILE="$TMP_DIR/output.log"
SYS_BIN="$TMP_DIR/sysbin"   # utilidades básicas, sin ninguna herramienta del catálogo
FAKE_BIN="$TMP_DIR/fakebin" # gestores falsos y lo que "instalan"
APP="$TMP_DIR/app"
export SETUP_LOG="$TMP_DIR/setup.log"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  if [ -f "$OUTPUT_FILE" ]; then
    printf '%s\n' '--- salida ---' >&2
    cat "$OUTPUT_FILE" >&2
  fi
  if [ -f "$SETUP_LOG" ]; then
    printf '%s\n' '--- comandos ---' >&2
    cat "$SETUP_LOG" >&2
  fi
  exit 1
}
assert_contains() { grep -Fq -- "$2" "$1" || fail "$1 no contiene: $2"; }
refute_contains() { if grep -Fq -- "$2" "$1"; then fail "$1 no debía contener: $2"; fi; }

mkdir -p "$SYS_BIN" "$FAKE_BIN" "$APP"
for util in bash sh env cat grep sed awk tr wc sort uniq mkdir mktemp rm mv cp dirname basename \
  head tail find xargs uname chmod ln date cut tee ls touch iconv base64; do
  path="$(command -v "$util" 2>/dev/null || true)"
  case "$path" in /*) ln -s "$path" "$SYS_BIN/$util" ;; esac
done
[ -x "$SYS_BIN/bash" ] && [ -x "$SYS_BIN/awk" ] || { printf 'SKIP: faltan utilidades básicas\n'; exit 0; }

# Un usuario normal aunque las pruebas corran como root
printf '#!/bin/sh\nif [ "$1" = -u ]; then echo 1000; else echo 1000; fi\n' >"$FAKE_BIN/id"

# "Instala" un paquete creando sus ejecutables en FAKE_BIN
cat >"$TMP_DIR/provide" <<'SH'
#!/bin/sh
for pkg in "$@"; do
  case "$pkg" in
    bubblewrap) bins=bwrap ;;
    golang-go|golang|go|GoLang.Go) bins="go gofmt" ;;
    nodejs|node|OpenJS.NodeJS.LTS) bins=node ;;
    Git.Git) bins=git ;;
    -*) continue ;;
    *) bins="$pkg" ;;
  esac
  for b in $bins; do
    printf '#!/bin/sh\nexit 0\n' >"$FAKE_BIN/$b"
    chmod +x "$FAKE_BIN/$b"
  done
done
SH
chmod +x "$TMP_DIR/provide"
export FAKE_BIN PROVIDE="$TMP_DIR/provide"

fake() {
  printf '#!/bin/sh\nprintf "%%s %%s\\n" "%s" "$*" >>"$SETUP_LOG"\n%s\n' "$1" "$2" >"$FAKE_BIN/$1"
  chmod +x "$FAKE_BIN/$1"
}
# apt-get install -y <paquetes>: falla la primera vez si FAKE_APT_STALE (listas viejas)
fake apt-get 'case "$1" in
  update) : >"$FAKE_BIN/.apt-updated"; exit 0 ;;
  install) shift; [ "$1" = -y ] && shift
    if [ -n "${FAKE_APT_STALE:-}" ] && [ ! -e "$FAKE_BIN/.apt-updated" ]; then echo "E: Unable to locate package" >&2; exit 100; fi
    "$PROVIDE" "$@" ;;
esac'
# pkexec: la ventana de contraseña. FAKE_PKEXEC=cancel → el humano la cierra
fake pkexec '[ "${FAKE_PKEXEC:-}" = cancel ] && exit 126; exec "$@"'
fake sudo 'exit 1'
fake brew '[ "$1" = install ] && shift; "$PROVIDE" "$@"'
fake osascript 'exit 0'
fake winget 'exit 0'
fake powershell.exe 'exit 0'
# pnpm lee la entrada estándar, como sudo o apt: no debe comerse la lista de instalación
fake pnpm 'cat >/dev/null; if [ "$1 $2 $3 $4" = "add -D --save-exact oxfmt" ]; then mkdir -p node_modules/.bin && printf "#!/bin/sh\nexit 0\n" >node_modules/.bin/oxfmt && chmod +x node_modules/.bin/oxfmt; fi'
fake uv 'case "$*" in "tool install ruff") "$PROVIDE" ruff ;; "add --dev ruff") mkdir -p .venv/bin && printf "#!/bin/sh\nexit 0\n" >.venv/bin/ruff && chmod +x .venv/bin/ruff ;; esac'

bash "$ROOT_DIR/apply-template.sh" "$APP" app >/dev/null 2>&1
mkdir -p "$APP/src" "$APP/tools"
printf 'const a = 1;\n' >"$APP/src/app.ts"
printf 'echo hola\n' >"$APP/tools/run.sh"
printf 'x = 1\n' >"$APP/src/util.py"
printf '{"name": "app", "private": true}\n' >"$APP/package.json"

# Entorno base: Linux con escritorio, sin git, node, sandbox ni formateadores
base_path="$FAKE_BIN:$SYS_BIN"
run() {
  (cd "$APP" && env -u CI DISPLAY=:0 PATH="$base_path" SETUP_TOOLS_OS="${OS_UNDER_TEST:-linux}" \
    bash scripts/setup-tools "$@" </dev/null) >"$OUTPUT_FILE" 2>&1
}
reset_fakes() {
  for b in bwrap socat shfmt ruff git node go gofmt .apt-updated; do
    [ ! -e "$FAKE_BIN/$b" ] || rm "$FAKE_BIN/$b"
  done
  [ ! -d "$APP/node_modules" ] || rm -r "$APP/node_modules"
  : >"$SETUP_LOG"
}

# ── Lista lo que falta, para qué y cómo
reset_fakes
run || fail "setup-tools (consulta) no debe fallar"
assert_contains "$OUTPUT_FILE" 'Faltan'
assert_contains "$OUTPUT_FILE" '✗ git — control de versiones'
assert_contains "$OUTPUT_FILE" '✗ node — los hooks del harness'
assert_contains "$OUTPUT_FILE" '✗ bubblewrap — sandbox de Claude Code en Linux'
assert_contains "$OUTPUT_FILE" '✗ socat — sandbox de Claude Code en Linux'
assert_contains "$OUTPUT_FILE" 'sudo apt-get install -y socat'
assert_contains "$OUTPUT_FILE" '(pide la contraseña de administrador)'
assert_contains "$OUTPUT_FILE" '✗ shfmt — formatear Shell (1 archivo(s))'
assert_contains "$OUTPUT_FILE" '✗ oxfmt — formatear JS/TS y web'
assert_contains "$OUTPUT_FILE" 'pnpm add -D --save-exact oxfmt'
assert_contains "$OUTPUT_FILE" '✗ ruff — formatear Python'
assert_contains "$OUTPUT_FILE" 'uv tool install ruff'
assert_contains "$OUTPUT_FILE" 'bash scripts/setup-tools --install'
[ ! -s "$SETUP_LOG" ] || fail "la consulta no debe instalar nada"

run --summary || fail "--summary no debe fallar"
assert_contains "$OUTPUT_FILE" 'AVISO Sandbox de Claude Code inactivo: falta bubblewrap socat'
assert_contains "$OUTPUT_FILE" 'AVISO Faltan herramientas: git, node, '
refute_contains "$OUTPUT_FILE" 'herramientas: git, node, bubblewrap'

# ── Instala: lo del proyecto sin contraseña; el sistema, en una sola ventana
run --install || fail "--install debía instalarlo todo"
assert_contains "$SETUP_LOG" 'pnpm add -D --save-exact oxfmt'
assert_contains "$SETUP_LOG" 'uv tool install ruff'
[ "$(grep -c '^pkexec ' "$SETUP_LOG")" -eq 1 ] || fail "los paquetes del sistema deben pedir la contraseña una sola vez"
assert_contains "$SETUP_LOG" 'DEBIAN_FRONTEND=noninteractive'
assert_contains "$SETUP_LOG" 'apt-get install -y git nodejs bubblewrap socat'
assert_contains "$OUTPUT_FILE" 'Se abrirá una ventana del sistema pidiendo la contraseña de administrador'
for tool in git node bubblewrap socat shfmt oxfmt ruff; do
  assert_contains "$OUTPUT_FILE" "✓ $tool instalado"
done
run || fail "consulta tras instalar"
assert_contains "$OUTPUT_FILE" 'OK no falta ninguna herramienta'
run --summary
assert_contains "$OUTPUT_FILE" 'OK Sandbox de Claude Code: bubblewrap y socat disponibles'
assert_contains "$OUTPUT_FILE" 'OK Herramientas: no falta ninguna'
run --install socat
assert_contains "$OUTPUT_FILE" '✓ socat ya está instalado'

# ── Listas de apt viejas: actualiza y reintenta, con la misma contraseña
reset_fakes
FAKE_APT_STALE=1 run --install socat || fail "con listas viejas debía actualizar y reintentar"
assert_contains "$SETUP_LOG" 'apt-get update'
assert_contains "$OUTPUT_FILE" '✓ socat instalado'
[ "$(grep -c '^pkexec ' "$SETUP_LOG")" -eq 1 ] || fail "actualizar no debe pedir la contraseña otra vez"
refute_contains "$SETUP_LOG" 'shfmt'

# ── El humano cierra la ventana: no se instala y se dice
reset_fakes
if FAKE_PKEXEC=cancel run --install socat; then fail "cancelar la contraseña debía hacer fallar --install"; fi
assert_contains "$OUTPUT_FILE" 'Cancelado: no se dio la contraseña'
assert_contains "$OUTPUT_FILE" '✗ socat aún no aparece'
[ ! -e "$FAKE_BIN/socat" ] || fail "con la ventana cancelada no debía instalarse"

# ── Sin escritorio ni terminal: no se queda esperando; da el comando exacto
reset_fakes
if (cd "$APP" && env -u CI -u DISPLAY -u WAYLAND_DISPLAY PATH="$base_path" SETUP_TOOLS_OS=linux \
  bash scripts/setup-tools --install socat </dev/null) >"$OUTPUT_FILE" 2>&1; then
  fail "sin forma de pedir la contraseña --install debía fallar"
fi
refute_contains "$SETUP_LOG" 'pkexec'
assert_contains "$OUTPUT_FILE" 'aquí no se puede pedir'
assert_contains "$OUTPUT_FILE" '! sudo '
assert_contains "$OUTPUT_FILE" 'apt-get install -y socat'

# ── Proyecto Python con uv: ruff va al proyecto
reset_fakes
printf '[project]\nname = "app"\n' >"$APP/pyproject.toml"
run --install ruff || fail "--install ruff falló"
assert_contains "$SETUP_LOG" 'uv add --dev ruff'
assert_contains "$OUTPUT_FILE" '✓ ruff instalado'
rm -r "$APP/.venv" "$APP/pyproject.toml"

# ── Sin package.json, oxfmt es solo una nota (no se crea un proyecto Node)
reset_fakes
mv "$APP/package.json" "$TMP_DIR/package.json"
run || fail "consulta sin package.json"
refute_contains "$OUTPUT_FILE" '✗ oxfmt'
assert_contains "$OUTPUT_FILE" 'Nota: oxfmt formatearía'
mv "$TMP_DIR/package.json" "$APP/package.json"

# ── REQUIRED_TOOLS desconocido: instrucción a mano, sin inventar paquetes
reset_fakes
printf '\nREQUIRED_TOOLS=("docker")\n' >>"$APP/init.config.sh"
run || fail "consulta con REQUIRED_TOOLS"
assert_contains "$OUTPUT_FILE" '✗ docker — REQUIRED_TOOLS en init.config.sh'
assert_contains "$OUTPUT_FILE" 'a mano: sigue la documentación oficial de docker'

# ── CI: sin sandbox
reset_fakes
(cd "$APP" && CI=true DISPLAY=:0 PATH="$base_path" SETUP_TOOLS_OS=linux bash scripts/setup-tools --summary) >"$OUTPUT_FILE" 2>&1
refute_contains "$OUTPUT_FILE" 'Sandbox'

# ── macOS: Homebrew sin contraseña; sin bubblewrap ni socat
reset_fakes
OS_UNDER_TEST=macos run --install shfmt || fail "macOS: brew install shfmt falló"
assert_contains "$SETUP_LOG" 'brew install shfmt'
refute_contains "$SETUP_LOG" 'osascript'
OS_UNDER_TEST=macos run --summary
assert_contains "$OUTPUT_FILE" 'Seatbelt'
refute_contains "$OUTPUT_FILE" 'socat'

# ── Windows: winget con una sola confirmación UAC (Start-Process -Verb RunAs)
reset_fakes
if OS_UNDER_TEST=windows run --install git; then :; fi
assert_contains "$SETUP_LOG" 'powershell.exe'
assert_contains "$SETUP_LOG" '-Verb RunAs'
assert_contains "$OUTPUT_FILE" 'pulsa Sí'
assert_contains "$OUTPUT_FILE" 'abre una terminal nueva'
if [ -x "$SYS_BIN/iconv" ] && [ -x "$SYS_BIN/base64" ]; then
  encoded="$(sed -n "s/.*'-EncodedCommand','\([A-Za-z0-9+/=]*\)'.*/\1/p" "$SETUP_LOG" | head -n 1)"
  [ -n "$encoded" ] || fail "no se encontró el comando codificado para PowerShell"
  printf '%s' "$encoded" | base64 -d 2>/dev/null | iconv -f UTF-16LE -t UTF-8 >"$TMP_DIR/ps1" ||
    printf '%s' "$encoded" | base64 -D | iconv -f UTF-16LE -t UTF-8 >"$TMP_DIR/ps1"
  assert_contains "$TMP_DIR/ps1" 'winget install --id Git.Git --exact --silent'
fi
OS_UNDER_TEST=windows run --summary
assert_contains "$OUTPUT_FILE" 'Windows nativo'

# ── Nunca ejecuta scripts de internet: uv sin gestor que lo tenga → a mano
reset_fakes
printf '' >"$APP/uv.lock"
mv "$FAKE_BIN/uv" "$TMP_DIR/uv"
if run --install uv; then fail "uv sin forma automática debía quedar pendiente"; fi
assert_contains "$OUTPUT_FILE" '· uv: instálalo a mano: curl -LsSf https://astral.sh/uv/install.sh'
refute_contains "$SETUP_LOG" 'curl'
mv "$TMP_DIR/uv" "$FAKE_BIN/uv"
rm "$APP/uv.lock"

# ── El hook de formato manda a setup-tools
assert_contains "$APP/scripts/format" 'bash scripts/setup-tools --install'
grep -Fq '"bash scripts/setup-tools --install *"' "$APP/.claude/settings.json" ||
  fail "--install debe ir fuera del sandbox (red y permisos de administrador)"
[ -x "$APP/scripts/setup-tools" ] || fail "scripts/setup-tools debe quedar ejecutable"

printf 'PASS: herramientas que faltan, instalación por sistema (apt, brew, winget) y permisos con ventana (pkexec, UAC) verificados\n'
