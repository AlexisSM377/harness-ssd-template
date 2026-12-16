#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  exit 1
}

assert_contains() {
  local file="$1"
  local expected="$2"

  grep -Fq "$expected" "$file" ||
    fail "$file no contiene la referencia esperada: $expected"
}

checkpoint_max="$(
  awk '
    /^## C[0-9]+ / {
      checkpoint = $2
      sub(/^C/, "", checkpoint)
      checkpoint += 0 # número, no texto: "10" < "9" como texto
      if (checkpoint > max) max = checkpoint
    }
    END {
      if (max > 0) print max
    }
  ' template/CHECKPOINTS.md
)"

[ -n "$checkpoint_max" ] ||
  fail "no se encontraron checkpoints en template/CHECKPOINTS.md"

assert_contains README.md "C1..C${checkpoint_max}"
assert_contains template/AGENTS.md "C1..C${checkpoint_max}"
assert_contains template/docs/specs.md "C1–C${checkpoint_max}"
assert_contains template/.claude/agents/leader.md "C2..C${checkpoint_max}"
assert_contains template/CHECKPOINTS.md "C1–C${checkpoint_max}"

# Claude Code solo registra un agente si su archivo empieza con una cabecera con
# name y description; sin ella lo toma por documentación y nadie puede lanzarlo.
for role in spec_author explorer implementer reviewer; do
  awk -v role="$role" '
    NR == 1 && $0 != "---" { exit }
    NR > 1 && $0 == "---" { closed = 1; exit }
    $0 == "name: " role { name = 1 }
    /^description: .{40}/ { description = 1 }
    /^disallowedTools: .*Agent/ { limits = 1 }
    END { exit !(closed && name && description && limits) }
  ' "template/.claude/agents/$role.md" ||
    fail "template/.claude/agents/$role.md necesita una cabecera con name: $role, description y disallowedTools con Agent"
done
# El leader es la sesión principal. Los subagentes también reciben CLAUDE.md: si
# no los excluye, el implementer leería "nunca implementes".
[ "$(head -n 1 template/.claude/agents/leader.md)" != "---" ] ||
  fail "leader.md no debe registrarse como subagente: es el rol de la sesión principal"
assert_contains template/CLAUDE.md 'Si te lanzaron como subagente'
for role in spec_author explorer implementer reviewer; do
  assert_contains template/CLAUDE.md "\`$role\`"
done

printf 'PASS: agentes registrables y referencias de checkpoints sincronizadas (C1–C%s)\n' "$checkpoint_max"
