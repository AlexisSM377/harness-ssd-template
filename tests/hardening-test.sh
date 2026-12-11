#!/usr/bin/env bash
# Secretos, registro de skills, permisos, C8, actualización del harness y CI.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-hardening-test.XXXXXX")"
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

git_q() {
  git -c user.name=harness-test -c user.email=harness-test@example.invalid \
    -c init.defaultBranch=main -c commit.gpgsign=false "$@" >/dev/null 2>&1
}

json_runtime=""
command -v node >/dev/null 2>&1 && json_runtime=node
[ -n "$json_runtime" ] || { command -v python3 >/dev/null 2>&1 && json_runtime=python3; } || true

new_project() {
  mkdir -p "$1"
  bash "$ROOT_DIR/apply-template.sh" "$1" demo >"$OUTPUT_FILE" 2>&1 ||
    fail "apply-template.sh falló en $1"
}

init_ok() {
  (cd "$1" && bash ./init.sh "${@:2}") >"$OUTPUT_FILE" 2>&1 ||
    fail "init.sh ${*:2} debía pasar en $1"
}

init_fails() {
  if (cd "$1" && bash ./init.sh "${@:3}") >"$OUTPUT_FILE" 2>&1; then
    fail "init.sh ${*:3} debía fallar en $1"
  fi
  assert_contains "$OUTPUT_FILE" "$2"
}

# ── Archivos nuevos de la plantilla ─────────────────────────────
APP="$TMP_DIR/app"
new_project "$APP"
for f in GEMINI.md .github/workflows/harness.yml docs/security.md \
  scripts/skills-lock .claude/skills/skills.lock .claude/harness-manifest.tsv; do
  [ -f "$APP/$f" ] || fail "falta $f en el proyecto generado"
done
assert_contains "$APP/GEMINI.md" 'AGENTS.md'
assert_contains "$APP/.github/workflows/harness.yml" 'bash ./init.sh'
assert_contains "$APP/.github/workflows/harness.yml" 'audit-deps --strict'
assert_contains "$APP/.claude/harness-manifest.tsv" '# project: demo'

# ── Permisos de Claude Code ────────────────────────────────────
if [ -n "$json_runtime" ]; then
  if [ "$json_runtime" = node ]; then
    node -e 'JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"))' "$APP/.claude/settings.json"
  else
    python3 -c 'import json, sys; json.load(open(sys.argv[1]))' "$APP/.claude/settings.json"
  fi || fail "settings.json no es JSON válido"
fi
for rule in 'Read(./.env)' 'Read(**/.env)' 'Read(**/.env.staging)' 'Bash(cat .env:*)' \
  'Bash(npx skills add:*)' 'Bash(pnpm dlx skills add:*)' 'Bash(bunx skills add:*)' 'Bash(yarn dlx skills add:*)' \
  'Bash(git push --force:*)' 'Bash(git push:*)' \
  'Bash(bash scripts/skills-lock:*)' 'Bash(./scripts/skills-lock:*)' 'Bash(scripts/skills-lock:*)'; do
  assert_contains "$APP/.claude/settings.json" "$rule"
done
if grep -Fq '.env.example' "$APP/.claude/settings.json"; then
  fail "settings.json no debe bloquear .env.example"
fi

[ -n "$json_runtime" ] || {
  printf 'SKIP: sin node ni python3, se omiten las pruebas de init.sh\n'
  exit 0
}
export HARNESS_JSON_RUNTIME="$json_runtime"

