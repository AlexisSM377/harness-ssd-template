#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/app"
bash "$root/apply-template.sh" "$tmp/app" demo >/dev/null
cd "$tmp/app"
ROOT="$(pwd -P)"
WORK="$ROOT/.agent-team"
mkdir -p "$WORK/state"
source scripts/team-inventory
team() { bash scripts/agent-team "$@"; }
team resources >"$tmp/summary"
grep -Fq 'RAM disponible' "$tmp/summary"
printf '\nTEAM_CACHE_DIRS="%s/cache"\n' "$tmp" >>init.config.sh
team resources >"$tmp/summary"
grep -Fq 'caché no disponible' "$tmp/summary"
mkdir "$tmp/cache"
AGENT_TEAM_MIN_FREE_MIB=0 AGENT_TEAM_MIN_FREE_RAM_MIB=0 team resources >"$tmp/summary"
grep -Fq 'Recursos suficientes' "$tmp/summary"
if ! command -v python3 >/dev/null; then echo 'SKIP: falta Python para artefactos'; exit 0; fi
mkdir -p "$WORK/hooks.anterior/informes"
dd if=/dev/zero of="$WORK/hooks.anterior/informes/resultado" bs=1048576 count=2 2>/dev/null
team cleanup --dry-run >"$tmp/heredado"
grep -Fq 'informes/resultado' "$tmp/heredado"
if HARNESS_GUARD_HOOK_OUTPUT=1 python3 -I lib/harness/supervisor.py --hook "$WORK" 2>"$tmp/exceso"; then
  echo 'El informe heredado quedó fuera del presupuesto' >&2
  exit 1
fi
grep -Fq 'informes/resultado' "$tmp/exceso"
mv "$WORK/hooks.anterior/informes/resultado" "$tmp/respaldo"
for task in activa ajena alterada enlace externa ocupada vencida; do
  id="$(new_inventory "$task")"
  dir="$WORK/runs/$id"
  printf 'run=%s\npath=%s\n' "$id" "$ROOT" >"$WORK/state/$task"
  printf 'contenido de %s\n' "$task" | HARNESS_RUN_DIR="$dir/output" python3 -I lib/harness/artifacts.py --store salida >"$tmp/$task"
  file="$(cat "$tmp/$task")"
  case "$task" in
    activa) continue ;;
    ajena) echo usuario >"$dir/output/.env" ;;
    alterada) echo cambio >>"$file" ;;
    enlace) ln -s "$tmp/cache" "$dir/output/target" ;;
    externa) ln "$file" "$tmp/hardlink" ;;
    ocupada) exec 8<"$file" ;;
  esac
  rm "$WORK/state/$task"
  mkdir "$dir/closed"
done
team artifacts --older-hours 0 >"$tmp/preview"
team artifacts --apply >"$tmp/new"
team artifacts --apply --older-hours 0 --min-kib 9999 >"$tmp/small"
[ -f "$(cat "$tmp/vencida")" ]
team artifacts --older-hours 0 --apply >"$tmp/applied"
cat "$tmp/applied"
for task in activa ajena alterada enlace externa ocupada; do
  [ -f "$(cat "$tmp/$task")" ] || exit 1
done
if [ "$(uname -s)" = Linux ] && command -v lsof >/dev/null && python3 -c 'import fcntl; print(fcntl.F_SETLEASE)' >/dev/null; then
  grep -q 'candidata' "$tmp/preview"
  [ ! -e "$(cat "$tmp/vencida")" ]
else
  [ -f "$(cat "$tmp/vencida")" ]
fi
team artifacts --older-hours 0 --apply >"$tmp/again"
grep -Fq 'Retirados: 0 bytes' "$tmp/again"
echo 'PASS: recursos y retirada conservadora de salidas'

id="$(new_inventory builds)"
dir="$WORK/runs/$id"
printf 'run=%s\n' "$id" >"$WORK/state/builds"
adapter() { HARNESS_RUN_DIR="$dir/output" python3 -I lib/harness/artifacts.py --build-dir "$1"; }
for label in cargo cmake vitest; do
  path="$(adapter "$label")"
  [ "$path" = "$dir/output/$label" ] && [ "$path" = "$(adapter "$label")" ] || exit 1
  echo demo >"$path/out"
done
mkdir "$dir/output/ajeno"
if adapter ajeno 2>/dev/null; then exit 1; fi
mkdir "$tmp/bin"
export REAL_PYTHON INVENTORY_CALLS="$tmp/calls"
REAL_PYTHON="$(command -v python3)"
cat >"$tmp/bin/python3" <<'SH'
#!/bin/sh
case "$*" in *artifacts.py*) echo llamada >>"$INVENTORY_CALLS" ;; esac
exec "$REAL_PYTHON" "$@"
SH
chmod +x "$tmp/bin/python3"
PATH="$tmp/bin:$PATH" team inventory >"$tmp/inventory"
[ "$(wc -l <"$INVENTORY_CALLS")" -eq 1 ] || exit 1
for label in cargo cmake vitest; do grep -Fq "adaptador $label ·" "$tmp/inventory"; done
mv "$dir/output/cargo" "$dir/output/original"
ln -s original "$dir/output/cargo"
if adapter cargo 2>/dev/null; then exit 1; fi
rm "$WORK/state/builds"
mkdir "$dir/closed"
echo privado >"$dir/output/.env"
team artifacts --older-hours 0 --apply >"$tmp/protected"
[ -s "$dir/output/.env" ] && [ -s "$dir/output/original/out" ] || exit 1
grep -Fq 'Retirados: 0 bytes' "$tmp/protected"
# La salida ocupada debe seguir abierta durante todas las pasadas de limpieza.
[ -f "$(cat "$tmp/ocupada")" ]
exec 8<&-
echo 'PASS: identidad y conservación de directorios por adaptador'

