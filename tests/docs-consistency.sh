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

# La documentación es la puerta de entrada: ningún enlace ni sección se queda atrás.
if command -v python3 >/dev/null 2>&1; then
  python3 -I - README.md STATUS.md docs/*.md template/*.md template/docs/*.md plans/*.md <<'PY' || fail "hay enlaces rotos en la documentación"
import re
import sys
from pathlib import Path


def slug(text):
    text = re.sub(r'\[([^\]]*)\]\([^)]*\)', r'\1', text)
    text = re.sub(r'[`*]', '', text).strip().lower()
    return re.sub(r'[^\w\- ]', '', text).replace(' ', '-')


def body(path):
    return re.sub(r'(?ms)^```.*?^```', '', path.read_text(encoding='utf-8'))


broken = 0
for name in sys.argv[1:]:
    page = Path(name)
    for link in re.findall(r'\]\(([^)\s]+)\)', body(page)):
        if re.match(r'[a-z]+:', link):
            continue
        path, _, anchor = link.partition('#')
        target = page.parent / path if path else page
        if not target.exists():
            print(f'{name}: {link} no existe', file=sys.stderr)
            broken += 1
        elif anchor and target.suffix == '.md' and anchor not in {
                slug(title) for title in re.findall(r'(?m)^#+ (.*)$', body(target))}:
            print(f'{name}: {link} apunta a una sección que no existe', file=sys.stderr)
            broken += 1
sys.exit(broken > 0)
PY
fi

# Cada skill incluida aparece en el README, y STATUS cuenta las suites reales.
for skill in template/.claude/skills/*/SKILL.md; do
  skill="${skill%/SKILL.md}"
  assert_contains README.md "\`${skill##*/}\`"
done
suites=0
for _ in tests/*-test.sh tests/*-consistency.sh; do suites=$((suites + 1)); done
assert_contains STATUS.md "$suites suites en \`bash tests/run.sh\`"
# El README manda ejecutarlo recién clonado.
[ -x apply-template.sh ] || fail "apply-template.sh no es ejecutable"

printf 'PASS: agentes registrables y referencias de checkpoints sincronizadas (C1–C%s)\n' "$checkpoint_max"
