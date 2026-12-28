#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Con parte/total ejecuta solo esa parte: el CI las lanza a la vez. Las suites se
# reparten por turnos. Delivery pondera los casos por su duración histórica.
group="${1:-all}" part="${2:-1/1}"
case "$group $part" in
  all\ [1-9]/[1-9]|delivery\ [1-9]/[1-9]|rest\ [1-9]/[1-9]) ;;
  *) printf 'Uso: bash tests/run.sh [all|delivery|rest] [parte/total]\n' >&2; exit 2 ;;
esac
number="${part%/*}" total="${part#*/}"
[ "$number" -le "$total" ] || { printf 'No existe la parte %s\n' "$part" >&2; exit 2; }
export HARNESS_TEST_PART="$part"
count=0 position=0
for test_file in "$SCRIPT_DIR"/*-test.sh "$SCRIPT_DIR"/*-consistency.sh; do
  [ -e "$test_file" ] || continue
  suite="${test_file##*/}"
  if [ "$suite" = delivery-test.sh ]; then
    [ "$group" != rest ] || continue
  elif [ "$group" = delivery ]; then continue
  else
    position=$((position + 1))
    [ "$(((position - 1) % total + 1))" = "$number" ] || continue
  fi
  printf '==> %s\n' "$suite"
  start=$SECONDS
  rc=0
  bash "$test_file" || rc=$?
  printf '<== %s · %d s · salida %d\n' "$suite" "$((SECONDS - start))" "$rc"
  [ "$rc" = 0 ] || exit "$rc"
  count=$((count + 1))
done

[ "$count" -gt 0 ] || { echo "Grupo sin suites: $group" >&2; exit 1; }
printf '\nTodas las pruebas pasaron. Grupo %s, parte %s · %d suites\n' "$group" "$part" "$count"
