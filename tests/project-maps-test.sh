#!/usr/bin/env bash
# scripts/project-maps con graphify y archify falsos (sin red ni dependencias).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-project-maps-test.XXXXXX")"
OUTPUT_FILE="$TMP_DIR/output.log"
FAKE_BIN="$TMP_DIR/bin"
APP="$TMP_DIR/app"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  if [ -f "$OUTPUT_FILE" ]; then
    printf '%s\n' '--- salida ---' >&2
    cat "$OUTPUT_FILE" >&2
  fi
  exit 1
}

assert_contains() {
  grep -Fq -- "$2" "$1" || fail "$1 no contiene: $2"
}

refute_contains() {
  if grep -Fq -- "$2" "$1"; then fail "$1 no debía contener: $2"; fi
}

if ! command -v node >/dev/null 2>&1; then
  printf 'SKIP: project-maps-test necesita node para simular archify\n'
  exit 0
fi

# PATH aislado: solo utilidades del sistema, node y las herramientas falsas.
# Así no influye un graphify real instalado en la máquina.
NODE_DIR="$(dirname "$(command -v node)")"
SAFE_PATH="$FAKE_BIN:$NODE_DIR:/usr/bin:/bin"
if PATH="$NODE_DIR:/usr/bin:/bin" command -v graphify >/dev/null 2>&1; then
  printf 'SKIP: graphify real comparte directorio con node; no se puede aislar\n'
  exit 0
fi

maps() {
  (cd "$APP" && PATH="$SAFE_PATH" bash scripts/project-maps "$@") >"$OUTPUT_FILE" 2>&1
}

mkdir -p "$APP" "$FAKE_BIN"
printf '{\n  "dependencies": { "express": "4.0.0" }\n}\n' >"$APP/package.json"
mkdir -p "$APP/src"
printf 'export const x = 1;\n' >"$APP/src/index.js"
bash "$ROOT_DIR/apply-template.sh" "$APP" app >/dev/null 2>&1

# ── Sin herramientas: todo opcional, nada desactualizado
maps status || fail "sin herramientas, status no debe avisar"
assert_contains "$OUTPUT_FILE" 'OK grafo no configurado'
assert_contains "$OUTPUT_FILE" 'OK diagramas no configurados'
assert_contains "$OUTPUT_FILE" 'OK diagrama del stack no configurado'
assert_contains "$OUTPUT_FILE" 'OK diagramas de flujo: se harán cuando haya una feature cerrada'
assert_contains "$APP/.graphifyignore" '.claude/'

if maps graph; then fail "graph sin graphify debe fallar"; fi
assert_contains "$OUTPUT_FILE" 'uv tool install graphifyy'

# ── graphify falso: registra cómo se le llamó y escribe sus salidas
cat >"$FAKE_BIN/graphify" <<'SH'
#!/usr/bin/env bash
printf 'BACKEND=%s ARGS=%s\n' "${GRAPHIFY_BACKEND:-}" "$*" >>"$GRAPHIFY_LOG"
case "$1" in
  --version) echo "graphify 0.0.0-test" ;;
  extract)
    # Como graphify real: extract solo escribe graph.json
    mkdir -p graphify-out
    echo '{"nodes":[]}' >graphify-out/graph.json ;;
  cluster-only)
    echo '# Graph report' >graphify-out/GRAPH_REPORT.md ;;
  update)
    echo '{"nodes":[]}' >graphify-out/graph.json
    echo '# Graph report' >graphify-out/GRAPH_REPORT.md ;;
esac
SH
chmod +x "$FAKE_BIN/graphify"
export GRAPHIFY_LOG="$TMP_DIR/graphify.log"

if maps status; then fail "graphify instalado sin grafo debe avisar"; fi
assert_contains "$OUTPUT_FILE" 'no hay grafo'