# ── Secretos ───────────────────────────────────────────────────
if command -v git >/dev/null 2>&1; then
  SEC="$TMP_DIR/secrets"
  new_project "$SEC"
  (
    cd "$SEC"
    git_q init
    printf 'TOKEN=x\n' >.env
    printf 'TOKEN=\n' >.env.example
    git check-ignore -q .env
    ! git check-ignore -q .env.example
    git check-ignore -q prod.key
  ) || fail ".gitignore debe ignorar .env y claves, pero no .env.example"

  init_ok "$SEC" --harness-only
  assert_contains "$OUTPUT_FILE" 'Sin secretos versionados'

  (cd "$SEC" && git_q add -f .env)
  init_fails "$SEC" 'Secretos versionados en git: .env' --harness-only
  (cd "$SEC" && git_q rm --cached .env)

  # Plantillas sin valores y claves públicas no son secretos (y .gitignore las deja pasar)
  (cd "$SEC" && printf 'A=\n' >.env.template && printf 'ssh-ed25519 AAAA x\n' >id_ed25519.pub &&
    git_q add .env.template id_ed25519.pub .env.example) || fail ".gitignore debe permitir plantillas .env y claves públicas"
  init_ok "$SEC" --harness-only
  # Un entorno concreto sí lo es, salvo que el proyecto lo declare en SECRETS_ALLOW
  (cd "$SEC" && printf 'T=x\n' >.env.staging && git_q add -f .env.staging)
  init_fails "$SEC" 'Secretos versionados en git: .env.staging' --harness-only
  printf 'SECRETS_ALLOW=".env.test .env.staging"\n' >>"$SEC/init.config.sh"
  init_ok "$SEC" --harness-only
  sed '/^SECRETS_ALLOW=/d' "$SEC/init.config.sh" >"$TMP_DIR/cfg" && mv "$TMP_DIR/cfg" "$SEC/init.config.sh"
  (cd "$SEC" && git_q rm -q --cached .env.staging .env.template id_ed25519.pub .env.example)

  grep -v '^\.env$' "$SEC/.gitignore" >"$TMP_DIR/gi" && mv "$TMP_DIR/gi" "$SEC/.gitignore"
  init_fails "$SEC" '.gitignore no lo ignora' --harness-only
fi

# ── Registro de skills ─────────────────────────────────────────
SK="$TMP_DIR/skills"
new_project "$SK"
init_ok "$SK" --harness-only
assert_contains "$OUTPUT_FILE" 'Skills verificadas'

printf '\nInstrucción inyectada\n' >>"$SK/.claude/skills/find-skills/SKILL.md"
init_fails "$SK" 'find-skills: su contenido cambió' --harness-only
(cd "$SK" && bash scripts/skills-lock relock find-skills) >/dev/null
init_ok "$SK" --harness-only

mkdir -p "$SK/.claude/skills/sin-revisar"
printf -- '---\nname: sin-revisar\ndescription: x\n---\n' >"$SK/.claude/skills/sin-revisar/SKILL.md"
init_fails "$SK" 'sin-revisar: instalada sin registrar' --harness-only
(cd "$SK" && bash scripts/skills-lock add-local sin-revisar) >/dev/null
init_ok "$SK" --harness-only

rm -rf "$SK/.claude/skills/sin-revisar"
init_fails "$SK" 'sin-revisar: registrada pero no instalada' --harness-only
(cd "$SK" && bash scripts/skills-lock remove sin-revisar) >/dev/null
init_ok "$SK" --harness-only

if command -v git >/dev/null 2>&1; then
  UPSTREAM="$TMP_DIR/upstream"
  mkdir -p "$UPSTREAM/skills/demo-skill"
  printf -- '---\nname: demo-skill\ndescription: demo\n---\nv1\n' >"$UPSTREAM/skills/demo-skill/SKILL.md"
  (cd "$UPSTREAM" && git_q init && git_q add . && git_q commit -m v1)
  sha_v1="$(git -C "$UPSTREAM" rev-parse HEAD)"
  printf 'v2 maliciosa\n' >>"$UPSTREAM/skills/demo-skill/SKILL.md"
  (cd "$UPSTREAM" && git_q commit -am v2)

  for bad in main "${sha_v1:0:7}" 0000000000000000000000000000000000000000; do
    if (cd "$SK" && bash scripts/skills-lock install demo-skill "$UPSTREAM" "$bad" skills/demo-skill) \
      >"$OUTPUT_FILE" 2>&1; then
      fail "skills-lock aceptó la revisión '$bad'"
    fi
  done
  [ ! -e "$SK/.claude/skills/demo-skill" ] || fail "una instalación rechazada dejó archivos"

  (cd "$SK" && bash scripts/skills-lock install demo-skill "$UPSTREAM" "$sha_v1" skills/demo-skill) \
    >"$OUTPUT_FILE" 2>&1 || fail "skills-lock no instaló un commit válido"
  if grep -Fq 'v2 maliciosa' "$SK/.claude/skills/demo-skill/SKILL.md"; then
    fail "skills-lock instaló la última versión en vez del commit revisado"
  fi
  assert_contains "$SK/.claude/skills/skills.lock" "$sha_v1"
  init_ok "$SK" --harness-only
fi

