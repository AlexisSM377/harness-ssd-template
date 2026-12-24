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

# audit: qué ve cada cliente, cuánto contexto ocupa y colisiones con el perfil personal
FAKE_HOME="$TMP_DIR/home-audit"
mkdir -p "$FAKE_HOME/.claude/skills/sin-revisar" "$FAKE_HOME/.claude/skills/solo-mia"
printf -- '---\nname: sin-revisar\ndescription: otra versión\n---\ncuerpo distinto\n' >"$FAKE_HOME/.claude/skills/sin-revisar/SKILL.md"
printf -- '---\nname: solo-mia\ndescription: resumen breve\ndisable-model-invocation: true\n---\nResponde en español.\n' >"$FAKE_HOME/.claude/skills/solo-mia/SKILL.md"
chmod 600 "$FAKE_HOME/.claude/skills/solo-mia/SKILL.md"
before="$(cd "$FAKE_HOME" && find . -type f -exec cksum {} + | LC_ALL=C sort; ls -l .claude/skills/solo-mia/SKILL.md | cut -c1-10)"
(cd "$SK" && HOME="$FAKE_HOME" bash scripts/skills-lock audit) >"$OUTPUT_FILE" 2>&1 || fail "skills-lock audit falló"
assert_contains "$OUTPUT_FILE" 'COLISIÓN sin-revisar: copias distintas en proyecto'
grep -Eq '^solo-mia +personal +claude +manual +0 ' "$OUTPUT_FILE" || fail "audit no marcó solo-mia como personal y manual, sin coste fijo"
grep -Eq '^harness-cambio-minimo +proyecto +claude +auto ' "$OUTPUT_FILE" || fail "audit no listó harness-cambio-minimo"
assert_contains "$OUTPUT_FILE" 'Contexto fijo por sesión'
(cd "$SK" && HOME="$FAKE_HOME" bash scripts/skills-lock audit --collisions) >"$OUTPUT_FILE" 2>&1
[ "$(grep -c . "$OUTPUT_FILE")" = 1 ] || fail "audit --collisions debía dar solo la colisión"
cp -R "$FAKE_HOME/.claude/skills/solo-mia" "$SK/.claude/skills/solo-mia"
(cd "$SK" && HOME="$FAKE_HOME" bash scripts/skills-lock audit --collisions) >"$OUTPUT_FILE" 2>&1
assert_contains "$OUTPUT_FILE" 'AVISO solo-mia: la misma skill copiada'
rm -rf "$SK/.claude/skills/solo-mia"
(cd "$SK" && HOME='' bash scripts/skills-lock audit) >/dev/null 2>&1 || fail "audit sin HOME falló"
after="$(cd "$FAKE_HOME" && find . -type f -exec cksum {} + | LC_ALL=C sort; ls -l .claude/skills/solo-mia/SKILL.md | cut -c1-10)"
[ "$before" = "$after" ] || fail "audit cambió el perfil personal"

# V09: la descripción larga no debe descontarse también del cuerpo.
mkdir "$SK/.claude/skills/breve"
printf -- '---\ndescription: %0100d\n---\nx\n' 1 >"$SK/.claude/skills/breve/SKILL.md"
audit_local() { (cd "$SK" && HOME='' bash scripts/skills-lock audit) >"$OUTPUT_FILE" 2>&1; }
audit_local
grep -Eq '^breve +proyecto +claude +auto +[0-9]+ +0$' "$OUTPUT_FILE" || fail "coste de cuerpo incorrecto"
rm -rf "$SK/.claude/skills/breve"
audit_local
fixed="$(grep '^Contexto fijo por sesión (claude)' "$OUTPUT_FILE")"

