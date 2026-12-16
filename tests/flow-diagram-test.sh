#!/usr/bin/env bash
# Diagramas de flujo: project-maps flow y check_flow.py (100 % en español), con
# una skill diagram-design falsa, sin red ni navegador real.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-flow-test.XXXXXX")"
OUTPUT_FILE="$TMP_DIR/output.log"
APP="$TMP_DIR/app"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  if [ -f "$OUTPUT_FILE" ]; then
    printf '%s\n' '--- salida ---' >&2
    cat "$OUTPUT_FILE" >&2
  fi
  exit 1
}
assert_contains() { grep -Fq -- "$2" "$1" || fail "$1 no contiene: $2"; }
refute_contains() { if grep -Fq -- "$2" "$1"; then fail "$1 no debía contener: $2"; fi; }

if ! command -v python3 >/dev/null 2>&1 || ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 9))'; then
  printf 'SKIP: flow-diagram-test necesita Python 3.9 o posterior\n'
  exit 0
fi

# ── check_flow.py: qué acepta y qué rechaza
CHECK="$ROOT_DIR/template/.claude/skills/docs-project-maps/check_flow.py"
# write_flow <archivo> <lang> <nombres-propios> <texto del nodo>
write_flow() {
  cat >"$1" <<HTML
<!DOCTYPE html>
<html lang="$2">
<head><meta charset="UTF-8">
<title>Cómo se reserva una cita</title>
<!-- nombres-propios: $3 -->
<style>.frame { content: "user login"; }</style>
</head>
<body><div class="frame"><div class="diagram-container">
<svg viewBox="0 0 1000 500" role="img"><text x="1" y="1">$4</text></svg>
</div></div></body>
</html>
HTML
}
accepts() {
  write_flow "$TMP_DIR/c.html" es "${2:-}" "$1"
  LC_ALL=C python3 -I "$CHECK" "$TMP_DIR/c.html" >"$OUTPUT_FILE" 2>&1 || fail "debía aceptar: $1"
}
rejects() {
  write_flow "$TMP_DIR/c.html" es "${3:-}" "$1"
  if LC_ALL=C python3 -I "$CHECK" "$TMP_DIR/c.html" >"$OUTPUT_FILE" 2>&1; then fail "debía rechazar: $1"; fi
  assert_contains "$OUTPUT_FILE" "$2"
}