# ── C8: riesgos aceptados con fecha de revisión ────────────────
RISK="$TMP_DIR/risk"
new_project "$RISK"
printf '| GHSA-xxxx | lib | sin arreglo | ninguna | humano | revisar: 2000-01-01 |\n' \
  >>"$RISK/docs/security.md"
init_ok "$RISK" --harness-only
assert_contains "$OUTPUT_FILE" 'revisión vencida'
init_fails "$RISK" 'revisión vencida'
sed 's/revisar: 2000-01-01/revisar: 2999-01-01/' "$RISK/docs/security.md" >"$TMP_DIR/sec"
mv "$TMP_DIR/sec" "$RISK/docs/security.md"
init_ok "$RISK"
assert_contains "$OUTPUT_FILE" 'Sin riesgos aceptados vencidos'

# ── apply-template.sh --upgrade ────────────────────────────────
# Copia de la plantilla para simular una versión nueva sin tocar el repo real.
NEWTPL="$TMP_DIR/newtpl"
mkdir -p "$NEWTPL"
cp "$ROOT_DIR/apply-template.sh" "$NEWTPL/"
cp -R "$ROOT_DIR/template" "$NEWTPL/template"

UP="$TMP_DIR/up"
mkdir -p "$UP"
bash "$NEWTPL/apply-template.sh" "$UP" 'Mi Proyecto' 'go' >/dev/null 2>&1

printf '\nNOTA LOCAL\n' >>"$UP/AGENTS.md"                 # modificado; la plantilla también cambiará
printf '\nNOTA LOCAL\n' >>"$UP/docs/obsidian.md"          # modificado; la plantilla no cambiará
printf '[{"id":1,"name":"x","status":"pending"}]\n' >"$UP/feature_list.json" # contenido del proyecto
mkdir -p "$UP/.claude/skills/mia"
printf -- '---\nname: mia\ndescription: x\n---\n' >"$UP/.claude/skills/mia/SKILL.md"
(cd "$UP" && bash scripts/skills-lock add-local mia) >/dev/null

# "Nueva versión" de la plantilla
printf '\nCAMBIO PLANTILLA\n' >>"$NEWTPL/template/AGENTS.md"
printf '\nCAMBIO PLANTILLA\n' >>"$NEWTPL/template/CHECKPOINTS.md"
printf '\nCAMBIO PLANTILLA\n' >>"$NEWTPL/template/feature_list.json"
printf 'nuevo\n' >"$NEWTPL/template/docs/nuevo.md"
rm "$NEWTPL/template/docs/obsidian.md"
printf '\ncambio\n' >>"$NEWTPL/template/.claude/skills/systematic-debugging/SKILL.md"
(cd "$NEWTPL/template" && HARNESS_ROOT="$NEWTPL/template" bash scripts/skills-lock relock systematic-debugging) >/dev/null

cp "$UP/CHECKPOINTS.md" "$TMP_DIR/checkpoints.before"
bash "$NEWTPL/apply-template.sh" --upgrade --dry-run "$UP" >"$OUTPUT_FILE" 2>&1 ||
  fail "--upgrade --dry-run falló"
assert_contains "$OUTPUT_FILE" 'ACTUALIZADO: CHECKPOINTS.md'
cmp -s "$TMP_DIR/checkpoints.before" "$UP/CHECKPOINTS.md" || fail "--dry-run modificó archivos"
[ ! -e "$UP/AGENTS.md.harness-new" ] || fail "--dry-run creó un .harness-new"

bash "$NEWTPL/apply-template.sh" --upgrade "$UP" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade falló"
assert_contains "$OUTPUT_FILE" 'ACTUALIZADO: CHECKPOINTS.md'
assert_contains "$UP/CHECKPOINTS.md" 'CAMBIO PLANTILLA'
assert_contains "$OUTPUT_FILE" 'CONFLICTO: AGENTS.md'
assert_contains "$UP/AGENTS.md" 'NOTA LOCAL'
assert_contains "$UP/AGENTS.md.harness-new" 'CAMBIO PLANTILLA'
assert_contains "$UP/AGENTS.md.harness-new" 'Proyecto: **Mi Proyecto**'
assert_contains "$OUTPUT_FILE" 'OK: docs/nuevo.md copiado'
assert_contains "$OUTPUT_FILE" 'OBSOLETO: docs/obsidian.md'
assert_contains "$UP/docs/obsidian.md" 'NOTA LOCAL'
if grep -Fq 'CAMBIO PLANTILLA' "$UP/feature_list.json"; then
  fail "--upgrade tocó feature_list.json"
