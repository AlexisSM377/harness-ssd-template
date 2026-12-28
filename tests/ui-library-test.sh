#!/usr/bin/env bash
# Librería de componentes: detección en detect-stack, ui_library en init.sh, la
# skill harness-ui-library y su catálogo de skills por librería.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEMPLATE="$ROOT_DIR/template"
DETECT="$TEMPLATE/scripts/detect-stack"
SKILL="$TEMPLATE/.claude/skills/harness-ui-library"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-ui-library-test.XXXXXX")"
OUTPUT_FILE="$TMP_DIR/output.log"
TAB="$(printf '\t')"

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

# Crea un proyecto con esas dependencias y deja su reporte en OUTPUT_FILE.
n=0
report_deps() { # dependencias JSON
  n=$((n + 1))
  CASE="$TMP_DIR/case$n"
  mkdir -p "$CASE"
  printf '{"dependencies":{%s}}\n' "$1" >"$CASE/package.json"
  bash "$DETECT" --report "$CASE" >"$OUTPUT_FILE"
}

# ── detect-stack: una librería por paquete, en la categoría ui
while IFS='|' read -r package tag; do
  report_deps "\"$package\":\"1.0.0\""
  grep -Fxq "ui${TAB}${tag}${TAB}package.json" "$OUTPUT_FILE" || fail "$package debía detectarse como $tag"
done <<'CASES'
@mui/material|material-ui
@mantine/core|mantine
@chakra-ui/react|chakra-ui
antd|ant-design
@heroui/react|heroui
@base-ui/react|base-ui
react-aria-components|react-aria
radix-ui|radix
@radix-ui/react-dialog|radix
react-bootstrap|bootstrap
daisyui|daisyui
@nuxt/ui|nuxt-ui
vuetify|vuetify
element-plus|element-plus
quasar|quasar
reka-ui|reka-ui
primevue|primevue
@angular/material|angular-material
ng-zorro-antd|ng-zorro
@spartan-ng/brain|spartan-ui
primeng|primeng
bits-ui|bits-ui
@skeletonlabs/skeleton-svelte|skeleton
gsap|gsap
@gsap/react|gsap
three|threejs
@react-three/fiber|react-three-fiber
react-native-paper|react-native-paper
@gluestack-ui/core|gluestack-ui
tamagui|tamagui
CASES

# shadcn copia código y no deja dependencia: se reconoce por components.json
while IFS='|' read -r schema tag; do
  report_deps '"react":"19.0.0"'
  printf '{\n  "$schema": "%s",\n  "style": "new-york"\n}\n' "$schema" >"$CASE/components.json"
  bash "$DETECT" --report "$CASE" >"$OUTPUT_FILE"
  grep -Fxq "ui${TAB}${tag}${TAB}components.json" "$OUTPUT_FILE" || fail "$schema debía detectarse como $tag"
done <<'CASES'
https://ui.shadcn.com/schema.json|shadcn
https://shadcn-vue.com/schema.json|shadcn-vue
https://shadcn-svelte.com/schema.json|shadcn-svelte
CASES
report_deps '"react":"19.0.0"'
printf '{"components":["button"]}\n' >"$CASE/components.json"
bash "$DETECT" --report "$CASE" >"$OUTPUT_FILE"
refute_contains "$OUTPUT_FILE" 'shadcn' # otro components.json no es shadcn

# Un script llamado "bootstrap" no es la librería; la dependencia sí
for script in 'lerna bootstrap' './scripts/bootstrap.sh' 'pnpm install && pnpm build' yarn make './scripts/0-setup.sh'; do
  n=$((n + 1))
  mkdir -p "$TMP_DIR/case$n"
  printf '{"scripts":{"bootstrap":"%s"},"dependencies":{"react":"19.0.0"}}\n' "$script" >"$TMP_DIR/case$n/package.json"
  bash "$DETECT" --report "$TMP_DIR/case$n" >"$OUTPUT_FILE"
  refute_contains "$OUTPUT_FILE" "ui${TAB}bootstrap"
  assert_contains "$OUTPUT_FILE" "framework${TAB}react"
done
for version in '^5.3.9' '>=5 <6' 'latest' 'catalog:' 'npm:bootstrap@5' '5.x'; do
  report_deps "\"bootstrap\":\"$version\""
  assert_contains "$OUTPUT_FILE" "ui${TAB}bootstrap"
done

