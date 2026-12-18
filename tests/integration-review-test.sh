#!/usr/bin/env bash
# Casos adicionales de la revisión de 7353eec. Cada uno usa un proyecto aislado.
set -euo pipefail
cd "$(dirname "$0")"
if [ "$#" = 0 ]; then set -- F01 F01-lite F01-full F01-critical F01-sub F02 F02-cost F03 F04 F05 F06 F07 F08; fi
for id in "$@"; do
  bash agent-team-test.sh revision "$id"
  echo "PASS: $id"
done