maps graph || fail "graph falló con graphify disponible"
assert_contains "$GRAPHIFY_LOG" 'BACKEND=none ARGS=extract . --code-only'
assert_contains "$GRAPHIFY_LOG" 'BACKEND=none ARGS=cluster-only .'
[ -f "$APP/graphify-out/GRAPH_REPORT.md" ] || fail "no se generó GRAPH_REPORT.md"
maps status || fail "el grafo recién construido debe estar al día"
assert_contains "$OUTPUT_FILE" 'OK grafo al día'

# El código cambia después del grafo → aviso; la siguiente vez se actualiza, no se reconstruye.
touch -t 200001010000 "$APP/graphify-out/graph.json"
if maps status; then fail "debía detectar código más nuevo que el grafo"; fi
assert_contains "$OUTPUT_FILE" 'cambiaron después del grafo'
touch -t 200001010000 "$APP/docs/maps/README.md" # un cambio solo de docs no cuenta…
maps graph || fail "la actualización del grafo falló"
assert_contains "$GRAPHIFY_LOG" 'BACKEND=none ARGS=update .'
maps status || fail "tras actualizar, el grafo debe estar al día"
printf 'nota\n' >>"$APP/docs/architecture.md"
touch "$APP/docs/architecture.md"
(cd "$APP" && PATH="$SAFE_PATH" bash scripts/project-maps status) >"$OUTPUT_FILE" 2>&1 || true
assert_contains "$OUTPUT_FILE" 'OK grafo al día' # …y tampoco un cambio en docs/

# ── archify falso instalado como skill
ARCHIFY_DIR="$APP/.claude/skills/archify"
mkdir -p "$ARCHIFY_DIR/bin"
printf -- '---\nname: archify\ndescription: test\n---\n' >"$ARCHIFY_DIR/SKILL.md"
cat >"$ARCHIFY_DIR/bin/archify.mjs" <<'JS'
import fs from 'node:fs';
import path from 'node:path';
const [cmd, ...args] = process.argv.slice(2);
fs.appendFileSync(process.env.ARCHIFY_LOG, `${process.env.ARCHIFY_UPDATE_CHECK_DISABLED}|${cmd} ${args.join(' ')}\n`);
if (cmd === 'finalize') {
  // Como archify real: exige meta.output, un navegador para browser-check y no
  // reutiliza una carpeta de evidencia que ya tenga recibos.
  const [type, src, out] = args;
  const ir = JSON.parse(fs.readFileSync(src, 'utf8'));
  if (ir.diagram_type !== type || ir.invalid || !ir.meta.output) { console.error('invalid IR'); process.exit(2); }
  const chrome = process.env.ARCHIFY_CHROME;
  if (!chrome || !fs.existsSync(chrome)) { console.error('browser-check skipped'); process.exit(3); }
  const stem = path.basename(out, '.html');
  const outDir = args.includes('--out-dir') ? args[args.indexOf('--out-dir') + 1] : path.dirname(out);
  if (fs.existsSync(path.join(outDir, `${stem}.browser-check.json`))) { console.error('ownership conflict'); process.exit(4); }
  fs.writeFileSync(out, `<html><title>${ir.meta.title}</title></html>`);
  fs.writeFileSync(path.join(path.dirname(out), `${stem}.delivery.json`), '{}');
  for (const r of ['finalize', 'finalize-summary', 'browser-check']) fs.writeFileSync(path.join(outDir, `${stem}.${r}.json`), '{}');
} else if (cmd === 'code-analysis') {
  // Como archify real: sin un exclude para .claude/ analizaría su propio código
  const out = args[args.indexOf('--out') + 1];
  const config = args.includes('--config') ? JSON.parse(fs.readFileSync(args[args.indexOf('--config') + 1], 'utf8')) : {};
  const excluded = (config.exclude || []).includes('**/.claude/**');
  fs.mkdirSync(path.join(out, 'analysis'), { recursive: true });
  fs.writeFileSync(path.join(out, 'analysis', 'repo.analysis.html'), '<html></html>');
  console.log(JSON.stringify({ status: 'ok', analyzed: excluded ? 1 : 300 }));
}
JS
export ARCHIFY_LOG="$TMP_DIR/archify.log"
mkdir -p "$ARCHIFY_DIR/modules/code-analysis/config"
printf '{"exclude":["**/node_modules/**","**/default-de-archify/**"]}\n' >"$ARCHIFY_DIR/modules/code-analysis/config/defaults.json"
# Chrome falso: archify solo comprueba que existe; stack-diagram le pide capturas
cat >"$FAKE_BIN/chrome" <<'SH'
#!/bin/sh
for a in "$@"; do
  case "$a" in --screenshot=*) printf 'PNG' >"${a#--screenshot=}" ;; esac
