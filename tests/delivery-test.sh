#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "$#" = 0 ]; then set -- A1 A2 A3 A4 A5 A6 E6 E6-sub E7 E7-sub B1 B2 E2 E2-sub E4 E4-sub E4-history; fi
for id in "$@"; do
  bash agent-team-test.sh revision "$id"
  echo "PASS: $id"
done
