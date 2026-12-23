#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/harness-resilience.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
app="$tmp/app"
mkdir "$app"
cp -R "$ROOT_DIR"/{template,apply-template.sh} "$tmp/"
bash "$tmp/apply-template.sh" "$app" demo >"$tmp/install"
cd "$app"
cp init.config.sh "$tmp/config"
cat >>init.config.sh <<'CONFIG'
export REQUIRED_CHECKS="test"
TEST_CMD='private-command HARNESS_TEST_COUNT_FILE'
touch unexpected-execution
CONFIG
cp init.config.sh "$tmp/preflight"
echo local >AGENTS.md.harness-new
bash "$tmp/apply-template.sh" --upgrade --dry-run "$app" >"$tmp/log"
grep -Fq 'contador antiguo' "$tmp/log" || fail "faltó aviso de informe antiguo"
if grep -Fq private-command "$tmp/log" || [ -e unexpected-execution ]; then fail "se expuso o ejecutó la configuración"; fi
cmp init.config.sh "$tmp/preflight"
grep -q "propuesta de fusión pendiente en AGENTS.md.harness-new" "$tmp/log"
grep -qx local AGENTS.md.harness-new
[ ! -e .harness-upgrade ] || fail "la vista previa creó el diario"
cat >init.config.sh <<'CONFIG'
TEST_CMD="cargo test --locked --manifest-path api/Cargo.toml && pnpm --dir web test"
CONFIG
bash "$tmp/apply-template.sh" --upgrade --dry-run "$app" >"$tmp/log"
grep -Fq 'scripts/test-cargo-vitest' "$tmp/log" || fail "faltó aviso del adaptador mixto"
echo 'TEST_CMD="bash scripts/test-cargo-vitest api/Cargo.toml web"' >>init.config.sh
bash "$tmp/apply-template.sh" --upgrade --dry-run "$app" >"$tmp/log"
grep -Fq 'requiere TEST_REPORT_FORMAT=junit' "$tmp/log" || fail "faltó aviso del formato"
echo 'TEST_REPORT_FORMAT=junit' >>init.config.sh
bash "$tmp/apply-template.sh" --upgrade --dry-run "$app" >"$tmp/log"
if grep -Fq 'AVISO de pruebas' "$tmp/log"; then fail "aviso incorrecto del adaptador"; fi
echo 'TEST_CMD="bash scripts/test-cargo-vitest cargo test --locked --manifest-path api/Cargo.toml -- pnpm --dir web test"' >>init.config.sh
bash "$tmp/apply-template.sh" --upgrade --dry-run "$app" >"$tmp/log"
if grep -Fq 'AVISO de pruebas' "$tmp/log"; then fail "aviso incorrecto del adaptador explícito"; fi
cp "$tmp/config" init.config.sh
cp .claude/harness-manifest.tsv "$tmp/before"
cp -p init.sh "$tmp/original"
echo '# cambio' >>"$tmp/template/init.sh"
echo nuevo >"$tmp/template/added.txt"
echo 'nota de usuario' >nota
if HARNESS_UPGRADE_VERIFY='test -f added.txt && exit 34' bash "$tmp/apply-template.sh" --upgrade "$app" >"$tmp/log" 2>&1; then
  fail "el instalador ignoró la validación"
else
  [ "$?" = 34 ] || fail "no se devolvió el código original"
