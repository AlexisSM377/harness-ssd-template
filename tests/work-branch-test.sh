#!/usr/bin/env bash
# Rama de prueba antes de la principal, y ninguna imagen durante el desarrollo.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-work-branch.XXXXXX")"
APP="$TMP_DIR/app"
OUT="$TMP_DIR/salida"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  [ ! -f "$OUT" ] || { echo '--- salida ---'; cat "$OUT"; } >&2
  exit 1
}
has() { grep -Fq -- "$1" "$OUT" || fail "falta: $1"; }
hasnt() { if grep -Fq -- "$1" "$OUT"; then fail "sobra: $1"; fi; }
harness() { bash scripts/harness "$@" >"$OUT" 2>&1 </dev/null; }
commit() { git add -A && git commit -qm "$1" >"$OUT" 2>&1; }
guard() { # json de la llamada
  local rc=0
  printf '%s' "$1" | bash .claude/hooks/guard >"$OUT" 2>&1 || rc=$?
  return "$rc"
}
bash_call() { guard "{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"$1\"}}"; }
allowed() { bash_call "$1" || fail "el guardián bloqueó: $1"; hasnt permissionDecision; }
denied() { if bash_call "$1"; then fail "el guardián dejó pasar: $1"; fi; }

export HOME="$TMP_DIR/home" GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t.invalid
unset HARNESS_WORKER HARNESS_PROFILE CI TEST_IMPACT_BASE
mkdir -p "$APP" "$HOME"
bash "$ROOT_DIR/apply-template.sh" "$APP" demo >/dev/null 2>&1
cd "$APP"
cat >>init.config.sh <<'CONFIG'
HARNESS_PROFILE=eco
TEST_CMD='test ! -e roto && echo x >>"$CUENTA" && printf "1..1\nok 1 - demo\n" >"$HARNESS_TEST_REPORT"'
CONFIG
export CUENTA="$TMP_DIR/cuenta"
sed 's/^status: [a-z]*/status: kept/; s/- \[ \] Aprobado por humano (fecha: ____-__-__)/- [x] Aprobado por humano (fecha: 2026-12-16)/' docs/stack.md >"$TMP_DIR/f" && cat "$TMP_DIR/f" >docs/stack.md
git init -q -b main 2>/dev/null || { git init -q && git checkout -q -b main; }
harness hooks || fail 'no se activaron los hooks'

# ── El primer commit entra en main. Los demás, no ──────────────
harness branch || fail 'sin commits no debe fallar'
has 'haz el primero aquí'
commit inicio || fail 'el primer commit debe entrar en main'
echo uno >uno.txt
if commit directo; then fail 'aceptó un commit directo en main'; fi
has 'bash scripts/harness branch'
bash init.sh --harness-only >"$OUT" 2>&1 || fail 'init.sh no debe fallar en main'
has 'Estás en la rama principal'
CI=1 bash init.sh --harness-only >"$OUT" 2>&1 || fail 'init.sh en CI'
hasnt 'Estás en la rama principal'
denied 'git commit -m x'
has 'harness branch'
denied 'git add . && git merge otra'
allowed 'git pull --ff-only'
allowed 'git merge --ff-only origin/main'
allowed 'git switch -c prueba/x && git commit -m x'
harness status || fail 'estado'
has 'Rama: main (principal)'

# ── Rama de prueba: conserva lo que había sin guardar ──────────
harness branch || fail 'no creó la rama'
has 'Rama de prueba creada: prueba/'
[ -f uno.txt ] || fail 'se perdió un archivo sin guardar'
git checkout -q main && git branch -q -d "prueba/$(date +%Y-%m-%d)"
harness branch login || fail 'rama con nombre'
[ "$(git symbolic-ref --short HEAD)" = prueba/login ] || fail 'rama distinta'
allowed 'git commit -m x'
commit uno || fail 'commit en la rama de prueba'
harness branch || fail 'repetir branch'
has 'Ya estás en una rama de prueba'
for bad in 'con espacio' 'a..b' main/; do
  if harness branch "$bad"; then fail "aceptó la rama $bad"; fi
