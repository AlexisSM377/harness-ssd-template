#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AUDIT="$ROOT_DIR/template/scripts/audit-deps"
DETECT="$ROOT_DIR/template/scripts/detect-stack"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-audit-deps-test.XXXXXX")"
OUTPUT_FILE="$TMP_DIR/output.log"
FAKE_BIN="$TMP_DIR/bin"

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
  grep -Fq "$2" "$1" || fail "$1 no contiene: $2"
}

# Herramientas falsas: registran su invocación y su resultado depende de FAKE_RESULT.
mkdir -p "$FAKE_BIN"
for tool in npm pnpm govulncheck osv-scanner; do
  cat >"$FAKE_BIN/$tool" <<'SH'
#!/usr/bin/env bash
printf '%s %s\n' "$(basename "$0")" "$*" >>"$AUDIT_LOG"
exit "${FAKE_RESULT:-0}"
SH
  chmod +x "$FAKE_BIN/$tool"
done
# cargo sin el subcomando audit: el real busca cargo-audit en ~/.cargo/bin aunque
# no esté en PATH, y la prueba dependería de lo instalado en cada máquina.
cat >"$FAKE_BIN/cargo" <<'SH'
#!/usr/bin/env bash
printf 'error: no such command: `%s`\n' "${1:-}" >&2
exit 101
SH
chmod +x "$FAKE_BIN/cargo"
export AUDIT_LOG="$TMP_DIR/calls.log"

# PATH mínimo: utilidades del sistema y las herramientas falsas, sin auditores reales.
SAFE_PATH="$FAKE_BIN:/usr/bin:/bin"

# ── Plan: un auditor por lockfile, también en subdirectorios
PROJECT="$TMP_DIR/project"
mkdir -p "$PROJECT/apps/web" "$PROJECT/api" "$PROJECT/node_modules/x"
touch "$PROJECT/package-lock.json" "$PROJECT/apps/web/pnpm-lock.yaml" \
  "$PROJECT/api/pyproject.toml" "$PROJECT/node_modules/x/package-lock.json"

bash "$AUDIT" --list "$PROJECT" >"$OUTPUT_FILE"
assert_contains "$OUTPUT_FILE" "$(printf '.\tnpm\tnpm audit --audit-level=high')"
assert_contains "$OUTPUT_FILE" "$(printf 'apps/web\tpnpm\tpnpm audit --audit-level high')"
assert_contains "$OUTPUT_FILE" "$(printf 'api\tpip-audit\tpip-audit .')"
[ "$(wc -l <"$OUTPUT_FILE" | tr -d ' ')" = "3" ] ||
  fail "node_modules no debe auditarse por separado"

AUDIT_LEVEL=critical bash "$AUDIT" --list "$PROJECT" >"$OUTPUT_FILE"
assert_contains "$OUTPUT_FILE" 'npm audit --audit-level=critical'

if AUDIT_LEVEL=altisimo bash "$AUDIT" --list "$PROJECT" >"$OUTPUT_FILE" 2>&1; then
  fail "se aceptó un AUDIT_LEVEL inválido"
fi

# ── Yarn clásico frente a Yarn moderno (.yarnrc.yml)
YARN="$TMP_DIR/yarn"
mkdir -p "$YARN/classic" "$YARN/berry"
touch "$YARN/classic/yarn.lock" "$YARN/berry/yarn.lock" "$YARN/berry/.yarnrc.yml"
bash "$AUDIT" --list "$YARN" >"$OUTPUT_FILE"
assert_contains "$OUTPUT_FILE" 'yarn audit --level high'
assert_contains "$OUTPUT_FILE" 'yarn npm audit --recursive --severity high'

# ── Sin vulnerabilidades: sale 0 y ejecuta cada auditor en su directorio
NODE="$TMP_DIR/node"
mkdir -p "$NODE"
touch "$NODE/package-lock.json"
PATH="$SAFE_PATH" FAKE_RESULT=0 bash "$AUDIT" "$NODE" >"$OUTPUT_FILE" 2>&1 ||
  fail "un auditor limpio no debe fallar"
assert_contains "$AUDIT_LOG" 'npm audit --audit-level=high'

# ── Con vulnerabilidades: sale 1
if PATH="$SAFE_PATH" FAKE_RESULT=1 bash "$AUDIT" "$NODE" >"$OUTPUT_FILE" 2>&1; then
  fail "un auditor con hallazgos debe hacer fallar audit-deps"
fi
assert_contains "$OUTPUT_FILE" 'reportó vulnerabilidades'

