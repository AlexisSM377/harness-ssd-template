#!/usr/bin/env bash
# Producto y dirección visual: detect-stack --roles, docs/product.md y
# docs/visual-direction.md en init.sh, la skill harness-product-design, el checkpoint C11
# y la búsqueda de skills por oficio en harness-stack-skills.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEMPLATE="$ROOT_DIR/template"
DETECT="$TEMPLATE/scripts/detect-stack"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-product-design-test.XXXXXX")"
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

roles() {
  bash "$DETECT" --roles "$1" >"$OUTPUT_FILE" 2>&1 || fail "detect-stack --roles falló en $1"
}

# ── detect-stack --roles
TAB="$(printf '\t')"

WEB="$TMP_DIR/web"
mkdir -p "$WEB/apps/web"
printf '{"dependencies":{"next":"15.0.0","react":"19.0.0","react-dom":"19.0.0","@prisma/client":"6.0.0","tailwindcss":"4.0.0"}}\n' \
  >"$WEB/apps/web/package.json"
roles "$WEB"
assert_contains "$OUTPUT_FILE" "frontend${TAB}nextjs, react, tailwind"
assert_contains "$OUTPUT_FILE" "data${TAB}prisma"
refute_contains "$OUTPUT_FILE" 'backend'
[ "$(head -n 1 "$OUTPUT_FILE" | cut -f1)" = "frontend" ] || fail "frontend debía ir primero"

API="$TMP_DIR/api"
mkdir -p "$API"
printf '[project]\nname = "api"\ndependencies = [\n  "fastapi>=0.115",\n  "sqlalchemy>=2",\n  "pandas",\n]\n' \
  >"$API/pyproject.toml"
roles "$API"
assert_contains "$OUTPUT_FILE" "backend${TAB}fastapi"
assert_contains "$OUTPUT_FILE" "data${TAB}sqlalchemy"
refute_contains "$OUTPUT_FILE" 'dataframes' # pandas es análisis, no una base de datos
refute_contains "$OUTPUT_FILE" 'frontend'

FULL="$TMP_DIR/full"
mkdir -p "$FULL/web" "$FULL/server" "$FULL/app"
printf '{"dependencies":{"vue":"3.5.0"}}\n' >"$FULL/web/package.json"
printf '{"dependencies":{"express":"5.0.0","mongoose":"8.0.0"}}\n' >"$FULL/server/package.json"
printf '{"dependencies":{"expo":"52.0.0"}}\n' >"$FULL/app/package.json"
roles "$FULL"
assert_contains "$OUTPUT_FILE" "frontend${TAB}vue"
assert_contains "$OUTPUT_FILE" "mobile${TAB}expo"
assert_contains "$OUTPUT_FILE" "backend${TAB}express"
assert_contains "$OUTPUT_FILE" "data${TAB}mongodb"
[ "$(cut -f1 "$OUTPUT_FILE" | tr '\n' ' ')" = "frontend mobile backend data " ] ||
  fail "--roles debía ordenar frontend, mobile, backend, data"

# Una app React Native depende de react (y Expo trae react-dom para su versión
# web): no por eso es un frontend web
MOBILE="$TMP_DIR/mobile"
mkdir -p "$MOBILE"
printf '{"dependencies":{"expo":"52.0.0","react":"19.0.0","react-dom":"19.0.0","react-native":"0.76.0","react-native-web":"0.19.0"}}\n' \
  >"$MOBILE/package.json"
roles "$MOBILE"
assert_contains "$OUTPUT_FILE" "mobile${TAB}expo, react-native"
refute_contains "$OUTPUT_FILE" 'frontend'

# Monorepo con web y móvil: React cuenta por la app web
MONO="$TMP_DIR/mono"
mkdir -p "$MONO/apps/web" "$MONO/apps/mobile"
cp "$MOBILE/package.json" "$MONO/apps/mobile/package.json"
printf '{"dependencies":{"vite":"6.0.0","react":"19.0.0","react-dom":"19.0.0"}}\n' >"$MONO/apps/web/package.json"
roles "$MONO"
assert_contains "$OUTPUT_FILE" "frontend${TAB}react"
assert_contains "$OUTPUT_FILE" "mobile${TAB}expo, react-native"

