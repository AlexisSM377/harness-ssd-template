#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [ "$#" = 0 ]; then
  set -- E15 E15-run E16 E16-during E16-late E16-stop E16-veto E16-msg A20 A20-run E10-ansi E10-pytest E10-red E10-stages E10-path \
    E16-prepare E16-format E16-add E16-bookkeeping E16-branch E16-head E16-retained E10-ctest E10-jest E10-jest-same \
    E19 E20 E20-critical E20-fix E21 E22 E18-worktree E18-worktree-run E10-truthy-same E10-multiline \
    E18-bool E18-bool-run E18-helper E18-helper-run E18-outside E18-outside-run E18-patch E10-unwrap \
    E18-change E18-change-run E18-config E18-config-run E18-empty E18-empty-run E18-limit E10-cases E10-cases-same E10-rust \
    E17-file E17-dir A1 A2 A3 A4 A5 A6 A7 A8 A9 A10 A11 A12 A13 A14 A15 \
    A1-run A5-run A10-run A11-run A12-run A13-run A14-run A16 A16-run A17 A17-run \
    E11 E11-run E11-empty E11-hook E11-manual E11-amend E12 E12-reject E12-id E12-dep E12-resume \
    A18 A18-run A19 A19-run E13-stop E13-run E13-fail E13-hook E13-late E14 E14-hook E14-merge E14-ignored \
    E10-order-same E10-long E10-diff E10-cause E10-cause-same E10-generic E10-xml E10-zero E10-pass E10-valid \
    E8 E8-race E9 E9-sub E10 E10-same E10-empty E6 E6-sub E7 E7-sub B1 B2 E2 E2-sub E4 E4-sub E4-history
fi
# Ambos trabajos usan la misma tabla versionada y el mismo inventario.
part="${HARNESS_TEST_PART:-1/1}"
platform="${RUNNER_OS:-$(uname -s)}"
if [ "$platform" = Darwin ]; then platform=macOS; fi
cases="$(python3 -I shards.py "$platform" "$part" "$@")"
if [ "$part" != 1/1 ]; then
  set --
  while IFS= read -r id; do
    if [ -n "$id" ]; then set -- "$@" "$id"; fi
  done <<<"$cases"
fi
for id in "$@"; do
  start=$SECONDS
  bash agent-team-test.sh revision "$id"
  printf 'TIME\t%s\t%s\t%d\n' "$platform" "$id" "$((SECONDS-start))"
  echo "PASS: $id"
done