accepts 'Elige servicio y hora'
accepts '¿Sigue libre?'
accepts 'SÍ'
accepts 'VALIDACIÓN, sesión y conexión'
accepts 'Has recibido el total. Complete el pago si hay un error de red'
accepts 'PostgreSQL guarda el PDF con un código QR'
accepts 'Env&iacute;o a domicilio'
accepts 'Date de alta para entrar' # imperativo de dar, no "date" en inglés
accepts 'Correo [opcional]'
accepts 'Si el pago falla, se avisa'
accepts '¿En qué local? ¿Para cuándo?'
accepts 'Si</text><text>no hay hora' # una frase partida en dos líneas
accepts 'Estrategia de marketing'
accepts 'Google Calendar recibe la cita' 'Google Calendar'
assert_contains "$OUTPUT_FILE" 'Nombres propios admitidos sin traducir: Google Calendar'
rejects 'User login' '"login" está en inglés: inicio de sesión'
rejects 'Guarda en la DATABASE' 'base de datos'
rejects 'Order shipping' '"shipping" parece inglés'
# shellcheck disable=SC1112 # el apóstrofo tipográfico es el caso que se prueba
rejects 'Don’t stop' 'está en inglés'
rejects 'VALIDACION' 'le falta la tilde: "validación"'
rejects 'Gestion de citas' '"Gestion" está en inglés o le falta la tilde'
rejects 'Nueva contrasena' '"contrasena" se escribe "contraseña"'
rejects 'SI' 'se escribe "sí", con tilde'
rejects 'SI, HAY HORA' 'se escribe "sí", con tilde'
rejects 'Si · Libre' 'se escribe "sí", con tilde'
rejects 'Si</text><text>No' 'se escribe "sí", con tilde'
rejects 'Reunion' 'le falta la tilde: "reunión"'
rejects 'Phone number' '"number" está en inglés'
rejects 'Click here' '"here" está en inglés'
rejects 'Hola <input type="submit" value="Submit order">' '"order" está en inglés'
rejects '¿Que hora prefieres?' '"Que" lleva tilde en una pregunta'
rejects '¿A que hora?' '"que" lleva tilde en una pregunta'
# Español correcto que parece un error: se admite declarándolo, y se enseña
rejects 'El negocio ultima el pedido' '"ultima" se escribe "última"'
printf '<html lang="es"><!-- palabras-admitidas: ultima --><svg><text>El negocio ultima el pedido</text></svg></html>\n' >"$TMP_DIR/c.html"
python3 -I "$CHECK" "$TMP_DIR/c.html" >"$OUTPUT_FILE" 2>&1 || fail "debía respetar palabras-admitidas"
assert_contains "$OUTPUT_FILE" 'Palabras admitidas tal cual: ultima'
rejects 'Hay sitio?' 'falta abrir con "¿"'
rejects '[Paso]' 'hueco de la plantilla sin rellenar: [Paso]'
# Admitir una marca no admite cada palabra suelta que contiene
rejects 'Tu calendar' '"calendar" está en inglés' 'Google Calendar'
# El texto para lectores de pantalla también cuenta
write_flow "$TMP_DIR/c.html" es '' 'Hola'
sed 's/role="img"/role="img" aria-label="Booking flow"/' "$TMP_DIR/c.html" >"$TMP_DIR/d.html"
if python3 -I "$CHECK" "$TMP_DIR/d.html" >"$OUTPUT_FILE" 2>&1; then fail "debía revisar aria-label"; fi
assert_contains "$OUTPUT_FILE" '"flow" está en inglés: flujo'
for lang in en ''; do
  write_flow "$TMP_DIR/c.html" "$lang" '' 'Hola'
  if python3 -I "$CHECK" "$TMP_DIR/c.html" >"$OUTPUT_FILE" 2>&1; then fail "debía exigir lang=\"es\" (era \"$lang\")"; fi
  assert_contains "$OUTPUT_FILE" '<html lang="es">'
done
write_flow "$TMP_DIR/c.html" es-MX '' 'Hola'
python3 -I "$CHECK" "$TMP_DIR/c.html" >"$OUTPUT_FILE" 2>&1 || fail "debía aceptar es-MX"

# ── Proyecto con la plantilla
mkdir -p "$APP"
printf '{\n  "dependencies": { "react": "19.0.0" }\n}\n' >"$APP/package.json"
bash "$ROOT_DIR/apply-template.sh" "$APP" app >/dev/null 2>&1
SRC="$APP/docs/maps/src/reservar-cita.flow.html"
OUT="$APP/docs/maps/reservar-cita.html"
SKILL="$APP/.claude/skills/diagram-design"
export FLOW_LOG="$TMP_DIR/flow.log" CHROME_LOG="$TMP_DIR/chrome.log"
: >"$FLOW_LOG"
: >"$CHROME_LOG"
# Playwright simulado con PYTHONPATH, para no depender de si la máquina lo tiene
mkdir -p "$TMP_DIR/pw-no/playwright" "$TMP_DIR/pw-yes/playwright"
printf 'raise ImportError("sin playwright")\n' >"$TMP_DIR/pw-no/playwright/__init__.py"
: >"$TMP_DIR/pw-yes/playwright/__init__.py"
: >"$TMP_DIR/pw-yes/playwright/sync_api.py"
export PYTHONPATH="$TMP_DIR/pw-no"
cat >"$TMP_DIR/chrome" <<'CHROME'
#!/bin/sh
for a in "$@"; do
  case "$a" in --screenshot=*) printf 'PNG' >"${a#--screenshot=}" ;; esac
done
printf '%s\n' "$*" >>"$CHROME_LOG"
CHROME
chmod +x "$TMP_DIR/chrome"
export ARCHIFY_CHROME="$TMP_DIR/chrome"

maps() { (cd "$APP" && bash scripts/project-maps "$@") >"$OUTPUT_FILE" 2>&1; }

