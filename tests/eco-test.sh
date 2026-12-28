#!/usr/bin/env bash
# Perfil eco: exige pruebas, no repite lo ya probado con el mismo código,
# reduce la salida y sube a full en rutas críticas. La integración y CI
# siempre lo ejecutan todo. Incluye "harness profile" y "harness omniroute".
#
# Los bloques no dependen entre sí: cada uno parte de una copia del mismo
# proyecto y corren a la vez. Para uno solo: bash tests/eco-test.sh recibos
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-eco-test.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT
OUT="$TMP_DIR/salida"
COUNTER="$TMP_DIR/ejecutado"
unset CI HARNESS_FRESH HARNESS_PROFILE HARNESS_WORKER HARNESS_DEVELOPMENT HARNESS_TEAM_BASE RESULT_CACHE

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  [ ! -f "$OUT" ] || { echo '--- salida ---' >&2; cat "$OUT" >&2; }
  exit 1
}
has() { grep -Fq -- "$1" "$OUT" || fail "falta en la salida: $1"; }
hasnt() { ! grep -Fq -- "$1" "$OUT" || fail "no debía salir: $1"; }
save() { git add -A && git -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false commit -qm "$1"; }

APP="$TMP_DIR/app"
git init -q "$APP"
bash "$ROOT_DIR/apply-template.sh" "$APP" demo >"$OUT" 2>&1 || fail "no se instaló"
cd "$APP"
[ -f docs/eco.md ] || fail "no se instaló docs/eco.md"
mkdir -p src/pagos tests
echo a >src/a
echo b >src/b
echo p >src/pagos/cobro
echo 1 >tests/a.test
echo 1 >tests/b.test
cat >>init.config.sh <<'CONFIG'
# Los recibos exigen la misma concesión de recursos entre llamadas.
# El ajuste automático se prueba por separado en workload-test.sh.
HARNESS_RESOURCE_PROFILE=eco
BUILD_CMD='echo build >>"$COUNTER"'
LINT_CMD='echo lint >>"$COUNTER"'
TEST_CMD='echo suite >>"$COUNTER"; printf "1..1\nok 1 - demo\n" >"$HARNESS_TEST_REPORT"'
AUDIT_CMD='echo audit >>"$COUNTER"'
CONFIG
save base

# Vuelve a ejecutar solo lo que se espera. Lista de pasos en orden.
ran() { # pasos orden…
  local expected="$1"
  shift
  : >"$COUNTER"
  "$@" >"$OUT" 2>&1 || fail "falló: $*"
  [ "$(tr '\n' ' ' <"$COUNTER")" = "${expected:+$expected }" ] ||
    fail "se ejecutó «$(tr '\n' ' ' <"$COUNTER")» y se esperaba «$expected» con: $*"
}
check() { bash scripts/harness check "$@"; }

# ── harness profile: lo muestra y lo cambia, solo con nombres válidos
case_perfil() {
  bash scripts/harness profile >"$OUT"
  has 'sin fijar'
  if bash scripts/harness profile turbo >"$OUT" 2>&1; then fail "aceptó un perfil inexistente"; fi
  has "'turbo' no existe (usa eco, lite, standard o full)"
  if HARNESS_WORKER=1 bash scripts/harness profile eco >"$OUT" 2>&1; then fail "un trabajador cambió el perfil"; fi
  [ "$(grep -c '^HARNESS_PROFILE=""$' init.config.sh)" = 1 ] || fail "el rechazo cambió la configuración"
  bash scripts/harness profile eco >"$OUT"
  has 'sin fijar → eco'
  grep -qx 'HARNESS_PROFILE="eco"' init.config.sh || fail "no se guardó el perfil"
  [ "$(grep -c '^HARNESS_PROFILE=' init.config.sh)" = 1 ] || fail "el perfil quedó repetido"
  bash scripts/harness perfil >"$OUT"
  has '→ eco'
  bash scripts/harness status >"$OUT" 2>&1
  has 'perfil eco'
  save eco

  # Una configuración que calcula el perfil no se rompe: se avisa y no se cambia
  cp init.config.sh "$TMP_DIR/config"
  echo 'if true; then HARNESS_PROFILE=lite; fi' >>init.config.sh
  cp init.config.sh "$TMP_DIR/dinamica"
  if bash scripts/harness profile full >"$OUT" 2>&1; then fail "dijo que cambió un perfil calculado"; fi
  cmp init.config.sh "$TMP_DIR/dinamica" || fail "se tocó una configuración que no se podía cambiar"
  cp "$TMP_DIR/config" init.config.sh

  # Entre proyecto y entorno gana el más exigente
  (
    source scripts/worker-runtime
    for row in ':eco:eco' 'eco::eco' 'eco:lite:lite' 'lite:eco:lite' 'eco:standard:standard' 'standard:eco:standard' 'full:eco:full' '::'; do
      IFS=: read -r project from_env expected <<<"$row"
      [ "$(strictest_profile "$project" "$from_env")" = "$expected" ] || fail "strictest_profile $row"
    done
    if strictest_profile rapido 2>/dev/null; then fail "aceptó un perfil inexistente"; fi
  )

  # Los demás perfiles no cambian: cada entrega lo ejecuta todo
  echo z >>src/a
  for profile in lite standard; do
    bash scripts/harness profile "$profile" >/dev/null
    ran 'build suite lint audit' check --delivery
    ran 'build suite lint audit' check --delivery
  done
}