done
printf '%s\n' "$*" >>"${CHROME_LOG:-/dev/null}"
exit 0
SH
chmod +x "$FAKE_BIN/chrome"
export ARCHIFY_CHROME="$FAKE_BIN/chrome"
(cd "$APP" && bash scripts/skills-lock adopt archify github:tt-a1i/archify test) >/dev/null ||
  fail "skills-lock adopt falló"

if maps status; then fail "archify sin diagramas debe avisar"; fi
assert_contains "$OUTPUT_FILE" 'no hay diagramas'

cat >"$APP/docs/maps/src/arquitectura.architecture.json" <<'JSON'
{
  "schema_version": "1",
  "diagram_type": "architecture",
  "meta": { "title": "Arquitectura general", "output": "docs/maps/arquitectura.html" },
  "layout": { "mode": "auto" },
  "components": [], "boundaries": [], "connections": []
}
JSON
if maps status; then fail "un diagrama sin generar debe avisar"; fi
assert_contains "$OUTPUT_FILE" 'nunca se generaron'

maps render || fail "render falló"
[ -f "$APP/docs/maps/arquitectura.html" ] || fail "no se generó el HTML"
assert_contains "$ARCHIFY_LOG" '1|finalize architecture docs/maps/src/arquitectura.architecture.json docs/maps/arquitectura.html --repo-root . --quality showcase --json --out-dir .archify/render/arquitectura/'
[ "$(find "$APP/.archify/render/arquitectura" -name 'arquitectura.browser-check.json' | wc -l | tr -d ' ')" = 1 ] ||
  fail "la evidencia del navegador debía quedar en .archify/render/arquitectura/"
assert_contains "$APP/docs/maps/README.md" '| Arquitectura general | architecture | [arquitectura.html](arquitectura.html) |'
refute_contains "$APP/docs/maps/README.md" 'Todavía no hay diagramas'
assert_contains "$APP/docs/maps/README.md" '<!-- /maps:index -->'
[ -f "$APP/docs/maps/maps-state.tsv" ] || fail "no se guardó el estado de los diagramas"
maps status || fail "los diagramas recién generados deben estar al día"
assert_contains "$OUTPUT_FILE" 'OK diagramas al día'

# Cambios que piden revisar los diagramas
printf '\nCapa nueva\n' >>"$APP/docs/architecture.md"
if maps status; then fail "un cambio en docs/architecture.md debe avisar"; fi
assert_contains "$OUTPUT_FILE" 'docs/architecture.md cambió'
printf '\n' >>"$APP/docs/maps/src/arquitectura.architecture.json"
touch -t 203001010000 "$APP/docs/maps/src/arquitectura.architecture.json"
maps status || true
assert_contains "$OUTPUT_FILE" 'tiene la fuente más nueva que el HTML'
touch "$APP/docs/maps/src/arquitectura.architecture.json"
maps render || fail "render falló al regenerar (¿reutilizó la carpeta de evidencia?)"
maps status || fail "tras regenerar, los diagramas deben estar al día"
[ "$(find "$APP/.archify/render/arquitectura" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')" = 1 ] ||
  fail "tras regenerar debía quedar solo la evidencia más reciente"

