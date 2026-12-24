#!/usr/bin/env bash
# Decisión de stack (docs/stack.md), su gate en init.sh y scripts/stack-check.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$ROOT_DIR/template/scripts/stack-check"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-stack-advisor-test.XXXXXX")"
OUTPUT_FILE="$TMP_DIR/output.log"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  if [ -f "$OUTPUT_FILE" ]; then
    printf '%s\n' '--- salida ---' >&2
    cat "$OUTPUT_FILE" >&2
  fi
  exit 1
}

assert_contains() {
  grep -Fq -- "$2" "$1" || fail "$1 no contiene: $2"
}

refute_contains() {
  if grep -Fq -- "$2" "$1"; then fail "$1 no debía contener: $2"; fi
}

check() {
  local expected="$1" dir="$2"
  set +e
  bash "$CHECK" "$dir" >"$OUTPUT_FILE" 2>&1
  local status=$?
  set -e
  [ "$status" -eq "$expected" ] || fail "stack-check en $dir salió con $status (se esperaba $expected)"
}

# ── stack-check: proyecto JS con todos los problemas
BAD="$TMP_DIR/bad"
mkdir -p "$BAD/apps/web"
printf '{"dependencies":{"next":"1.0.0"}}\n' >"$BAD/package.json"
printf '{}\n' >"$BAD/apps/web/package.json"
touch "$BAD/package-lock.json" "$BAD/apps/web/yarn.lock"
printf 'FROM node AS build\nFROM build\nFROM nginx:latest\nFROM --platform=linux/amd64 node:22-slim AS app\nFROM scratch\n' >"$BAD/Dockerfile"
check 1 "$BAD"
for code in JS001 JS002 JS003 JS004 JS005; do
  assert_contains "$OUTPUT_FILE" "AVISO $code"
done
assert_contains "$OUTPUT_FILE" 'apps/web/yarn.lock'
assert_contains "$OUTPUT_FILE" 'la imagen "node" sin versión fija'
assert_contains "$OUTPUT_FILE" 'la imagen "nginx:latest" sin versión fija'
refute_contains "$OUTPUT_FILE" '"build"'   # una etapa del propio Dockerfile no es una imagen
refute_contains "$OUTPUT_FILE" '"scratch"'

# packageManager de otro gestor
printf '{"packageManager":"yarn@4.0.0","dependencies":{"a":"1"}}\n' >"$TMP_DIR/pm.json"
mkdir -p "$TMP_DIR/yarnpm" && mv "$TMP_DIR/pm.json" "$TMP_DIR/yarnpm/package.json"
check 1 "$TMP_DIR/yarnpm"
assert_contains "$OUTPUT_FILE" "\"packageManager\" es 'yarn@4.0.0'"

# ── stack-check: proyecto JS correcto
GOOD="$TMP_DIR/good"
mkdir -p "$GOOD/packages/core"
printf '{"packageManager":"pnpm@10.1.0","dependencies":{"a":"1"}}\n' >"$GOOD/package.json"
printf '{}\n' >"$GOOD/packages/core/package.json"
printf 'packages:\n  - packages/*\n' >"$GOOD/pnpm-workspace.yaml"
printf '22\n' >"$GOOD/.nvmrc"
touch "$GOOD/pnpm-lock.yaml"
printf 'FROM node:22-slim AS base\nFROM base\n' >"$GOOD/Dockerfile"
check 0 "$GOOD"
assert_contains "$OUTPUT_FILE" 'OK higiene del stack sin avisos'

# Con python3 en lugar de node (mismo resultado)
if command -v python3 >/dev/null 2>&1 && [ -x /usr/bin/python3 ]; then
  PATH_NO_NODE="/usr/bin:/bin"
  if ! PATH="$PATH_NO_NODE" command -v node >/dev/null 2>&1; then
    (PATH="$PATH_NO_NODE" bash "$CHECK" "$GOOD") >"$OUTPUT_FILE" 2>&1 ||
      fail "stack-check con python3 debía pasar"
    (PATH="$PATH_NO_NODE" bash "$CHECK" "$BAD") >"$OUTPUT_FILE" 2>&1 || true
    assert_contains "$OUTPUT_FILE" 'AVISO JS004'
  fi
fi