# ── Una entrega ejecuta cada paso una vez y deja la auditoría a la integración
case_recibos() {
  use_eco
  echo edit >>src/a
  ran 'build suite lint' check --delivery
  has 'Pruebas acreditadas: 1'
  has 'Perfil eco: exige test'
  has 'Avisos del proyecto: '
  has 'Verde sin: install, format, typecheck, audit'
  hasnt 'Producto sin definir'
  [ "$(wc -l <"$OUT")" -le 15 ] || fail "la salida de eco debe ser breve ($(wc -l <"$OUT") líneas)"

  # El mismo código no se vuelve a probar: ni otra vez, ni tras escribir el
  # informe y la trazabilidad, ni después del commit. Así revisa el reviewer.
  ran '' check
  mkdir -p specs/x
  echo informe >progress/impl_x.md
  echo traza >specs/x/traceability.md
  echo tareas >specs/x/tasks.md
  ran '' check --delivery
  save 'feat: x (R1)'
  ran '' check --delivery
  has 'pruebas ejecutadas ahora 0'
  echo veredicto >progress/review_x.md
  ran '' check --delivery

  # El código, los permisos y la spec sí cuentan, también dentro de un commit
  echo otra >>src/b
  ran 'build suite lint' check
  chmod +x src/b
  ran 'build suite lint' check
  echo requisito >specs/x/requirements.md
  ran 'build suite lint' check
  save 'feat: b'
  ran '' check
  git -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false revert --no-edit HEAD >/dev/null
  ran 'build suite lint' check
  echo nuevo >src/nuevo
  ran 'build suite lint' check
  rm src/nuevo
  # Git no ve lo que hay detrás de un enlace sin versionar: sin recibo
  ln -s ../fuera src/enlace
  ran 'build suite lint' check
  ran 'build suite lint' check
  rm src/enlace
  # El índice y los objetos del proyecto quedan intactos
  echo pendiente >>src/a
  before="$(git status --porcelain; git count-objects)"
  ran 'build suite lint' check
  [ "$before" = "$(git status --porcelain; git count-objects)" ] || fail "calcular el recibo tocó el repositorio"

}