# Copias para Codex, Gemini y Antigravity: al día, sin tocar lo ajeno
mkdir -p "$SK/.agents/skills/ajena" && printf -- '---\nname: ajena\n---\n' >"$SK/.agents/skills/ajena/SKILL.md"
(cd "$SK" && bash scripts/skills-lock sync-clients) >"$OUTPUT_FILE" 2>&1 || fail "sync-clients falló"
assert_contains "$OUTPUT_FILE" 'Copias para Codex, Gemini y Antigravity'
audit_local
assert_contains "$OUTPUT_FILE" "$fixed"
assert_contains "$OUTPUT_FILE" "Contexto fijo por sesión (codex)"
# V10: ni la actualización ni la desaparición de la fuente deben borrar notas.
copy="$SK/.agents/skills/harness-cambio-minimo"
echo nota >"$copy/nota"
if (cd "$SK" && bash scripts/skills-lock sync-clients) >"$OUTPUT_FILE" 2>&1; then fail "se pisó una edición"; fi
assert_contains "$OUTPUT_FILE" "Conflicto"
assert_contains "$copy/nota" nota
rm "$copy/nota"
[ -f "$SK/.agents/skills/harness-cambio-minimo/SKILL.md" ] || fail "sync-clients no copió harness-cambio-minimo"
cmp -s "$SK/.claude/skills/find-skills/SKILL.md" "$SK/.agents/skills/find-skills/SKILL.md" || fail "la copia de find-skills no es igual"
[ -f "$SK/.agents/skills/ajena/SKILL.md" ] || fail "sync-clients borró una skill que no era suya"
(cd "$SK" && HOME="$FAKE_HOME" bash scripts/skills-lock audit --collisions) >"$OUTPUT_FILE" 2>&1
! grep -q "AVISO find-skills" "$OUTPUT_FILE" || fail "audit avisó de la copia hecha por sync-clients"
init_ok "$SK" --harness-only
printf '\nregla nueva\n' >>"$SK/.claude/skills/sin-revisar/SKILL.md"
init_fails "$SK" 'no están al día con .claude/skills' --harness-only
(cd "$SK" && bash scripts/skills-lock sync-clients) >/dev/null 2>&1
init_ok "$SK" --harness-only
rm -rf "$SK/.claude/skills/sin-revisar"
echo nota >"$SK/.agents/skills/sin-revisar/nota"
if (cd "$SK" && bash scripts/skills-lock sync-clients) >"$OUTPUT_FILE" 2>&1; then fail "se borró una edición"; fi
assert_contains "$SK/.agents/skills/sin-revisar/nota" nota
rm "$SK/.agents/skills/sin-revisar/nota"
(cd "$SK" && bash scripts/skills-lock sync-clients --check) >"$OUTPUT_FILE" 2>&1 && fail "--check debía fallar con una copia que sobra"
assert_contains "$OUTPUT_FILE" 'sin-revisar sobra'
(cd "$SK" && bash scripts/skills-lock sync-clients) >/dev/null 2>&1
[ ! -e "$SK/.agents/skills/sin-revisar" ] || fail "sync-clients no borró la copia que sobraba"
rm -rf "$SK/.agents"
mkdir -p "$SK/.claude/skills/sin-revisar" && printf -- '---\nname: sin-revisar\ndescription: x\n---\n' >"$SK/.claude/skills/sin-revisar/SKILL.md"

rm -rf "$SK/.claude/skills/sin-revisar"
init_fails "$SK" 'sin-revisar: registrada pero no instalada' --harness-only
(cd "$SK" && bash scripts/skills-lock remove sin-revisar) >/dev/null
init_ok "$SK" --harness-only

