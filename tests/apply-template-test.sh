#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-sdd-test.XXXXXX")"
DEST_DIR="$TMP_DIR/project"
OUTPUT_FILE="$TMP_DIR/output.log"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  if [ -f "$OUTPUT_FILE" ]; then
    printf '%s\n' '--- salida del instalador ---' >&2
    cat "$OUTPUT_FILE" >&2
  fi
  exit 1
}

assert_file() {
  [ -f "$1" ] || fail "no se creó el archivo $1"
}

refute_contains() {
  if grep -Fq -- "$2" "$1"; then fail "$1 no debía contener: $2"; fi
}

assert_contains() {
  local file="$1"
  local expected="$2"

  grep -Fq "$expected" "$file" ||
    fail "$file no contiene el texto esperado: $expected"
}

mkdir "$DEST_DIR"

project_name='Proyecto / I+D & Operaciones'
stack='Node.js / PostgreSQL & Redis'

bash "$ROOT_DIR/apply-template.sh" \
  "$DEST_DIR" \
  "$project_name" \
  "$stack" >"$OUTPUT_FILE" 2>&1

assert_file "$DEST_DIR/AGENTS.md"
assert_file "$DEST_DIR/.gitignore"
assert_file "$DEST_DIR/.claude/settings.json"
for skill in find-skills systematic-debugging diagram-design \
  fixing-accessibility improve-ui fixing-motion-performance; do
  assert_contains "$DEST_DIR/.claude/skills/$skill/SKILL.md" "name: $skill"
  assert_file "$DEST_DIR/.claude/skills/$skill/LICENSE"
done
assert_file "$DEST_DIR/.claude/skills/systematic-debugging/root-cause-tracing.md"
# Las skills de terceros se copian byte a byte: su huella está en skills.lock
diff -r "$ROOT_DIR/template/.claude/skills/diagram-design" "$DEST_DIR/.claude/skills/diagram-design" >/dev/null ||
  fail "diagram-design no se copió tal cual"