# ── stack-check: frontend y backend en carpetas, sin manifiesto en la raíz
MIX="$TMP_DIR/mixto"
mkdir -p "$MIX/apps/web" "$MIX/apps/api" "$MIX/servicio" "$MIX/tools"
printf '{"packageManager":"pnpm@10.0.0","dependencies":{"react":"19.0.0"}}\n' >"$MIX/apps/web/package.json"
printf '[project]\nname = "api"\ndependencies = ["fastapi"]\n' >"$MIX/apps/api/pyproject.toml"
printf '[package]\nname = "servicio"\n' >"$MIX/servicio/Cargo.toml"
printf '[tool.ruff]\nline-length = 100\n' >"$MIX/tools/pyproject.toml" # solo ajustes: no cuenta
bash "$CHECK" "$MIX" >"$OUTPUT_FILE" 2>&1 || true
assert_contains "$OUTPUT_FILE" 'AVISO JS002: apps/web: sin pnpm-lock.yaml'
assert_contains "$OUTPUT_FILE" 'AVISO PY001: apps/api: pyproject.toml sin lockfile'
assert_contains "$OUTPUT_FILE" 'AVISO LK001: servicio: Cargo.toml sin Cargo.lock'
refute_contains "$OUTPUT_FILE" 'tools:'
refute_contains "$OUTPUT_FILE" 'sin manifiestos'
# El lockfile y las versiones de la raíz valen para todas las carpetas
touch "$MIX/pnpm-lock.yaml" "$MIX/uv.lock" "$MIX/servicio/Cargo.lock"
echo 22 >"$MIX/.nvmrc"
echo 3.13 >"$MIX/.python-version"
bash "$CHECK" "$MIX" >"$OUTPUT_FILE" 2>&1 || fail "un monorepo correcto no debía dar avisos"
refute_contains "$OUTPUT_FILE" 'AVISO'

# ── stack-check: Tailwind v4 no debe escanear .claude/
TW="$TMP_DIR/tailwind"
mkdir -p "$TW/src/styles" "$TW/apps/web/src" "$TW/.claude"
printf '{"packageManager":"pnpm@10.0.0","engines":{"node":">=24"}}\n' >"$TW/package.json"
printf 'body { color: red }\n' >"$TW/src/otro.css"
check 0 "$TW"
refute_contains "$OUTPUT_FILE" 'Tailwind'
printf '@import "tailwindcss";\n' >"$TW/src/styles/app.css"
check 1 "$TW"
assert_contains "$OUTPUT_FILE" 'AVISO TW001: src/styles/app.css'
assert_contains "$OUTPUT_FILE" '@source not "../../.claude";'
# La línea que propone lo resuelve, igual que acotar el origen
printf '@import "tailwindcss";\n@source not "../../.claude";\n' >"$TW/src/styles/app.css"
check 0 "$TW"
assert_contains "$OUTPUT_FILE" 'OK Tailwind no escanea .claude/'
printf "@import 'tailwindcss' source('../../src');\n" >"$TW/src/styles/app.css"
check 0 "$TW"
# El CSS de una app del monorepo parte de su propia carpeta
rm "$TW/src/styles/app.css"
printf '{}\n' >"$TW/apps/web/package.json"
: >"$TW/pnpm-workspace.yaml"
printf '@import "tailwindcss";\n' >"$TW/apps/web/src/app.css"
check 0 "$TW"
refute_contains "$OUTPUT_FILE" 'TW001'

# ── stack-check: Python
PY="$TMP_DIR/py"
mkdir -p "$PY"
printf '[project]\nname = "x"\n' >"$PY/pyproject.toml"
check 1 "$PY"
assert_contains "$OUTPUT_FILE" 'AVISO PY001'
assert_contains "$OUTPUT_FILE" 'AVISO PY002'
printf '[project]\nname = "x"\nrequires-python = ">=3.12"\n' >"$PY/pyproject.toml"
touch "$PY/uv.lock"
check 0 "$PY"

REQ="$TMP_DIR/req"
mkdir -p "$REQ"
printf '# deps\n-r base.txt\nfastapi>=0.1\nuvicorn==0.30.0\n' >"$REQ/requirements.txt"
printf '3.12\n' >"$REQ/.python-version"
check 1 "$REQ"
assert_contains "$OUTPUT_FILE" 'sin versión fija en requirements (fastapi>=0.1)'

mkdir -p "$TMP_DIR/empty"
check 0 "$TMP_DIR/empty"
assert_contains "$OUTPUT_FILE" 'nada que revisar'

# ── Gate de decisión de stack en init.sh
command -v node >/dev/null 2>&1 || command -v python3 >/dev/null 2>&1 || {
  printf 'SKIP: sin node ni python3, se omiten las pruebas de init.sh\n'
  exit 0
}

APP="$TMP_DIR/app"
mkdir -p "$APP"
bash "$ROOT_DIR/apply-template.sh" "$APP" app >"$OUTPUT_FILE" 2>&1
assert_contains "$OUTPUT_FILE" 'harness-stack-advisor'
assert_contains "$APP/docs/stack.md" 'status: pending'