# React sin react-dom (p. ej. una CLI con Ink) no es una interfaz web
INK="$TMP_DIR/ink"
mkdir -p "$INK"
printf '{"dependencies":{"ink":"5.0.0","react":"18.0.0"}}\n' >"$INK/package.json"
roles "$INK"
refute_contains "$OUTPUT_FILE" 'frontend'

# GraphQL es backend solo con un paquete de servidor, no con el cliente
SPA="$TMP_DIR/spa"
mkdir -p "$SPA"
printf '{"dependencies":{"react":"19.0.0","react-dom":"19.0.0","@apollo/client":"3.0.0","graphql":"16.0.0"}}\n' \
  >"$SPA/package.json"
roles "$SPA"
assert_contains "$OUTPUT_FILE" "frontend${TAB}react"
refute_contains "$OUTPUT_FILE" 'backend'
GQL="$TMP_DIR/gql"
mkdir -p "$GQL"
printf '{"dependencies":{"@apollo/server":"4.0.0","graphql":"16.0.0"}}\n' >"$GQL/package.json"
roles "$GQL"
assert_contains "$OUTPUT_FILE" "backend${TAB}graphql"

EMPTY="$TMP_DIR/empty"
mkdir -p "$EMPTY"
roles "$EMPTY"
[ ! -s "$OUTPUT_FILE" ] || fail "--roles debía salir vacío sin manifiestos"

bash "$DETECT" --help >"$OUTPUT_FILE" 2>&1
assert_contains "$OUTPUT_FILE" '--roles'

# ── La plantilla trae los documentos, la skill y su registro
command -v node >/dev/null 2>&1 || command -v python3 >/dev/null 2>&1 || {
  printf 'SKIP: sin node ni python3, se omiten las pruebas de init.sh\n'
  exit 0
}

APP="$TMP_DIR/app"
mkdir -p "$APP"
bash "$ROOT_DIR/apply-template.sh" "$APP" citas-demo >"$OUTPUT_FILE" 2>&1 || fail "apply-template falló"
for file in docs/product.md docs/visual-direction.md .claude/skills/harness-product-design/SKILL.md \
  .claude/skills/harness-product-design/generic-tells.md; do
  [ -f "$APP/$file" ] || fail "falta $file en el proyecto"
done
assert_contains "$APP/docs/product.md" '# Producto — citas-demo'
assert_contains "$APP/docs/visual-direction.md" '# Dirección visual — citas-demo'
assert_contains "$APP/.claude/skills/skills.lock" "harness-product-design${TAB}local"
assert_contains "$APP/.claude/skills/README.md" '[harness-product-design]'

run_init() {
  (cd "$APP" && bash ./init.sh --harness-only) >"$OUTPUT_FILE" 2>&1
}

set_status() { # archivo estado
  sed "s/^status: [a-z-]*/status: $2/" "$APP/$1" >"$TMP_DIR/doc.md"
  mv "$TMP_DIR/doc.md" "$APP/$1"
}

approve() { # archivo
  sed 's/^- \[ \] Aprobado por humano (fecha: ____-__-__)/- [x] Aprobado por humano (fecha: 2026-12-10)/' \
    "$APP/$1" >"$TMP_DIR/doc.md"
  mv "$TMP_DIR/doc.md" "$APP/$1"
}

unapprove() { # archivo
  sed 's/^- \[x\] Aprobado por humano (fecha: 2026-12-10)/- [ ] Aprobado por humano (fecha: ____-__-__)/' \
    "$APP/$1" >"$TMP_DIR/doc.md"
  mv "$TMP_DIR/doc.md" "$APP/$1"
}

# Solo una de las dos mitades de la casilla: marcada sin fecha, o fecha sin marcar
half_approve() { # archivo casilla fecha
  sed "s/^- \\[ \\] Aprobado por humano (fecha: ____-__-__)/- [$2] Aprobado por humano (fecha: $3)/" \
    "$APP/$1" >"$TMP_DIR/doc.md"
  mv "$TMP_DIR/doc.md" "$APP/$1"
}

