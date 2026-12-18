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
team inventory >"$tmp/inventory"
grep -q 'adaptador cargo' "$tmp/inventory"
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