# ── Con la diagram-design real, que viene con la plantilla
[ -f "$SKILL/LICENSE" ] || fail "diagram-design debía venir con la plantilla"
maps status || true
assert_contains "$OUTPUT_FILE" 'OK diagramas de flujo: se harán cuando haya una feature cerrada'
cp "$APP/.claude/skills/docs-project-maps/ejemplo-flujo.html" "$SRC"
maps flow || fail "el ejemplo en español debía pasar las comprobaciones reales de la skill"
assert_contains "$APP/docs/maps/README.md" '| Cómo se reserva una cita | flujo |'
# Un texto que no cabe en su caja lo detecta la skill real
sed 's/Guarda la cita</Guarda la cita del cliente en la agenda</' "$SRC" >"$TMP_DIR/largo.html"
cp "$TMP_DIR/largo.html" "$SRC"
if maps flow; then fail "un texto que no cabe en su caja no debía publicarse"; fi
assert_contains "$OUTPUT_FILE" 'no cumple las reglas de la skill'
rm "$SRC" "$OUT" "$APP/docs/maps/flow-state.tsv"
cp "$ROOT_DIR/template/docs/maps/README.md" "$APP/docs/maps/README.md"
(cd "$APP" && bash scripts/skills-lock verify) >"$OUTPUT_FILE" 2>&1 || fail "usar la skill no debía cambiar sus archivos"

# ── Con una falsa, para los casos de error
(cd "$APP" && bash scripts/skills-lock remove diagram-design) >/dev/null
maps status || true
assert_contains "$OUTPUT_FILE" 'OK diagramas de flujo no configurados'
if maps flow; then fail "flow sin la skill debe fallar"; fi
assert_contains "$OUTPUT_FILE" 'falta diagram-design'

mkdir -p "$SKILL/scripts"
printf -- '---\nname: diagram-design\ndescription: test\n---\n' >"$SKILL/SKILL.md"
cat >"$SKILL/scripts/self_check.py" <<'PY'
import sys
assert sys.argv[1] == "--offline" and len(sys.argv) == 3, sys.argv
if "fonts.googleapis.com" in open(sys.argv[2], encoding="utf-8").read():
    sys.exit("offline: file loads Google Fonts")
PY
cat >"$SKILL/scripts/verify_geometry.py" <<'PY'
import sys
if "data-torcida" in open(sys.argv[1], encoding="utf-8").read():
    sys.exit("diagonal segment")
PY
cat >"$SKILL/scripts/export_png.py" <<'PY'
import os, sys
if os.environ.get("FAKE_PLAYWRIGHT_BROKEN"):
    sys.exit("BrowserType.launch: run python3 -m playwright install chromium")
open(sys.argv[2], "wb").write(b"PNG")
open(os.environ["FLOW_LOG"], "a").write("export " + " ".join(sys.argv[1:]) + "\n")
PY

# Con una feature cerrada, pide el primer diagrama
cp "$APP/feature_list.json" "$TMP_DIR/features.bak"
printf '[{"id":1,"name":"reservas","status":"done"}]\n' >"$APP/feature_list.json"
maps status || true
assert_contains "$OUTPUT_FILE" 'ya hay features cerradas y ningún diagrama que explique cómo funciona'
cp "$TMP_DIR/features.bak" "$APP/feature_list.json"
if maps flow; then fail "flow sin fuentes debe fallar"; fi
assert_contains "$OUTPUT_FILE" 'no hay fuentes en docs/maps/src'

# La plantilla sin rellenar no se publica, ni entra en el índice
cp "$APP/.claude/skills/docs-project-maps/plantilla-flujo.html" "$SRC"
refute_contains "$SRC" 'fonts.googleapis.com'
if maps flow; then fail "la plantilla sin rellenar no debía publicarse"; fi
assert_contains "$OUTPUT_FILE" 'hueco de la plantilla sin rellenar: [Título del flujo]'
refute_contains "$OUTPUT_FILE" 'está en inglés'
[ ! -e "$OUT" ] || fail "se publicó un diagrama que no pasó las comprobaciones"
assert_contains "$APP/docs/maps/README.md" 'Todavía no hay diagramas'

