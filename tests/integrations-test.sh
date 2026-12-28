#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/app" "$tmp/bin" "$tmp/cache"
bash "$root/apply-template.sh" "$tmp/app" app >/dev/null
cd "$tmp/app"
git init -q
export PATH="$tmp/bin:$PATH"
printf '#!/bin/sh\nexit 0\n' >"$tmp/bin/sccache"
chmod +x "$tmp/bin/sccache"
(
  source scripts/worker-runtime
  unset RUSTC_WRAPPER CMAKE_C_COMPILER_LAUNCHER CMAKE_CXX_COMPILER_LAUNCHER
  # Igual que en init.sh, cada paso libera su plaza al salir del subshell.
  (
    HARNESS_SCCACHE=0 worker_limits
    [ -z "${RUSTC_WRAPPER:-}" ]
  )
  export HARNESS_SCCACHE=1
  export HARNESS_SCCACHE_DIR="$tmp/cache"
  export HARNESS_SCCACHE_SIZE=64M
  worker_limits
  [ "$SCCACHE_SERVER_UDS" = "$tmp/cache/server.sock" ] && [ "$SCCACHE_CACHE_SIZE" = 64M ] || exit 1
  [ "$RUSTC_WRAPPER" = "$tmp/bin/sccache" ] && [ "$CMAKE_C_COMPILER_LAUNCHER" = "$RUSTC_WRAPPER" ] || exit 1
  if RUSTC_WRAPPER=other worker_limits 2>/dev/null; then exit 1; fi
  if HARNESS_SCCACHE_DIR=relative worker_limits 2>/dev/null; then exit 1; fi
)
python3 -I "$root/tests/integrations.py"
bash "$root/tests/agent-team-test.sh" revision routing
bash "$root/tests/agent-team-test.sh" revision routing-eco
echo "OK modelos, proveedores, recibos y sccache"