fi
assert_contains "$UP/.claude/skills/systematic-debugging/SKILL.md" 'cambio'
assert_contains "$UP/.claude/skills/skills.lock" "$(printf 'mia\tlocal')"
[ -x "$UP/scripts/skills-lock" ] || fail "--upgrade dejó scripts sin permiso de ejecución"
[ -x "$UP/.claude/hooks/guard" ] || fail "--upgrade dejó el hook guardián sin permiso de ejecución"

sed 's/Features completadas\*\*: 0\/0/Features completadas**: 0\/1/' "$UP/STATUS.md" >"$TMP_DIR/st"
mv "$TMP_DIR/st" "$UP/STATUS.md"
init_ok "$UP" --harness-only
assert_contains "$OUTPUT_FILE" 'Conflictos de actualización del harness sin resolver: AGENTS.md.harness-new'

# Resuelto el conflicto, una segunda actualización no vuelve a molestar.
rm "$UP/AGENTS.md.harness-new"
bash "$NEWTPL/apply-template.sh" --upgrade "$UP" >"$OUTPUT_FILE" 2>&1 || fail "segunda --upgrade falló"
if grep -Fq 'CONFLICTO' "$OUTPUT_FILE"; then
  fail "un conflicto ya resuelto no debe repetirse si la plantilla no cambió"
fi

# Lo que el proyecto quitó a propósito no vuelve con --upgrade
rm "$UP/.github/workflows/harness.yml" "$UP/GEMINI.md"
(cd "$UP" && bash scripts/skills-lock remove find-skills) >/dev/null || fail "skills-lock remove falló"
[ ! -e "$UP/.claude/skills/find-skills" ] || fail "skills-lock remove no borró la skill"
for run in 1 2; do
  bash "$NEWTPL/apply-template.sh" --upgrade "$UP" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade $run tras borrar archivos falló"
  assert_contains "$OUTPUT_FILE" 'BORRADO: .github/workflows/harness.yml lo quitaste tú'
  assert_contains "$OUTPUT_FILE" 'BORRADO: .claude/skills/find-skills/SKILL.md'
  assert_contains "$OUTPUT_FILE" 'AVISO: skill find-skills quitada por ti'
  assert_contains "$OUTPUT_FILE" 'borrados por ti (respetados)'
  [ ! -e "$UP/.github/workflows/harness.yml" ] || fail "--upgrade $run restauró harness.yml"
  [ ! -e "$UP/GEMINI.md" ] || fail "--upgrade $run restauró GEMINI.md"
  [ ! -e "$UP/.claude/skills/find-skills" ] || fail "--upgrade $run restauró find-skills"
  if grep -q '^find-skills' "$UP/.claude/skills/skills.lock"; then fail "--upgrade $run volvió a registrar find-skills"; fi
done
init_ok "$UP" --harness-only
# Para recuperar un archivo basta con quitar su línea del manifiesto
grep -v '^GEMINI\.md' "$UP/.claude/harness-manifest.tsv" >"$TMP_DIR/mf" && mv "$TMP_DIR/mf" "$UP/.claude/harness-manifest.tsv"
bash "$NEWTPL/apply-template.sh" --upgrade "$UP" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade para recuperar falló"
assert_contains "$OUTPUT_FILE" 'OK: GEMINI.md copiado'

# Proyecto anterior al manifiesto: las diferencias se tratan como conflicto.
LEGACY="$TMP_DIR/legacy"
new_project "$LEGACY"
rm "$LEGACY/.claude/harness-manifest.tsv"
printf '\nLOCAL\n' >>"$LEGACY/CHECKPOINTS.md"
bash "$ROOT_DIR/apply-template.sh" --upgrade "$LEGACY" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade sin manifiesto falló"
assert_contains "$OUTPUT_FILE" 'CONFLICTO: CHECKPOINTS.md'
assert_contains "$LEGACY/.claude/harness-manifest.tsv" '# project: demo'

if bash "$ROOT_DIR/apply-template.sh" --dry-run "$APP" demo >"$OUTPUT_FILE" 2>&1; then
  fail "--dry-run sin --upgrade debe rechazarse"
fi

printf 'PASS: secretos, skills.lock, permisos, C8, --upgrade y CI del proyecto verificados\n'