# Hooks de git del harness: protegen con cualquier agente
if command -v git >/dev/null 2>&1; then
  GH="$TMP_DIR/githooks"
  mkdir -p "$GH"
  bash "$ROOT_DIR/apply-template.sh" "$GH" demo >/dev/null 2>&1 || fail "no se pudo instalar el proyecto de los hooks"
  g() { git -C "$GH" -c user.name=t -c user.email=t@t.invalid "$@"; }
  g init -q && g add -A && g commit -qm base || fail "no se pudo preparar el repositorio de los hooks"
  (cd "$GH" && bash init.sh --harness-only) >"$OUTPUT_FILE" 2>&1 || true
  assert_contains "$OUTPUT_FILE" 'Hooks de git del harness sin activar'
  # V08: Git debe seguir consultando el hook original.
  printf '#!/bin/sh\necho rechazo >&2\nexit 1\n' >"$GH/.git/hooks/pre-commit"
  chmod +x "$GH/.git/hooks/pre-commit"
  if (cd "$GH" && bash scripts/harness hooks) >"$OUTPUT_FILE" 2>&1; then fail "se ocultó el hook previo"; fi
  if g commit --allow-empty -qm prueba >"$OUTPUT_FILE" 2>&1; then fail "el hook no rechazó el commit"; fi
  assert_contains "$OUTPUT_FILE" rechazo
  rm "$GH/.git/hooks/pre-commit"
  (cd "$GH" && bash scripts/harness hooks) >"$OUTPUT_FILE" 2>&1 || fail "harness hooks falló"
  [ "$(git -C "$GH" config core.hooksPath)" = .githooks ] || fail "harness hooks no activó .githooks"
  (cd "$GH" && bash init.sh --harness-only) >"$OUTPUT_FILE" 2>&1 || true
  ! grep -q 'Hooks de git del harness sin activar' "$OUTPUT_FILE" || fail "init.sh siguió avisando con los hooks activos"
  g checkout -q -b prueba/hooks # en la principal se rechazaría cualquier commit
  # Secretos: archivo y contenido
  printf 'X=1\n' >"$GH/config.env.local" && printf 'Y=1\n' >"$GH/.env.produccion"
  g add -f .env.produccion
  if g commit -qm secreto 2>"$OUTPUT_FILE"; then fail "pre-commit dejó pasar un .env"; fi
  assert_contains "$OUTPUT_FILE" 'añade archivos de secretos: .env.produccion'
  g rm -q --cached .env.produccion
  printf 'token = "ghp_%s"\n' "abcdefghijklmnopqrstuvwxyz0123456789" >"$GH/ajustes.txt"
  g add ajustes.txt
  if g commit -qm token 2>"$OUTPUT_FILE"; then fail "pre-commit dejó pasar un token"; fi
  assert_contains "$OUTPUT_FILE" 'forma de clave privada o token'
  ! grep -q 'abcdefghijklmnop' "$OUTPUT_FILE" || fail "pre-commit enseñó el token"
  printf 'normal\n' >"$GH/ajustes.txt" && g add ajustes.txt
  g commit -qm normal 2>"$OUTPUT_FILE" || fail "pre-commit rechazó un commit normal"
  # Skills sin registrar
  mkdir -p "$GH/.claude/skills/a-mano" && printf -- '---\nname: a-mano\n---\n' >"$GH/.claude/skills/a-mano/SKILL.md"
  g add .claude/skills/a-mano
  if g commit -qm skill 2>"$OUTPUT_FILE"; then fail "pre-commit dejó pasar una skill sin registrar"; fi
  assert_contains "$OUTPUT_FILE" 'no cuadran con .claude/skills/skills.lock'
  g rm -rq --cached .claude/skills/a-mano && rm -rf "$GH/.claude/skills/a-mano"
  # Push forzado y borrar rama remota
  git init -q --bare "$TMP_DIR/remoto.git"
  g remote add origin "$TMP_DIR/remoto.git" && g push -q origin HEAD:refs/heads/main 2>"$OUTPUT_FILE" || fail "pre-push rechazó un push normal"
  g commit -q --amend -m reescrito
  if g push -q --force origin HEAD:refs/heads/main 2>"$OUTPUT_FILE"; then fail "pre-push dejó pasar un push forzado"; fi
  assert_contains "$OUTPUT_FILE" 'reescribe historia remota'
  if g push -q origin :refs/heads/main 2>"$OUTPUT_FILE"; then fail "pre-push dejó borrar la rama remota"; fi
  assert_contains "$OUTPUT_FILE" 'borra la rama remota'
  # Hooks propios: no se pisan
  (cd "$GH" && bash scripts/harness hooks --off) >/dev/null 2>&1
  [ -z "$(git -C "$GH" config core.hooksPath || true)" ] || fail "harness hooks --off no los quitó"
  g config core.hooksPath mis-hooks
  if (cd "$GH" && bash scripts/harness hooks) >"$OUTPUT_FILE" 2>&1; then fail "harness hooks pisó un core.hooksPath propio"; fi
  [ "$(git -C "$GH" config core.hooksPath)" = mis-hooks ] || fail "harness hooks cambió el core.hooksPath propio"
