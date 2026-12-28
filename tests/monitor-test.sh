#!/usr/bin/env bash
# Git real, CI y agente simulados. Esta suite nunca consulta servicios externos.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
tmp="$(cd "$tmp" && pwd -P)"
export HOME="$tmp/home" PATH="$tmp/bin:$PATH"
unset OPENAI_API_KEY HARNESS_WORKER
mkdir -p "$HOME" "$tmp/bin" "$tmp/app/src" "$tmp/app/template"
cat >"$tmp/bin/gh" <<'STUB'
#!/usr/bin/env bash
set -eu
printf 'llamada\n' >>"$HOME/gh"
sha="$(git rev-parse refs/remotes/origin/main)"
case "$2" in
  list)
    if [ -f "$HOME/wait" ]; then echo '[]'; exit; fi
    printf '[{"headSha":"%s","headBranch":"main","event":"push","status":"completed","conclusion":"%s","databaseId":42}]\n' "$sha" "$(cat "$HOME/ci")" ;;
  view)
    printf '{"headSha":"%s","jobs":[{"name":"Linux","steps":[{"conclusion":"failure","name":"%s"}]}]}\n' "$sha" "$(cat "$HOME/step")" ;;
  *) exit 2 ;;
esac
STUB
cat >"$tmp/bin/codex" <<'STUB'
#!/usr/bin/env bash
set -eu
[ "$1" = exec ] && [ -z "${HARNESS_TELEGRAM_TOKEN:-}" ] && [ -z "$(git remote)" ] || exit 30
grep -q 'tests/demo.sh:A13' || exit 31
echo attempt >>"$HOME/codex"
case "$(cat "$HOME/mode")" in
  ok) echo fixed >src/demo ;;
  extra) echo fixed >src/demo; echo unexpected >other ;;
  same) echo bad >src/demo ;;
esac
STUB
cat >"$tmp/bin/check" <<'STUB'
#!/usr/bin/env bash
set -eu
echo 'tests/demo.sh:A13' >"$HARNESS_MONITOR_CASE"
grep -qx fixed src/demo
STUB
chmod +x "$tmp/bin/"*
cd "$tmp/app"
git init -q
git config user.name test
git config user.email demo@example.org
git remote add origin https://github.com/example/demo.git
echo original >src/demo
touch template/init.sh
git add .
git commit -qm base
next_commit() {
  sha="$(git commit-tree 'HEAD^{tree}' -p HEAD -m "$1")"
  git update-ref refs/remotes/origin/main "$sha"
  queue="$tmp/app/.git/harness-monitor/$sha"
}
monitor() { HARNESS_ROOT="$root/template" bash "$root/template/scripts/harness" monitor "$@"; }
run() { python3 -I "$root/template/lib/harness/monitor.py" "$@"; }
repair() { HARNESS_TELEGRAM_TOKEN=prueba run --codex --allow src --check "$tmp/bin/check"; }
monitor --help >"$tmp/help"
grep -q -- '--codex' "$tmp/help"
next_commit green
touch "$HOME/wait"
run
[ "$(cat "$queue/phase")" = waiting ]
rm "$HOME/wait"
echo success >"$HOME/ci"
run
run
[ "$(cat "$queue/phase")" = green ] && [ "$(wc -l <"$HOME/gh")" -eq 2 ] || exit 1
grep -q '"mode": "template"' "$queue/event.json"
echo failure >"$HOME/ci"
echo 'Run regression tests' >"$HOME/step"
next_commit observation
run
[ "$(cat "$queue/phase")" = blocked ]
[ ! -e "$HOME/codex" ]
next_commit restart
mkdir "$queue"
echo running >"$queue/phase"
repair
[ "$(cat "$queue/phase")" = blocked ]
[ ! -e "$HOME/codex" ]
next_commit infra
echo 'Set up job' >"$HOME/step"
repair
[ ! -e "$HOME/codex" ]
echo 'Run regression tests' >"$HOME/step"
next_commit policy
mkdir docs
echo '{}' >docs/team-policy.json
repair
[ ! -e "$HOME/codex" ]
rm docs/team-policy.json
next_commit fix
echo ok >"$HOME/mode"
repair
repair
[ "$(cat "$queue/phase")" = patch ]
[ "$(wc -l <"$HOME/codex")" -eq 1 ]
git apply --check "$queue/changes.patch"
grep -q 'demo.sh:A13' "$queue/review.md"
grep -qx original src/demo
next_commit forbidden
echo extra >"$HOME/mode"
repair
[ "$(cat "$queue/phase")" = blocked ]
[ ! -f "$queue/changes.patch" ]
next_commit identical
echo same >"$HOME/mode"
repair
[ "$(cat "$queue/phase")" = blocked ]
[ "$(cat "$queue/attempt")" = 2 ]
[ ! -f "$queue/changes.patch" ]
[ "$(wc -l <"$HOME/codex")" -eq 4 ]
[ -z "$(git status --porcelain)" ]
echo 'PASS: cola por SHA, reanudación, alcance, intentos y parche local'