# ── Herramienta ausente: aviso, o fallo con --strict; osv-scanner como respaldo
CARGO="$TMP_DIR/cargo"
mkdir -p "$CARGO"
touch "$CARGO/Cargo.lock"
rm "$FAKE_BIN/osv-scanner"
PATH="$SAFE_PATH" bash "$AUDIT" "$CARGO" >"$OUTPUT_FILE" 2>&1 ||
  fail "una herramienta ausente no debe fallar sin --strict"
assert_contains "$OUTPUT_FILE" 'no está instalado'
set +e
PATH="$SAFE_PATH" bash "$AUDIT" --strict "$CARGO" >"$OUTPUT_FILE" 2>&1
status=$?
set -e
[ "$status" -eq 3 ] || fail "--strict con herramienta ausente debe salir con 3 (salió $status)"

cat >"$FAKE_BIN/osv-scanner" <<'SH'
#!/usr/bin/env bash
printf '%s %s\n' "$(basename "$0")" "$*" >>"$AUDIT_LOG"
exit "${FAKE_RESULT:-0}"
SH
chmod +x "$FAKE_BIN/osv-scanner"
PATH="$SAFE_PATH" bash "$AUDIT" --strict "$CARGO" >"$OUTPUT_FILE" 2>&1 ||
  fail "osv-scanner debe cubrir la herramienta ausente"
assert_contains "$AUDIT_LOG" 'osv-scanner --lockfile=Cargo.lock'

# ── Un auditor que lee la entrada no se come el resto del plan
MULTI="$TMP_DIR/multi"
mkdir -p "$MULTI/a" "$MULTI/b"
touch "$MULTI/a/package-lock.json" "$MULTI/b/Cargo.lock"
cat >"$FAKE_BIN/npm" <<'SH'
#!/usr/bin/env bash
cat >/dev/null
printf '%s %s\n' "$(basename "$0")" "$*" >>"$AUDIT_LOG"
exit 0
SH
: >"$AUDIT_LOG"
PATH="$SAFE_PATH" bash "$AUDIT" "$MULTI" >"$OUTPUT_FILE" 2>&1 || fail "el plan con dos lockfiles debía pasar"
assert_contains "$AUDIT_LOG" 'npm audit'
assert_contains "$AUDIT_LOG" 'osv-scanner --lockfile=Cargo.lock'

# ── AUDIT_EXCLUDE: se salta lo heredado, pero lo dice
mkdir -p "$MULTI/legacy/php" "$MULTI/legacy2"
touch "$MULTI/legacy/php/composer.lock" "$MULTI/legacy2/package-lock.json"
for pattern in 'legacy/*' 'legacy' './legacy/'; do
  AUDIT_EXCLUDE="$pattern" bash "$AUDIT" --list "$MULTI" >"$OUTPUT_FILE" 2>&1
  assert_contains "$OUTPUT_FILE" 'Sin auditar por AUDIT_EXCLUDE: legacy/php/composer.lock'
  assert_contains "$OUTPUT_FILE" "$(printf 'legacy2\tnpm')"
  if grep -q "$(printf '^legacy/php\t')" "$OUTPUT_FILE"; then fail "AUDIT_EXCLUDE='$pattern' no excluyó legacy/php"; fi
done
printf 'AUDIT_EXCLUDE="legacy/* legacy2"\n' >"$MULTI/init.config.sh"
bash "$AUDIT" --list "$MULTI" >"$OUTPUT_FILE" 2>&1
assert_contains "$OUTPUT_FILE" 'legacy2/package-lock.json'
if grep -q "$(printf '^legacy')" "$OUTPUT_FILE"; then fail "no leyó AUDIT_EXCLUDE de init.config.sh"; fi
rm -r "$MULTI/legacy" "$MULTI/legacy2" "$MULTI/init.config.sh"

# ── AUDIT_LEVEL: entorno > init.config.sh > high
printf 'AUDIT_LEVEL="critical"\n' >"$NODE/init.config.sh"
bash "$AUDIT" --list "$NODE" >"$OUTPUT_FILE"
assert_contains "$OUTPUT_FILE" 'npm audit --audit-level=critical'
AUDIT_LEVEL=moderate bash "$AUDIT" --list "$NODE" >"$OUTPUT_FILE"
assert_contains "$OUTPUT_FILE" 'npm audit --audit-level=moderate'
rm "$NODE/init.config.sh"