# Las librerías móviles no convierten una app React Native en frontend web
report_deps '"expo":"54.0.0","react":"19.0.0","react-native":"0.81.0","react-native-paper":"5.0.0"'
bash "$DETECT" --roles "$CASE" >"$OUTPUT_FILE"
assert_contains "$OUTPUT_FILE" "mobile${TAB}expo, react-native, react-native-paper"
refute_contains "$OUTPUT_FILE" 'frontend'
# Y las que también son para web no convierten una web en app móvil
report_deps '"next":"16.0.0","react":"19.0.0","react-dom":"19.0.0","tamagui":"1.0.0"'
bash "$DETECT" --roles "$CASE" >"$OUTPUT_FILE"
assert_contains "$OUTPUT_FILE" "frontend${TAB}nextjs, react, tamagui"
refute_contains "$OUTPUT_FILE" 'mobile'

# ── Catálogo: cada skill proponible lleva revisión fijada y una suma correcta
[ -f "$SKILL/SKILL.md" ] || fail "falta harness-ui-library/SKILL.md"
for section in '## React' '## Vue y Nuxt' '## Angular' '## Svelte' '## Cualquier framework' '## Móvil'; do
  assert_contains "$SKILL/libraries.md" "$section"
done
awk '/^### Proponibles/ { on = 1; next } /^### / { on = 0 } on && /^\| / && !/^\| Librería/' \
  "$SKILL/libraries.md" >"$TMP_DIR/skills"
[ "$(wc -l <"$TMP_DIR/skills" | tr -d ' ')" -ge 5 ] || fail "libraries.md debía listar al menos 5 skills proponibles"
STACK_SKILLS="$TEMPLATE/.claude/skills/harness-stack-skills"
SOURCES="$STACK_SKILLS/sources.md"
for doc in "$SOURCES" "$STACK_SKILLS/SKILL.md" "$STACK_SKILLS/profile-template.md" "$ROOT_DIR/README.md"; do
  assert_contains "$doc" '40/100'
done
assert_contains "$SOURCES" 'cualquier `fail` = rechazo'
assert_contains "$STACK_SKILLS/SKILL.md" 'Instala **solo** las marcadas `[x]`'

# Valida la tabla de seis señales de sources.md, incluida la banda de 40 a 59.
valid_score() { # desglose, señales
  awk -v signals="$2" '
    NF != 8 || $1 !~ /^[0-9]+$/ || $2 != "=" || tolower(signals) ~ /fail/ { exit 1 }
    tolower(signals) ~ /warn/ && $4 != "A8" { exit 1 }
    $3 !~ /^O(0|10|20|30)$/ || $4 !~ /^A(0|5|8|20)$/ || $5 !~ /^I(0|6|12|16|20)$/ { exit 1 }
    $6 !~ /^E(0|5|8|10)$/ || $7 !~ /^M(0|3|6|10)$/ || $8 !~ /^Aj(0|5|10)$/ { exit 1 }
    {
      for (i = 3; i <= NF; i++) { sub(/^[A-Za-z]+/, "", $i); sum += $i }
      exit !(sum == $1 && sum >= 40)
    }' <<<"$1"
}
valid_score '40 = O0 A20 I0 E0 M10 Aj10' 'pass/pass/pass' || fail "se perdió una skill de nicho con 40"
valid_score '59 = O10 A20 I16 E0 M3 Aj10' 'pass/pass/pass' || fail "se excluyeron 59 puntos"
valid_score '60 = O10 A20 I0 E10 M10 Aj10' 'pass/pass/pass' || fail "regresión en el mínimo anterior"
if valid_score '39 = O0 A20 I6 E0 M3 Aj10' 'pass/pass/pass'; then fail "se aceptaron 39 puntos"; fi
if valid_score '40 = O0 A20 I6 E0 M3 Aj10' 'pass/pass/pass'; then fail "suma incorrecta"; fi
if valid_score '86 = O30 A20 I16 E8 M6 Aj6' 'pass/pass/pass'; then fail "ajuste fuera de escala"; fi
if valid_score '40 = O0 A20 I0 E0 M10 Aj10' 'pass/pass/warn'; then fail "se puntuó warn como pass"; fi
if valid_score '80 = O30 A0 I20 E10 M10 Aj10' 'pass/pass/**fail**'; then fail "se ignoró un fail"; fi

check_rows() { # archivo con filas de una tabla de candidatas
  local row score signals
  while IFS= read -r row; do
    grep -Eq '`[0-9a-f]{40}`' <<<"$row" || fail "skill sin revisión fijada: $row"
    IFS='|' read -r _ _ _ _ score signals _ <<<"$row"
    valid_score "$score" "$signals" || fail "puntuación o auditoría inválida: $row"
  done <"$1"
}
check_rows "$TMP_DIR/skills"

# ── Candidatas por tecnología de interfaz (catálogo UI Skills)
awk '/^### Candidatas por tecnología de interfaz/ { on = 1; next } /^### / { on = 0 } on && /^\| / && !/^\| Tecnología/' \
  "$SOURCES" >"$TMP_DIR/by-stack"
