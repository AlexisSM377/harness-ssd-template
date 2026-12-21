#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
QUERY_SCRIPT="$ROOT_DIR/template/scripts/feature-list-query"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-feature-list-test.XXXXXX")"
OUTPUT_FILE="$TMP_DIR/output.log"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  if [ -f "$OUTPUT_FILE" ]; then
    cat "$OUTPUT_FILE" >&2
  fi
  exit 1
}

write_valid_fixture() {
  cat >"$TMP_DIR/feature_list.json" <<'JSON'
[
  {
    "id": 1,
    "name": "primera-feature",
    "status": "done",
    "priority": "P1"
  },
  {
    "id": 2,
    "name": "segunda-feature",
    "status": "pending"
  },
  {
    "id": 3,
    "name": "tercera-feature",
    "status": "spec_ready"
  }
]
JSON
}

run_query() {
  local runtime="$1"
  shift
  (
    cd "$TMP_DIR"
    HARNESS_JSON_RUNTIME="$runtime" bash "$QUERY_SCRIPT" "$@"
  )
}

runtimes=()
command -v node >/dev/null 2>&1 && runtimes+=("node")
command -v python3 >/dev/null 2>&1 && runtimes+=("python3")

if [ "${#runtimes[@]}" -eq 0 ]; then
  printf 'SKIP: node y python3 no están disponibles\n'
  exit 0
fi

git init -q "$TMP_DIR"
snapshot() {
  git -C "$TMP_DIR" add feature_list.json
  git -C "$TMP_DIR" -c user.name=Test -c user.email=test@example.invalid commit -qm lista
  git -C "$TMP_DIR" rev-parse HEAD
}

for runtime in "${runtimes[@]}"; do
  write_valid_fixture
  run_query "$runtime" validate >"$OUTPUT_FILE" 2>&1 ||
    fail "el fixture válido fue rechazado por $runtime"

  [ "$(run_query "$runtime" count all)" = "3" ] ||
    fail "$runtime devolvió un total incorrecto"
  [ "$(run_query "$runtime" count pending)" = "1" ] ||
    fail "$runtime devolvió un conteo pending incorrecto"
  [ "$(run_query "$runtime" first pending name)" = "segunda-feature" ] ||
    fail "$runtime devolvió una próxima feature incorrecta"
  active_output="$(run_query "$runtime" active | tr -d '\r')"
  [ "$active_output" = $'primera-feature|done\ntercera-feature|spec_ready' ] ||
    fail "$runtime no incluyó spec_ready entre las features con gate"

  initial="$(snapshot)"
  for status in pending in_progress 'done'; do
    run_query "$runtime" set-status tercera-feature "$status"
    target="$(snapshot)"
    if run_query "$runtime" can-close tercera-feature "$initial" "$target" >"$OUTPUT_FILE" 2>&1; then
      fail "$runtime permitió cerrar una tarea en $status"
    fi
    grep -Fq "$status" "$OUTPUT_FILE" || fail "$runtime no identificó el estado"
  done
  printf '%s\n' '[{"id":3,"name":"tercera-feature","status":"spec_ready","depends_on":["b","c"]},
    {"id":4,"name":"b","status":"pending"},{"id":5,"name":"c","status":"in_progress"}]' >"$TMP_DIR/feature_list.json"
  waiting="$(snapshot)"
  run_query "$runtime" set-status b 'done'
  run_query "$runtime" set-status c 'done'
  ready="$(snapshot)"
  if run_query "$runtime" can-close tercera-feature "$initial" "$waiting" >"$OUTPUT_FILE" 2>&1; then
    fail "$runtime consultó el árbol actual en vez del commit seleccionado"
  fi
  grep -Fq 'depende de b, c' "$OUTPUT_FILE" || fail "$runtime omitió una dependencia"
  run_query "$runtime" can-close tercera-feature "$initial" "$ready" || fail "$runtime bloqueó dependencias resueltas"
  if run_query "$runtime" can-close primera-feature "$initial" "$ready" >"$OUTPUT_FILE" 2>&1; then
    fail "$runtime permitió cerrar una tarea eliminada"
  fi
  grep -Fq 'ya no existe' "$OUTPUT_FILE" || fail "$runtime no explicó la eliminación"

  cat >"$TMP_DIR/feature_list.json" <<'JSON'
[
  {"id": 1, "name": "primera", "status": "pending"},
  {"id": 1, "name": "segunda", "status": "estado-inventado"}
]
JSON

  if run_query "$runtime" validate >"$OUTPUT_FILE" 2>&1; then
    fail "$runtime aceptó un feature_list.json inválido"
  fi
  grep -Eq 'id duplicado|status no es válido' "$OUTPUT_FILE" ||
    fail "$runtime no explicó el error de schema"
done

printf 'PASS: consultas y schema de feature_list.json verificados con %s\n' \
  "${runtimes[*]}"
