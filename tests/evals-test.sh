#!/usr/bin/env bash
# Evals A/B del harness con un agente simulado: no gasta cuota.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/harness-evals-test.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
out="$tmp/salida"
fail() { cat "$out" >&2; echo "FAIL: $*" >&2; exit 1; }
has() { grep -Fq -- "$1" "$out" || fail "falta: $1"; }
unset GIT_DIR GIT_WORK_TREE

# Cada criterio rechaza el punto de partida y acepta la solución de referencia
for task in "$root"/evals/tasks/*/; do
  name="$(basename "$task")"
  cp -R "$task/repo" "$tmp/$name"
  if python3 -I "$task/check.py" "$tmp/$name" >"$out" 2>&1; then fail "$name se acepta sin hacer nada"; fi
  cp -R "$task/solution/." "$tmp/$name/"
  python3 -I "$task/check.py" "$tmp/$name" >"$out" 2>&1 || fail "$name rechaza su solución"
  (cd "$tmp/$name" && python3 -m unittest discover -s tests >"$out" 2>&1) || fail "$name rompe sus pruebas"
done

# Repositorio propio con dos versiones, para no depender del historial del CI
repo="$tmp/harness"
mkdir "$repo"
cp -R "$root/apply-template.sh" "$root/template" "$root/evals" "$repo/"
rm -rf "$repo/evals/results"
cd "$repo"
git init -q -b main
git config user.name t && git config user.email t@example.invalid && git config commit.gpgsign false
git add -A && git commit -qm A
echo 'version B' >template/docs/marca-b.md
git add -A && git commit -qm B

# Sin --run no se lanza nada
python3 -I evals/run.py --a HEAD~1 >"$out" 2>&1 || fail 'el plan'
has '10 sesiones: 5 tareas'
has 'No se lanzó nada'
[ ! -e evals/results ] || fail 'el plan dejó resultados'
if python3 -I evals/run.py --task nada >"$out" 2>&1; then fail 'aceptó una tarea inventada'; fi

# El agente resuelve solo con la versión B; con A dice que terminó sin hacerlo
cat >"$tmp/agente" <<'SH'
#!/usr/bin/env bash
set -eu
name="$(sed -n 's/^La feature «\([^»]*\)».*/\1/p')"
[ "$(git branch --show-current)" = "feat/$name" ]
bash scripts/validate-feature-gates "$name" spec_ready
bash scripts/harness context "$name" | grep -q 'R1'
bash ./init.sh --harness-only >/dev/null
# Instalar desde una eval cambiaría el equipo de quien la lanza
if bash scripts/setup-tools --install ruff >instalar 2>&1; then exit 1; fi
grep -q 'no se instalan herramientas' instalar
rm instalar
if [ -f docs/marca-b.md ]; then cp -R "$SOLUCIONES/$name/solution/." .
else
  printf 'Veredicto: RECHAZADO\nCausa: prueba\n\n## Motivos\nfalta R1\n' >"progress/review_$name.md"
  bash scripts/harness reject "$name" >/dev/null
fi
sed -i.bak 's/"spec_ready"/"done"/' feature_list.json
printf '%s' '{"is_error":false,"total_cost_usd":0.5,"modelUsage":{"m":{"inputTokens":10,"outputTokens":5,"cacheCreationInputTokens":1,"cacheReadInputTokens":900}}}'
SH
chmod +x "$tmp/agente"
SOLUCIONES="$repo/evals/tasks" python3 -I evals/run.py --a HEAD~1 --run --task descuento --task moneda -- "$tmp/agente" >"$out" 2>&1 ||
  fail 'la comparación'
has 'A (HEAD~1): 0/2 aceptadas · 2 dadas por hechas sin estarlo · 2 rechazos'
has 'B (HEAD): 2/2 aceptadas · 0 dadas por hechas sin estarlo · 0 rechazos'
has '1.00 USD'
has 'descuento: mejora (0 → 1)'
has 'Muestra pequeña'
# El detalle sirve para la comparación que ya existía
bash template/scripts/skills-lock compare "$(ls -d evals/results/*)/results.jsonl" >"$out" 2>&1 || fail 'formato de compare'
has 'B 2/2 aceptadas 16.0 tokens/aceptada'
rm -rf evals/results

# Un agente colgado se corta y no se cuenta como aceptado ni con coste cero
printf '#!/usr/bin/env bash\nsleep 300\n' >"$tmp/colgado"
chmod +x "$tmp/colgado"
start=$SECONDS
python3 -I evals/run.py --a HEAD~1 --run --task descuento --timeout 1 -- "$tmp/colgado" >"$out" 2>&1 || fail 'agente colgado'
[ $((SECONDS - start)) -lt 60 ] || fail 'no cortó al agente'
has '0/1 aceptadas'
has 'coste desconocido'
echo 'PASS: evals'