# Errores: tipo desconocido y JSON rechazado por archify
printf '{"diagram_type":"pizza","meta":{"title":"x"}}\n' >"$APP/docs/maps/src/malo.pizza.json"
if maps render; then fail "render debe fallar con un tipo desconocido"; fi
assert_contains "$OUTPUT_FILE" "tipo 'pizza' desconocido"
rm "$APP/docs/maps/src/malo.pizza.json"
printf '{"diagram_type":"erd","invalid":true,"meta":{"title":"x","output":"docs/maps/datos.html"}}\n' >"$APP/docs/maps/src/datos.erd.json"
if maps render; then fail "render debe fallar si archify rechaza el JSON"; fi
assert_contains "$OUTPUT_FILE" 'archify rechazó el diagrama'
assert_contains "$OUTPUT_FILE" 'datos.finalize-summary.json'
printf '{"diagram_type":"erd","meta":{"title":"x"}}\n' >"$APP/docs/maps/src/datos.erd.json"
if maps render; then fail "render debe fallar sin meta.output"; fi
assert_contains "$OUTPUT_FILE" '"meta.output" debe ser "docs/maps/datos.html" (ahora: "falta")'
printf '{"diagram_type":"erd","meta":{"title":"x","output":"datos.html"}}\n' >"$APP/docs/maps/src/datos.erd.json"
if maps render; then fail "render debe fallar con meta.output en otra ruta"; fi
assert_contains "$OUTPUT_FILE" '(ahora: "datos.html")'
printf '{"diagram_type":"erd","meta":{"title":"x","output":"docs/maps/datos.html","quality_profile":"draft"}}\n' >"$APP/docs/maps/src/datos.erd.json"
if maps render; then fail "render debe fallar con un quality_profile desconocido"; fi
assert_contains "$OUTPUT_FILE" 'debe ser showcase o standard (ahora: "draft")'
printf '{"diagram_type":"erd","meta":{"title":"Datos","output":"docs/maps/datos.html","quality_profile":"standard"}}\n' >"$APP/docs/maps/src/datos.erd.json"
maps render datos || fail "un ERD en standard debía generarse"
assert_contains "$ARCHIFY_LOG" 'docs/maps/datos.html --repo-root . --quality standard --json'
rm "$APP/docs/maps/src/datos.erd.json" "$APP/docs/maps/datos.html"
maps render arquitectura || fail "render de un solo diagrama falló"

# Sin navegador: se detiene antes de llamar a archify, con un mensaje claro
lines_before="$(wc -l <"$ARCHIFY_LOG")"
if ARCHIFY_CHROME="$TMP_DIR/no-existe" maps render arquitectura; then fail "render sin navegador debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'Chrome o Chromium'
[ "$(wc -l <"$ARCHIFY_LOG")" = "$lines_before" ] || fail "sin navegador no debía llamarse a archify"
ARCHIFY_CHROME="$TMP_DIR/no-existe" maps doctor >/dev/null 2>&1 || true
assert_contains "$OUTPUT_FILE" 'sin Chrome ni Chromium'
maps doctor || fail "doctor falló"
assert_contains "$OUTPUT_FILE" "OK navegador para verificar diagramas: $FAKE_BIN/chrome"

# Análisis de código: lenguaje deducido del stack
maps analysis || fail "analysis falló"
assert_contains "$ARCHIFY_LOG" 'code-analysis prepare . --out .archify/analysis --config .archify/analysis.config.json --language ts --locale en'
assert_contains "$OUTPUT_FILE" 'OK análisis local (no se versiona): .archify/analysis/analysis/repo.analysis.html'
[ -f "$APP/.archify/analysis/analysis/repo.analysis.html" ] || fail "no se generó el análisis en .archify/"
assert_contains "$APP/.archify/analysis.log" '"analyzed":1'
# exclude de archify (sus valores por defecto) + carpetas del harness
for pattern in '**/default-de-archify/**' '**/.claude/**' '**/graphify-out/**' '**/.archify/**' 'docs/maps/**'; do
  assert_contains "$APP/.archify/analysis.config.json" "\"$pattern\""
done
refute_contains "$APP/docs/maps/README.md" 'repo.analysis.html'
[ ! -e "$APP/docs/maps/analysis" ] || fail "el análisis no debe quedar en docs/maps/"

