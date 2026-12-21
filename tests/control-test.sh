#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "$#" = 0 ]; then set -- C01 C02 C03 C04 C05; fi
for id in "$@"; do
  bash agent-team-test.sh revision "$id"
  echo "PASS: $id"
done