# ── Riesgos aceptados en docs/security.md
cat >"$FAKE_BIN/npm" <<'SH'
#!/usr/bin/env bash
printf '%s %s\n' "$(basename "$0")" "$*" >>"$AUDIT_LOG"
printf '%b\n' "${FAKE_OUTPUT:-}"
exit "${FAKE_RESULT:-0}"
SH
mkdir -p "$NODE/docs"
accept() {
  printf '## Riesgos aceptados\n\n| Aviso | Paquete | Motivo | Mitigación | Aprobado por | Revisión |\n|---|---|---|---|---|---|\n| %s | lib | sin arreglo | validación previa | ana | revisar: %s |\n\n## Otra sección\n| GHSA-zzzz-zzzz-zzzz | x | x | x | x | revisar: 2999-01-01 |\n' "$1" "$2" >"$NODE/docs/security.md"
}
audit_node() { PATH="$SAFE_PATH" FAKE_RESULT=1 FAKE_OUTPUT="$1" bash "$AUDIT" "$NODE" >"$OUTPUT_FILE" 2>&1; }

accept 'GHSA-abcd-efgh-ijkl / CVE-2026-12345' 2999-01-01
audit_node 'high  lib  https://github.com/advisories/ghsa-abcd-efgh-ijkl (CVE-2026-12345)' ||
  fail "un hallazgo aceptado y vigente no debe bloquear"
assert_contains "$OUTPUT_FILE" 'solo riesgos aceptados en docs/security.md: CVE-2026-12345 GHSA-ABCD-EFGH-IJKL'
assert_contains "$OUTPUT_FILE" '0 con hallazgos, 1 solo con riesgos aceptados'

if audit_node 'GHSA-abcd-efgh-ijkl\nGHSA-nuev-oooo-oooo'; then fail "un ID sin aceptar debe bloquear"; fi
assert_contains "$OUTPUT_FILE" 'sin aceptar en docs/security.md: GHSA-NUEV-OOOO-OOOO'

if audit_node 'npm ERR! network timeout'; then fail "una salida sin IDs debe bloquear"; fi
assert_contains "$OUTPUT_FILE" 'reportó vulnerabilidades o falló'

if audit_node 'GHSA-zzzz-zzzz-zzzz'; then fail "solo cuentan las filas de §Riesgos aceptados"; fi

accept 'GHSA-abcd-efgh-ijkl' 2020-01-01
if audit_node 'GHSA-abcd-efgh-ijkl'; then fail "un riesgo con la revisión vencida debe bloquear"; fi
rm -r "$NODE/docs"

# ── Sin lockfiles: nada que auditar
mkdir "$TMP_DIR/empty"
bash "$AUDIT" "$TMP_DIR/empty" >"$OUTPUT_FILE" 2>&1 || fail "un proyecto vacío no debe fallar"
assert_contains "$OUTPUT_FILE" 'nada que auditar'

# ── detect-stack reconoce herramientas de seguridad y SEO ya presentes
SIGNALS="$TMP_DIR/signals"
mkdir -p "$SIGNALS/.github" "$SIGNALS/public"
touch "$SIGNALS/.github/dependabot.yml" "$SIGNALS/public/robots.txt" "$SIGNALS/.gitleaks.toml"
bash "$DETECT" --report "$SIGNALS" >"$OUTPUT_FILE"
assert_contains "$OUTPUT_FILE" "$(printf 'security\tdependabot')"
assert_contains "$OUTPUT_FILE" "$(printf 'security\tgitleaks')"
assert_contains "$OUTPUT_FILE" "$(printf 'seo\trobots-txt')"

# ── init.sh: AUDIT_CMD vacío avisa; con hallazgos bloquea
if command -v node >/dev/null 2>&1 || command -v python3 >/dev/null 2>&1; then
  APP="$TMP_DIR/app"
  mkdir "$APP"
  bash "$ROOT_DIR/apply-template.sh" "$APP" app >/dev/null 2>&1
  (cd "$APP" && bash ./init.sh) >"$OUTPUT_FILE" 2>&1 || fail "init.sh falló sin AUDIT_CMD"
  assert_contains "$OUTPUT_FILE" 'AUDIT_CMD vacío'

  printf "AUDIT_CMD='exit 1'\n" >>"$APP/init.config.sh"
  if (cd "$APP" && bash ./init.sh) >"$OUTPUT_FILE" 2>&1; then
    fail "init.sh debe bloquear cuando la auditoría encuentra vulnerabilidades"
  fi
  assert_contains "$OUTPUT_FILE" 'security-vuln-patch'

  (cd "$APP" && bash ./init.sh --harness-only) >"$OUTPUT_FILE" 2>&1 ||
    fail "--harness-only no debe ejecutar la auditoría (necesita red)"
fi

printf 'PASS: auditoría de dependencias, respaldo osv-scanner y señales de seguridad/SEO verificados\n'