# Este test cubre el gate de stack: el producto queda omitido por decisión
# humana para que su gate (tests/product-design-test.sh) no intervenga
skip_product() { # proyecto
  sed -e 's/^status: pending/status: skipped/' \
    -e 's/^- \[ \] Aprobado por humano (fecha: ____-__-__)/- [x] Aprobado por humano (fecha: 2026-12-10)/' \
    "$1/docs/product.md" >"$TMP_DIR/product.md"
  mv "$TMP_DIR/product.md" "$1/docs/product.md"
}
skip_product "$APP"

run_init() {
  (cd "$APP" && bash ./init.sh --harness-only) >"$OUTPUT_FILE" 2>&1
}

set_status() {
  sed "s/^status: [a-z]*/status: $1/" "$APP/docs/stack.md" >"$TMP_DIR/stack.md"
  mv "$TMP_DIR/stack.md" "$APP/docs/stack.md"
}

approve() {
  sed 's/^- \[ \] Aprobado por humano (fecha: ____-__-__)/- [x] Aprobado por humano (fecha: 2026-12-10)/' \
    "$APP/docs/stack.md" >"$TMP_DIR/stack.md"
  mv "$TMP_DIR/stack.md" "$APP/docs/stack.md"
}

# Proyecto desde cero, sin decisión: aviso, no bloqueo
run_init || fail "init.sh no debe fallar sin decisión de stack si no hay nada en curso"
assert_contains "$OUTPUT_FILE" 'Sin stack decidido'

set_status proposed
run_init || fail "una propuesta pendiente no debe bloquear el arranque"
assert_contains "$OUTPUT_FILE" 'Propuesta de stack esperando aprobación humana'

# approved sin la casilla humana: bloquea
set_status approved
if run_init; then fail "status: approved sin aprobación humana debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'falta la aprobación humana'

approve
run_init || fail "una decisión aprobada debía pasar"
assert_contains "$OUTPUT_FILE" 'Stack decidido (docs/stack.md: approved)'

# El stack real cambia respecto a la decisión (fingerprint none → hay package.json)
printf '{\n  "dependencies": { "express": "4.0.0" }\n}\n' >"$APP/package.json"
run_init || fail "un cambio de stack solo debe avisar"
assert_contains "$OUTPUT_FILE" 'cambió desde la decisión'
assert_contains "$OUTPUT_FILE" 'Stack: JS003' # la higiene aparece como aviso
fp="$(cd "$APP" && bash scripts/detect-stack --fingerprint)"
sed "s/^fingerprint: [a-z0-9]*/fingerprint: $fp/" "$APP/docs/stack.md" >"$TMP_DIR/stack.md"
mv "$TMP_DIR/stack.md" "$APP/docs/stack.md"
run_init || fail "con el fingerprint actualizado debía pasar"
refute_contains "$OUTPUT_FILE" 'cambió desde la decisión'

set_status bogus
if run_init; then fail "un status desconocido debía fallar"; fi
assert_contains "$OUTPUT_FILE" "status 'bogus' desconocido (pending | proposed | approved | kept | migrating)"

# Feature in_progress con la decisión pendiente: bloquea; con kept + aprobación: pasa
mkdir -p "$APP/specs/login"
cat >"$APP/specs/login/requirements.md" <<'MD'
---
feature: "login"
status: approved
---
- **R1**: WHEN x THE SYSTEM SHALL y
- [x] Aprobado por humano (fecha: 2026-12-10)
MD
printf '[{"id":1,"name":"login","status":"in_progress"}]\n' >"$APP/feature_list.json"
sed 's/Features completadas\*\*: 0\/0/Features completadas**: 0\/1/' "$APP/STATUS.md" >"$TMP_DIR/st"
mv "$TMP_DIR/st" "$APP/STATUS.md"
set_status pending
if run_init; then fail "una feature in_progress sin stack decidido debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'Hay una feature in_progress sin decisión de stack aprobada'
set_status kept
run_init || fail "status: kept con aprobación debía permitir implementar"
assert_contains "$OUTPUT_FILE" 'Stack decidido (docs/stack.md: kept)'

# ── Migración dirigida: status migrating
set_status migrating
# El stack cambia durante la migración (aparece fastify junto a express)
printf '{\n  "dependencies": { "express": "4.0.0", "fastify": "5.0.0" }\n}\n' >"$APP/package.json"
run_init || fail "una migración aprobada debe permitir implementar sus fases"
assert_contains "$OUTPUT_FILE" 'Migración de stack en curso'
refute_contains "$OUTPUT_FILE" 'cambió desde la decisión'
refute_contains "$OUTPUT_FILE" 'Hay una feature in_progress sin decisión'

