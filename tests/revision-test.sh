#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
for id in R01 R02 R03 R04 R05 R06 R07; do
  bash agent-team-test.sh revision "$id"
  echo "PASS: $id"
done