[ "$(wc -l <"$TMP_DIR/by-stack" | tr -d ' ')" -ge 12 ] || fail "sources.md debía listar al menos 12 candidatas por tecnología"
check_rows "$TMP_DIR/by-stack"
# La primera columna son nombres que detect-stack emite: si no, nadie llegaría a la fila
sed -n "/^  cat <<'RULES'/,/^RULES/p" "$DETECT" | cut -f4 | sort -u >"$TMP_DIR/techs"
cut -d '|' -f 2 "$TMP_DIR/by-stack" | grep -oE '`[^`]+`' | tr -d '`' | sort -u >"$TMP_DIR/used"
[ -s "$TMP_DIR/used" ] || fail "las candidatas no nombran tecnologías"
while IFS= read -r tech; do
  grep -Fxq "$tech" "$TMP_DIR/techs" || fail "detect-stack no reconoce la tecnología '$tech' de sources.md"
done <"$TMP_DIR/used"
# Lo que ya viene con la plantilla no se propone
cut -f1 "$TEMPLATE/.claude/skills/skills.lock" | grep -v '^#' >"$TMP_DIR/bundled"
while IFS= read -r name; do
  if grep -Fq "| \`$name\` |" "$TMP_DIR/by-stack"; then fail "$name ya viene incluida: no debe proponerse"; fi
done <"$TMP_DIR/bundled"

# React Router como librería y como framework son skills distintas
report_deps '"react":"19.0.0","react-router-dom":"7.9.0"'
assert_contains "$OUTPUT_FILE" "framework${TAB}react-router${TAB}package.json"
refute_contains "$OUTPUT_FILE" 'remix'
report_deps '"react":"19.0.0","react-router":"7.9.0","@react-router/dev":"7.9.0"'
assert_contains "$OUTPUT_FILE" "framework${TAB}remix${TAB}package.json"

# ── El resto del harness la usa
assert_contains "$TEMPLATE/.claude/agents/leader.md" 'harness-ui-library'
assert_contains "$TEMPLATE/.claude/agents/implementer.md" 'docs/stack.md` §5.1'
assert_contains "$TEMPLATE/.claude/agents/implementer.md" 'fixing-accessibility'
assert_contains "$TEMPLATE/.claude/agents/implementer.md" 'fixing-motion-performance'
assert_contains "$TEMPLATE/.claude/agents/reviewer.md" 'fixing-accessibility'
assert_contains "$TEMPLATE/.claude/agents/leader.md" 'solo §1 a §5'
assert_contains "$TEMPLATE/AGENTS.md" 'harness-ui-library'
assert_contains "$TEMPLATE/CHECKPOINTS.md" 'N/A mientras `ui_library` no exista'
# La sección que se añade a un proyecto anterior es la misma que la de la plantilla
section_5_1() { awk '/^### 5.1 Librería de componentes$/ { on = 1 } on && /^(```|## )/ { on = 0 } on && (/^\|/ || /^- /)' "$1"; }
[ -n "$(section_5_1 "$TEMPLATE/docs/stack.md")" ] || fail "docs/stack.md no tiene §5.1"
[ "$(section_5_1 "$TEMPLATE/docs/stack.md")" = "$(section_5_1 "$SKILL/SKILL.md")" ] ||
  fail "el §5.1 de harness-ui-library/SKILL.md no coincide con el de docs/stack.md"
for skill in harness-stack-advisor harness-stack-skills harness-product-design; do
  assert_contains "$TEMPLATE/.claude/skills/$skill/SKILL.md" 'harness-ui-library'
done
assert_contains "$TEMPLATE/.claude/skills/harness-stack-skills/profile-template.md" '## Skills de librerías de componentes'

# ── init.sh
command -v node >/dev/null 2>&1 || command -v python3 >/dev/null 2>&1 || {
  printf 'SKIP: sin node ni python3, se omiten las pruebas de init.sh\n'
  exit 0
}

APP="$TMP_DIR/app"
mkdir -p "$APP"
bash "$ROOT_DIR/apply-template.sh" "$APP" demo >"$OUTPUT_FILE" 2>&1 || fail "apply-template falló"
[ -f "$APP/.claude/skills/harness-ui-library/libraries.md" ] || fail "no se copió la skill"
assert_contains "$APP/.claude/skills/skills.lock" "harness-ui-library${TAB}local"
assert_contains "$APP/.claude/skills/README.md" '[harness-ui-library]'
assert_contains "$APP/docs/stack.md" '### 5.1 Librería de componentes'

run_init() {
  (cd "$APP" && bash ./init.sh --harness-only) >"$OUTPUT_FILE" 2>&1
}

