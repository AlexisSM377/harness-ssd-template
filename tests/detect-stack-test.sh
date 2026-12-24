#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DETECT="$ROOT_DIR/template/scripts/detect-stack"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-detect-stack-test.XXXXXX")"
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

assert_tag() {
  grep -Fxq "$2" <(bash "$DETECT" --tags "$1") ||
    fail "no se detectó '$2' en $1"
}

refute_tag() {
  if grep -Fxq "$2" <(bash "$DETECT" --tags "$1"); then
    fail "se detectó '$2' en $1 y no debía"
  fi
}

# ── Monorepo Node: dependencias en un subdirectorio, lockfile y CI en la raíz
NODE="$TMP_DIR/node"
mkdir -p "$NODE/apps/web" "$NODE/.github/workflows" "$NODE/node_modules/dep"
cat >"$NODE/apps/web/package.json" <<'JSON'
{
  "name": "web",
  "scripts": { "dev": "next dev" },
  "dependencies": { "next": "14.0.0", "react": "18.0.0", "@prisma/client": "5.0.0" },
  "devDependencies": { "typescript": "5.0.0", "tailwindcss": "3.0.0", "@playwright/test": "1.0.0" }
}
JSON
printf '{"dependencies":{"vue":"3.0.0"}}\n' >"$NODE/node_modules/dep/package.json"
touch "$NODE/pnpm-lock.yaml" "$NODE/Dockerfile" "$NODE/.github/workflows/ci.yml"

for tag in javascript typescript nextjs react tailwind prisma playwright pnpm docker github-actions; do
  assert_tag "$NODE" "$tag"
done
refute_tag "$NODE" vue # node_modules no cuenta

bash "$DETECT" --report "$NODE" >"$OUTPUT_FILE"
grep -Fq "$(printf 'framework\tnextjs\tapps/web/package.json')" "$OUTPUT_FILE" ||
  fail "el reporte no incluye categoría y evidencia"

[ "$(bash "$DETECT" --summary "$NODE")" = "javascript, typescript, nextjs, react, prisma" ] ||
  fail "resumen inesperado: $(bash "$DETECT" --summary "$NODE")"

# ── Formas de declarar dependencias que antes se perdían, y con ellas las
#    skills de backend y datos. Las listas ajenas (keywords) no cuentan.
roles() { # carpeta rol esperado
  [ "$(bash "$DETECT" --roles "$1" | awk -F '\t' -v role="$2" '$1 == role { print $2 }')" = "$3" ] ||
    fail "rol $2 en $1: $(bash "$DETECT" --roles "$1" | tr '\n' ' ')"
}
mkdir -p "$TMP_DIR/uv" "$TMP_DIR/setup" "$TMP_DIR/cargo/api" "$TMP_DIR/bun"
cat >"$TMP_DIR/uv/pyproject.toml" <<'TOML'
[project]
name = "api"
keywords = ["django", "flask"]
dependencies = ["fastapi[standard]>=0.115", 'sqlmodel'] # en una línea

[dependency-groups]
dev = [
  "pytest", "ruff>=0.6",
]

[tool.ruff]
extend-exclude = ["celery"]
TOML
roles "$TMP_DIR/uv" backend fastapi
roles "$TMP_DIR/uv" data sqlmodel
assert_tag "$TMP_DIR/uv" pytest
for tag in django flask celery; do refute_tag "$TMP_DIR/uv" "$tag"; done
printf 'from setuptools import setup\nsetup(name="x", install_requires=["flask", "sqlalchemy"])\n' >"$TMP_DIR/setup/setup.py"
roles "$TMP_DIR/setup" backend flask
roles "$TMP_DIR/setup" data sqlalchemy
printf '[workspace]\nmembers = ["api"]\n' >"$TMP_DIR/cargo/Cargo.toml"
printf '[package]\nname = "api"\n[dependencies]\naxum.workspace = true\n[dependencies.sqlx]\nversion = "0.8"\n' >"$TMP_DIR/cargo/api/Cargo.toml"
roles "$TMP_DIR/cargo" backend axum
roles "$TMP_DIR/cargo" data sqlx
printf '{"dependencies":{"elysia":"1.0.0","kysely":"0.27.0"}}\n' >"$TMP_DIR/bun/package.json"
roles "$TMP_DIR/bun" backend elysia
roles "$TMP_DIR/bun" data kysely

# ── Python: PEP 621 + Poetry + requirements; las descripciones no cuentan
PY="$TMP_DIR/py"
mkdir -p "$PY"
cat >"$PY/pyproject.toml" <<'TOML'
[project]
name = "api"
description = "A flask-free django-free service"
dependencies = [
  "fastapi>=0.110",
  "SQLAlchemy[asyncio]>=2",
]

[tool.poetry.dependencies]
anthropic = "^0.30"
TOML
printf 'pytest==8.0\n' >"$PY/requirements-dev.txt"

for tag in python fastapi sqlalchemy claude-api pytest; do
  assert_tag "$PY" "$tag"
done
refute_tag "$PY" flask
refute_tag "$PY" django