# Proyecto nuevo, sin interfaz detectada: solo el aviso de producto
run_init || fail "init.sh no debe fallar con el producto sin definir"
assert_contains "$OUTPUT_FILE" 'Producto sin definir: pide al leader la skill harness-product-design'
refute_contains "$OUTPUT_FILE" 'dirección visual'

# Con interfaz detectada, avisa también de la dirección visual
printf '{\n  "dependencies": { "next": "15.0.0", "react": "19.0.0", "react-dom": "19.0.0" }\n}\n' >"$APP/package.json"
run_init || fail "la falta de dirección visual solo debe avisar"
assert_contains "$OUTPUT_FILE" 'Proyecto con interfaz (nextjs, react) sin dirección visual'

# docs/product.md: estados
set_status docs/product.md proposed
run_init || fail "una propuesta de producto no debe bloquear"
assert_contains "$OUTPUT_FILE" 'Propuesta de producto esperando aprobación humana en docs/product.md'

set_status docs/product.md approved
if run_init; then fail "producto approved sin la casilla humana debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'docs/product.md tiene status: approved pero falta la aprobación humana'

cp "$APP/docs/product.md" "$TMP_DIR/product.pristine"
half_approve docs/product.md x '____-__-__'
if run_init; then fail "la casilla marcada sin fecha no es una aprobación"; fi
cp "$TMP_DIR/product.pristine" "$APP/docs/product.md"
half_approve docs/product.md ' ' '2026-12-10'
if run_init; then fail "una fecha sin la casilla marcada no es una aprobación"; fi
cp "$TMP_DIR/product.pristine" "$APP/docs/product.md"

approve docs/product.md
run_init || fail "un producto aprobado con fecha debía pasar"
assert_contains "$OUTPUT_FILE" 'Producto definido (docs/product.md)'
refute_contains "$OUTPUT_FILE" 'Producto sin definir'

# El frontmatter tolera comillas, espacios finales, CRLF y BOM
sed 's/^status: approved.*/status: "approved"   /' "$APP/docs/product.md" >"$TMP_DIR/doc.md"
cp "$APP/docs/product.md" "$TMP_DIR/product.approved"
mv "$TMP_DIR/doc.md" "$APP/docs/product.md"
run_init || fail "status entre comillas y con espacios finales debía leerse como approved"
assert_contains "$OUTPUT_FILE" 'Producto definido (docs/product.md)'
{ printf '\357\273\277'; awk '{ printf "%s\r\n", $0 }' "$TMP_DIR/product.approved"; } >"$APP/docs/product.md"
run_init || fail "docs/product.md con CRLF y BOM debía leerse como approved"
assert_contains "$OUTPUT_FILE" 'Producto definido (docs/product.md)'
cp "$TMP_DIR/product.approved" "$APP/docs/product.md"

set_status docs/product.md skipped
run_init || fail "skipped con la casilla humana debía pasar"
assert_contains "$OUTPUT_FILE" 'Producto sin definir por decisión humana (docs/product.md: skipped)'
unapprove docs/product.md
if run_init; then fail "skipped sin la casilla humana debía fallar (lo decide el humano)"; fi
assert_contains "$OUTPUT_FILE" 'docs/product.md tiene status: skipped pero falta la aprobación humana'
approve docs/product.md

set_status docs/product.md inventado
if run_init; then fail "un estado desconocido en docs/product.md debía fallar"; fi
assert_contains "$OUTPUT_FILE" "docs/product.md: status 'inventado' desconocido"
set_status docs/product.md approved

# docs/visual-direction.md: estados
set_status docs/visual-direction.md proposed
run_init || fail "una propuesta de dirección visual no debe bloquear"
assert_contains "$OUTPUT_FILE" 'Propuesta de dirección visual esperando aprobación humana en docs/visual-direction.md'

set_status docs/visual-direction.md approved
if run_init; then fail "dirección visual approved sin la casilla humana debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'docs/visual-direction.md tiene status: approved pero falta la aprobación humana'