# Un diagrama en español: HTML, captura, índice y estado
write_flow "$SRC" es 'Google Calendar' 'Google Calendar recibe la cita'
maps flow || fail "flow falló con un diagrama correcto"
cmp -s "$SRC" "$OUT" || fail "el HTML publicado debía ser la fuente comprobada"
assert_contains "$OUTPUT_FILE" '.flow-diagram/check/reservar-cita.png'
assert_contains "$OUTPUT_FILE" 'Nombres propios admitidos sin traducir: Google Calendar'
[ -s "$APP/.flow-diagram/check/reservar-cita.png" ] || fail "falta la captura"
assert_contains "$CHROME_LOG" '--window-size=1120,780'
assert_contains "$APP/.flow-diagram/check/reservar-cita.captura.html" 'overflow:visible!important'
assert_contains "$APP/docs/maps/README.md" '| Cómo se reserva una cita | flujo | [reservar-cita.html](reservar-cita.html) |'
[ "$(grep -c '^reservar-cita	' "$APP/docs/maps/flow-state.tsv")" = 1 ] || fail "no se guardó el estado"
maps status || true
assert_contains "$OUTPUT_FILE" 'OK diagramas de flujo al día'
maps flow reservar-cita || fail "flow de un solo diagrama falló"
[ "$(grep -c '^reservar-cita	' "$APP/docs/maps/flow-state.tsv")" = 1 ] || fail "el estado debía tener una línea por diagrama"
if maps flow nada; then fail "una fuente inexistente debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'no existe la fuente docs/maps/src/nada.flow.html'

# Todos los problemas a la vez, y lo ya publicado no se toca
cp "$OUT" "$TMP_DIR/publicado.html"
write_flow "$SRC" es '' 'User login'
printf '<p data-torcida="1"></p><link href="https://fonts.googleapis.com/css2?family=X">\n' >>"$SRC"
if maps flow; then fail "un diagrama en inglés no debía publicarse"; fi
assert_contains "$OUTPUT_FILE" 'no está 100 % en español'
assert_contains "$OUTPUT_FILE" '"login" está en inglés: inicio de sesión'
assert_contains "$OUTPUT_FILE" 'Google Fonts'
assert_contains "$OUTPUT_FILE" 'diagonal segment'
cmp -s "$TMP_DIR/publicado.html" "$OUT" || fail "un fallo no debía cambiar el HTML publicado"
write_flow "$SRC" es '' 'Elige servicio y hora'

# Sin navegador: se publica, pero avisa de que nadie lo ha mirado
ARCHIFY_CHROME="$TMP_DIR/no-existe" maps flow || fail "sin navegador debía publicarse igualmente"
assert_contains "$OUTPUT_FILE" 'SIN revisar a la vista'
# Un navegador que falla no es un éxito, ni cambia lo que ya estaba publicado
cp "$OUT" "$TMP_DIR/publicado.html"
write_flow "$SRC" es '' 'Elige servicio, día y hora'
printf '#!/bin/sh\nexit 1\n' >"$TMP_DIR/chrome-roto"
chmod +x "$TMP_DIR/chrome-roto"
if ARCHIFY_CHROME="$TMP_DIR/chrome-roto" maps flow; then fail "una captura fallida no debía darse por buena"; fi
assert_contains "$OUTPUT_FILE" 'no se pudo hacer la captura'
cmp -s "$TMP_DIR/publicado.html" "$OUT" || fail "se publicó un diagrama sin su captura"
touch -t 203001010000 "$SRC"
maps status || true
refute_contains "$OUTPUT_FILE" 'OK diagramas de flujo al día'
touch "$SRC"
# Playwright: lo prefiere; si no arranca, usa Chrome
PYTHONPATH="$TMP_DIR/pw-yes" maps flow || fail "flow con Playwright falló"
assert_contains "$FLOW_LOG" 'export docs/maps/src/reservar-cita.flow.html .flow-diagram/check/reservar-cita.png 2'
calls="$(wc -l <"$CHROME_LOG")"
PYTHONPATH="$TMP_DIR/pw-yes" FAKE_PLAYWRIGHT_BROKEN=1 maps flow || fail "si Playwright no arranca debía usarse Chrome"
[ "$(wc -l <"$CHROME_LOG")" -gt "$calls" ] || fail "no se usó Chrome tras fallar Playwright"