edit_stack() { # expresión de sed
  sed "$1" "$APP/docs/stack.md" >"$TMP_DIR/stack.md"
  mv "$TMP_DIR/stack.md" "$APP/docs/stack.md"
}

approve_stack() {
  edit_stack 's/^status: [a-z]*/status: approved/; s/^- \[ \] Aprobado por humano (fecha: ____-__-__)/- [x] Aprobado por humano (fecha: 2026-12-15)/'
}

WARNING='sin librería de componentes decidida'

# Sin stack aprobado no hay framework para el que elegir
printf '{"dependencies":{"react":"19.0.0","react-dom":"19.0.0"}}\n' >"$APP/package.json"
run_init || fail "init.sh no debía fallar con el stack pendiente"
refute_contains "$OUTPUT_FILE" "$WARNING"

# Stack aprobado con interfaz: avisa, no falla
approve_stack
run_init || fail "la librería pendiente solo debe avisar"
assert_contains "$OUTPUT_FILE" "$WARNING"
assert_contains "$OUTPUT_FILE" 'harness-ui-library'
# También si el humano decidió conservar el stack que ya tenía
edit_stack 's/^status: approved/status: kept/'
run_init || fail "la librería pendiente solo debe avisar (stack kept)"
assert_contains "$OUTPUT_FILE" "$WARNING"
edit_stack 's/^status: kept/status: approved/'

# Stack aprobado sin interfaz: nada que elegir
mv "$APP/package.json" "$TMP_DIR/package.json"
run_init || fail "init.sh no debía fallar sin interfaz"
refute_contains "$OUTPUT_FILE" "$WARNING"
mv "$TMP_DIR/package.json" "$APP/package.json"

# Elegida o descartada por un agente, sin la línea humana: falla, aunque el
# stack esté aprobado
for value in 'mantine, shadcn' none; do
  edit_stack "s/^ui_library: [a-z, -]*/ui_library: $value /"
  if run_init; then fail "ui_library: $value sin aprobación debía fallar"; fi
  assert_contains "$OUTPUT_FILE" "falta la línea 'Librería elegida por humano'"
done

# Marcada sin fecha sigue sin valer
edit_stack 's/^- \[ \] Librería elegida por humano/- [x] Librería elegida por humano/'
if run_init; then fail "la elección sin fecha debía fallar"; fi

edit_stack 's/^- \[x\] Librería elegida por humano (fecha: ____-__-__)/- [x] Librería elegida por humano (fecha: 2026-12-15)/'
run_init || fail "ninguna librería, por decisión humana, debía pasar"
assert_contains "$OUTPUT_FILE" 'Sin librería de componentes por decisión humana'
edit_stack 's/^ui_library: none/ui_library: mantine, shadcn/'
run_init || fail "varias librerías elegidas debían pasar"
assert_contains "$OUTPUT_FILE" 'Librería de componentes elegida (docs/stack.md §5.1: mantine, shadcn)'

# La línea de la librería no aprueba el stack
edit_stack 's/^- \[x\] Aprobado por humano (fecha: 2026-12-15)/- [ ] Aprobado por humano (fecha: ____-__-__)/'
if run_init; then fail "elegir librería no debe aprobar el stack"; fi
assert_contains "$OUTPUT_FILE" 'falta la aprobación humana'
approve_stack

# Un docs/stack.md anterior a esta decisión: ni aviso ni fallo, y --upgrade lo respeta
edit_stack '/^ui_library:/d'
cp "$APP/docs/stack.md" "$TMP_DIR/stack-before.md"
run_init || fail "un docs/stack.md sin ui_library no debía fallar"
refute_contains "$OUTPUT_FILE" "$WARNING"
rm -rf "$APP/.claude/skills/harness-ui-library"
grep -v 'harness-ui-library' "$APP/.claude/harness-manifest.tsv" >"$TMP_DIR/mf"
mv "$TMP_DIR/mf" "$APP/.claude/harness-manifest.tsv"
grep -v '^harness-ui-library' "$APP/.claude/skills/skills.lock" >"$TMP_DIR/lock"
mv "$TMP_DIR/lock" "$APP/.claude/skills/skills.lock"
bash "$ROOT_DIR/apply-template.sh" --upgrade "$APP" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade falló"
[ -f "$APP/.claude/skills/harness-ui-library/SKILL.md" ] || fail "--upgrade no copió la skill"
cmp -s "$TMP_DIR/stack-before.md" "$APP/docs/stack.md" || fail "--upgrade cambió docs/stack.md"
run_init || fail "init.sh falló tras --upgrade"

printf 'PASS: detección de librerías de componentes, elección humana en init.sh, catálogo de skills y --upgrade verificados\n'