# Configuración del equipo: se conservan sus ajustes y se añaden las exclusiones
printf '{"thresholds":{"complexity":30},"exclude":["**/legacy/**"]}\n' >"$APP/docs/maps/analysis.config.json"
printf '\nMAPS_ANALYSIS_CONFIG="docs/maps/analysis.config.json"\n' >>"$APP/init.config.sh"
maps analysis || fail "analysis con MAPS_ANALYSIS_CONFIG falló"
assert_contains "$APP/.archify/analysis.config.json" '"complexity": 30'
assert_contains "$APP/.archify/analysis.config.json" '"**/legacy/**"'
assert_contains "$APP/.archify/analysis.config.json" '"**/.claude/**"'
refute_contains "$APP/.archify/analysis.config.json" 'default-de-archify'
printf '{roto\n' >"$APP/docs/maps/analysis.config.json"
if maps analysis; then fail "una configuración inválida debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'MAPS_ANALYSIS_CONFIG'
rm "$APP/docs/maps/analysis.config.json"
sed '/MAPS_ANALYSIS_CONFIG/d' "$APP/init.config.sh" >"$TMP_DIR/cfg" && mv "$TMP_DIR/cfg" "$APP/init.config.sh"

# ── stack-diagram falso instalado como skill (sin red: los "logotipos" se inventan)
SD="$APP/.claude/skills/stack-diagram"
DRAFT="$APP/docs/maps/src/stack.stack.html"
ICONS="$APP/docs/maps/src/stack.icons"
export STACK_LOG="$TMP_DIR/stack.log" CHROME_LOG="$TMP_DIR/chrome.log"
: >"$STACK_LOG"
: >"$CHROME_LOG"
# Playwright simulado con PYTHONPATH, para no depender de si la máquina lo tiene
mkdir -p "$TMP_DIR/pw-no/playwright" "$TMP_DIR/pw-yes/playwright"
printf 'raise ImportError("sin playwright")\n' >"$TMP_DIR/pw-no/playwright/__init__.py"
: >"$TMP_DIR/pw-yes/playwright/__init__.py"
: >"$TMP_DIR/pw-yes/playwright/sync_api.py"
export PYTHONPATH="$TMP_DIR/pw-no"

if maps stack; then fail "stack sin la skill debe fallar"; fi
assert_contains "$OUTPUT_FILE" 'stack-diagram no está instalado'

mkdir -p "$SD/scripts" "$SD/assets/generic" "$SD/assets/fonts"
printf -- '---\nname: stack-diagram\ndescription: test\n---\n' >"$SD/SKILL.md"
cat >"$SD/scripts/fetch_icons.py" <<'PY'
import os, pathlib, sys, urllib.request
out = pathlib.Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
with open(os.environ["STACK_LOG"], "a") as log:
    log.write("fetch " + " ".join(sys.argv[2:]) + "\n")
failed = []
for spec in sys.argv[2:]:
    name, url = (spec.split("=", 1) if "=" in spec else (spec.split(":", 1)[0], None))
    if name == "nope":
        failed.append(name)
        continue
    # Como el real: lee "name=URL" (aquí, file:// de los glifos genéricos)
    data = urllib.request.urlopen(url).read() if url else b"<svg>" + name.encode() + b"</svg>"
    (out / (name + ".svg")).write_bytes(data)
    print("OK  ", name)
for name in failed:
    print("FAIL", name, "no source has it")
sys.exit(1 if failed else 0)
PY
cat >"$SD/scripts/build.py" <<'PY'
import base64, pathlib, re, sys
args = sys.argv[1:]
i = args.index("--fonts")
fonts = pathlib.Path(args[i + 1])
del args[i:i + 2]
draft, icons, out = map(pathlib.Path, args)
html = draft.read_text()
html = html.replace("%%FONT_DISPLAY%%", base64.b64encode((fonts / "Geist.woff2").read_bytes()).decode())
for f in sorted(icons.iterdir()):
    if f.suffix == ".svg":
        html = html.replace("%%ICON_" + f.stem + "%%", "data:image/svg+xml;base64," + base64.b64encode(f.read_bytes()).decode())