# Cuándo hay que revisarlo
printf '\nUsuarios nuevos\n' >>"$APP/docs/product.md"
maps status || true
assert_contains "$OUTPUT_FILE" 'docs/product.md cambió desde reservar-cita'
maps flow || fail "flow falló"
sed 's/^\(reservar-cita	[^	]*	\)[^	]*/\1999/' "$APP/docs/maps/flow-state.tsv" >"$TMP_DIR/state"
cp "$TMP_DIR/state" "$APP/docs/maps/flow-state.tsv"
touch -t 203001010000 "$SRC"
maps status || true
assert_contains "$OUTPUT_FILE" 'se cerraron features desde reservar-cita'
assert_contains "$OUTPUT_FILE" 'reservar-cita tiene la fuente más nueva que el HTML'
touch "$SRC"

# Dos fuentes no pueden generar el mismo HTML, en ninguno de los dos comandos
printf '{"diagram_type":"workflow","meta":{"title":"x"}}\n' >"$APP/docs/maps/src/reservar-cita.workflow.json"
if maps flow; then fail "el mismo nombre que un diagrama de archify debía fallar"; fi
assert_contains "$OUTPUT_FILE" 'ya lo genera docs/maps/src/reservar-cita.workflow.json'
if command -v node >/dev/null 2>&1; then
  cp "$OUT" "$TMP_DIR/publicado.html"
  printf 'import fs from "fs"; fs.writeFileSync(process.argv[5], "archify");\n' >"$TMP_DIR/archify.mjs"
  printf '{"meta":{"title":"x","output":"docs/maps/reservar-cita.html"}}\n' >"$APP/docs/maps/src/reservar-cita.workflow.json"
  if ARCHIFY_BIN="$TMP_DIR/archify.mjs" maps render; then fail "render no debía aceptar el nombre de un diagrama de flujo"; fi
  assert_contains "$OUTPUT_FILE" 'ya lo genera docs/maps/src/reservar-cita.flow.html'
  cmp -s "$TMP_DIR/publicado.html" "$OUT" || fail "render sobrescribió un diagrama de flujo publicado"
fi
rm "$APP/docs/maps/src/reservar-cita.workflow.json"
# Un nombre que solo empieza igual no choca
printf '{"meta":{"title":"x"}}\n' >"$APP/docs/maps/src/reservar-cita.v2.workflow.json"
maps flow || fail "reservar-cita.v2 no es el mismo nombre que reservar-cita"
rm "$APP/docs/maps/src/reservar-cita.v2.workflow.json"
# Los espacios en el nombre se explican, no se parten en dos archivos
cp "$SRC" "$APP/docs/maps/src/pagar pedido.flow.html"
if maps flow; then fail "una fuente con espacios debía rechazarse"; fi
assert_contains "$OUTPUT_FILE" "renombra 'docs/maps/src/pagar pedido.flow.html'"
maps status || true
assert_contains "$OUTPUT_FILE" 'no puede llevar espacios'
rm "$APP/docs/maps/src/pagar pedido.flow.html"
maps flow || fail "flow falló tras corregir los errores"
maps doctor || fail "doctor falló"
assert_contains "$OUTPUT_FILE" 'OK diagram-design en .claude/skills/diagram-design'

# ── Conexión con el resto del harness
for file in .gitignore .graphifyignore; do assert_contains "$APP/$file" '.flow-diagram/'; done
assert_contains "$APP/.oxfmtrc.json" '.flow-diagram/**'
assert_contains "$APP/scripts/format" '.flow-diagram/*'
assert_contains "$APP/.claude/settings.json" 'bash scripts/project-maps flow *'
if command -v git >/dev/null 2>&1; then
  (cd "$APP" && git init -q) || fail "git init falló"
  (cd "$APP" && git check-ignore -q .flow-diagram/check/reservar-cita.png) || fail ".gitignore debía ignorar las capturas"
  for kept in docs/maps/src/reservar-cita.flow.html docs/maps/reservar-cita.html docs/maps/flow-state.tsv; do
    if (cd "$APP" && git check-ignore -q "$kept"); then fail ".gitignore no debía ignorar $kept"; fi
  done
fi

printf 'PASS: diagramas de flujo (español, sin red, geometría, captura, índice, avisos) verificados\n'