# ── Go, Ruby y PHP
GO="$TMP_DIR/go"
mkdir -p "$GO"
printf 'module x\n\ngo 1.22\n\nrequire (\n\tgithub.com/gin-gonic/gin v1.9.1\n\tgorm.io/gorm v1.25.0\n)\n' >"$GO/go.mod"
printf "source 'https://rubygems.org'\ngem 'rails', '~> 7.1'\n" >"$GO/Gemfile"
printf '{\n  "require": {\n    "laravel/framework": "^11.0"\n  }\n}\n' >"$GO/composer.json"
for tag in go gin gorm ruby rails php laravel; do
  assert_tag "$GO" "$tag"
done

# ── Proyecto vacío
EMPTY="$TMP_DIR/empty"
mkdir -p "$EMPTY"
[ -z "$(bash "$DETECT" --report "$EMPTY")" ] || fail "un proyecto vacío no debe reportar tecnologías"
[ "$(bash "$DETECT" --fingerprint "$EMPTY")" = "none" ] || fail "la huella de un proyecto vacío debe ser none"

# ── La huella cambia con el stack, no con la versión de una dependencia
before="$(bash "$DETECT" --fingerprint "$NODE")"
sed 's/"next": "14.0.0"/"next": "15.0.0"/' "$NODE/apps/web/package.json" >"$TMP_DIR/pkg"
mv "$TMP_DIR/pkg" "$NODE/apps/web/package.json"
[ "$(bash "$DETECT" --fingerprint "$NODE")" = "$before" ] ||
  fail "un cambio de versión no debe cambiar la huella"
touch "$NODE/vercel.json"
[ "$(bash "$DETECT" --fingerprint "$NODE")" != "$before" ] ||
  fail "una tecnología nueva debe cambiar la huella"
rm "$NODE/vercel.json"

# ── Errores de uso
if bash "$DETECT" --nope "$NODE" >"$OUTPUT_FILE" 2>&1; then
  fail "se aceptó una opción desconocida"
fi
if bash "$DETECT" "$TMP_DIR/no-existe" >"$OUTPUT_FILE" 2>&1; then
  fail "se aceptó un directorio inexistente"
fi

# ── Integración: apply-template.sh detecta el stack si no se indica
PROJECT="$TMP_DIR/project"
cp -R "$NODE" "$PROJECT"
bash "$ROOT_DIR/apply-template.sh" "$PROJECT" demo >"$OUTPUT_FILE" 2>&1 ||
  fail "apply-template.sh falló sobre un proyecto existente"
grep -Fq 'stack: `javascript, typescript, nextjs, react, prisma`' "$PROJECT/AGENTS.md" ||
  fail "apply-template.sh no usó el stack detectado"
grep -Fq 'harness-stack-skills' "$OUTPUT_FILE" ||
  fail "apply-template.sh no indica el paso de skills por stack"
[ -f "$PROJECT/.claude/skills/harness-stack-skills/SKILL.md" ] ||
  fail "no se copió la skill harness-stack-skills"

# ── Integración: init.sh avisa según el estado del perfil, sin fallar
if command -v node >/dev/null 2>&1 || command -v python3 >/dev/null 2>&1; then
  run_init() {
    (cd "$PROJECT" && bash ./init.sh --harness-only) >"$OUTPUT_FILE" 2>&1 ||
      fail "init.sh --harness-only no debe fallar por el perfil de skills"
  }

  run_init
  grep -Fq 'Stack sin perfil de skills' "$OUTPUT_FILE" ||
    fail "init.sh no avisó de la falta de perfil"

  fingerprint="$(bash "$DETECT" --fingerprint "$PROJECT")"
  printf -- '---\nstatus: proposed\nfingerprint: %s\n---\n' "$fingerprint" \
    >"$PROJECT/.claude/stack-profile.md"
  run_init
  grep -Fq 'esperando aprobación humana' "$OUTPUT_FILE" ||
    fail "init.sh no avisó de la propuesta pendiente"

  printf -- '---\nstatus: approved\nfingerprint: %s\n---\n' "$fingerprint" \
    >"$PROJECT/.claude/stack-profile.md"
  run_init
  grep -Fq 'Perfil de skills al día' "$OUTPUT_FILE" ||
    fail "init.sh no reconoció un perfil aprobado y al día"

  printf '[package]\nname = "x"\n\n[dependencies]\naxum = "0.7"\n' >"$PROJECT/Cargo.toml"
  run_init
  grep -Fq 'El stack cambió' "$OUTPUT_FILE" ||
    fail "init.sh no detectó un cambio de stack"

  rm "$PROJECT/.claude/stack-profile.md"
  EMPTY_PROJECT="$TMP_DIR/empty-project"
  mkdir "$EMPTY_PROJECT"
  bash "$ROOT_DIR/apply-template.sh" "$EMPTY_PROJECT" vacio >/dev/null 2>&1
  (cd "$EMPTY_PROJECT" && bash ./init.sh --harness-only) >"$OUTPUT_FILE" 2>&1 ||
    fail "init.sh falló en un proyecto sin manifiestos"
  grep -Fq 'Sin manifiestos de stack' "$OUTPUT_FILE" ||
    fail "init.sh no reconoció un proyecto sin manifiestos"
  grep -Fq 'stack: `por definir`' "$EMPTY_PROJECT/AGENTS.md" ||
    fail "sin manifiestos el stack debe quedar por definir"
fi

printf 'PASS: detección de stack, huella, instalador e init.sh verificados\n'