done
git checkout -q main
harness branch || fail 'volver a la rama'
has 'Continúas en prueba/login'
harness status || fail 'estado en la rama'
has '1 commits sin pasar a main'

# ── Publicar: autorización, pruebas y main exacto ──────────────
before="$(git rev-parse main)"
same() { [ "$(git rev-parse main)" = "$before" ] || fail "$1"; }
if harness publish; then fail 'publicó sin autorización'; fi
has 'falta la autorización de una persona'
same 'main cambió sin autorización'
[ ! -e "$CUENTA" ] || fail 'probó antes de tener autorización'
echo suelto >suelto.txt
if harness publish --authorized; then fail 'publicó con cambios sin guardar'; fi
has 'suelto.txt'
rm suelto.txt
: >roto && commit roto
if harness publish --authorized; then fail 'publicó con las pruebas en rojo'; fi
has 'main no ha cambiado'
same 'main recibió código roto'
git rm -q roto && commit arreglado
if HARNESS_WORKER=1 harness publish --authorized; then fail 'publicó un trabajador del equipo'; fi
same 'un trabajador cambió main'

# main avanzó por su cuenta: se une antes de probar
git checkout -q main
echo hotfix >hotfix.txt && git add -A && git commit -q --no-verify -m hotfix
git checkout -q prueba/login
before="$(git rev-parse main)"
harness publish --authorized || fail 'no publicó'
has 'main tiene lo probado en prueba/login'
has 'git push origin main'
[ "$(git rev-parse 'main^{tree}')" = "$(git rev-parse 'HEAD^{tree}')" ] || fail 'main no es lo que se probó'
[ "$(git rev-parse main)" = "$(git rev-parse HEAD)" ] || fail 'la rama no avanzó con main'
[ "$(git rev-parse 'main^1')" = "$before" ] || fail 'main perdió su historia'
[ "$(git symbolic-ref --short HEAD)" = prueba/login ] || fail 'cambió de rama'
git show main:hotfix.txt >/dev/null || fail 'se perdió el arreglo de main'
[ -s "$CUENTA" ] || fail 'no se ejecutaron las pruebas'
harness publish --authorized || fail 'publicar sin cambios'
has 'ya tiene todo'

# Un choque deja todo como estaba
echo rama >choque.txt && commit rama
git checkout -q main && echo principal >choque.txt && git add -A && git commit -q --no-verify -m principal
git checkout -q prueba/login
before="$(git rev-parse main)" mine="$(git rev-parse HEAD)"
if harness publish --authorized; then fail 'publicó con un choque'; fi
has 'choque.txt'
same 'main cambió con un choque'
[ "$(git rev-parse HEAD)" = "$mine" ] && [ -z "$(git status --porcelain)" ] || fail 'el choque dejó restos'
git merge -q main >/dev/null 2>&1 || true
echo ambos >choque.txt && commit resuelto

# main por detrás del remoto
git clone -q --bare . "$TMP_DIR/remoto.git"
git remote add origin "$TMP_DIR/remoto.git" && git fetch -q origin
# Lo primero que se subió fue la rama de prueba: el remoto la da por principal. Git
# lo anota al traer cambios desde la 2.48; aquí se fija para probarlo con cualquiera
git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/prueba/login
[ "$(bash scripts/work-branch main)" = main ] || fail 'tomó una rama de prueba por la principal'
(git clone -q "$TMP_DIR/remoto.git" "$TMP_DIR/otro" 2>/dev/null && cd "$TMP_DIR/otro" && git checkout -q main &&
  echo z >z && git add z && git commit -qm z && git push -q origin main)
git fetch -q origin
if harness publish --authorized; then fail 'publicó con main atrasada'; fi
has 'va por detrás de origin/main'

# ── Protección en GitHub, con un gh de mentira ─────────────────
mkdir -p "$TMP_DIR/bin"
cat >"$TMP_DIR/bin/gh" <<'GH'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$GH_LOG"
case "$*" in
  'repo view '*) echo equipo/demo ;;
  *'--method POST'*|*'--method PUT'*) [ ! -e "$GH_LOG.privado" ] || { echo 'gh: Upgrade to GitHub Pro (HTTP 403)' >&2; exit 1; }; cat >"$GH_LOG.json"; echo 7 >"$GH_LOG.id" ;;
  *'--method DELETE'*) rm "$GH_LOG.id" ;;
  *) [ ! -f "$GH_LOG.id" ] || cat "$GH_LOG.id" ;;
