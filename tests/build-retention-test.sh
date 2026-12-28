#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/app"
bash "$root/apply-template.sh" "$tmp/app" demo >/dev/null
cd "$tmp/app"
WORK="$(pwd -P)/.agent-team"
mkdir -p "$WORK/state"
source scripts/team-inventory
art() { python3 -I lib/harness/artifacts.py "$@"; }
clean() { bash scripts/harness team artifacts --builds --older-hours 0 "$@"; }
begin() {
  id="$(new_inventory "$1")"
  run="$WORK/runs/$id"
  export HARNESS_RUN_DIR="$run/output"
  printf 'run=%s\n' "$id" >"$WORK/state/$1"
}
close() { rm "$WORK/state/$1"; mkdir "$run/closed"; }
begin normal
normal="$(art --build-dir cargo)"
echo importante >"$normal/existing"
if art --build-dir cargo --disposable 2>/dev/null; then exit 1; fi
if art --seal-build cargo 2>/dev/null; then exit 1; fi
close normal
clean --apply >"$tmp/pre"
[ -f "$normal/existing" ]
echo 'PASS: no se adopta una compilación previa'
if [ "$(uname -s)" != Linux ] || ! command -v lsof >/dev/null ||
   ! python3 -c 'import fcntl; print(fcntl.F_SETLEASE)' >/dev/null ||
   [ ! -r /proc/self/fdinfo/0 ] || [ "$(wc -l <"$run/adapters/cargo")" -lt 2 ]; then
  echo 'SKIP: se necesitan Linux, marcas, fdinfo, lsof y leases para retirar compilaciones'
  exit 0
fi
for task in parcial activa retenida enlace duro sustituida ocupada cambiada secreto ajena valida; do
  begin "$task"
  build="$(art --build-dir cmake --disposable)"
  echo "$build" >"$tmp/$task"
  mkdir "$build/out"
  printf 'resultado' >"$build/out/item"
  case "$task" in
    parcial) close "$task"; continue ;;
    enlace) ln -s "$normal" "$build/link" ;;
    duro) ln "$build/out/item" "$tmp/otro" ;;
    secreto) echo privado >"$build/.env" ;;
    valida) keep="$(art --build-dir dotnet)"; echo manual >"$keep/app" ;;
  esac
  case "$task" in
    enlace|duro|secreto)
      if art --seal-build cmake 2>/dev/null; then exit 1; fi
      close "$task"; continue ;;
  esac
  art --seal-build cmake
  if art --seal-build cmake 2>/dev/null; then exit 1; fi
  case "$task" in
    activa) continue ;;
    retenida) mkdir -p "$WORK/cleanup"; touch "$WORK/cleanup/$task" ;;
    sustituida) mv "$build" "$run/old"; cp -R "$run/old" "$build" ;;
    ocupada) exec 8<"$build/out/item" ;;
    cambiada) echo cambio >>"$build/out/item" ;;
    ajena) echo personal >"$HARNESS_RUN_DIR/user.file" ;;
  esac
  close "$task"
done
bash scripts/harness team artifacts --older-hours 0 --apply >"$tmp/tradicional"
bash scripts/harness team artifacts --builds --apply >"$tmp/reciente"
clean --apply --min-kib 99999 >"$tmp/pequena"
clean >"$tmp/vista"
grep -q "^$id: compilación candidata" "$tmp/vista" || { cat "$tmp/vista"; exit 1; }
[ -s "$build/out/item" ]
clean --apply >"$tmp/aplicada"
grep -q "^$id: compilación retirada" "$tmp/aplicada" || { cat "$tmp/aplicada"; exit 1; }
[ ! -e "$build" ] && [ -s "$keep/app" ] && [ -s "$normal/existing" ]
clean --apply >"$tmp/repetida"
grep -q '^Retirados: 0 bytes' "$tmp/repetida"
for task in parcial activa retenida enlace duro sustituida ocupada cambiada secreto ajena; do
  [ -s "$(cat "$tmp/$task")/out/item" ] || { echo "Se retiró $task"; exit 1; }
done
exec 8<&-
echo 'PASS: sellado, retención, vista previa, identidad, actividad y retirada exclusiva'