approve docs/visual-direction.md
sed 's/^direction: none/direction: taller-de-barrio/' "$APP/docs/visual-direction.md" >"$TMP_DIR/doc.md"
mv "$TMP_DIR/doc.md" "$APP/docs/visual-direction.md"
run_init || fail "una dirección visual aprobada con fecha debía pasar"
assert_contains "$OUTPUT_FILE" 'Dirección visual definida (docs/visual-direction.md: taller-de-barrio)'

set_status docs/visual-direction.md skipped
run_init || fail "dirección visual skipped con la casilla humana debía pasar"
assert_contains "$OUTPUT_FILE" 'Dirección visual sin definir por decisión humana (docs/visual-direction.md: skipped)'

set_status docs/visual-direction.md not-applicable
run_init || fail "not-applicable con interfaz solo debe avisar"
assert_contains "$OUTPUT_FILE" 'docs/visual-direction.md dice not-applicable, pero el proyecto tiene interfaz (nextjs, react)'

printf '{\n  "dependencies": { "express": "5.0.0" }\n}\n' >"$APP/package.json"
run_init || fail "not-applicable sin interfaz debía pasar"
assert_contains "$OUTPUT_FILE" 'Proyecto sin interfaz (docs/visual-direction.md: not-applicable)'

unapprove docs/visual-direction.md
if run_init; then fail "not-applicable sin la casilla humana debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'docs/visual-direction.md tiene status: not-applicable pero falta la aprobación humana'
approve docs/visual-direction.md

# Una app que sirve HTML desde el servidor no sale como frontend: cuenta la
# superficie Web marcada en docs/product.md §8
sed 's/^- \[ \] Web$/- [x] Web/' "$APP/docs/product.md" >"$TMP_DIR/doc.md"
mv "$TMP_DIR/doc.md" "$APP/docs/product.md"
run_init || fail "not-applicable con Web en §8 solo debe avisar"
assert_contains "$OUTPUT_FILE" 'pero el proyecto tiene interfaz (Web según docs/product.md §8)'
set_status docs/visual-direction.md pending
run_init || fail "pending con Web en §8 solo debe avisar"
assert_contains "$OUTPUT_FILE" 'Proyecto con interfaz (Web según docs/product.md §8) sin dirección visual'
sed 's/^- \[x\] Web$/- [ ] Web/' "$APP/docs/product.md" >"$TMP_DIR/doc.md"
mv "$TMP_DIR/doc.md" "$APP/docs/product.md"
set_status docs/visual-direction.md not-applicable

# Si detect-stack --roles falla, no se concluye "sin interfaz"
mv "$APP/scripts/detect-stack" "$APP/scripts/detect-stack.real"
printf '#!/usr/bin/env bash\n[ "${1:-}" != --roles ] || exit 2\nexec bash "$(dirname "$0")/detect-stack.real" "$@"\n' \
  >"$APP/scripts/detect-stack"
run_init || fail "un fallo de detect-stack --roles solo debe avisar"
assert_contains "$OUTPUT_FILE" 'No se pudo comprobar si el proyecto tiene interfaz'
refute_contains "$OUTPUT_FILE" 'Proyecto sin interfaz'
mv "$APP/scripts/detect-stack.real" "$APP/scripts/detect-stack"

set_status docs/visual-direction.md otra-cosa
if run_init; then fail "un estado desconocido en docs/visual-direction.md debía fallar"; fi
assert_contains "$OUTPUT_FILE" "docs/visual-direction.md: status 'otra-cosa' desconocido"
set_status docs/visual-direction.md not-applicable

# Un documento propio del proyecto con el mismo nombre no se interpreta
cp "$APP/docs/visual-direction.md" "$TMP_DIR/design.saved"
printf -- '---\ntitle: Notas de diseño\nstatus: draft\n---\n\n# Notas\n' >"$APP/docs/visual-direction.md"
run_init || fail "un docs/visual-direction.md ajeno al harness solo debe avisar"
assert_contains "$OUTPUT_FILE" "docs/visual-direction.md no es el del harness (falta 'harness: visual-direction'"
cp "$TMP_DIR/design.saved" "$APP/docs/visual-direction.md"