# Las carpetas de compilación se conservan sin impedir que se retire lo desechable.
if [ "$(uname -s)" = Linux ] && command -v lsof >/dev/null && python3 -c 'import fcntl; print(fcntl.F_SETLEASE)' >/dev/null; then
  for task in solo-store con-cargo; do
    id="$(new_inventory "$task")"
    dir="$WORK/runs/$id"
    printf 'run=%s\n' "$id" >"$WORK/state/$task"
    head -c 4096 /dev/zero | HARNESS_RUN_DIR="$dir/output" python3 -I lib/harness/artifacts.py --store salida >"$tmp/$task"
    if [ "$task" = con-cargo ]; then
      build="$(HARNESS_RUN_DIR="$dir/output" python3 -I lib/harness/artifacts.py --build-dir cargo)"
      head -c 1048576 /dev/zero >"$build/lib.rlib"
      ln "$build/lib.rlib" "$build/otro.rlib"
      other="$(adapter vitest)"
      ln "$build/lib.rlib" "$other/cache"
      team inventory >"$tmp/links"
      kib="$(du -skx "$build" | awk '{print $1}')"
      grep -Fq "adaptador cargo · $kib KiB" "$tmp/links"
      # du por carpeta incluye el archivo en ambas. El total lo atribuye
      # a Cargo y solo añade los bloques del segundo directorio.
      extra="$(python3 -c 'import os,sys; print(os.stat(sys.argv[1]).st_blocks*512)' "$other")"
      expected="$((kib * 1024 + extra)) bytes (cargo $((kib * 1024)), vitest $extra)"
    fi
    rm "$WORK/state/$task"
    mkdir "$dir/closed"
  done
  team artifacts --older-hours 0 >"$tmp/split-preview"
  grep -q "^$(basename "$(dirname "$(dirname "$(cat "$tmp/con-cargo")")")"): candidata, [1-9][0-9]* bytes · compilación conservada: [1-9][0-9]* bytes (cargo [1-9]" "$tmp/split-preview"
  grep -Fq "compilación conservada: $expected" "$tmp/split-preview" || { cat "$tmp/split-preview"; exit 1; }
  team artifacts --older-hours 0 --apply >"$tmp/split"
  cat "$tmp/split"
  [ ! -e "$(cat "$tmp/solo-store")" ] && [ ! -e "$(cat "$tmp/con-cargo")" ] || exit 1
  [ -s "$build/lib.rlib" ] && [ "$build/lib.rlib" -ef "$other/cache" ] && [ "$build/lib.rlib" -ef "$build/otro.rlib" ] || exit 1
  grep -Fq "compilación conservada: $expected" "$tmp/split"
  grep -Eq '^Retirados: (8192|[1-9][0-9]{4,}) bytes asignados$' "$tmp/split"
  grep -Eq '^Compilación conservada para revisión manual: [1-9][0-9]* bytes asignados$' "$tmp/split"
  # Una carpeta de compilación sustituida sigue protegiendo toda la ejecución.
  id="$(new_inventory sustituida)"
  dir="$WORK/runs/$id"
  printf 'run=%s\n' "$id" >"$WORK/state/sustituida"
  echo dato | HARNESS_RUN_DIR="$dir/output" python3 -I lib/harness/artifacts.py --store salida >"$tmp/sustituida"
  build="$(HARNESS_RUN_DIR="$dir/output" python3 -I lib/harness/artifacts.py --build-dir cmake)"
  # ext4 puede devolver el mismo inodo. Simular esa coincidencia también
  # en tmpfs para verificar que se comprueba la marca de creación.
  rmdir "$build" && mkdir "$build"
  record="$dir/adapters/cmake"
  { disk_identity "$build"; tail -n +2 "$record"; } >"$tmp/reused"
  cp "$tmp/reused" "$record"
  if adapter cmake 2>/dev/null; then echo 'FAIL: reutilizó la carpeta sustituida'; exit 1; fi
  team inventory >"$tmp/check-id"
  awk -v id="$id" '$1 == id && getline > 0 {found = index($0, "directorio de adaptador sin verificar")} END {exit !found}' "$tmp/check-id"
  rm "$WORK/state/sustituida"
  mkdir "$dir/closed"
  team artifacts --older-hours 0 --apply >"$tmp/replaced"
  grep -q "^$id: se conserva (cambió el directorio del adaptador cmake)" "$tmp/replaced" || { cat "$tmp/replaced"; exit 1; }
  [ -f "$(cat "$tmp/sustituida")" ] || exit 1
  echo 'PASS: desechables retirados y compilación conservada por separado'
fi