esac
GH
chmod +x "$TMP_DIR/bin/gh"
export GH_LOG="$TMP_DIR/gh"
real_path="$PATH" PATH="$TMP_DIR/bin:$PATH"
if harness protect; then fail 'cambió GitHub sin autorización'; fi
has 'falta la autorización'
[ ! -f "$GH_LOG.json" ] || fail 'llegó a escribir en GitHub'
harness protect --authorized || fail 'proteger la rama'
python3 - "$GH_LOG.json" <<'PY2' || fail 'regla distinta'
import json, sys
rule = json.load(open(sys.argv[1]))
assert rule['conditions']['ref_name']['include'] == ['refs/heads/main'] and rule['enforcement'] == 'active'
assert [item['type'] for item in rule['rules']] == ['deletion', 'non_fast_forward']
PY2
harness protect --pr --authorized || fail 'exigir pull request'
has 'git push directo a main dejará de funcionar'
grep -q 'PUT repos/equipo/demo/rulesets/7' "$GH_LOG" || fail 'debe cambiar su regla, no crear otra'
python3 - "$GH_LOG.json" <<'PY2' || fail 'regla de pull request distinta'
import json, sys
rules = {item['type']: item.get('parameters') for item in json.load(open(sys.argv[1]))['rules']}
assert rules['pull_request']['required_approving_review_count'] == 0
assert rules['required_status_checks']['required_status_checks'] == [{'context': 'init.sh'}]
PY2
grep -q '^    name: init.sh$' .github/workflows/harness.yml || fail 'el CI ya no se llama como la regla'
harness protect --off --authorized || fail 'quitar la regla'
harness protect --off --authorized || fail 'quitarla dos veces'
has 'no tiene la regla'
touch "$GH_LOG.privado"
if harness protect --authorized; then fail 'ocultó el rechazo de GitHub'; fi
has 'puede hacer falta un plan de pago'
PATH="$real_path"

# ── Otro nombre, y desactivado ─────────────────────────────────
git branch -q develop main
echo 'MAIN_BRANCH="develop"' >>init.config.sh && commit config
harness status || fail 'estado con develop'
has 'sin pasar a develop'
echo 'PROTECT_MAIN=0' >>init.config.sh && commit sin-proteccion
git checkout -q main
git merge -q prueba/login
echo libre >libre.txt
commit libre || fail 'PROTECT_MAIN=0 debe permitir el commit'
if harness publish --authorized; then fail 'publicó con la protección desactivada'; fi

# ── Sin imágenes durante el desarrollo ─────────────────────────
for order in 'docker build -t app .' 'docker buildx build .' 'docker compose build' 'docker compose -f x.yml up -d --build' 'cd api && podman build .' 'docker-compose build'; do
  denied "$order"
  has 'DEPLOY_ENABLED=1'
done
for order in 'docker compose up -d db' 'docker run --rm node:22 npm run build' 'pnpm run build' 'docker ps'; do
  allowed "$order"
done
if guard "{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$APP/Dockerfile\"}}"; then fail 'dejó crear un Dockerfile'; fi
echo 'FROM scratch' >Dockerfile
if commit imagen; then fail 'aceptó el primer Dockerfile'; fi
has 'DEPLOY_ENABLED=1'
git reset -q
echo "BUILD_CMD='docker build -t app .'" >>init.config.sh
bash init.sh --harness-only >"$OUT" 2>&1 || fail 'init.sh con imagen'
has 'construye una imagen en cada verificación'
echo 'DEPLOY_ENABLED=1' >>init.config.sh
bash init.sh --harness-only >"$OUT" 2>&1 || fail 'init.sh con despliegue'
hasnt 'construye una imagen'
allowed 'docker build -t app .'
guard "{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$APP/Containerfile\"}}" || fail 'bloqueó la imagen pedida'
commit imagen || fail 'rechazó la imagen pedida'

echo 'PASS: rama de prueba, paso a la principal e imágenes'