fi
cmp "$tmp/before" .claude/harness-manifest.tsv
cmp "$tmp/original" init.sh
[ -x init.sh ] && [ ! -f added.txt ] && [ ! -e .harness-upgrade ] || fail "reversión incompleta"
grep -qx 'nota de usuario' nota
if HARNESS_UPGRADE_VERIFY='echo concurrente >>init.sh; exit 8' bash "$tmp/apply-template.sh" --upgrade "$app" >"$tmp/log" 2>&1; then fail "se esperaba conflicto"; fi
grep -qx concurrente init.sh
grep -q 'Reversión incompleta' "$tmp/log"
[ -d .harness-upgrade ] || fail "no se guardó el respaldo"
# La prueba conserva ese proyecto intacto y usa otra copia independiente.
mkdir "$tmp/dev"
bash "$ROOT_DIR/apply-template.sh" "$tmp/dev" demo >"$tmp/install"
cd "$tmp/dev"
git init -q
mkdir src cases
echo demo >src/a
echo test >"cases/a con espacios"
echo test >cases/b
printf 'src/a\tcases/a con espacios\nsrc/a\tcases/b\nsrc/*\tcases/b\n' >docs/test-impact.tsv
cat >>init.config.sh <<'CONFIG'
TEST_CMD='echo completa >>"$RESULT"'
IMPACT_TEST_CMD='printf "%s\n" >>"$RESULT"'
CONFIG
git add -A
git -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false commit -qm base
echo edit >>src/a
export RESULT="$tmp/results"
dev() { env -u CI -u HARNESS_WORKER HARNESS_DEVELOPMENT=1 "$@" bash init.sh >"$tmp/log" 2>&1 || { tail -25 "$tmp/log"; fail "falló init"; }; }
dev env
printf 'cases/a con espacios\ncases/b\n' >"$tmp/expected"
cmp "$tmp/expected" "$RESULT"
grep -q 'Resultado parcial' "$tmp/log"
dev env HARNESS_FRESH=1
dev env CI=true
dev env HARNESS_WORKER=1
touch desconocido
dev env
[ "$(grep -cx completa "$RESULT")" = 4 ] || fail "no se ejecutó la suite completa"
rm desconocido
if CRITICAL_PATHS='src/*' bash scripts/test-impact >"$tmp/paths"; then fail "se omitieron pruebas de una ruta crítica"; fi

# Una configuración fallida no puede desactivar las cuotas silenciosamente.
cp init.config.sh "$tmp/config"
echo 'return 42' >>init.config.sh
if bash scripts/agent-team run >"$tmp/log" 2>&1; then fail "se ignoró el error de configuración"; fi
grep -q 'no se pudo leer TEAM_CPU_PERCENT' "$tmp/log" || fail "no se diagnosticó la cuota"
cp "$tmp/config" init.config.sh

# Competencia entre coordinadores. Todos intentan entrar mientras el titular sigue vivo.
source scripts/team-control
(
  git init -q "$tmp/origen"
  git init -q "$tmp/copia"
  cd "$tmp/origen"
  git config --local --add harness.mergeConfigKey Proyecto.Exigir
  git config --local --add harness.mergeConfigKey proyecto.vacia
  git config --local --add harness.mergeConfigKey proyecto.texto
  printf '\n[proyecto]\n    exigir\n    vacia = ""\n' >>.git/config
  git config proyecto.texto '  regla "local" # comentario \ fin  '
  git config proyecto.otra privada
  merge_config "$tmp/copia/.git/config"
  [ "$(git -C "$tmp/copia" config --local --bool --get proyecto.exigir)" = true ]
  [ "$(git -C "$tmp/copia" config --local --bool --get proyecto.vacia)" = false ]
  [ "$(git -C "$tmp/copia" config --local --get proyecto.texto)" = "$(git config proyecto.texto)" ]
  if grep -q privada "$tmp/copia/.git/config"; then fail "se copió una clave ajena"; fi
  git config --add proyecto.texto privado
  if merge_config >"$tmp/log" 2>&1; then fail "se aceptó una regla ambigua"; fi
  if grep -q privado "$tmp/log"; then fail "se imprimió el valor de la regla"; fi
  git config --replace-all proyecto.texto $'primera\nsegunda'
  if merge_config >"$tmp/log" 2>&1; then fail "se aceptó una regla multilínea"; fi
  git config proyecto.texto normal
  git config extensions.worktreeConfig true
  git config --worktree proyecto.texto privado
  git config --worktree --add proyecto.texto otro
  if merge_config >"$tmp/log" 2>&1; then fail "se aceptó una regla ambigua del worktree"; fi
  grep -q 'proyecto.texto.*worktree' "$tmp/log"
  if grep -q privado "$tmp/log"; then fail "se imprimió la regla privada"; fi
  git config --worktree --unset-all proyecto.texto
  if GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=proyecto.texto GIT_CONFIG_VALUE_0=privado merge_config >"$tmp/log" 2>&1; then
    fail "se aceptó una regla sobrescrita en el comando"
  fi
  grep -q 'proyecto.texto.*command' "$tmp/log"
  if grep -q privado "$tmp/log"; then fail "se imprimió la regla del comando"; fi
  # El destino también puede ser un worktree enlazado, con su propio
  # config.worktree y valores booleanos distintos de la copia principal.
  git -c user.name=test -c user.email=test@example.org commit --allow-empty -qm base
  git worktree add -q -b destino "$tmp/destino"
  git init -q "$tmp/aislada"
  (
    cd "$tmp/destino"
    printf '\n[proyecto]\n    exigir = ""\n    vacia\n' >>"$(git rev-parse --git-path config.worktree)"
    merge_config "$tmp/aislada/.git/config"
    for key in proyecto.exigir proyecto.vacia; do
      [ "$(git config --bool --get "$key")" = "$(git -C "$tmp/aislada" config --bool --get "$key")" ]
    done
  )
  [ "$(git -C "$tmp/aislada" config --bool --get proyecto.exigir)" = false ]
  [ "$(git -C "$tmp/aislada" config --bool --get proyecto.vacia)" = true ]
  [ "$(git config --bool --get proyecto.exigir)" = true ]
  for path in /fuera ./../fuera reglas/../../fuera .git/config ./; do
    git config --local harness.mergeHookPath "$path"
    if check_hook_changes --validate >"$tmp/log" 2>&1; then fail "se aceptó $path"; fi
  done
  git config --local --unset-all harness.mergeHookPath

  mkdir -p .githooks/helpers reglas apps/api
  echo politica >.githooks/helpers/check
  ln -s .githooks activos
  git config core.hooksPath activos
  git add -A
  before="$(git write-tree)"
  ln -sfn reglas activos
  git add activos
  after="$(git write-tree)"
  ln -sfn .githooks activos
  if (cd apps/api && check_hook_changes "$before" "$after") >"$tmp/log" 2>&1; then
    fail "cambió el enlace al directorio de hooks"
  fi
  grep -q activos "$tmp/log"
  git add activos
  echo codigo >apps/api/normal
  git add apps/api/normal
  after="$(git write-tree)"
  (cd apps/api && check_hook_changes "$before" "$after")
)
export WORK="$tmp/work"
export ROOT="$tmp/dev"
has() { command -v "$1" >/dev/null; }
(
  team_lock
  touch "$tmp/ready"
  for _ in {1..300}; do [ ! -f "$tmp/release" ] || exit 0; sleep .1; done
  exit 1
) &
owner=$!
for _ in {1..100}; do [ ! -e "$tmp/ready" ] || break; sleep .1; done
[ -e "$tmp/ready" ] || fail "no arrancó el titular"
pids=()
for i in {1..24}; do
  (team_lock; echo error >>"$tmp/collision") 2>"$tmp/log-$i" &
  pids+=("$!")
