#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

group="${1:-all}"
case "$group" in
  all|delivery|rest) ;;
  *) printf 'Uso: bash tests/run.sh [all|delivery|rest]\n' >&2; exit 2 ;;
esac
count=0
for test_file in "$SCRIPT_DIR"/*-test.sh "$SCRIPT_DIR"/*-consistency.sh; do
  [ -e "$test_file" ] || continue
  suite="${test_file##*/}"
  if [ "$suite" = delivery-test.sh ]; then
    [ "$group" != rest ] || continue
  elif [ "$group" = delivery ]; then continue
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
printf '\nTodas las pruebas pasaron. Grupo %s · %d suites\n' "$group" "$count"