fi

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
  # Un commit que no cuelga de ninguna rama ni tag (en GitHub, el de un fork)
  suelto="$(cd "$UPSTREAM" && git_q commit-tree -p HEAD -m suelto "HEAD^{tree}")"
  if (cd "$SK" && bash scripts/skills-lock install demo-skill "$UPSTREAM" "$suelto" skills/demo-skill) \
    >"$OUTPUT_FILE" 2>&1; then
    fail "skills-lock aceptó un commit ajeno a las ramas del repositorio"
  fi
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

# Mover la propuesta tal cual no resuelve las reglas contradictorias.
cp "$UP/AGENTS.md" "$TMP_DIR/agents-original"
printf '\n<<<<<<< tu versión\nA\n=======\nB\n>>>>>>> plantilla nueva\n' >>"$UP/AGENTS.md"
init_fails "$UP" 'AGENTS.md contiene marcas de conflicto' --harness-only
cp "$TMP_DIR/agents-original" "$UP/AGENTS.md"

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

# ── --upgrade con historial: reconoce versiones anteriores y une cambios ──
HISTPL="$TMP_DIR/histpl"
mkdir -p "$HISTPL"
cp "$ROOT_DIR/apply-template.sh" "$HISTPL/"
cp -R "$ROOT_DIR/template" "$HISTPL/template"
(cd "$HISTPL" && git_q init && git_q add -A && git_q commit -m v1) || fail "no se pudo crear la plantilla con historial"

# Proyecto antiguo, sin manifiesto: un archivo intacto, varios con cambios propios
MERGE="$TMP_DIR/merge"
mkdir -p "$MERGE"
bash "$HISTPL/apply-template.sh" "$MERGE" 'Mi & Proyecto' 'go' >/dev/null 2>&1
rm "$MERGE/.claude/harness-manifest.tsv"
printf '\n## 99. Lo nuestro\n\nREGLA LOCAL\n' >>"$MERGE/AGENTS.md"
sed '1s/.*/# Nuestro título/' "$MERGE/CHECKPOINTS.md" >"$TMP_DIR/f" && cat "$TMP_DIR/f" >"$MERGE/CHECKPOINTS.md"
printf '\n# local\nmi-carpeta/\n' >>"$MERGE/.gitignore"
printf '*.psd binary\n' >"$MERGE/.gitattributes"
printf '\nsin commit\n' >>"$MERGE/GEMINI.md"
edit_json() { # archivo, expresión sobre j
  if command -v node >/dev/null 2>&1; then
    node -e 'const fs=require("fs"),f=process.argv[1],j=JSON.parse(fs.readFileSync(f));eval(process.argv[2]);fs.writeFileSync(f,JSON.stringify(j,null,2)+"\n")' "$1" "$2"
  else
    python3 -c 'import json,sys
f=sys.argv[1]; j=json.load(open(f)); exec(sys.argv[2].replace(".push(",".append(").replace(".shift()",".pop(0)"))
json.dump(j,open(f,"w"),indent=2)' "$1" "$2"
  fi
}
edit_json "$MERGE/.claude/settings.json" 'j["sandbox"]["excludedCommands"].push("local-cmd *")'
edit_json "$MERGE/.claude/settings.json" 'j["permissions"]["deny"].shift()'
removed="$(sed -n '/"deny"/{n;p;}' "$HISTPL/template/.claude/settings.json" | tr -d ' ,')"
(cd "$MERGE" && git_q init && git_q add -A && git_q commit -m base) || fail "git falló en el proyecto a fusionar"
printf '\notra sin commit\n' >>"$MERGE/GEMINI.md"

