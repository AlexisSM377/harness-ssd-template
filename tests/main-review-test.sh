#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "$#" = 0 ]; then set -- M01 M02 M02-clone M02-legacy M03 M04 M05 M06 M07 M08 M09 M09-propuesta; fi
for id in "$@"; do
  bash agent-team-test.sh revision "$id"
  echo "PASS: $id"
done
