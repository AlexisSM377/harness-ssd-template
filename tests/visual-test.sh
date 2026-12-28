#!/usr/bin/env bash
# Usa el ejecutor del proyecto simulado. Sin instalación, red ni navegador.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/harness-visual.XXXXXXXX")"
trap 'rm -rf "$tmp"' EXIT
export TMPDIR="$tmp"
mkdir -p "$tmp/app/tests/visual-baselines"
cd "$tmp/app"
visual() { python3 -I "$root/template/lib/harness/visual.py" "$@" >"$tmp/result" 2>&1; }
must_fail() {
  if visual "$@"; then cat "$tmp/result" >&2; exit 1; fi
}
printf '<h1>Cobrar</h1>\n' >demo.html
must_fail compra demo.html
grep -q 'Falta tests/visual-baselines' "$tmp/result"
must_fail compra demo.html --candidate
grep -qi 'playwright' "$tmp/result"
must_fail ../x demo.html --candidate
must_fail compra demo.html --width 0
ln -s demo.html copia.html
must_fail compra copia.html --candidate
if ! command -v node >/dev/null; then echo 'SKIP: falta Node para simular Playwright'; exit 0; fi
mkdir -p node_modules/@playwright/test
echo '{}' >node_modules/@playwright/test/package.json
cat >node_modules/@playwright/test/cli.js <<'JS'
const fs = require('node:fs'), path = require('node:path'), assert = require('node:assert');
const config = require(path.resolve('config.cjs'));
const test = fs.readFileSync('visual.spec.cjs','utf8');
assert(test.includes('toHaveScreenshot('));
assert(test.includes('route.abort()'));
assert(!config.webServer && !config.use.javaScriptEnabled && config.use.serviceWorkers === 'block');
assert(!process.env.TEST_SECRET);
assert.strictEqual(config.workers,1);
const html = fs.readFileSync('scene.html','utf8');
const shot = Buffer.concat([Buffer.from('89504e470d0a1a0a', 'hex'), Buffer.from(html)]);
let ok = false;
if (config.updateSnapshots === 'missing') {
  assert(!fs.existsSync('scene.png'));
  fs.writeFileSync('scene.png', shot);
  ok = true;
} else {
  assert.strictEqual(config.updateSnapshots, 'none');
  ok = shot.equals(fs.readFileSync('scene.png'));
  if (!ok) {
    fs.mkdirSync('results');
    fs.writeFileSync('results/scene-actual.png', shot);
    fs.writeFileSync('results/scene-diff.png', shot);
  }
}
if (html.includes('crash')) process.exit(1);
const stats = {expected: Number(ok), unexpected: Number(!ok), skipped:0, flaky:0};
fs.writeFileSync('cases.json', JSON.stringify({stats}));
process.exitCode = Number(!ok);
JS
export TEST_SECRET=oculto
visual compra demo.html --candidate || { cat "$tmp/result"; exit 1; }
name="compra-1280x720.png"
baseline="tests/visual-baselines/$name"
proposal="$(sed -n 's/^Propuesta sin aprobar: //p' "$tmp/result")"
[ -f "$proposal" ] && [ ! -f "$baseline" ] || exit 1
cp "$proposal" "$baseline"
visual compra demo.html
grep -q 'OK escena' "$tmp/result"
must_fail compra demo.html --width 390 --height 844
printf '<h1>Devolver</h1>\n' >demo.html
must_fail compra demo.html
grep -q 'difiere' "$tmp/result"
report="$(sed -n 's/^Informe local: //p' "$tmp/result")"
[ -f "${report%/*}/diff.png" ] && [ -f "${report%/*}/actual.png" ] || exit 1
visual compra demo.html --candidate
cmp "$proposal" "$baseline"
echo crash >demo.html
must_fail compra demo.html
grep -q 'no produjo el informe' "$tmp/result"
echo 'PASS: comparación visual local, propuesta separada y referencia intacta'