# Versión 2 de la plantilla
sed 's/^## 3\. .*/## 3. ESTADOS V2/' "$HISTPL/template/AGENTS.md" >"$TMP_DIR/f" && cat "$TMP_DIR/f" >"$HISTPL/template/AGENTS.md"
sed '1s/.*/# Título de la plantilla v2/' "$HISTPL/template/CHECKPOINTS.md" >"$TMP_DIR/f" && cat "$TMP_DIR/f" >"$HISTPL/template/CHECKPOINTS.md"
printf '\nFINAL V2\n' >>"$HISTPL/template/CHECKPOINTS.md"
printf '\nV2\n' >>"$HISTPL/template/docs/specs.md"
printf '\nV2\n' >>"$HISTPL/template/GEMINI.md"
printf '\nnuevo-v2/\n' >>"$HISTPL/template/.gitignore"
edit_json "$HISTPL/template/.claude/settings.json" 'j["sandbox"]["excludedCommands"].push("plantilla-v2 *")'
(cd "$HISTPL" && git_q add -A && git_q commit -m v2) || fail "no se pudo publicar la v2"

(cd "$MERGE" && cp -R . "$TMP_DIR/merge-dry")
bash "$HISTPL/apply-template.sh" --upgrade --dry-run "$TMP_DIR/merge-dry" >"$OUTPUT_FILE" 2>&1 || fail "--dry-run con historial falló"
assert_contains "$OUTPUT_FILE" 'FUSIONADO: AGENTS.md'
[ "$(cd "$TMP_DIR/merge-dry" && git status --porcelain)" = ' M GEMINI.md' ] || fail "--dry-run cambió archivos al fusionar"