# ── Integración, CI y revisión fresca: todo, siempre
case_cierre() {
  use_eco
  echo edit >>src/a
  ran 'build suite lint' check
  ran 'build suite lint audit' check --fresh
  ran 'build suite lint audit' env HARNESS_FRESH=1 bash init.sh
  ran 'build suite lint audit' env CI=true bash init.sh
  hasnt 'Registro local'
  # Un fallo borra el recibo aunque antes pasara
  : >"$COUNTER"
  sed -i.bak 's/^TEST_CMD=.*/TEST_CMD='"'"'[ ! -f "$COUNTER.falla" ] || exit 9; echo suite >>"$COUNTER"; printf "1..1\\nok 1 - demo\\n" >"$HARNESS_TEST_REPORT"'"'"'/' init.config.sh
  rm init.config.sh.bak
  ran 'build suite lint' check
  touch "$COUNTER.falla"
  if check --fresh >"$OUT" 2>&1; then fail "aprobó con las pruebas en rojo"; fi
  if check --delivery >"$OUT" 2>&1; then fail "un recibo viejo tapó un fallo"; fi
  rm "$COUNTER.falla"
  # Lint no llegó a repetirse: su recibo, del mismo código, sigue valiendo
  ran 'suite' check
  save config

  # Una auditoría obligatoria no se aplaza. Una configuración rota falla y lo dice
  echo 'REQUIRED_CHECKS="audit"' >>init.config.sh
  ran 'build suite lint audit' check --delivery
  echo 'HARNESS_PROFILE=rapido' >>init.config.sh
  if check --delivery >"$OUT" 2>&1; then fail "aceptó un perfil inválido"; fi
  has 'usa eco, lite, standard o full'
  git checkout -q -- init.config.sh

  # RESULT_CACHE="" del proyecto manda: eco sin recibos
  echo 'RESULT_CACHE=""' >>init.config.sh
  ran 'build suite lint' check
  ran 'build suite lint' check
  git checkout -q -- init.config.sh

  # ── --no-tests: rápido, parcial y nunca una entrega
  echo mas >>src/a
  ran 'build lint' check --no-tests
  has 'Pruebas sin ejecutar'
  has 'Resultado parcial'
  ran 'suite' check
  hasnt 'Resultado parcial'
  if check --delivery --no-tests >"$OUT" 2>&1; then fail "aceptó una entrega sin pruebas"; fi
  ran 'build suite lint audit' check --fresh --no-tests
  has 'no se pueden aplazar'
  ran 'build suite lint audit' env CI=true HARNESS_SKIP_TESTS=1 bash init.sh

}

# ── Pruebas por impacto: solo las del archivo, con recibo propio
case_impacto() {
  use_eco
  printf 'src/a\ttests/a.test\nsrc/b\ttests/b.test\n' >docs/test-impact.tsv
  cat >>init.config.sh <<'CONFIG'
IMPACT_TEST_CMD='impact() { echo "impacto:$*" >>"$COUNTER"; printf "1..1\nok 1 - demo\n" >"$HARNESS_TEST_REPORT"; }; impact'
CONFIG
  save impacto
  echo i >>src/a
  ran 'build impacto:tests/a.test lint' check --delivery
  has 'Resultado parcial'
  ran '' check --delivery
  echo informe2 >progress/impl_x.md
  ran '' check --delivery
  # Un recibo parcial no acredita la suite completa
  ran 'suite audit' bash init.sh
  echo i >>src/b
  ran 'build impacto:tests/a.test tests/b.test lint' check
  echo i >src/sin-mapa
  ran 'build suite lint' check
  rm src/sin-mapa
  save 'feat: impacto'
  # En el equipo se compara con la base de la feature, también tras el commit
  base="$(git rev-parse HEAD~1)"
  rm -rf .harness-logs
  ran 'build impacto:tests/a.test tests/b.test lint' env HARNESS_WORKER=1 HARNESS_TEAM_BASE="$base" bash scripts/harness check --delivery
  rm -rf .harness-logs
  ran 'build suite lint' env HARNESS_WORKER=1 bash scripts/harness check --delivery

}

# ── CRITICAL_PATHS: eco sube a full, por el cambio o por lo previsto
case_criticas() {
  use_eco
  sed -i.bak 's|^CRITICAL_PATHS=.*|CRITICAL_PATHS="src/pagos/*"|' init.config.sh
  rm init.config.sh.bak
  save criticas
  echo cobro >>src/pagos/cobro
  if check >"$OUT" 2>&1; then fail "una ruta crítica pasó con eco"; fi
  has 'Perfil full en esta comprobación: src/pagos/cobro está en CRITICAL_PATHS'
  has 'pero el perfil full lo exige'
  cat >>init.config.sh <<'CONFIG'
TYPECHECK_CMD='echo tipos >>"$COUNTER"'
FORMAT_CMD='echo formato >>"$COUNTER"'
CONFIG
  ran 'build suite lint formato tipos audit' check --delivery
  ran 'build suite lint formato tipos audit' check --delivery
  save cobro
  # Varias líneas de patrones, y un cambio ya guardado que se compara con su base
  printf 'CRITICAL_PATHS="src/otro/*\n  src/pagos/*"\n' >>init.config.sh
  save lineas
  echo cobro >>src/pagos/cobro
  save 'feat: cobro'
  TEST_IMPACT_BASE=HEAD~1 bash scripts/harness check --delivery >"$OUT" 2>&1 || fail 'falló con la base de la rama'
  has 'Perfil full en esta comprobación: src/pagos/cobro'
  echo '[{"id":1,"name":"y","status":"in_progress","files_affected":["src/pagos/nuevo"]}]' >feature_list.json
  bash scripts/harness check >"$OUT" 2>&1 || true
  has 'Perfil full en esta comprobación: src/pagos/nuevo'

}