(cd "$DEST_DIR" && bash scripts/skills-lock verify) >/dev/null || fail "skills-lock verify falló tras instalar"
assert_contains "$DEST_DIR/.claude/skills/.gitattributes" '* -text'
assert_contains "$DEST_DIR/.gitattributes" '/init.sh'
# Cada script del harness está en .gitattributes: si falta, en Windows no arranca
for script in "$ROOT_DIR"/template/scripts/*; do
  grep -q "^/scripts/$(basename "$script")[[:space:]].*eol=lf" "$DEST_DIR/.gitattributes" ||
    fail ".gitattributes no protege scripts/$(basename "$script")"
done
[ "$(grep -c '^OK: .claude/skills/diagram-design/' "$OUTPUT_FILE")" -le 3 ] || fail "el instalador anuncia cada archivo interno de una skill"
refute_contains "$OUTPUT_FILE" 'no fija LF'
# Un .gitattributes propio se respeta, pero se avisa de lo que falta
OWN_GA="$TMP_DIR/gitattributes-propio"
mkdir -p "$OWN_GA"
printf '*.psd binary\n' >"$OWN_GA/.gitattributes"
bash "$ROOT_DIR/apply-template.sh" "$OWN_GA" demo >"$TMP_DIR/ga.log" 2>&1 || fail "el instalador falló con un .gitattributes propio"
[ "$(cat "$OWN_GA/.gitattributes")" = '*.psd binary' ] || fail "se cambió el .gitattributes del proyecto"
assert_contains "$TMP_DIR/ga.log" 'AVISO: tu .gitattributes no fija LF'
cat "$ROOT_DIR/template/.gitattributes" >>"$OWN_GA/.gitattributes"
bash "$ROOT_DIR/apply-template.sh" --upgrade "$OWN_GA" >"$TMP_DIR/ga.log" 2>&1 || fail "--upgrade falló con un .gitattributes propio"
refute_contains "$TMP_DIR/ga.log" 'no fija LF'
assert_file "$DEST_DIR/specs/_template/requirements.md"
assert_file "$DEST_DIR/scripts/feature-list-query"
assert_file "$DEST_DIR/scripts/validate-feature-gates"
assert_contains "$DEST_DIR/AGENTS.md" "Proyecto: **${project_name}**"
assert_contains "$DEST_DIR/AGENTS.md" "stack: \`${stack}\`"

if grep -R -Fq \
  -e '{{PROJECT_NAME}}' \
  -e '{{STACK}}' \
  "$DEST_DIR"; then
  fail "quedaron placeholders sin sustituir en el proyecto generado"
fi

[ -x "$DEST_DIR/init.sh" ] ||
  fail "init.sh no quedó marcado como ejecutable"

if command -v node >/dev/null 2>&1; then
  (
    cd "$DEST_DIR"
    HARNESS_JSON_RUNTIME=node bash ./init.sh
  ) >"$OUTPUT_FILE" 2>&1 ||
    fail "init.sh falló usando node como runtime JSON"
fi

if command -v python3 >/dev/null 2>&1; then
  (
    cd "$DEST_DIR"
    HARNESS_JSON_RUNTIME=python3 bash ./init.sh
  ) >"$OUTPUT_FILE" 2>&1 ||
    fail "init.sh falló usando python3 como runtime JSON"
fi

json_runtime=""
if command -v node >/dev/null 2>&1; then
  json_runtime="node"
elif command -v python3 >/dev/null 2>&1; then
  json_runtime="python3"
fi

if [ -n "$json_runtime" ]; then
  # Un arranque, dos verificaciones independientes y un cierre administrativo.
  # Cada etapa configurada debe ejecutarse exactamente dos veces en ese ciclo.
  cp "$DEST_DIR/init.config.sh" "$TMP_DIR/init.config.original"
  cat >>"$DEST_DIR/init.config.sh" <<'CONFIG'
INSTALL_CMD='echo install >> etapas.log'
BUILD_CMD='echo build >> etapas.log'
TEST_CMD='echo test >> etapas.log'
LINT_CMD='echo lint >> etapas.log'
TYPECHECK_CMD='echo typecheck >> etapas.log'
CONFIG
  (
    cd "$DEST_DIR"
    export HARNESS_JSON_RUNTIME="$json_runtime"
    bash ./init.sh --harness-only &&
      [ ! -e etapas.log ] &&
      bash ./init.sh &&
      bash ./init.sh &&
      bash ./init.sh --harness-only
  ) >"$OUTPUT_FILE" 2>&1 ||
    fail "falló el ciclo de arranque, entrega, revisión y cierre"
  printf '%s\n' install build test lint typecheck install build test lint typecheck >"$TMP_DIR/esperado"
  diff -u "$TMP_DIR/esperado" "$DEST_DIR/etapas.log" ||
    fail "las etapas completas deben ejecutarse una vez por entrega y una por revisión"

  printf '%s\n' "TEST_CMD='exit 7'" >>"$DEST_DIR/init.config.sh"
  if (cd "$DEST_DIR" && bash ./init.sh) >"$OUTPUT_FILE" 2>&1; then
    fail "una suite fallida debe bloquear la revisión aunque la entrega anterior pasó"
  fi
  cp "$TMP_DIR/init.config.original" "$DEST_DIR/init.config.sh"

  # Sin REQUIRED_CHECKS, como siempre: verde, pero dice qué no se ejecutó
  (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh) >"$OUTPUT_FILE" 2>&1 ||
    fail "init.sh sin comandos debía seguir pasando sin REQUIRED_CHECKS"
  grep -Fq 'Verde sin: install, build, test, lint' "$OUTPUT_FILE" || fail "init.sh no resumió los controles saltados"
  # Con REQUIRED_CHECKS, un control exigido sin comando hace fallar init.sh
  printf '%s\n' "REQUIRED_CHECKS='test'" >>"$DEST_DIR/init.config.sh"
  if (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh) >"$OUTPUT_FILE" 2>&1; then
    fail "REQUIRED_CHECKS=test con TEST_CMD vacío debía fallar"
  fi
  grep -Fq 'REQUIRED_CHECKS en init.config.sh lo exige' "$OUTPUT_FILE" || fail "no explicó por qué falla REQUIRED_CHECKS"
  # --harness-only no ejecuta tests: no se le exige
  (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh --harness-only) >"$OUTPUT_FILE" 2>&1 ||
    fail "--harness-only no debía exigir REQUIRED_CHECKS"
  printf '%s\n' "TEST_CMD='printf \"1..1\\nok 1 - demo\\n\" >\"\$HARNESS_TEST_REPORT\"'" >>"$DEST_DIR/init.config.sh"
  (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh) >"$OUTPUT_FILE" 2>&1 ||
    fail "REQUIRED_CHECKS=test con TEST_CMD debía pasar"
  printf '%s\n' "REQUIRED_CHECKS='tests'" >>"$DEST_DIR/init.config.sh"
  if (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh --harness-only) >"$OUTPUT_FILE" 2>&1; then
    fail "un nombre desconocido en REQUIRED_CHECKS debía fallar"
  fi
  grep -Fq "'tests' no existe" "$OUTPUT_FILE" || fail "no dijo qué nombre de REQUIRED_CHECKS sobra"
  cp "$TMP_DIR/init.config.original" "$DEST_DIR/init.config.sh"

  # Perfiles: cada uno exige un mínimo; del entorno solo se acepta uno más exigente
  printf '%s\n' "HARNESS_PROFILE='lite'" >>"$DEST_DIR/init.config.sh"
  if (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh) >"$OUTPUT_FILE" 2>&1; then
    fail "el perfil lite con TEST_CMD vacío debía fallar"
  fi
  grep -Fq 'pero el perfil lite lo exige' "$OUTPUT_FILE" || fail "no explicó que el perfil lite exige tests"
  printf '%s\n' "TEST_CMD='printf \"1..1\\nok 1 - demo\\n\" >\"\$HARNESS_TEST_REPORT\"'" >>"$DEST_DIR/init.config.sh"
  (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh) >"$OUTPUT_FILE" 2>&1 ||
    fail "el perfil lite con tests debía pasar"
  grep -Fq 'Perfil lite: exige test' "$OUTPUT_FILE" || fail "el resumen no dijo qué exige el perfil"
  if (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" HARNESS_PROFILE=full bash ./init.sh) >"$OUTPUT_FILE" 2>&1; then
    fail "con HARNESS_PROFILE=full en el entorno debía exigir build"
  fi
  grep -Fq 'BUILD_CMD vacío en init.config.sh — se salta build, pero el perfil full lo exige (este cambio toca rutas críticas' "$OUTPUT_FILE" ||
    fail "no explicó que el perfil subió a full"
  printf '%s\n' "HARNESS_PROFILE='full'" >>"$DEST_DIR/init.config.sh"
  if (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" HARNESS_PROFILE=lite bash ./init.sh) >"$OUTPUT_FILE" 2>&1; then
    fail "HARNESS_PROFILE=lite en el entorno no debía rebajar el full del proyecto"
  fi
  printf '%s\n' "HARNESS_PROFILE='maximo'" >>"$DEST_DIR/init.config.sh"
  if (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh --harness-only) >"$OUTPUT_FILE" 2>&1; then
    fail "un perfil desconocido debía fallar"
  fi
  grep -Fq "HARNESS_PROFILE='maximo' no existe" "$OUTPUT_FILE" || fail "no dijo qué perfil no existe"
  cp "$TMP_DIR/init.config.original" "$DEST_DIR/init.config.sh"

  # V05: ni un informe anterior ni una suite vacía acreditan casos.
  cat >>"$DEST_DIR/init.config.sh" <<'CONFIG'
HARNESS_PROFILE=full
BUILD_CMD=true
LINT_CMD=true
FORMAT_CMD=true
TYPECHECK_CMD=true
AUDIT_CMD=true
TEST_CMD='echo 0 tests collected; echo 1 >"$HARNESS_TEST_REPORT"'
CONFIG
  if (cd "$DEST_DIR" && bash scripts/harness check --fresh) >"$OUTPUT_FILE" 2>&1; then fail "full pasó sin casos"; fi
  assert_contains "$OUTPUT_FILE" 'Faltan pruebas acreditadas'
  echo "TEST_CMD=true" >>"$DEST_DIR/init.config.sh"
  if (cd "$DEST_DIR" && bash init.sh) >"$OUTPUT_FILE" 2>&1; then fail "full pasó sin informe"; fi
  cp "$TMP_DIR/init.config.original" "$DEST_DIR/init.config.sh"

  # Recibos: un paso que ya pasó con el mismo código no se repite
  if command -v git >/dev/null 2>&1; then
    # V12: sin HEAD no debe haber lecturas ni publicaciones de recibos.
    git -C "$DEST_DIR" init -q
    printf '%s\n' "TEST_CMD='echo corre >>\"$TMP_DIR/sin-head\"'" "RESULT_CACHE='test'" >>"$DEST_DIR/init.config.sh"
    for value in uno dos; do
      echo "$value" >"$DEST_DIR/staged.txt"
      git -C "$DEST_DIR" add staged.txt
      (cd "$DEST_DIR" && env -u CI bash init.sh) >"$OUTPUT_FILE" 2>&1 || fail "no se ejecutó sin HEAD"
    done
    [ "$(wc -l <"$TMP_DIR/sin-head")" -eq 2 ] || fail "se usó un recibo sin HEAD"
    [ ! -e "$DEST_DIR/.harness-logs/recibos/test" ] || fail "se publicó sin HEAD"
    cp "$TMP_DIR/init.config.original" "$DEST_DIR/init.config.sh"
    (cd "$DEST_DIR" && git init -q . 2>/dev/null; git add -A >/dev/null 2>&1; git -c user.name=t -c user.email=t@t.invalid commit -qm base >/dev/null 2>&1 || true)
    printf '%s\n' "TEST_CMD='echo corre >>\"$TMP_DIR/veces-test\"'" "HARNESS_RESOURCE_PROFILE=eco" "RESULT_CACHE='test'" >>"$DEST_DIR/init.config.sh"
    for _ in 1 2; do
      (cd "$DEST_DIR" && env -u CI HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh) >"$OUTPUT_FILE" 2>&1 || fail "init.sh con recibos falló"
    done
    [ "$(wc -l <"$TMP_DIR/veces-test")" -eq 1 ] || fail "con el mismo código el test no debía repetirse"
    assert_contains "$OUTPUT_FILE" 'ya pasaron (recibo .harness-logs/recibos/test)'
    printf 'nuevo\n' >"$DEST_DIR/archivo-nuevo.txt"
    (cd "$DEST_DIR" && env -u CI HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh) >"$OUTPUT_FILE" 2>&1 || fail "init.sh con un archivo nuevo falló"
    [ "$(wc -l <"$TMP_DIR/veces-test")" -eq 2 ] || fail "un archivo nuevo debía invalidar el recibo"
    (cd "$DEST_DIR" && env -u CI HARNESS_FRESH=1 HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh) >"$OUTPUT_FILE" 2>&1 || fail "init.sh con HARNESS_FRESH falló"
    [ "$(wc -l <"$TMP_DIR/veces-test")" -eq 3 ] || fail "HARNESS_FRESH=1 debía repetir el test"
    (cd "$DEST_DIR" && CI=true HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh) >"$OUTPUT_FILE" 2>&1 || fail "init.sh en CI falló"
    [ "$(wc -l <"$TMP_DIR/veces-test")" -eq 4 ] || fail "en CI no debían usarse recibos"
    # V04: el árbol y el comando permanecen iguales.
    printf '%s\n' "TEST_CMD='test ! -f \"$TMP_DIR/fallo\"'" >>"$DEST_DIR/init.config.sh"
    cached_check() { (cd "$DEST_DIR" && env -u CI bash scripts/harness check "$@") >"$OUTPUT_FILE" 2>&1; }
    cached_check || fail "no se pudo crear el recibo"
    touch "$TMP_DIR/fallo"
    if cached_check --fresh || cached_check; then fail "sobrevivió un recibo a un fallo fresco"; fi
    rm "$TMP_DIR/fallo"
    cached_check || fail "no se regeneró el recibo"
    touch "$TMP_DIR/fallo"
    if EXTERNAL_INPUT_CHECKS="test" cached_check; then fail "se reutilizó un resultado con entradas externas"; fi
    rm "$TMP_DIR/fallo"
    cached_check || fail "no se regeneró el recibo tras la exclusión"
    touch "$TMP_DIR/fallo"
    if HARNESS_FRESH=1 cached_check; then fail "la CLI ignoró HARNESS_FRESH"; fi
    printf '%s\n' "TEST_CMD='exit 1'" >>"$DEST_DIR/init.config.sh"
    (cd "$DEST_DIR" && env -u CI HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh) >"$OUTPUT_FILE" 2>&1 && fail "con otro comando el recibo no debía valer"
    printf '%s\n' "RESULT_CACHE='install'" >>"$DEST_DIR/init.config.sh"
    (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh --harness-only) >"$OUTPUT_FILE" 2>&1 && fail "RESULT_CACHE con install debía fallar"
    assert_contains "$OUTPUT_FILE" "'install' no se puede guardar"
    rm -rf "$DEST_DIR/.git" "$DEST_DIR/.harness-logs" "$DEST_DIR/archivo-nuevo.txt"
    cp "$TMP_DIR/init.config.original" "$DEST_DIR/init.config.sh"
  fi

  # El resumen compacto lo lee un modelo: lo que parece un secreto se tapa
  printf '%s\n' "TEST_CMD='echo \"error: API_KEY=supersecreto123 Bearer abcdefghijklmn\"; exit 1'" >>"$DEST_DIR/init.config.sh"
  if (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" HARNESS_COMPACT=1 bash ./init.sh) >"$OUTPUT_FILE" 2>&1; then
    fail "el test con secreto debía fallar"
  fi
  grep -Fq 'API_KEY=[oculto]' "$OUTPUT_FILE" || fail "el resumen debía conservar la línea con el secreto tapado"
  if grep -Fq 'supersecreto123' "$OUTPUT_FILE" || grep -Fq 'abcdefghijklmn' "$OUTPUT_FILE"; then
    fail "el resumen compacto mostró un secreto"
  fi
  cp "$TMP_DIR/init.config.original" "$DEST_DIR/init.config.sh"

  # HARNESS_COMPACT=1: la salida va a .harness-logs/ y aquí solo el resumen
  printf '%s\n' "TEST_CMD='seq 1 500; echo \"boom error\" >&2; exit 3'" >>"$DEST_DIR/init.config.sh"
  if (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" HARNESS_COMPACT=1 bash ./init.sh) >"$OUTPUT_FILE" 2>&1; then
    fail "en modo compacto un test fallido debía seguir fallando"
  fi
  grep -Fq 'test falló (exit 3, 501 líneas)' "$OUTPUT_FILE" || fail "el resumen compacto no dio el código y las líneas"
  grep -Fq 'boom error' "$OUTPUT_FILE" || fail "el resumen compacto perdió la línea del error"
  if grep -qx '250' "$OUTPUT_FILE"; then fail "el modo compacto copió la salida entera"; fi
  [ "$(wc -l <"$DEST_DIR/.harness-logs/test.log" | tr -d ' ')" = 501 ] || fail "la salida completa debía quedar en .harness-logs/test.log"
  if grep -q harness-logs <<<"$(cd "$DEST_DIR" && git status --porcelain 2>/dev/null)"; then fail ".harness-logs debía quedar fuera de git"; fi
  # Igual que sin el modo compacto: un fallo a mitad de comando para el resto
  if (cd "$DEST_DIR" && LOG_MAX_KIB=1 HARNESS_COMPACT=1 bash init.sh) >"$OUTPUT_FILE" 2>&1; then fail "el log ocultó el fallo"; fi
  [ "$(wc -c <"$DEST_DIR/.harness-logs/test.log")" -eq 1024 ] || fail "log sin límite"
  assert_contains "$OUTPUT_FILE" "boom error"
  assert_contains "$OUTPUT_FILE" "exit 3"
  printf '%s\n' "TEST_CMD='false; echo siguio >siguio.txt'" >>"$DEST_DIR/init.config.sh"
  if (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" HARNESS_COMPACT=1 bash ./init.sh) >"$OUTPUT_FILE" 2>&1; then
    fail "en modo compacto un fallo a mitad de TEST_CMD debía fallar"
  fi
  [ ! -e "$DEST_DIR/siguio.txt" ] || fail "el modo compacto siguió tras un fallo a mitad de comando"
  printf '%s\n' "TEST_CMD='seq 1 500'" >>"$DEST_DIR/init.config.sh"
  (cd "$DEST_DIR" && HARNESS_JSON_RUNTIME="$json_runtime" HARNESS_COMPACT=1 bash ./init.sh) >"$OUTPUT_FILE" 2>&1 ||
    fail "en modo compacto un test que pasa debía pasar"
  grep -Fq '(500 líneas de salida en .harness-logs/test.log)' "$OUTPUT_FILE" || fail "el modo compacto no resumió la salida correcta"
  rm -rf "$DEST_DIR/.harness-logs"
  cp "$TMP_DIR/init.config.original" "$DEST_DIR/init.config.sh"

  mkdir -p "$DEST_DIR/specs/feature-bloqueada"
  cp \
    "$DEST_DIR/specs/_template/requirements.md" \
    "$DEST_DIR/specs/feature-bloqueada/requirements.md"
  cat >"$DEST_DIR/feature_list.json" <<'JSON'
[
  {
    "id": 1,
    "name": "feature-bloqueada",
    "status": "spec_ready"
  }
]
JSON

  if (
    cd "$DEST_DIR"
    HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh
  ) >"$OUTPUT_FILE" 2>&1; then
    fail "init.sh aceptó una feature spec_ready sin aprobación"
  fi
  assert_contains "$OUTPUT_FILE" 'no supera los gates'
  if (cd "$DEST_DIR" && bash ./init.sh --harness-only) >"$OUTPUT_FILE" 2>&1; then
    fail "el modo de arranque aceptó una feature spec_ready sin aprobación"
  fi
  assert_contains "$OUTPUT_FILE" 'no supera los gates'

  cat >"$DEST_DIR/feature_list.json" <<'JSON'
[
  {
    "id": 2,
    "name": "feature-pendiente",
    "status": "pending"
  }
]
JSON

  if (
    cd "$DEST_DIR"
    HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh
  ) >"$OUTPUT_FILE" 2>&1; then
    fail "init.sh aceptó STATUS.md desincronizado"
  fi
  assert_contains "$OUTPUT_FILE" 'STATUS.md desactualizado'

  sed 's/Features completadas\*\*: 0\/0/Features completadas**: 0\/1/' \
    "$DEST_DIR/STATUS.md" >"$DEST_DIR/STATUS.tmp"
  mv "$DEST_DIR/STATUS.tmp" "$DEST_DIR/STATUS.md"
  (
    cd "$DEST_DIR"
    HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh
  ) >"$OUTPUT_FILE" 2>&1 ||
    fail "init.sh rechazó una feature pending con STATUS.md sincronizado"

  sed '/Features completadas/d' \
    "$DEST_DIR/STATUS.md" >"$DEST_DIR/STATUS.tmp"
  mv "$DEST_DIR/STATUS.tmp" "$DEST_DIR/STATUS.md"
  if (
    cd "$DEST_DIR"
    HARNESS_JSON_RUNTIME="$json_runtime" bash ./init.sh
  ) >"$OUTPUT_FILE" 2>&1; then
    fail "init.sh aceptó STATUS.md sin conteo de features"
  fi
  assert_contains "$OUTPUT_FILE" 'no tiene la línea'
  printf '\n**Features completadas**: 0/1 (`feature_list.json`)\n' \
    >>"$DEST_DIR/STATUS.md"

  printf '[]\n' >"$DEST_DIR/feature_list.json"
  sed 's/Features completadas\*\*: 0\/1/Features completadas**: 0\/0/' \
    "$DEST_DIR/STATUS.md" >"$DEST_DIR/STATUS.tmp"
  mv "$DEST_DIR/STATUS.tmp" "$DEST_DIR/STATUS.md"
fi

printf '\nMARCADOR_LOCAL_NO_SOBRESCRIBIR\n' >>"$DEST_DIR/AGENTS.md"

bash "$ROOT_DIR/apply-template.sh" \
  "$DEST_DIR" \
  'Nombre diferente' \
  'Stack diferente' >"$OUTPUT_FILE" 2>&1

assert_contains "$DEST_DIR/AGENTS.md" 'MARCADOR_LOCAL_NO_SOBRESCRIBIR'
assert_contains "$DEST_DIR/AGENTS.md" "Proyecto: **${project_name}**"
assert_contains "$OUTPUT_FILE" 'SKIP: AGENTS.md ya existe'
assert_contains "$OUTPUT_FILE" 'Nada que sustituir'

missing_dest="$TMP_DIR/no-existe"
if bash "$ROOT_DIR/apply-template.sh" \
  "$missing_dest" \
  'Proyecto inválido' >"$OUTPUT_FILE" 2>&1; then
  fail "el instalador aceptó un directorio destino inexistente"
fi
assert_contains "$OUTPUT_FILE" 'no existe'

if bash "$ROOT_DIR/apply-template.sh" >"$OUTPUT_FILE" 2>&1; then
  fail "el instalador aceptó una invocación sin argumentos"
fi
assert_contains "$OUTPUT_FILE" 'Uso:'

# scripts/harness: una puerta para todo
CLI="$TMP_DIR/cli"
mkdir -p "$CLI"
bash "$ROOT_DIR/apply-template.sh" "$CLI" demo >/dev/null 2>&1 || fail "no se pudo instalar el proyecto para scripts/harness"
cat >"$CLI/feature_list.json" <<'JSON'
[
 {"id":1,"name":"alta","status":"done"},
 {"id":2,"name":"baja","status":"spec_ready"},
 {"id":3,"name":"informe","status":"pending"}]
JSON
(cd "$CLI" && bash scripts/harness) >"$OUTPUT_FILE" 2>&1 || fail "harness status falló"
grep -Fq 'Features: 3 · 1 pending · 1 spec_ready · 1 done' "$OUTPUT_FILE" || fail "harness status no contó las features"
grep -Fq 'Siguiente (spec aprobada): baja' "$OUTPUT_FILE" || fail "harness status no dijo cuál sigue"
grep -Fq 'Contexto fijo por sesión' "$OUTPUT_FILE" || fail "harness status no dio el coste de las skills"
(cd "$CLI" && HARNESS_WATCH_ONCE=1 bash scripts/harness watch 1) >"$OUTPUT_FILE" 2>&1 || fail "harness watch falló"
grep -Fq 'harness watch · cada 1 s' "$OUTPUT_FILE" || fail "harness watch no dibujó la cabecera"
(cd "$CLI" && bash scripts/harness skills list) >"$OUTPUT_FILE" 2>&1 || fail "harness skills no llegó a skills-lock"
grep -Fq 'harness-cambio-minimo' "$OUTPUT_FILE" || fail "harness skills list no listó las skills"
if (cd "$CLI" && bash scripts/harness watch abc) >"$OUTPUT_FILE" 2>&1; then fail "harness watch abc debía fallar"; fi
if (cd "$CLI" && bash scripts/harness nada) >"$OUTPUT_FILE" 2>&1; then fail "una orden desconocida debía fallar"; fi
grep -Fq 'orden desconocida' "$OUTPUT_FILE" || fail "harness no explicó la orden desconocida"
grep -Fq 'harness check [--fresh]' <<<"$(cd "$CLI" && bash scripts/harness help)" || fail "harness help no mostró el uso"

# --preguntar: repite lo inválido y escribe solo valores válidos
ASK="$TMP_DIR/preguntar"
mkdir -p "$ASK"
printf 'maximo\nstandard\nsrc/auth/* "x"\nsrc/auth/* db/migrations/*\ntests\ntest lint\nquizas\ns\n' |
  bash "$ROOT_DIR/apply-template.sh" --preguntar "$ASK" demo >"$OUTPUT_FILE" 2>&1 || fail "--preguntar falló"
grep -q '^HARNESS_PROFILE="standard"$' "$ASK/init.config.sh" || fail "--preguntar no guardó el perfil"
grep -q '^CRITICAL_PATHS="src/auth/\* db/migrations/\*"$' "$ASK/init.config.sh" || fail "--preguntar no guardó las rutas críticas"
grep -q '^REQUIRED_CHECKS="test lint"$' "$ASK/init.config.sh" || fail "--preguntar no guardó los controles"
grep -Fq "'tests' no existe" "$OUTPUT_FILE" || fail "--preguntar no explicó el control inválido"
grep -q '^OMNIROUTE_ENABLED="1"$' "$ASK/init.config.sh" || fail "--preguntar no activó OmniRoute"
bash -n "$ASK/init.config.sh" || fail "--preguntar dejó init.config.sh roto"
# Sin responder, OmniRoute sigue apagado: es opcional
mkdir -p "$ASK-no"
printf 'eco\n' | bash "$ROOT_DIR/apply-template.sh" --preguntar "$ASK-no" demo >"$OUTPUT_FILE" 2>&1 || fail "--preguntar con Enter falló"
if grep -q '^OMNIROUTE_ENABLED' "$ASK-no/init.config.sh"; then fail "OmniRoute se activó sin pedirlo"; fi
if bash "$ROOT_DIR/apply-template.sh" --upgrade --preguntar "$ASK" >"$OUTPUT_FILE" 2>&1; then fail "--preguntar con --upgrade debía fallar"; fi

# --upgrade añade a init.config.sh las opciones nuevas (vacías o comentadas),
# sin tocar lo que el proyecto ya tenía, y una sola vez
OLD_CFG="$TMP_DIR/config-viejo"
mkdir -p "$OLD_CFG"
bash "$ROOT_DIR/apply-template.sh" "$OLD_CFG" demo >/dev/null 2>&1 || fail "no se pudo instalar el proyecto de la prueba de configuración"
awk '/^# Perfil del proyecto/ { skip = 1 } skip && /^$/ { skip = 0; next } !skip' "$OLD_CFG/init.config.sh" |
  sed '/^#* *REQUIRED_CHECKS=/d; s/^TEST_CMD=""/TEST_CMD="echo mio"/' >"$TMP_DIR/cfg" && cat "$TMP_DIR/cfg" >"$OLD_CFG/init.config.sh"
printf '\nexport REQUIRED_CHECKS="test"\n: >"%s/no-ejecutar"\n' "$TMP_DIR" >>"$OLD_CFG/init.config.sh"
grep -q '^HARNESS_PROFILE=' "$OLD_CFG/init.config.sh" && fail "la preparación no quitó HARNESS_PROFILE"
bash "$ROOT_DIR/apply-template.sh" --upgrade --dry-run "$OLD_CFG" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade --dry-run falló"
grep -Fq 'se añadirían opciones nuevas' "$OUTPUT_FILE" || fail "--dry-run no avisó de las opciones nuevas"
grep -q '^HARNESS_PROFILE=' "$OLD_CFG/init.config.sh" && fail "--dry-run cambió init.config.sh"
bash "$ROOT_DIR/apply-template.sh" --upgrade "$OLD_CFG" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade falló"
grep -Fq 'CRITICAL_PATHS HARNESS_PROFILE' "$OUTPUT_FILE" || fail "--upgrade no dijo qué opciones añadió"
grep -q '^# HARNESS_PROFILE=""$' "$OLD_CFG/init.config.sh" || fail "--upgrade no añadió HARNESS_PROFILE vacío"
grep -q '^TEST_CMD="echo mio"$' "$OLD_CFG/init.config.sh" || fail "--upgrade cambió un valor del proyecto"
bash -n "$OLD_CFG/init.config.sh" || fail "init.config.sh quedó con errores de sintaxis"
bash "$ROOT_DIR/apply-template.sh" --upgrade "$OLD_CFG" >"$OUTPUT_FILE" 2>&1 || fail "el segundo --upgrade falló"
grep -Fq 'opciones nuevas' "$OUTPUT_FILE" && fail "el segundo --upgrade volvió a añadir opciones"
[ "$(grep -c '^# HARNESS_PROFILE=' "$OLD_CFG/init.config.sh")" = 1 ] || fail "HARNESS_PROFILE quedó repetido"

[ ! -e "$TMP_DIR/no-ejecutar" ] || fail "upgrade ejecutó la configuración"
assert_contains "$OLD_CFG/init.config.sh" 'export REQUIRED_CHECKS="test"'
[ "$(grep -c '^REQUIRED_CHECKS=' "$OLD_CFG/init.config.sh")" = 0 ] || fail "upgrade añadió una asignación activa"

printf 'PASS: instalación, placeholders, idempotencia y errores verificados\n'