# Una spec aprobada exige el producto definido; las exentas solo avisan
cp "$APP/docs/product.md" "$TMP_DIR/product.saved"
set_status docs/product.md pending
mkdir -p "$APP/specs/agenda"
printf -- '---\nfeature: "agenda"\nstatus: approved\n---\n\n- **R1**: WHEN llega una reserva THE SYSTEM SHALL guardarla\n\n## Aprobación\n\n- [x] Aprobado por humano (fecha: 2026-12-10)\n' \
  >"$APP/specs/agenda/requirements.md"
printf '[{"id":1,"name":"agenda","status":"spec_ready"}]\n' >"$APP/feature_list.json"
cp "$APP/STATUS.md" "$TMP_DIR/status.saved"
sed 's|\(Features completadas\*\*:[[:space:]]*\)0/0|\10/1|' "$TMP_DIR/status.saved" >"$APP/STATUS.md"
if run_init; then fail "una feature spec_ready sin producto definido debía fallar"; fi
assert_contains "$OUTPUT_FILE" "La feature 'agenda' está spec_ready sin producto definido"
awk 'NR > 1 && /^status:/ && !d { print; print "exenta: otra, agenda    # anterior al gate"; d = 1; next } { print }' \
  "$APP/docs/product.md" >"$TMP_DIR/doc.md"
mv "$TMP_DIR/doc.md" "$APP/docs/product.md"
run_init || fail "una feature exenta solo debe avisar"
assert_contains "$OUTPUT_FILE" 'Specs anteriores al gate de producto (exentas): agenda'
refute_contains "$OUTPUT_FILE" "La feature 'agenda' está spec_ready sin producto definido"
printf '[]\n' >"$APP/feature_list.json"
rm -r "$APP/specs/agenda"
cp "$TMP_DIR/status.saved" "$APP/STATUS.md"
cp "$TMP_DIR/product.saved" "$APP/docs/product.md"

# Los documentos son obligatorios (C1)
mv "$APP/docs/visual-direction.md" "$TMP_DIR/design.saved"
if run_init; then fail "init.sh debía fallar sin docs/visual-direction.md"; fi
assert_contains "$OUTPUT_FILE" 'docs/visual-direction.md no encontrado'
mv "$TMP_DIR/design.saved" "$APP/docs/visual-direction.md"

# ── --upgrade respeta el producto y la dirección del proyecto, aunque la
# plantilla haya cambiado desde que se instaló (hash antiguo en el manifiesto)
awk -F '\t' 'BEGIN { OFS = "\t" } $1 == "docs/product.md" || $1 == "docs/visual-direction.md" { $2 = "0000" } { print }' \
  "$APP/.claude/harness-manifest.tsv" >"$TMP_DIR/manifest.tsv"
mv "$TMP_DIR/manifest.tsv" "$APP/.claude/harness-manifest.tsv"
printf '\nNota propia del producto\n' >>"$APP/docs/product.md"
cp "$APP/docs/product.md" "$TMP_DIR/product.before"
cp "$APP/docs/visual-direction.md" "$TMP_DIR/design.before"
bash "$ROOT_DIR/apply-template.sh" --upgrade "$APP" >"$OUTPUT_FILE" 2>&1 || fail "apply-template --upgrade falló"
refute_contains "$OUTPUT_FILE" 'CONFLICTO: docs/product.md'
refute_contains "$OUTPUT_FILE" 'CONFLICTO: docs/visual-direction.md'
cmp -s "$TMP_DIR/product.before" "$APP/docs/product.md" || fail "--upgrade modificó docs/product.md"
cmp -s "$TMP_DIR/design.before" "$APP/docs/visual-direction.md" || fail "--upgrade modificó docs/visual-direction.md"