left = sorted(set(re.findall(r"%%[A-Za-z0-9_-]+%%", html)))
if left:
    sys.exit("unresolved tokens: " + ", ".join(left))
out.write_text(html)
print("built", out)
PY
cat >"$SD/scripts/render_png.py" <<'PY'
import os, pathlib, sys
if os.environ.get("FAKE_PLAYWRIGHT_BROKEN"):
    sys.exit("BrowserType.launch: Executable doesn't exist. Run: python3 -m playwright install chromium")
with open(os.environ["STACK_LOG"], "a") as log:
    log.write("render " + " ".join(sys.argv[1:]) + "\n")
out = pathlib.Path(sys.argv[2])
out.write_bytes(b"PNG")
out.with_name(out.stem + "-dark" + out.suffix).write_bytes(b"PNG")
PY
printf '<svg xmlns="http://www.w3.org/2000/svg"><circle r="4"/></svg>\n' >"$SD/assets/generic/user.svg"
printf 'woff2' >"$SD/assets/fonts/Geist.woff2"
printf 'woff2' >"$SD/assets/fonts/JetBrainsMono.woff2"
(cd "$APP" && bash scripts/skills-lock adopt stack-diagram github:caru-ini/stack-diagram test) >/dev/null ||
  fail "skills-lock adopt stack-diagram falló"

maps status || true
assert_contains "$OUTPUT_FILE" 'stack-diagram está instalado pero no hay fuente'
if maps stack; then fail "stack sin fuentes debe fallar"; fi
assert_contains "$OUTPUT_FILE" 'no hay fuentes en docs/maps/src'