# ── harness omniroute: opcional, apagado al instalar y solo lo decide el humano
case_omniroute() {
  export HOME="$TMP_DIR/casa" HARNESS_OMNIROUTE_URL=http://127.0.0.1:1/v1
  mkdir -p "$HOME"
  cp init.config.sh "$TMP_DIR/config"
  bash scripts/harness omniroute >"$OUT"
  has 'OmniRoute: desactivado. Es opcional'
  cmp init.config.sh "$TMP_DIR/config" || fail "mirar el estado cambió la configuración"
  if bash scripts/harness omniroute quizas >"$OUT" 2>&1; then fail "aceptó una opción inexistente"; fi
  if HARNESS_WORKER=1 bash scripts/harness omniroute on >"$OUT" 2>&1; then fail "un trabajador activó OmniRoute"; fi
  cmp init.config.sh "$TMP_DIR/config" || fail "el rechazo cambió la configuración"

  # Al activarlo dice todo lo que falta, no solo lo primero
  bash scripts/harness omniroute on >"$OUT" 2>&1 || fail "no se activó"
  has 'OmniRoute: activado'
  has 'harness omniroute key'
  has 'REQUIRE_API_KEY=true omniroute'
  has 'team propose'
  # La opción comentada se convierte en la activa: no quedan dos
  [ "$(grep -c 'OMNIROUTE_ENABLED=' init.config.sh)" = 1 ] || fail "la opción quedó repetida"
  grep -qx 'OMNIROUTE_ENABLED="1"' init.config.sh || fail "no se guardó la opción"
  printf 'clave-de-prueba' | bash scripts/harness omniroute key >"$OUT" 2>&1 || fail "no guardó la clave"
  printf '| [x] | kilo | |\n' >.claude/agent-team.md
  bash scripts/harness omniroute >"$OUT"
  hasnt 'omniroute key'
  hasnt 'Marca kilo'
  if bash scripts/harness omniroute check >"$OUT" 2>&1; then fail "dio por bueno un OmniRoute apagado"; fi
  has 'OmniRoute no responde'

  bash scripts/harness omniroute off >"$OUT"
  has 'OmniRoute: desactivado'
  if bash scripts/harness omniroute check >"$OUT" 2>&1; then fail "comprobó un OmniRoute desactivado"; fi
  has 'es opcional y está desactivado'
  sed 's/^OMNIROUTE_ENABLED="0"$/# OMNIROUTE_ENABLED=1/' init.config.sh | cmp - "$TMP_DIR/config" ||
    fail "activar y desactivar cambió algo más"
}

use_eco() {
  bash scripts/harness profile eco >/dev/null
  save eco
}

run_case() ( # bloque
  mkdir "$TMP_DIR/$1"
  TMP_DIR="$TMP_DIR/$1"
  trap - EXIT
  cp -R "$APP" "$TMP_DIR/app"
  OUT="$TMP_DIR/salida"
  export COUNTER="$TMP_DIR/ejecutado"
  cd "$TMP_DIR/app"
  "case_$1"
)

[ $# -gt 0 ] || set -- perfil omniroute recibos cierre impacto criticas
pids=()
for id in "$@"; do
  run_case "$id" >"$TMP_DIR/$id.log" 2>&1 &
  pids+=("$!")
done
failed=0
for id in "$@"; do
  if wait "${pids[0]}"; then printf 'OK %s\n' "$id"
  else cat "$TMP_DIR/$id.log" >&2; failed=1
  fi
  pids=("${pids[@]:1}")
done
[ "$failed" = 0 ] || exit 1

echo 'PASS: perfil eco (recibos por contenido, impacto, sin pruebas, críticas, CI e integración), harness profile y harness omniroute'