# Un proyecto anterior a esta versión recibe los documentos al actualizar
OLD="$TMP_DIR/old"
mkdir -p "$OLD"
bash "$ROOT_DIR/apply-template.sh" "$OLD" viejo >/dev/null 2>&1 || fail "apply-template falló (old)"
rm "$OLD/docs/product.md" "$OLD/docs/visual-direction.md"
grep -v -e '^docs/product\.md' -e '^docs/visual-direction\.md' "$OLD/.claude/harness-manifest.tsv" >"$TMP_DIR/mf"
mv "$TMP_DIR/mf" "$OLD/.claude/harness-manifest.tsv"
bash "$ROOT_DIR/apply-template.sh" --upgrade "$OLD" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade (old) falló"
assert_contains "$OUTPUT_FILE" 'docs/product.md'
[ -f "$OLD/docs/product.md" ] || fail "--upgrade no copió docs/product.md"
[ -f "$OLD/docs/visual-direction.md" ] || fail "--upgrade no copió docs/visual-direction.md"
assert_contains "$OLD/docs/product.md" '# Producto — viejo'

# Y si ya tenía specs aprobadas, esas quedan exentas del gate de producto
OLD2="$TMP_DIR/old2"
mkdir -p "$OLD2"
bash "$ROOT_DIR/apply-template.sh" "$OLD2" viejo >/dev/null 2>&1 || fail "apply-template falló (old2)"
rm "$OLD2/docs/product.md"
grep -v -e '^docs/product\.md' "$OLD2/.claude/harness-manifest.tsv" >"$TMP_DIR/mf"
mv "$TMP_DIR/mf" "$OLD2/.claude/harness-manifest.tsv"
printf '[{"id":1,"name":"agenda","status":"spec_ready"},{"id":2,"name":"cobros","status":"pending"},{"id":3,"name":"login","status":"done"}]\n' \
  >"$OLD2/feature_list.json"
bash "$ROOT_DIR/apply-template.sh" --upgrade "$OLD2" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade (old2) falló"
assert_contains "$OUTPUT_FILE" 'quedan exentas: agenda'
assert_contains "$OLD2/docs/product.md" 'exenta: agenda'
refute_contains "$OLD2/docs/product.md" 'cobros'

# ── Documentación: C11, agentes y búsqueda por oficio
assert_contains "$TEMPLATE/CHECKPOINTS.md" '## C11 — Producto y diseño propios'
assert_contains "$TEMPLATE/CHECKPOINTS.md" '`docs/product.md`, `docs/visual-direction.md`'
assert_contains "$TEMPLATE/.claude/agents/reviewer.md" '## Checklist C11 — Producto y diseño propios'
assert_contains "$TEMPLATE/.claude/agents/spec_author.md" 'docs/product.md'
assert_contains "$TEMPLATE/.claude/agents/implementer.md" 'docs/visual-direction.md'
assert_contains "$TEMPLATE/.claude/agents/leader.md" 'harness-product-design'
assert_contains "$TEMPLATE/AGENTS.md" 'Ninguna spec se escribe sin producto definido'
assert_contains "$TEMPLATE/.claude/skills/harness-stack-skills/SKILL.md" 'bash scripts/detect-stack --roles'
assert_contains "$TEMPLATE/.claude/skills/harness-stack-skills/SKILL.md" '### 5. Buscar candidatas por oficio'

# Cada candidata de referencia lleva una revisión fijada de 40 caracteres
SOURCES="$TEMPLATE/.claude/skills/harness-stack-skills/sources.md"
awk '/^### Propuestas posibles/ { on = 1; next } /^### / { on = 0 } on && /^\| [A-ZÁÉÍÓÚa-z]/ && !/^\| Oficio/' "$SOURCES" >"$TMP_DIR/candidates"
[ "$(wc -l <"$TMP_DIR/candidates" | tr -d ' ')" -ge 8 ] || fail "sources.md debía listar al menos 8 candidatas por oficio"
while IFS= read -r row; do
  printf '%s\n' "$row" | grep -Eq '`[0-9a-f]{40}`' || fail "candidata sin revisión fijada: $row"
done <"$TMP_DIR/candidates"

printf 'PASS: roles del proyecto, producto y dirección visual en init.sh, --upgrade, C11 y skills por oficio verificados\n'