cat >"$DRAFT" <<'HTML'
<!DOCTYPE html>
<html lang="es">
<head><title>Stack de la app</title>
<style>
.canvas { position: relative; width: 900px; height: 400px; background: #fff; }
@font-face { src:url(data:font/woff2;base64,%%FONT_DISPLAY%%) format("woff2"); }
</style></head>
<body><div class="canvas"><img src="%%ICON_nextjs%%" alt=""><img src="%%ICON_user%%" alt=""></div></body>
</html>
HTML
printf '# Logotipos del diagrama\nnextjs\nuser:generic/user   # glifo de la skill\n' >"$ICONS"

# Sin Playwright ni Chrome: se detiene antes de descargar nada
if ARCHIFY_CHROME="$TMP_DIR/no-existe" maps stack; then fail "stack sin con qué hacer capturas debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'no hay con qué hacerlas'
[ ! -s "$STACK_LOG" ] || fail "sin capturas posibles no debía descargarse nada"

# Con Chrome y sin Playwright: HTML autocontenido, capturas clara y oscura, índice y estado
maps stack || fail "stack con Chrome falló"
assert_contains "$OUTPUT_FILE" 'docs/maps/stack.html listo'
assert_contains "$STACK_LOG" 'fetch nextjs user=file://'
refute_contains "$APP/docs/maps/stack.html" '%%'
assert_contains "$APP/docs/maps/stack.html" 'data:image/svg+xml;base64,'
for png in stack.png stack-dark.png; do
  [ -s "$APP/.stack-diagram/check/$png" ] || fail "falta la captura $png"
done
assert_contains "$CHROME_LOG" '--window-size=1060,860'
assert_contains "$CHROME_LOG" '.stack-diagram/chrome-profile'
assert_contains "$APP/.stack-diagram/check/stack.dark.html" '<html data-theme="dark" lang="es">'
assert_contains "$APP/docs/maps/README.md" '| Stack de la app | stack | [stack.html](stack.html) |'
assert_contains "$APP/docs/maps/README.md" '| Arquitectura general | architecture |'
[ "$(grep -c '^stack	' "$APP/docs/maps/stack-state.tsv")" = 1 ] || fail "no se guardó el estado del diagrama del stack"
maps status || true
assert_contains "$OUTPUT_FILE" 'OK diagrama del stack al día'

# Repetir no vuelve a descargar; cambiar una especificación descarga solo esa
fetches="$(grep -c '^fetch' "$STACK_LOG")"
maps stack || fail "stack falló al repetir"
[ "$(grep -c '^fetch' "$STACK_LOG")" = "$fetches" ] || fail "no debía volver a descargar logotipos ya descargados"
[ "$(grep -c '^stack	' "$APP/docs/maps/stack-state.tsv")" = 1 ] || fail "el estado debía tener una sola línea por diagrama"
printf '# Logotipos del diagrama\nnextjs:next.js\nuser:generic/user\n' >"$ICONS"
maps stack || fail "stack falló tras cambiar una especificación"
[ "$(tail -n 1 "$STACK_LOG")" = 'fetch nextjs:next.js' ] || fail "solo debía descargarse el logotipo que cambió"

# Cambios que piden revisar el diagrama
printf '\nNota nueva en la decisión\n' >>"$APP/docs/stack.md"
maps status || true
assert_contains "$OUTPUT_FILE" 'docs/stack.md cambió desde stack'
touch -t 203001010000 "$DRAFT"
maps status || true
assert_contains "$OUTPUT_FILE" 'stack tiene la fuente más nueva que el HTML'
touch "$DRAFT"
maps stack stack || fail "stack de un solo diagrama falló"
maps status || true
assert_contains "$OUTPUT_FILE" 'OK diagrama del stack al día'
if maps stack nada; then fail "una fuente inexistente debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'no existe la fuente docs/maps/src/nada.stack.html'

# Playwright: lo prefiere; si está pero no arranca (falta su Chromium), usa Chrome
PYTHONPATH="$TMP_DIR/pw-yes" maps stack || fail "stack con Playwright falló"
assert_contains "$STACK_LOG" 'render docs/maps/stack.html .stack-diagram/check/stack.png --selector .canvas --scale 2'
chrome_calls="$(wc -l <"$CHROME_LOG")"
PYTHONPATH="$TMP_DIR/pw-yes" FAKE_PLAYWRIGHT_BROKEN=1 maps stack || fail "si Playwright no arranca debía usarse Chrome"
assert_contains "$OUTPUT_FILE" 'Playwright no pudo arrancar'
[ "$(wc -l <"$CHROME_LOG")" -gt "$chrome_calls" ] || fail "no se usó Chrome tras fallar Playwright"

# Errores con mensaje claro
cp "$DRAFT" "$TMP_DIR/draft.bak"
printf '%s\n' '<img src="%%ICON_falta%%">' >>"$DRAFT"
fetches="$(grep -c '^fetch' "$STACK_LOG")"
if maps stack; then fail "un icono sin especificación debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'el borrador usa iconos que no están en docs/maps/src/stack.icons: falta'
[ "$(grep -c '^fetch' "$STACK_LOG")" = "$fetches" ] || fail "con un icono sin especificar no debía descargarse nada"
cp "$TMP_DIR/draft.bak" "$DRAFT"
printf '%s\n' '<img src="%%ICON_nextjs_dark%%">' >>"$DRAFT"
if maps stack; then fail "un token sin resolver debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'unresolved tokens: %%ICON_nextjs_dark%%'
cp "$TMP_DIR/draft.bak" "$DRAFT"
printf 'nextjs:next.js\nuser:generic/user\nnope\n' >"$ICONS"
printf '%s\n' '<img src="%%ICON_nope%%">' >>"$DRAFT"
if maps stack; then fail "un logotipo que no existe debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'FAIL nope'
assert_contains "$OUTPUT_FILE" 'name=URL del archivo oficial'
cp "$TMP_DIR/draft.bak" "$DRAFT"
printf 'nextjs:next.js\nuser:generic/robot\n' >"$ICONS"
if maps stack; then fail "un glifo genérico inexistente debía fallar"; fi
assert_contains "$OUTPUT_FILE" "no existe el icono genérico 'robot' (hay: user )"
printf 'next js\n' >"$ICONS"
if maps stack; then fail "un nombre de icono con espacios debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'nombre de icono inválido'
printf 'nextjs:next.js\nuser:generic/user\n' >"$ICONS"
printf '{"diagram_type":"architecture","meta":{"title":"x","output":"docs/maps/stack.html"}}\n' >"$APP/docs/maps/src/stack.architecture.json"
if maps stack; then fail "el mismo nombre que un diagrama de archify debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'ya lo genera docs/maps/src/stack.architecture.json'
mv "$APP/docs/maps/src/stack.architecture.json" "$TMP_DIR/"
maps stack || fail "stack falló tras corregir los errores"

# Las dependencias reales cambian
printf '{\n  "dependencies": { "express": "4.0.0", "hono": "4.0.0" }\n}\n' >"$APP/package.json"
maps status || true
assert_contains "$OUTPUT_FILE" 'las dependencias cambiaron desde stack'

maps doctor || fail "doctor falló"
assert_contains "$OUTPUT_FILE" 'OK stack-diagram en .claude/skills/stack-diagram'
assert_contains "$OUTPUT_FILE" "OK capturas del diagrama del stack: $FAKE_BIN/chrome (sin Playwright)"

# ── init.sh: muestra el estado de los mapas sin bloquear, y las skills siguen verificadas
touch -t 200001010000 "$APP/graphify-out/graph.json"
(cd "$APP" && PATH="$SAFE_PATH" bash ./init.sh) >"$OUTPUT_FILE" 2>&1 ||
  fail "init.sh no debe fallar por mapas desactualizados"
assert_contains "$OUTPUT_FILE" 'Mapas: grafo: '
assert_contains "$OUTPUT_FILE" 'Skills verificadas'

# Un cambio en la skill adoptada se detecta como cualquier otra de terceros
printf 'cambio\n' >>"$ARCHIFY_DIR/SKILL.md"
if (cd "$APP" && bash ./init.sh --harness-only) >"$OUTPUT_FILE" 2>&1; then
  fail "una skill adoptada modificada debe hacer fallar init.sh"
fi
assert_contains "$OUTPUT_FILE" 'archify: su contenido cambió'

# ── .gitignore: del grafo solo se versionan graph.json y GRAPH_REPORT.md
if command -v git >/dev/null 2>&1; then
  (cd "$APP" && git init -q) || fail "git init falló"
  for ignored in graphify-out/manifest.json graphify-out/.graphify_build.json \
    graphify-out/cache/x graphify-out/graph.html graphify-out/2026-12-10/graph.json \
    .archify/x docs/maps/arquitectura.finalize-summary.json docs/maps/arquitectura.finalize.json \
    docs/maps/arquitectura.delivery.json docs/maps/arquitectura.browser-check.json \
    .stack-diagram/icons/stack/nextjs.svg .stack-diagram/check/stack.png; do
    (cd "$APP" && git check-ignore -q "$ignored") || fail ".gitignore debía ignorar $ignored"
  done
  for kept in graphify-out/graph.json graphify-out/GRAPH_REPORT.md docs/maps/arquitectura.html \
    docs/maps/src/arquitectura.architecture.json docs/maps/maps-state.tsv \
    docs/maps/stack.html docs/maps/src/stack.stack.html docs/maps/src/stack.icons docs/maps/stack-state.tsv; do
    if (cd "$APP" && git check-ignore -q "$kept"); then fail ".gitignore no debía ignorar $kept"; fi
  done
  rm -rf "$APP/.git"
fi

# ── --upgrade no pisa el índice de diagramas del proyecto
cp "$APP/docs/maps/README.md" "$TMP_DIR/index.before"
bash "$ROOT_DIR/apply-template.sh" --upgrade "$APP" >"$OUTPUT_FILE" 2>&1 || fail "--upgrade falló"
cmp -s "$TMP_DIR/index.before" "$APP/docs/maps/README.md" || fail "--upgrade modificó docs/maps/README.md"

printf 'PASS: grafo (graphify), diagramas (archify), diagrama del stack (stack-diagram), índice, avisos y skills adoptadas verificados\n'