done
for pid in "${pids[@]}"; do
  if wait "$pid"; then fail "entraron dos escritores"; else [ "$?" = 3 ] || fail "error inesperado del bloqueo"; fi
done
touch "$tmp/release"
wait "$owner"
[ ! -e "$tmp/collision" ] || fail "colisión"
(team_lock)

# Coste, reservas pendientes, períodos y evidencia inválida.
source scripts/team-budget
export TEAM_BUDGET_PERIOD=feature
export TEAM_COST_BUDGET_MICRO_USD=5000
export ROUND_COST_RESERVE_MICRO_USD=3000
first="$(team_budget reserve uno implementer claude)"
if team_budget reserve uno reviewer codex 2>/dev/null; then fail "se superó la cuota"; fi
team_budget reserve dos implementer codex >/dev/null
printf '40\t10\t1500\n' >"$first"
team_budget reserve uno reviewer codex >/dev/null
team_budget report >"$tmp/summary"
grep -q '50 tokens y 1500 micro-USD' "$tmp/summary"
export TEAM_BUDGET_PERIOD=day
if team_budget check tres 2>/dev/null; then fail "no se sumaron costes diarios"; fi
export TEAM_BUDGET_PERIOD=month
if team_budget check tres 2>/dev/null; then fail "no se sumaron costes mensuales"; fi
echo invalido >"$first"
if team_budget report 2>/dev/null; then fail "se aceptó un recibo inválido"; fi
# Carga de un historial de mil rondas con 20 features. El límite incluye
# las reservas pendientes incluso cuando no existe aún el primer recibo.
export TEAM_BUDGET_PERIOD=project TEAM_COST_BUDGET_MICRO_USD=1000000 ROUND_COST_RESERVE_MICRO_USD=1000
awk 'BEGIN { for (i=1;i<=1000;i++) printf "round.%08d\t2026-01-01\tf%d\timplementer\tmock\t100\t1000\n",i,i%20 }' >"$WORK/usage/rounds.tsv"
if team_budget check uno 2>/dev/null; then fail "se ignoraron reservas en carga"; fi
team_budget report >"$tmp/summary"
grep -q 'Pendientes: 1000 (reserva 100000 tokens y 1000000 micro-USD)' "$tmp/summary"
echo 'PASS: reversión, impacto, 24 contendientes y presupuestos verificados'