bash "$HISTPL/apply-template.sh" --upgrade "$MERGE" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade con historial falló"
cp "$OUTPUT_FILE" "$TMP_DIR/merge.log"
assert_contains "$OUTPUT_FILE" 'ACTUALIZADO: docs/specs.md (era una versión anterior, sin cambios tuyos)'
assert_contains "$OUTPUT_FILE" 'FUSIONADO: AGENTS.md'
assert_contains "$MERGE/AGENTS.md" 'REGLA LOCAL'
assert_contains "$MERGE/AGENTS.md" '## 3. ESTADOS V2'
assert_contains "$MERGE/AGENTS.md" 'Proyecto: **Mi & Proyecto**'
# Choque de verdad: el tuyo no se toca; el .harness-new trae lo demás unido y la parte marcada
assert_contains "$OUTPUT_FILE" 'CONFLICTO: CHECKPOINTS.md: 1 parte(s)'
if grep -Fq 'V2' "$MERGE/CHECKPOINTS.md"; then fail "un conflicto no debía cambiar tu archivo"; fi
assert_contains "$MERGE/CHECKPOINTS.md.harness-new" '# Nuestro título'
assert_contains "$MERGE/CHECKPOINTS.md.harness-new" '||||||| plantilla anterior'
assert_contains "$MERGE/CHECKPOINTS.md.harness-new" "$(head -1 "$ROOT_DIR/template/CHECKPOINTS.md")"
assert_contains "$MERGE/CHECKPOINTS.md.harness-new" '# Título de la plantilla v2'
assert_contains "$MERGE/CHECKPOINTS.md.harness-new" 'FINAL V2'
# Sin commit no hay vuelta atrás: no se fusiona
assert_contains "$OUTPUT_FILE" 'CONFLICTO: GEMINI.md modificado localmente'
assert_contains "$MERGE/GEMINI.md" 'otra sin commit'
# Listas y JSON
assert_contains "$MERGE/.gitignore" 'mi-carpeta/'
assert_contains "$MERGE/.gitignore" 'nuevo-v2/'
if grep -q '^<<<<<<<' "$MERGE/.gitignore"; then fail ".gitignore quedó con marcas de conflicto"; fi
assert_contains "$MERGE/.gitattributes" '*.psd binary'
grep -q '^/init\.sh.*eol=lf' "$MERGE/.gitattributes" || fail ".gitattributes no recibió las reglas del harness"
assert_contains "$MERGE/.claude/settings.json" 'local-cmd *'
assert_contains "$MERGE/.claude/settings.json" 'plantilla-v2 *'
if grep -Fq -- "$removed" "$MERGE/.claude/settings.json"; then fail "--upgrade restauró un permiso que el proyecto quitó: $removed"; fi
[ -x "$MERGE/init.sh" ] || fail "--upgrade con historial dejó init.sh sin permiso de ejecución"
# Un .gitignore que ya era tuyo: se suman las reglas sin estropear sus excepciones
OWN="$TMP_DIR/propio"
mkdir -p "$OWN"
printf 'node_modules/\n!.env.example\n' >"$OWN/.gitignore"
printf '# Mi propio archivo\n' >"$OWN/CLAUDE.md"
bash "$HISTPL/apply-template.sh" "$OWN" demo >/dev/null 2>&1
(cd "$OWN" && git_q init && git_q add -A && git_q commit -m x)
bash "$HISTPL/apply-template.sh" --upgrade "$OWN" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade con archivos propios falló"
assert_contains "$OUTPUT_FILE" 'FUSIONADO: .gitignore'
assert_contains "$OUTPUT_FILE" 'CONFLICTO: CLAUDE.md modificado localmente'
[ "$(cat "$OWN/CLAUDE.md")" = '# Mi propio archivo' ] || fail "--upgrade cambió un CLAUDE.md que era tuyo"
(cd "$OWN" && git check-ignore -q .env) || fail "el .gitignore fusionado debía ignorar .env"
if (cd "$OWN" && git check-ignore -q --no-index .env.example); then fail "el .gitignore fusionado dejó de versionar .env.example"; fi
# Ya fusionado, repetir no cambia nada
rm "$MERGE"/*.harness-new
(cd "$MERGE" && git_q add -A && git_q commit -m fusionado)
bash "$HISTPL/apply-template.sh" --upgrade "$MERGE" >"$OUTPUT_FILE" 2>&1 || fail "repetir --upgrade falló"
assert_contains "$OUTPUT_FILE" '0 actualizados, 0 fusionados, 0 en conflicto'

# Los dos motores de JSON fusionan igual
if command -v node >/dev/null 2>&1 && command -v python3 >/dev/null 2>&1; then
  printf '{"a":[1,2,3],"o":{"x":1,"quitada":1,"y":"ñ"},"s":"v1"}\n' >"$TMP_DIR/j1"
  printf '{"a":[2,3,9],"o":{"x":1,"y":"ñ","mia":[]},"s":"v1"}\n' >"$TMP_DIR/j2"
  printf '{"a":[1,2,4],"o":{"x":2,"quitada":1,"y":"ñ","nueva":true},"s":"v2"}\n' >"$TMP_DIR/j3"
  printf '{"a":[],"o":{"x":7},"s":"v3"}\n' >"$TMP_DIR/j4"
  sed -n '/^merge_json() {/,/^}/p' "$ROOT_DIR/apply-template.sh" >"$TMP_DIR/merge.sh"
  sed 's/command -v node/command -v no-hay-node/' "$TMP_DIR/merge.sh" >"$TMP_DIR/merge-py.sh"
  for engine in merge merge-py; do
    bash -c ". '$TMP_DIR/$engine.sh'; merge_json '$TMP_DIR/j1' '$TMP_DIR/j2' '$TMP_DIR/j3'" | tr -d ' \n' >"$TMP_DIR/$engine.out"
    [ "$(cat "$TMP_DIR/$engine.out")" = '{"a":[2,9,4],"o":{"x":2,"y":"ñ","mia":[],"nueva":true},"s":"v2"}' ] ||
      fail "$engine fusionó mal: $(cat "$TMP_DIR/$engine.out")"
    if bash -c ". '$TMP_DIR/$engine.sh'; merge_json '$TMP_DIR/j1' '$TMP_DIR/j4' '$TMP_DIR/j3'" >/dev/null 2>&1; then
      fail "$engine debía rechazar un valor que cambiaron los dos"
    fi
  done
fi

# Skills anteriores al registro: se avisa al actualizar, no después
mkdir -p "$MERGE/.claude/skills/vieja"
printf -- '---\nname: vieja\ndescription: x\n---\n' >"$MERGE/.claude/skills/vieja/SKILL.md"
bash "$HISTPL/apply-template.sh" --upgrade "$MERGE" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade con una skill sin registrar falló"
assert_contains "$OUTPUT_FILE" 'ya tenías estas skills sin registrar y ./init.sh no pasará hasta que lo estén: vieja'

# ── Varias features en progreso: solo las que permita el humano ──
PAR="$TMP_DIR/paralelo"
new_project "$PAR"
ready() { sed "s/^status: [a-z]*/status: $2/; s/- \[ \] Aprobado por humano (fecha: ____-__-__)/- [x] Aprobado por humano (fecha: 2026-12-16)/" "$PAR/$1" >"$TMP_DIR/f" && cat "$TMP_DIR/f" >"$PAR/$1"; }
ready docs/product.md skipped
ready docs/stack.md kept
for f in uno dos; do
  mkdir -p "$PAR/specs/$f"
  printf -- '---\nstatus: approved\n---\n- **R1**: x\n\n- [x] Aprobado por humano (fecha: 2026-12-16)\n' >"$PAR/specs/$f/requirements.md"
  printf '| R1 | pendiente | pendiente |\n' >"$PAR/specs/$f/traceability.md"