# Perfil de skills: sin modo migración avisa; con él, no compara la huella
cat >"$APP/.claude/stack-profile.md" <<'MD'
---
status: approved
exposure: internal
fingerprint: 12345
mode: normal
---
MD
run_init || fail "el perfil sin modo migración solo debe avisar"
assert_contains "$OUTPUT_FILE" 'Migración aprobada sin skills para el stack destino'
sed 's/^mode: normal/mode: migration/' "$APP/.claude/stack-profile.md" >"$TMP_DIR/prof"
mv "$TMP_DIR/prof" "$APP/.claude/stack-profile.md"
run_init || fail "el perfil en modo migración debe pasar"
assert_contains "$OUTPUT_FILE" 'Perfil de skills en modo migración'
refute_contains "$OUTPUT_FILE" 'El stack cambió desde el último perfil'
sed 's/^status: approved/status: proposed/' "$APP/.claude/stack-profile.md" >"$TMP_DIR/prof"
mv "$TMP_DIR/prof" "$APP/.claude/stack-profile.md"
run_init || true
assert_contains "$OUTPUT_FILE" 'Propuesta de skills para la migración esperando aprobación humana'

# Al terminar la migración (approved) vuelve a compararse la huella
set_status approved
run_init || fail "approved con huella distinta solo avisa"
assert_contains "$OUTPUT_FILE" 'cambió desde la decisión'
assert_contains "$OUTPUT_FILE" 'El stack cambió desde el último perfil'
rm "$APP/.claude/stack-profile.md"

# migrating sin la aprobación humana: bloquea
set_status migrating
sed 's/^- \[x\] Aprobado por humano (fecha: 2026-12-10)/- [ ] Aprobado por humano (fecha: ____-__-__)/' \
  "$APP/docs/stack.md" >"$TMP_DIR/stack.md"
mv "$TMP_DIR/stack.md" "$APP/docs/stack.md"
if run_init; then fail "status: migrating sin aprobación humana debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'tiene status: migrating pero falta la aprobación humana'
approve
set_status kept

# ── --upgrade no toca la decisión de stack del proyecto
cp "$APP/docs/stack.md" "$TMP_DIR/stack.before"
bash "$ROOT_DIR/apply-template.sh" --upgrade "$APP" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade falló"
cmp -s "$TMP_DIR/stack.before" "$APP/docs/stack.md" || fail "--upgrade modificó docs/stack.md"

# ── Proyecto anterior al gate de stack, actualizado a mitad de una feature
OLD="$TMP_DIR/old"
mkdir -p "$OLD/specs/login"
bash "$ROOT_DIR/apply-template.sh" "$OLD" old >/dev/null 2>&1
skip_product "$OLD"
rm "$OLD/docs/stack.md"
grep -v '^docs/stack\.md' "$OLD/.claude/harness-manifest.tsv" >"$TMP_DIR/mf" && mv "$TMP_DIR/mf" "$OLD/.claude/harness-manifest.tsv"
cp "$APP/specs/login/requirements.md" "$OLD/specs/login/requirements.md"
printf '[{"id":1,"name":"login","status":"in_progress"}]\n' >"$OLD/feature_list.json"
sed 's/Features completadas\*\*: 0\/0/Features completadas**: 0\/1/' "$OLD/STATUS.md" >"$TMP_DIR/st" && mv "$TMP_DIR/st" "$OLD/STATUS.md"
bash "$ROOT_DIR/apply-template.sh" --upgrade "$OLD" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade del proyecto antiguo falló"
assert_contains "$OUTPUT_FILE" 'OK: docs/stack.md copiado'
assert_contains "$OUTPUT_FILE" "'login' ya estaba in_progress: queda exenta del gate de stack"
assert_contains "$OLD/docs/stack.md" 'exenta: login'
(cd "$OLD" && bash ./init.sh --harness-only) >"$OUTPUT_FILE" 2>&1 ||
  fail "la feature que ya estaba en curso no debe bloquearse tras --upgrade"
assert_contains "$OUTPUT_FILE" "La feature 'login' empezó antes del gate de stack (exenta)"
# La exención es solo para esa feature
sed 's/^exenta: login/exenta: otra/' "$OLD/docs/stack.md" >"$TMP_DIR/stack.md" && mv "$TMP_DIR/stack.md" "$OLD/docs/stack.md"
if (cd "$OLD" && bash ./init.sh --harness-only) >"$OUTPUT_FILE" 2>&1; then
  fail "una feature distinta de la exenta debe bloquearse"
fi
assert_contains "$OUTPUT_FILE" 'Hay una feature in_progress sin decisión de stack aprobada'

# ── Permisos: instalar con otro gestor pide confirmación
for rule in 'Bash(npm install:*)' 'Bash(yarn add:*)' 'Bash(bun add:*)'; do
  assert_contains "$APP/.claude/settings.json" "$rule"
done

printf 'PASS: decisión de stack (gate, aprobación y migración), stack-check (pnpm, Tailwind, Python, Docker) e instalador verificados\n'
