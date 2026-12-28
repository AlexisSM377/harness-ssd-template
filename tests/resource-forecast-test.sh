#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/demo"
bash "$root/apply-template.sh" "$tmp/demo" demo >/dev/null
cd "$tmp/demo"
ROOT="$(pwd -P)"
WORK="$ROOT/.agent-team"
source scripts/team-clients
source scripts/team-copies
source scripts/team-inventory
export AGENT_TEAM_MIN_FREE_RAM_MIB=0 AGENT_TEAM_MIN_FREE_MIB=100
free_disk_mib() { echo "$available"; }
max_parallel() { echo 2; }
printf '\nWORKTREE_GROWTH_MIB=auto\nWORKTREE_GROWTH_FLOOR_MIB=300\n' >>init.config.sh
available=699
if disk_room "$ROOT"; then exit 1; fi
[[ "$DISK_REASON" = *"700 MiB"* ]]
available=700
disk_room "$ROOT"
resource_path proyecto "$ROOT" >"$tmp/forecast"
grep -q 'previsión por plaza 300 MiB' "$tmp/forecast"
echo WORKTREE_GROWTH_FLOOR_MIB=oops >>init.config.sh
if disk_room "$ROOT"; then exit 1; fi
[[ "$DISK_REASON" = *WORKTREE_GROWTH_FLOOR_MIB* ]]
echo WORKTREE_GROWTH_FLOOR_MIB=0 >>init.config.sh
echo 'PASS: primera compilación y margen por plaza'
forecast() { python3 -I lib/harness/supervisor.py forecast "$@"; }
id="$(new_inventory primera)"
run="$WORK/runs/$id"
echo 501 >"$run/peak-mib"
[ "$(forecast "$ROOT")" = 0 ]
mkdir "$run/closed"
[ "$(forecast "$ROOT")" = 627 ]
dev="$(python3 -c 'import os;print(os.stat(".").st_dev)')"
echo 300 >"$run/peak-volume-$dev-install"
echo 120 >"$run/peak-volume-$dev-check"
echo 201 >"$run/peak-volume-$((dev + 1))-install"
[ "$(forecast "$ROOT")" = 375 ]
[ "$(forecast)" = 627 ]
[ "$(HARNESS_FORECAST_FLOOR=400 forecast "$ROOT")" = 400 ]
available=850
disk_room "$ROOT"
available=849
if disk_room "$ROOT"; then exit 1; fi
echo 301 >"$run/peak-volume-$dev-check"
[ "$(forecast "$ROOT")" = 377 ]
echo corrupto >"$run/peak-volume-$dev-check"
if disk_room "$ROOT" 2>/dev/null; then exit 1; fi
[[ "$DISK_REASON" = *historial* ]]
echo 'PASS: previsión por volumen y fase, registros antiguos y datos inciertos'

mkdir -p "$tmp/grupo/hijo"
echo 'max 100000' >"$tmp/grupo/hijo/cpu.max"
echo '200000 100000' >"$tmp/grupo/cpu.max"
echo '314572800' >"$tmp/grupo/memory.max"
echo '104857600' >"$tmp/grupo/memory.current"
echo 'max' >"$tmp/grupo/hijo/memory.max"
echo '1024' >"$tmp/grupo/hijo/memory.current"
[ "$(group_limits cpu 8 "$tmp/grupo/hijo" "$tmp/grupo")" = 2 ]
[ "$(group_limits ram 1024 "$tmp/grupo/hijo" "$tmp/grupo")" = 200 ]
echo '50000 100000' >"$tmp/grupo/hijo/cpu.max"
echo '1000' >"$tmp/grupo/hijo/memory.max"
[ "$(group_limits cpu 8 "$tmp/grupo/hijo" "$tmp/grupo")" = 1 ]
[ "$(group_limits ram 1024 "$tmp/grupo/hijo" "$tmp/grupo")" = 0 ]
echo 'PASS: techo conjunto de CPU y RAM de cgroup v2'