done
printf '[{"id":1,"name":"uno","status":"in_progress"},{"id":2,"name":"dos","status":"in_progress"}]\n' >"$PAR/feature_list.json"
sed 's/Features completadas\*\*: 0\/0/Features completadas**: 0\/2/' "$PAR/STATUS.md" >"$TMP_DIR/st" && cat "$TMP_DIR/st" >"$PAR/STATUS.md"
init_fails "$PAR" 'Más de 1 feature en in_progress (2): uno, dos.' --harness-only
assert_contains "$OUTPUT_FILE" 'MAX_IN_PROGRESS'
printf 'MAX_IN_PROGRESS=2\n' >>"$PAR/init.config.sh"
init_ok "$PAR" --harness-only
assert_contains "$OUTPUT_FILE" 'Features en progreso (2 de 2 permitidas): uno, dos'
printf 'MAX_IN_PROGRESS=muchas\n' >>"$PAR/init.config.sh"
init_fails "$PAR" 'no es un número mayor que 0' --harness-only

if bash "$ROOT_DIR/apply-template.sh" --dry-run "$APP" demo >"$OUTPUT_FILE" 2>&1; then
  fail "--dry-run sin --upgrade debe rechazarse"
fi

# ── --upgrade y la huella de las skills de terceros ───────────
SKUP="$TMP_DIR/skill-upgrade"
mkdir -p "$SKUP"
bash "$ROOT_DIR/apply-template.sh" "$SKUP" demo >/dev/null
# Un cambio propio aceptado con relock sigue valiendo tras actualizar
printf '\nnota propia\n' >>"$SKUP/.claude/skills/fixing-accessibility/SKILL.md"
(cd "$SKUP" && bash scripts/skills-lock relock fixing-accessibility) >/dev/null
# Y una revisión nueva que ya no trae un archivo no deja el viejo suelto
SKTPL="$TMP_DIR/skill-template"
mkdir -p "$SKTPL"
cp -R "$ROOT_DIR/template" "$ROOT_DIR/apply-template.sh" "$SKTPL/"
dropped=.claude/skills/diagram-design/references/type-wardley.md
[ -f "$SKTPL/template/$dropped" ] || fail "la prueba necesita $dropped"
rm "$SKTPL/template/$dropped"
(cd "$SKTPL/template" && HARNESS_ROOT="$SKTPL/template" bash scripts/skills-lock relock diagram-design) >/dev/null
bash "$SKTPL/apply-template.sh" --upgrade --dry-run "$SKUP" >"$OUTPUT_FILE" 2>&1 || fail "--dry-run falló"
[ -f "$SKUP/$dropped" ] || fail "--dry-run no debía borrar nada"
bash "$SKTPL/apply-template.sh" --upgrade "$SKUP" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade con cambios en skills falló"
assert_contains "$OUTPUT_FILE" 'skill fixing-accessibility con cambios tuyos'
assert_contains "$OUTPUT_FILE" "ELIMINADO: $dropped"
[ ! -e "$SKUP/$dropped" ] || fail "quedó un archivo que la skill ya no trae"
assert_contains "$SKUP/.claude/skills/fixing-accessibility/SKILL.md" 'nota propia'
(cd "$SKUP" && bash scripts/skills-lock verify) >"$OUTPUT_FILE" 2>&1 || fail "--upgrade dejó skills.lock sin cuadrar"

# ── Git para Windows (core.autocrlf): el harness sigue en LF ──
if command -v git >/dev/null 2>&1; then
  WIN="$TMP_DIR/win"
  mkdir -p "$WIN"
  bash "$ROOT_DIR/apply-template.sh" "$WIN" demo >/dev/null
  (cd "$WIN" && git init -q && git add -A && git -c user.name=t -c user.email=t@t.invalid commit -qm x) >/dev/null 2>&1 ||
    fail "no se pudo preparar el repositorio de prueba"
  git clone -q -c core.autocrlf=true "$WIN" "$WIN-clon" || fail "git clone falló"
  (cd "$WIN-clon" && bash init.sh --harness-only) >"$OUTPUT_FILE" 2>&1 || fail "init.sh debía funcionar en un clon con core.autocrlf"
  bash "$ROOT_DIR/apply-template.sh" --upgrade "$WIN-clon" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade en el clon falló"
  assert_contains "$OUTPUT_FILE" 'Resumen: 0 nuevos, 0 actualizados, 0 fusionados, 0 en conflicto, 0 con cambios tuyos'
fi

# El reparto de CI se prueba con dobles para no ejecutar dos veces las suites.
ci="$TMP_DIR/runner"
mkdir "$ci"
cp "$ROOT_DIR/tests/run.sh" "$ci/"
for suite in "$ROOT_DIR"/tests/*-test.sh "$ROOT_DIR"/tests/*-consistency.sh; do
  printf 'echo "${0##*/}" >>"$SUITES"\n' >"$ci/${suite##*/}"
  echo "${suite##*/}" >>"$ci/expected"
done
SUITES="$ci/linux" bash "$ci/run.sh" all >"$OUTPUT_FILE"
SUITES="$ci/mac" bash "$ci/run.sh" delivery >"$OUTPUT_FILE"
assert_contains "$OUTPUT_FILE" '<== delivery-test.sh'
[ "$(cat "$ci/mac")" = delivery-test.sh ] || fail 'grupo de entrega incorrecto'
SUITES="$ci/mac" bash "$ci/run.sh" rest >"$OUTPUT_FILE"
for platform in linux mac; do
  diff <(sort "$ci/expected") <(sort "$ci/$platform") || fail "suite ausente o duplicada en $platform"
done
echo 'exit 19' >"$ci/delivery-test.sh"
rc=0
bash "$ci/run.sh" delivery >"$OUTPUT_FILE" || rc=$?
[ "$rc" = 19 ] && assert_contains "$OUTPUT_FILE" 'salida 19' || fail 'se perdió el fallo de la suite'

printf 'PASS: secretos, skills.lock, permisos, C8, --upgrade y CI del proyecto verificados\n'
