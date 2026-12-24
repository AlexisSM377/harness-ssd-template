#!/usr/bin/env bash
# apply-template.sh — instala o actualiza el harness SDD en un proyecto
#
# Instalar:    ./apply-template.sh [--preguntar] <dir-proyecto-destino> <nombre-proyecto> [stack]
# Actualizar:  ./apply-template.sh --upgrade [--dry-run] [--repair-modules] [--repair-gitignore] [--strict] <dir-proyecto-destino>
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE_DIR="$SCRIPT_DIR/template"
MANIFEST_REL=".claude/harness-manifest.tsv"
TAB="$(printf '\t')"

usage() {
  echo "Uso: $0 [--preguntar] <dir-proyecto-destino> <nombre-proyecto> [stack]"
  echo "     $0 --upgrade [--dry-run] [--repair-modules] [--repair-gitignore] [--strict] <dir-proyecto-destino>"
  echo ""
  echo "  <dir-proyecto-destino>  Debe existir ya (este script no lo crea)."
  echo "  <nombre-proyecto>       Sustituye {{PROJECT_NAME}} en los archivos copiados."
  echo "  [stack]                 Sustituye {{STACK}}. Si se omite, se detecta de los"
  echo "                          manifiestos del destino (package.json, pyproject.toml,"
  echo "                          go.mod...) y, si no hay ninguno, queda \"por definir\"."
  echo ""
  echo "  --upgrade   Actualiza un proyecto que ya tiene el harness. Los archivos del"
  echo "              harness que no modificaste se actualizan; en los que modificaste"
  echo "              se unen tus cambios con los nuevos si no chocan (y están en un commit,"
  echo "              para que puedas volver atrás). Si chocan, el tuyo no se toca y la"
  echo "              versión nueva queda al lado como <archivo>.harness-new."
  echo "              Nunca toca specs, estado ni configuración del proyecto."
  echo "  --dry-run   Con --upgrade: muestra el plan sin cambiar nada."
  echo "  --strict    Con --upgrade: falla si quedan módulos ausentes o excluidos de Git."
  echo "  --repair-gitignore Con --upgrade: retira el bloque antiguo que oculta código en lib/."
  echo "  --repair-modules Con --upgrade: recupera módulos ausentes sin historial en Git."
  echo "  --preguntar Al instalar: pregunta el perfil, las rutas críticas y los controles"
  echo "              obligatorios y los deja en init.config.sh (Enter deja cada uno vacío)."
  exit 1
}

# ── Argumentos ───────────────────────────────
upgrade=false
strict=false
repair_modules=false
repair_gitignore=false
dry_run=false
ask=false
positional=()
for arg in "$@"; do
  case "$arg" in
    --upgrade) upgrade=true ;;
    --strict) strict=true ;;
    --repair-modules) repair_modules=true ;;
    --repair-gitignore) repair_gitignore=true ;;
    --dry-run) dry_run=true ;;
    --preguntar) ask=true ;;
    -h|--help) usage ;;
    -*) echo "Opción desconocida: $arg" >&2; usage ;;
    *) positional+=("$arg") ;;
  esac
done

if [ "$upgrade" = true ]; then
  [ "${#positional[@]}" -eq 1 ] || usage
  [ "$ask" = false ] || { echo "--preguntar solo se usa al instalar" >&2; usage; }
else
  [ "$strict" = false ] || { echo "--strict requiere --upgrade" >&2; usage; }
  [ "$repair_gitignore" = false ] || { echo "--repair-gitignore requiere --upgrade" >&2; usage; }
  [ "$repair_modules" = false ] || { echo "--repair-modules requiere --upgrade" >&2; usage; }
  [ "$dry_run" = false ] || { echo "--dry-run solo se usa con --upgrade" >&2; usage; }
  [ "${#positional[@]}" -ge 2 ] && [ "${#positional[@]}" -le 3 ] || usage
fi

DEST_DIR="${positional[0]}"
[ -d "$DEST_DIR" ] || { echo "Error: el directorio destino '$DEST_DIR' no existe. Créalo primero." >&2; usage; }
[ -d "$TEMPLATE_DIR" ] || { echo "Error: no se encontró template/ junto a este script." >&2; exit 1; }
DEST_DIR="$(cd "$DEST_DIR" && pwd)"
MANIFEST="$DEST_DIR/$MANIFEST_REL"

# ── Utilidades ───────────────────────────────
sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

# "hash  ./ruta" de cada archivo de la plantilla, con pocos procesos.
template_hashes() {
  (
    cd "$TEMPLATE_DIR"
    if command -v sha256sum >/dev/null 2>&1; then
      find . -type f -print0 | xargs -0 sha256sum
    else
      find . -type f -print0 | xargs -0 shasum -a 256
    fi
  )
}

sed_escape() { printf '%s' "$1" | sed -e 's/[\/&]/\\&/g'; }

# Renderiza un archivo de la plantilla con los placeholders sustituidos.
# Sin "sed -i": funciona igual con GNU sed y BSD sed.
render() {
  sed "s/{{PROJECT_NAME}}/${PROJECT_NAME_ESC}/g; s/{{STACK}}/${STACK_ESC}/g" "$1" >"$2"
}

# Archivos internos de una skill (assets/, references/, scripts/…): pueden ser
# cientos, así que no se anuncian uno a uno.
say_file() {
  case "$2" in .claude/skills/*/*/*) ;; *) echo "$1: $2 $3" ;; esac
}

manifest_value() {
  [ -f "$MANIFEST" ] || return 0
  sed -n "s/^# $1: //p" "$MANIFEST" | head -n 1
}

manifest_hash() {
  [ -f "$MANIFEST" ] || return 0
  awk -F '\t' -v p="$1" '$1 == p {print $2}' "$MANIFEST"
}

template_revision() {
  local rev
  rev="$(git -C "$SCRIPT_DIR" rev-parse HEAD 2>/dev/null || true)"
  [ -n "$rev" ] || { echo "desconocida"; return; }
  if [ -n "$(git -C "$SCRIPT_DIR" status --porcelain -- template 2>/dev/null)" ]; then
    rev="${rev}+cambios-locales"
  fi
  echo "$rev"
}

# ── Fusión de archivos que cambiaron los dos (--upgrade) ─────────

# Versiones anteriores de un archivo de la plantilla, según su historial de git:
# una por archivo en $WORK_DIR/old, de la más nueva a la más vieja y ya con los
# placeholders sustituidos. Sin historial (zip, clon superficial) no deja nada.
old_versions() { # ruta
  local rev n=0
  rm -rf "$WORK_DIR/old"
  mkdir -p "$WORK_DIR/old"
  git -C "$TEMPLATE_DIR" log --format=%H -- "./$1" 2>/dev/null >"$WORK_DIR/revs" || return 0
  while IFS= read -r rev; do
    git -C "$TEMPLATE_DIR" show "$rev:./$1" >"$WORK_DIR/old.raw" 2>/dev/null || continue
    n=$((n + 1))
    render "$WORK_DIR/old.raw" "$WORK_DIR/old/$(printf '%04d' "$n")"
  done <"$WORK_DIR/revs"
}

# Texto con el que se comparan dos versiones: un JSON, sin depender de su formato
comparable() { # archivo ruta
  case "$2" in
    *.json)
      if command -v node >/dev/null 2>&1; then
        node -e 'process.stdout.write(JSON.stringify(JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")), null, 1) + "\n")' "$1"
      else
        python3 -I -c 'import json, sys; print(json.dumps(json.load(open(sys.argv[1], encoding="utf-8")), indent=1))' "$1"
      fi 2>/dev/null | sed 's/,$//' ;;
    *) cat "$1" ;;
  esac
}

# Deja en BASE_FILE la versión de la plantilla de la que salió tu archivo:
# la del manifiesto si se conoce o, si no, la que mejor encaja.
# BASE_SAME=true si tu archivo es exactamente una versión anterior.
# Sin manifiesto, una línea de la plantilla que te falta pesa más que una que
# te sobra: tomar una versión demasiado nueva haría pasar sus novedades por
# cosas que tú quitaste, y se perderían sin avisar. Si a tu archivo le falta
# más de la cuarta parte, no salió de ella (era tuyo de antes): sin base.
find_base() { # ruta hash-actual hash-del-manifiesto
  local file hash lacks score best=""
  BASE_FILE="" BASE_SAME=false
  old_versions "$1"
  for file in "$WORK_DIR"/old/*; do
    [ -f "$file" ] || continue
    hash="$(sha256_file "$file")"
    if [ "$hash" = "$2" ]; then BASE_FILE="$file" BASE_SAME=true; return 0; fi
    if [ -n "$3" ] && [ "$hash" = "$3" ]; then BASE_FILE="$file"; fi
  done
  [ -z "$BASE_FILE" ] || return 0
  comparable "$DEST_DIR/$1" "$1" >"$WORK_DIR/mine.cmp"
  for file in "$WORK_DIR"/old/*; do
    [ -f "$file" ] || continue
    comparable "$file" "$1" >"$WORK_DIR/old.cmp"
    # Formato unificado y sin su cabecera: es el único que da el diff de BusyBox
    diff -u "$WORK_DIR/old.cmp" "$WORK_DIR/mine.cmp" 2>/dev/null | sed '1,2d' >"$WORK_DIR/old.diff" || true
    lacks="$(grep -c '^-' "$WORK_DIR/old.diff" || true)"
    [ $((lacks * 4)) -le "$(wc -l <"$WORK_DIR/old.cmp")" ] || continue
    score=$((lacks * 3 + $(grep -c '^+' "$WORK_DIR/old.diff" || true)))
    if [ -z "$best" ] || [ "$score" -le "$best" ]; then best="$score" BASE_FILE="$file"; fi
  done
}

# ¿Se puede volver atrás con git si la fusión no gusta?
recoverable() { # ruta
  git -C "$DEST_DIR" ls-files --error-unmatch -- "$1" >/dev/null 2>&1 &&
    git -C "$DEST_DIR" diff --quiet HEAD -- "$1" 2>/dev/null
}

# Fusiona tres versiones de un JSON: conserva lo que añadiste o quitaste y suma
# lo que la plantilla añadió o quitó. Falla si los dos cambiasteis el mismo valor.
merge_json() { # base tuyo nuevo
  if command -v node >/dev/null 2>&1; then
    node -e '
      const fs = require("fs");
      const [base, mine, next] = process.argv.slice(1).map(f => JSON.parse(fs.readFileSync(f, "utf8")));
      const eq = (a, b) => JSON.stringify(a) === JSON.stringify(b);
      const has = (list, x) => list.some(y => eq(x, y));
      const obj = v => v !== null && typeof v === "object" && !Array.isArray(v);
      const own = (o, k) => Object.prototype.hasOwnProperty.call(o, k);
      function merge(b, m, n) {
        if (eq(m, n) || eq(b, n)) return m;
        if (eq(b, m)) return n;
        if (obj(m) && obj(n)) {
          const was = obj(b) ? b : {}, out = {};
          for (const k of Object.keys(m)) {
            if (own(n, k)) out[k] = merge(was[k], m[k], n[k]);
            else if (!own(was, k) || !eq(was[k], m[k])) out[k] = m[k];
          }
          for (const k of Object.keys(n)) if (!own(m, k) && !own(was, k)) out[k] = n[k];
          return out;
        }
        if (Array.isArray(m) && Array.isArray(n)) {
          const was = Array.isArray(b) ? b : [];
          return m.filter(x => !has(was, x) || has(n, x)).concat(n.filter(x => !has(m, x) && !has(was, x)));
        }
        process.exit(1);
      }
      process.stdout.write(JSON.stringify(merge(base, mine, next), null, 2) + "\n");' "$1" "$2" "$3"
  else
    python3 -I -c '
import json, sys
base, mine, new = (json.load(open(f, encoding="utf-8")) for f in sys.argv[1:4])
def merge(b, m, n):
    if m == n or b == n:
        return m
    if b == m:
        return n
    if isinstance(m, dict) and isinstance(n, dict):
        was, out = b if isinstance(b, dict) else {}, {}
        for k in m:
            if k in n:
                out[k] = merge(was.get(k), m[k], n[k])
            elif k not in was or was[k] != m[k]:
                out[k] = m[k]
        for k in n:
            if k not in m and k not in was:
                out[k] = n[k]
        return out
    if isinstance(m, list) and isinstance(n, list):
        was = b if isinstance(b, list) else []
        return [x for x in m if x not in was or x in n] + [x for x in n if x not in m and x not in was]
    sys.exit(1)
text = json.dumps(merge(base, mine, new), indent=2, ensure_ascii=False) + "\n"
sys.stdout.buffer.write(text.encode("utf-8"))' "$1" "$2" "$3"
  fi
}

# Intenta unir tus cambios con los de la plantilla en $WORK_DIR/merged.
# Solo vale si sale limpio: con un choque, decide el humano. Si el choque es de
# texto, deja en CLASHES cuántas partes son y en merged el resto ya unido.
merge_changes() { # ruta versión-nueva
  local rel="$1" new="$2" mine="$DEST_DIR/$1" out="$WORK_DIR/merged" skill
  CLASHES=0
  skill="${rel#.claude/skills/}"
  # Una skill de terceros vale por su huella: no se mezcla
  if [ "$skill" != "$rel" ] && [ "${skill#*/}" != "$skill" ] && locked_in_template "${skill%%/*}"; then return 1; fi
  case "$rel" in
    .gitignore|.gitattributes|.graphifyignore)
      # Listas: se quedan tus líneas y se suman las que faltan. Añadir al final no pierde nada
      if [ -z "$BASE_FILE" ]; then
        {
          cat "$mine"
          [ -z "$(tail -c 1 "$mine")" ] || echo
          printf '\n# Harness SDD\n'
          # Las excepciones (!x) van siempre otra vez: en .gitignore gana la última
          grep -v '^[[:space:]]*#' "$new" | grep . | awk '
            NR == FNR { mine[$0] = 1; next }
            !mine[$0] || /^!/
          ' "$mine" - || true
        } >"$out"
        return 0
      fi
      recoverable "$rel" && git merge-file -p --union "$mine" "$BASE_FILE" "$new" >"$out" 2>/dev/null
      return ;;
  esac
  [ -n "$BASE_FILE" ] && recoverable "$rel" || return 1
  case "$rel" in
    *.json) merge_json "$BASE_FILE" "$mine" "$new" >"$out" 2>/dev/null ;;
    *)
      git merge-file -p --diff3 -L "tu versión" -L "plantilla anterior" -L "plantilla nueva" \
        "$mine" "$BASE_FILE" "$new" >"$out" 2>/dev/null || {
        CLASHES="$(grep -c '^<<<<<<< tu versión' "$out" || true)"
        return 1
      }
      case "$rel" in
        init.sh|scripts/*|.claude/hooks/*) bash -n "$out" 2>/dev/null ;;
      esac ;;
  esac
}

make_executable() {
  case "$1" in
    init.sh|scripts/*|.claude/hooks/*) chmod +x "$DEST_DIR/$1" ;;
  esac
}

# Archivos con contenido del proyecto: --upgrade solo los crea si faltan.
is_project_owned() {
  case "$1" in
    feature_list.json|STATUS.md|init.config.sh|progress/*) return 0 ;;
    docs/conventions.md|docs/architecture.md|docs/security.md|docs/stack.md) return 0 ;;
    docs/product.md|docs/visual-direction.md) return 0 ;; # producto y dirección visual del proyecto
    docs/maps/*) return 0 ;; # índice y diagramas generados por el proyecto
    .editorconfig|.oxfmtrc.json) return 0 ;; # formato: cada proyecto lo ajusta
    .claude/skills/skills.lock) return 0 ;; # se fusiona aparte
    *) return 1 ;;
  esac
}

# Inspección orientativa antes de crear el diario. Nunca ejecutar el código
# de un proyecto al simular una actualización ni mostrar sus comandos.
check_report_config() {
  local config="$DEST_DIR/init.config.sh"
  [ -f "$config" ] && [ ! -L "$config" ] || return 0
  awk '
    /^[[:space:]]*(export[[:space:]]+)?(HARNESS_PROFILE|REQUIRED_CHECKS|CRITICAL_PATHS|TEST_CMD|TEST_REPORT_FORMAT)=/ {
      sub(/^[[:space:]]*(export[[:space:]]+)?/, "")
      name=substr($0,1,index($0,"=")-1)
      sub(/^[^=]*=/, "")
      sub(/[[:space:]]+#.*/, "")
      gsub(/["\047\r]/, "")
      sub(/[[:space:]]+$/, "")
      value[name]=$0
    }
    END {
      cmd=value["TEST_CMD"]; format=value["TEST_REPORT_FORMAT"]
      required=(value["HARNESS_PROFILE"] ~ /^(eco|lite|standard|full)$/ ||
        value["REQUIRED_CHECKS"] ~ /(^|[[:space:]])test([[:space:]]|$)/)
      if (!required && value["CRITICAL_PATHS"]=="" && cmd=="") exit
      if (cmd=="") msg="TEST_CMD está vacío"
      else if (cmd ~ /HARNESS_TEST_COUNT_FILE/ && cmd !~ /HARNESS_TEST_REPORT/)
        msg="TEST_CMD usa el contador antiguo HARNESS_TEST_COUNT_FILE"
      else if (format!="" && format !~ /^(tap|jest|junit|trx|go-json)$/)
        msg="revisa TEST_REPORT_FORMAT (tap, jest, junit, trx o go-json)"
      else if (cmd ~ /^bash (\.\/)?scripts\/test-cargo-vitest ([^ ]+ [^ ]+|cargo test --locked --manifest-path [^ ]+ -- pnpm --dir [^ ]+ test)$/) {
        if (format!="junit") msg="test-cargo-vitest requiere TEST_REPORT_FORMAT=junit"
      } else if (cmd !~ /HARNESS_TEST_REPORT/) {
        msg="no se detecta HARNESS_TEST_REPORT en TEST_CMD"
        if (cmd ~ /cargo test/ && cmd ~ /(vitest|pnpm .*test)/)
          msg=msg ". Si usas Vitest, revisa scripts/test-cargo-vitest y TEST_REPORT_FORMAT=junit"
      }
      if (msg!="") {
        print "AVISO de pruebas: " msg "."
        print "  Si test es obligatorio, comprueba que el adaptador genere un informe compatible (ver docs/verification.md)."
        print "  Revisión estática. Verifica el proyecto de confianza con bash scripts/harness check --fresh."
      }
    }
  ' "$config"
}
if [ "$upgrade" = true ]; then check_report_config; fi

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/apply-template.XXXXXX")"
# Solo --upgrade escribe un diario. Se prepara cada reemplazo al lado
# del destino y se publica con rename después de guardar su versión anterior.
TX=""
tx_count=0
safe_path() {
  local part="$1"
  case "/$part/" in *'/../'*|*'/./'*|*'//'*|*'/.git/'*|*'/.harness-upgrade/'*|*$'\n'*|*$'\t'*) return 1 ;; esac
  while :; do
    [ ! -L "$DEST_DIR/$part" ] || return 1
    case "$part" in */*) part="${part%/*}" ;; *) return 0 ;; esac
  done
}

write_file() {
  local src="$1" dst="$2" name="${2#"$DEST_DIR"/}" slot temp old=- new=-
  if [ "$upgrade" = false ]; then cp "$src" "$dst"; return; fi
  safe_path "$name" || { echo "Ruta no segura: $name" >&2; return 1; }
  tx_count=$((tx_count + 1))
  slot="$TX/$tx_count"
  if [ -e "$dst" ]; then
    [ -f "$dst" ] || { echo "Destino inesperado: $name" >&2; return 1; }
    cp -p "$dst" "$slot.before"
    old="$(sha256_file "$slot.before")"
  fi
  if [ "$src" != - ]; then
    temp="$(mktemp "$TX/stage.XXXXXX")"
    if [ -f "$slot.before" ]; then
      cp -p "$slot.before" "$temp"
      cat "$src" >"$temp"
    else
      # Las ACL de la plantilla pueden ser incompatibles con el destino.
      # Mantén el propietario local y respeta la umask al habilitar lectura.
      cat "$src" >"$temp"
      chmod +r "$temp"
      [ ! -x "$src" ] || chmod +x "$temp"
    fi
    new="$(sha256_file "$temp")"
    case "$name" in
      init.sh|scripts/*|.claude/hooks/*|.githooks/*)
        bash -n "$temp" || { echo "Sintaxis inválida en $name" >&2; return 1; } ;;
    esac
  fi
  printf '%s\t%s\t%s\n' "$old" "$new" "$name" >"$slot.tmp"
  mv "$slot.tmp" "$slot.entry"
  if [ "$old" = - ]; then
    [ ! -e "$dst" ] && [ ! -L "$dst" ] || return 1
  else
    cmp -s "$dst" "$slot.before" || { echo "Cambio concurrente en $name" >&2; return 1; }
  fi
  if [ "$src" = - ]; then rm -f "$dst"; else mv -f "$temp" "$dst"; fi
}

restore_upgrade() {
  local slot old new name dst current failed=0
  while [ "$tx_count" -gt 0 ]; do
    slot="$TX/$tx_count"
    tx_count=$((tx_count - 1))
    [ -f "$slot.entry" ] || continue
    IFS="$TAB" read -r old new name <"$slot.entry" || return 1
    safe_path "$name" || return 1
    dst="$DEST_DIR/$name"
    current=-
    if [ -e "$dst" ]; then
      [ -f "$dst" ] || return 1
      current="$(sha256_file "$dst")" || return 1
    fi
    if [ "$current" != "$new" ]; then
      if [ "$current" != "$old" ]; then
        echo "Se conserva la edición posterior de $name" >&2
        failed=1
      fi
      continue
    fi
    if [ "$old" = - ]; then
      rm -f "$dst" || return 1
    else
      [ "$(sha256_file "$slot.before")" = "$old" ] || return 1
      cp -p "$slot.before" "$slot.restore" && mv -f "$slot.restore" "$dst" || return 1
    fi
  done
  return "$failed"
}

finish_install() {
  local rc=$? keep=0
  trap - EXIT
  trap '' INT TERM HUP
  if [ -n "$TX" ]; then
    if [ "$rc" -ne 0 ]; then
      if restore_upgrade; then echo "Actualización revertida" >&2
      else keep=1; echo "Reversión incompleta. Revisa las copias privadas en $TX" >&2; fi
    fi
    if [ "$keep" = 0 ]; then
      rm -f "$TX"/.gitignore "$TX"/[0-9]*.before "$TX"/[0-9]*.entry "$TX"/[0-9]*.tmp "$TX"/stage.??????
      rmdir "$TX" || echo "Se conservan archivos adicionales en $TX" >&2
    fi
  fi
  rm -rf "$WORK_DIR"
  exit "$rc"
}
trap finish_install EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP
if [ "$upgrade" = true ] && [ "$dry_run" = false ]; then
  mkdir -m 700 "$DEST_DIR/.harness-upgrade" 2>/dev/null ||
    { echo "No se pudo reservar $DEST_DIR/.harness-upgrade. Revisa si hay otra actualización o una reversión pendiente" >&2; exit 1; }
  TX="$DEST_DIR/.harness-upgrade"
  printf '*\n' >"$TX/.gitignore"
fi
NEW_MANIFEST="$WORK_DIR/manifest"
: >"$NEW_MANIFEST"
record() { printf '%s\t%s\n' "$1" "$2" >>"$NEW_MANIFEST"; }

# ── Nombre y stack ───────────────────────────
if [ "$upgrade" = true ]; then
  PROJECT_NAME="$(manifest_value project)"
  STACK="$(manifest_value stack)"
  if [ -z "$PROJECT_NAME" ] && [ -f "$DEST_DIR/init.config.sh" ]; then
    PROJECT_NAME="$(sed -n 's/^PROJECT_NAME="\(.*\)"$/\1/p' "$DEST_DIR/init.config.sh" | head -n 1)"
  fi
  if [ -z "$STACK" ] && [ -f "$DEST_DIR/AGENTS.md" ]; then
    STACK="$(sed -n 's/.*(stack: `\(.*\)`).*/\1/p' "$DEST_DIR/AGENTS.md" | head -n 1)"
  fi
  [ -n "$PROJECT_NAME" ] || { echo "Error: no se pudo leer el nombre del proyecto (ni manifiesto ni init.config.sh). ¿Tiene el harness instalado?" >&2; exit 1; }
  STACK="${STACK:-por definir}"
  DETECTED_STACK=""
else
  PROJECT_NAME="${positional[1]}"
  STACK="${positional[2]:-}"
  # Stack detectado en el destino (antes de copiar, para no contar el propio harness)
  DETECTED_STACK=$(bash "$TEMPLATE_DIR/scripts/detect-stack" --summary "$DEST_DIR" 2>/dev/null || true)
  if [ -z "$STACK" ]; then
    STACK="${DETECTED_STACK:-por definir}"
  fi
fi

PROJECT_NAME_ESC="$(sed_escape "$PROJECT_NAME")"
STACK_ESC="$(sed_escape "$STACK")"

if [ "$upgrade" = true ]; then
  echo "Actualizando harness SDD en: $DEST_DIR"
  [ "$dry_run" = false ] || echo "  (simulación: no se cambia nada)"
else
  echo "Instalando harness SDD en: $DEST_DIR"
fi
echo "  Proyecto: $PROJECT_NAME"
echo "  Stack:    $STACK"
if [ -n "$DETECTED_STACK" ] && [ "$DETECTED_STACK" != "$STACK" ]; then
  echo "  Detectado en los manifiestos: $DETECTED_STACK"
fi
echo ""

locked_in_template() { # nombre de una skill de terceros incluida en la plantilla
  awk -F '\t' -v n="$1" '$1 == n && $5 != "-" && $5 != "" { found = 1 } END { exit !found }' \
    "$TEMPLATE_DIR/.claude/skills/skills.lock"
}

# Un manifiesto puede llegar a un clon sin sus módulos. El índice y la
# historia de la rama tienen prioridad, incluso con --repair-modules.
recover_ignored_module() {
  local history rule tracked
  case "$1" in lib/harness/*.py) ;; *) return 1 ;; esac
  [ "$(git -C "$DEST_DIR" rev-parse --is-shallow-repository 2>/dev/null)" = false ] || return 1
  tracked="$(git -C "$DEST_DIR" ls-files -- "$1")" || return 1
  [ -z "$tracked" ] || return 1
  history="$(git -C "$DEST_DIR" log -1 --format=%H -- "$1" 2>/dev/null)" || return 1
  [ -z "$history" ] || return 1
  if [ "$repair_modules" = true ]; then return 0; fi
  # Compatibilidad con F03 solo cuando la exclusión sigue en el proyecto.
  if git -C "$DEST_DIR" check-ignore -q -- "$1" &&
     rule="$(git -C "$DEST_DIR" check-ignore -v -- "$1")" &&
     [[ "$rule" == .gitignore:* ]] && [ "$(manifest_hash "$1")" != - ]; then
    return 0
  fi
  echo "$1 no tiene historial en esta rama. Revisa la reparación con --upgrade --repair-modules --dry-run."
  return 1
}

ignore_repo=(git -C "$DEST_DIR")
# En la simulación con --repair-gitignore, la vista de reglas omite el bloque antiguo.
legacy_planned=false
# Contenido que la actualización escribiría en .gitignore y rutas que dejaría
# idénticas a la plantilla. Solo se rellenan en la simulación.
PLANNED_IGNORE="$WORK_DIR/planned.gitignore"
PLANNED_PATHS="$WORK_DIR/planned"
: >"$PLANNED_PATHS"

# Clasifica el bloque antiguo «solo los módulos distribuidos» de <archivo>.
# 0: bloque completo de f4c60ac/8dafd71 (!/lib/, /lib/*, …), retirado en <salida>.
# 3: bloque que solo abre lib/harness/ después de una regla /lib/* del proyecto.
# 2: bloque modificado, repetido o con /lib/* detrás del encabezado.
legacy_block() { # archivo salida
  python3 -I - "$1" "$2" <<'PYIGNORE'
from pathlib import Path
import sys

data = Path(sys.argv[1]).read_bytes()
header = b'# Harness SDD: solo los m\xc3\xb3dulos distribuidos'
names = 'artifacts limits providers reports routing statements subscriptions unittest_tap'.split()
full = [b'!/lib/', b'/lib/*', b'!/lib/harness/', b'/lib/harness/*']
lines = data.splitlines(keepends=True)
plain = [line.rstrip(b'\r\n') for line in lines]


def block_end(i, prefix):
    # f4c60ac distribuía ocho módulos. En 8dafd71 el mismo encabezado
    # también se usaba para diez módulos con una exclusión del proyecto.
    for modules in (names, sorted(names + ['dashboard', 'supervisor'])):
        expected = [header] + prefix + [f'!/lib/harness/{name}.py'.encode() for name in modules]
        end = i + len(expected)
        if plain[i:end] == expected and (end == len(plain) or not plain[end]):
            return end
    sys.exit(2)


starts = [i for i, line in enumerate(plain) if line == header and
          (plain[i+1:i+2] == [b'!/lib/'] or b'/lib/*' in plain[i+1:i+5])]
if len(starts) == 1:
    i = starts[0]
    end = block_end(i, full)
    Path(sys.argv[2]).write_bytes(b''.join(lines[:i] + lines[end:]))
    sys.exit(0)
if starts:
    sys.exit(2)
# Si el proyecto ya tenía /lib/*, el instalador solo abría lib/harness/. Esa
# variante no oculta nada nuevo mientras la regla quede delante del encabezado.
opens = [i for i, line in enumerate(plain) if line == header and plain[i+1:i+2] == [full[2]]]
if len(opens) != 1 or any(line == full[1] for line in plain[opens[0]:]):
    sys.exit(2)
block_end(opens[0], full[2:])
sys.exit(3)
PYIGNORE
}

# Vista de reglas para la simulación: el .gitignore resultante en un directorio
# temporal, evaluado con el índice y las exclusiones privadas reales.
rule_view() { # .gitignore resultante
  local view="$WORK_DIR/view" gitdir sub top prefix project parent
  gitdir="$(git -C "$DEST_DIR" rev-parse --absolute-git-dir 2>/dev/null)" || return 0
  top="$(git -C "$DEST_DIR" rev-parse --show-toplevel)" || return 1
  prefix="$(git -C "$DEST_DIR" rev-parse --show-prefix)" || return 1
  rm -rf "$view"
  project="$view/${prefix%/}"
  mkdir -p "$project/lib/harness"
  # El índice y las exclusiones privadas se refieren a la raíz de Git.
  # Copiar también las reglas heredadas, sin seguir enlaces simbólicos.
  parent="${prefix%/}"
  while [ -n "$parent" ]; do
    case "$parent" in */*) parent="${parent%/*}" ;; *) parent="" ;; esac
    if [ -f "$top/$parent/.gitignore" ] && [ ! -L "$top/$parent/.gitignore" ]; then
      cp "$top/$parent/.gitignore" "$view/$parent/.gitignore" || return 1
    fi
  done
  for sub in lib lib/harness scripts; do
    if [ -f "$DEST_DIR/$sub/.gitignore" ]; then
      safe_path "$sub/.gitignore" || return 1
      mkdir -p "$project/$sub"
      cp "$DEST_DIR/$sub/.gitignore" "$project/$sub/.gitignore"
    fi
  done
  cp "$1" "$project/.gitignore"
  ignore_repo=(git -C "$project" --git-dir="$gitdir" --work-tree="$view")
}

# Simulación: recordar lo que la actualización escribiría en <ruta>.
plan_write() { # contenido ruta
  case "$2" in
    .gitignore) cp "$1" "$PLANNED_IGNORE" ;;
    lib/harness/*.py) cp "$1" "$WORK_DIR/planned-${2##*/}" ;;
  esac
  if cmp -s "$1" "$TEMPLATE_DIR/$2"; then printf '%s\n' "$2" >>"$PLANNED_PATHS"; fi
}

# .gitignore que quedaría antes de añadir excepciones: el previsto por la
# plantilla y, con --repair-gitignore, sin el bloque antiguo.
preview_ignore() { # salida
  local base="$DEST_DIR/.gitignore" rc=0
  [ ! -f "$PLANNED_IGNORE" ] || base="$PLANNED_IGNORE"
  if [ "$base" = "$DEST_DIR/.gitignore" ]; then
    # Sin archivo seguro, la actualización tampoco lo modificaría.
    [ -f "$base" ] && safe_path .gitignore || return 0
  fi
  if [ "$legacy_planned" = true ]; then
    legacy_block "$base" "$1" || rc=$?
    # La fusión con la plantilla no debería alterar el bloque. Si lo hace, vale
    # la reparación calculada sobre el archivo original.
    [ "$rc" = 0 ] || cp "$WORK_DIR/legacy/.gitignore" "$1"
  else
    cp "$base" "$1"
  fi
  rule_view "$1"
}

# f4c60ac podía convertir una exclusión personal en una regla compartida.
# Examinar los bytes exactos y probar el resultado sin exclusiones personales.
legacy_ignore() {
  local file="$DEST_DIR/.gitignore" candidate="$WORK_DIR/legacy/.gitignore" rc=0
  [ "$upgrade" = true ] && [ -f "$file" ] || return 0
  safe_path .gitignore || return 1
  grep -Fq '# Harness SDD: solo los módulos distribuidos' "$file" || return 0
  grep -Fq '/lib/*' "$file" || return 0
  mkdir "$WORK_DIR/legacy"
  cp "$file" "$WORK_DIR/ignore.before"
  legacy_block "$WORK_DIR/ignore.before" "$candidate" || rc=$?
  if [ "$rc" = 3 ]; then
    echo "Se mantiene la regla /lib/* del proyecto: el bloque de Harness solo abre lib/harness/."
    return 0
  fi
  if [ "$rc" != 0 ]; then
    echo "AVISO: bloque antiguo de .gitignore modificado o ambiguo. Revisión manual de /lib/* necesaria."
    [ "$repair_gitignore" = false ] && [ "$strict" = false ]
    return
  fi
  git init -q --template= "$WORK_DIR/legacy"
  mkdir "$WORK_DIR/legacy/lib"
  rc=0
  git -C "$WORK_DIR/legacy" -c core.excludesFile=/dev/null check-ignore -q -- lib || rc=$?
  if [ "$rc" = 0 ]; then
    echo "Se mantiene la exclusión de lib/ definida por el proyecto y sus excepciones."
    return 0
  fi
  [ "$rc" = 1 ] || return 1
  echo "AVISO: el bloque antiguo /lib/* puede ocultar código nuevo como lib/app/nuevo.py."
  echo "Revisa el diff antes de usar --upgrade --repair-gitignore. Comprueba los archivos que pasarían a ser visibles."
  diff -U0 "$WORK_DIR/ignore.before" "$candidate" || [ "$?" = 1 ] || return 1
  if [ "$repair_gitignore" = false ]; then
    [ "$strict" = false ]
    return
  fi
  if [ "$dry_run" = true ]; then
    # check_git_exclusions evalúa el archivo propuesto en la vista de reglas.
    legacy_planned=true
    return 0
  fi
  cmp -s "$file" "$WORK_DIR/ignore.before" || { echo ".gitignore cambió durante la revisión"; return 1; }
  write_file "$candidate" "$file"
}

check_git_exclusions() {
  local file rel rule ignore="$DEST_DIR/.gitignore" rules="$WORK_DIR/exceptions" rc=0
  local view="$WORK_DIR/view.gitignore" in_git=true
  command -v git >/dev/null || return 0
  # La simulación evalúa las reglas finales en una vista temporal, igual que
  # la comprobación de --strict al final.
  if [ "$dry_run" = true ]; then preview_ignore "$view" || return 1; fi
  local -a repo=("${ignore_repo[@]}")
  if ! git -C "$DEST_DIR" rev-parse --show-toplevel >/dev/null 2>&1; then
    in_git=false
    # Un proyecto puede tener .gitignore antes de su primer git init.
    [ -f "$ignore" ] || return 0
    git init -q --bare "$WORK_DIR/probe"
    repo+=(--git-dir="$WORK_DIR/probe" --work-tree="$DEST_DIR")
  fi
  (
    cd "$TEMPLATE_DIR"
    printf '%s\n' init.sh init.config.sh scripts/* lib/harness/*.py
  ) | "${repo[@]}" check-ignore --stdin >"$WORK_DIR/ignored" || rc=$?
  [ "$rc" != 1 ] || return 0
  [ "$rc" = 0 ] || { echo "AVISO: no se pudieron comprobar las exclusiones de Git"; return 0; }
  : >"$rules"
  while IFS= read -r rel; do
    echo "AVISO: Git excluye $rel. Regla vigente:"
    rule="$("${repo[@]}" check-ignore -v -- "$rel")" || continue
    printf '%s\n' "$rule"
    case "$rel" in lib/harness/*.py) ;; *) continue ;; esac
    # No abrir una carpeta con reglas internas que puedan exponer otras rutas.
    if [ -e "$DEST_DIR/lib/.gitignore" ] || [ -e "$DEST_DIR/lib/harness/.gitignore" ]; then
      echo "Revisa las reglas internas antes de añadir una excepción para /$rel."
      continue
    fi
    safe_path "$rel" || continue
    file="$DEST_DIR/$rel"
    if [ "$dry_run" = true ] && grep -Fxq "$rel" "$PLANNED_PATHS"; then
      : # La actualización lo dejará idéntico a la plantilla.
    elif [ -e "$file" ]; then
      cmp -s "$file" "$TEMPLATE_DIR/$rel" || continue
    else
      [ "$dry_run" = true ] && ! grep -Fxq "$rel" "$DELETED_PATHS" || continue
    fi
    # Nunca publicar en .gitignore una regla privada o de otro directorio.
    case "$rule" in
      .gitignore:*) ;;
      *)
        echo "Exclusión externa al .gitignore del proyecto. Tras revisar el archivo, puedes usar: git add -f -- $rel"
        continue ;;
    esac
    if [ ! -s "$rules" ]; then
      printf '\n# Harness SDD: excepciones del proyecto para módulos distribuidos\n' >"$rules"
      # En la simulación una carpeta futura necesita la barra final.
      if "${repo[@]}" check-ignore -q -- lib ||
         { [ ! -d "$DEST_DIR/lib" ] && "${repo[@]}" check-ignore -q -- lib/; }; then
        printf '!/lib/\n/lib/*\n!/lib/harness/\n/lib/harness/*\n' >>"$rules"
      elif "${repo[@]}" check-ignore -q -- lib/harness ||
           { [ ! -d "$DEST_DIR/lib/harness" ] && "${repo[@]}" check-ignore -q -- lib/harness/; }; then
        printf '!/lib/harness/\n/lib/harness/*\n' >>"$rules"
      fi
    fi
    printf '!/%s\n' "$rel" >>"$rules"
  done <"$WORK_DIR/ignored"
  if [ -s "$rules" ] && safe_path .gitignore && { [ -f "$ignore" ] || [ -f "$view" ]; }; then
    echo "Excepciones para .gitignore (revisa el diff antes del commit):"
    cat "$rules"
    if [ "$dry_run" = true ]; then
      # Las excepciones previstas entran en la vista, no en el proyecto.
      if [ -f "$view" ]; then
        cat "$rules" >>"$view"
        rule_view "$view" || return 1
        [ "$in_git" = false ] || repo=("${ignore_repo[@]}")
      fi
    else
      cat "$ignore" "$rules" >"$WORK_DIR/with-exceptions"
      write_file "$WORK_DIR/with-exceptions" "$ignore"
    fi
  fi
  while IFS= read -r rel; do
    if "${repo[@]}" check-ignore -q -- "$rel"; then
      echo "AVISO: $rel seguirá ausente de otras copias. Revisa la exclusión antes de repartir trabajo."
    fi
  done <"$WORK_DIR/ignored"
}

copied=0
merged_count=0
marked=0
updated=0
conflicts=0
kept=0
deleted=0
stack_doc_new=false
product_doc_new=false
CONFLICT_PATHS="$WORK_DIR/conflicts"
: >"$CONFLICT_PATHS"
DELETED_PATHS="$WORK_DIR/deleted"
: >"$DELETED_PATHS"
KEPT_PATHS="$WORK_DIR/kept"
: >"$KEPT_PATHS"

# Solo se renderizan los archivos con placeholders. El resto se copia byte a
# byte: sed puede añadir un salto final (BSD) y cambiaría la huella de una skill
# de terceros registrada en skills.lock.
NL='
'
PLACEHOLDER_FILES="$NL$(cd "$TEMPLATE_DIR" && grep -rlE '\{\{(PROJECT_NAME|STACK)\}\}' . || true)$NL"
template_hashes >"$WORK_DIR/hashes"
legacy_ignore

while IFS= read -r entry; do
  new_hash="${entry%% *}"
  rel="${entry#*./}"
  src="$TEMPLATE_DIR/$rel"
  dest="$DEST_DIR/$rel"
  if [ "$upgrade" = true ]; then safe_path "$rel" || { echo "Ruta no segura: $rel" >&2; exit 1; }; fi
  if [ "$upgrade" = true ] && [ -e "$dest.harness-new" ]; then
    echo "AVISO: propuesta de fusión pendiente en $rel.harness-new. Revísala aunque no haya conflictos nuevos."
  fi
  rendered="$src"
  case "$PLACEHOLDER_FILES" in
    *"$NL./$rel$NL"*)
      rendered="$WORK_DIR/rendered"
      render "$src" "$rendered"
      new_hash="$(sha256_file "$rendered")" ;;
  esac

  if [ ! -e "$dest" ]; then
    # Instalado antes según el manifiesto y ya no está: lo borró el proyecto a
    # propósito (p. ej. harness.yml o una skill quitada con skills-lock remove).
    # Se respeta y se recuerda con hash "-" para las siguientes actualizaciones.
    if [ "$upgrade" = true ] && [ -n "$(manifest_hash "$rel")" ] && ! recover_ignored_module "$rel"; then
      record "$rel" "-"
      printf '%s\n' "$rel" >>"$DELETED_PATHS"
      case "$rel" in
        lib/harness/*.py)
          echo "AVISO: instalación incompleta. Se conserva la ausencia de $rel. Comprueba el índice y el historial de Git." ;;
        *) deleted=$((deleted + 1)); say_file BORRADO "$rel" "lo quitaste tú; no se restaura (para recuperarlo, borra su línea de $MANIFEST_REL y repite --upgrade)" ;;
      esac
      continue
    fi
    if [ "$dry_run" = false ]; then
      [ -d "${dest%/*}" ] || mkdir -p "${dest%/*}"
      write_file "$rendered" "$dest"
      make_executable "$rel"
    else
      plan_write "$rendered" "$rel"
    fi
    record "$rel" "$new_hash"
    copied=$((copied + 1))
    [ "$rel" != docs/stack.md ] || stack_doc_new=true
    [ "$rel" != docs/product.md ] || product_doc_new=true
    say_file OK "$rel" "copiado"
    continue
  fi

  if [ "$upgrade" = false ]; then
    echo "SKIP: $rel ya existe"
    base="$(manifest_hash "$rel")"
    [ -z "$base" ] || record "$rel" "$base"
    continue
  fi

  if is_project_owned "$rel"; then
    base="$(manifest_hash "$rel")"
    [ -z "$base" ] || record "$rel" "$base"
    continue
  fi

  if cmp -s "$rendered" "$dest"; then
    record "$rel" "$new_hash"
    continue
  fi

  current_hash="$(sha256_file "$dest")"
  base="$(manifest_hash "$rel")"
  if [ -n "$base" ] && [ "$new_hash" = "$base" ]; then
    # La plantilla no cambió este archivo: se respeta tu versión.
    record "$rel" "$base"
    printf '%s\n' "$rel" >>"$KEPT_PATHS"
    kept=$((kept + 1))
  elif [ -n "$base" ] && [ "$current_hash" = "$base" ]; then
    # No lo modificaste: se actualiza.
    if [ "$dry_run" = false ]; then
      write_file "$rendered" "$dest"
      make_executable "$rel"
    else
      plan_write "$rendered" "$rel"
    fi
    record "$rel" "$new_hash"
    updated=$((updated + 1))
    echo "ACTUALIZADO: $rel"
  else
    # Tu archivo y el de la plantilla no coinciden con lo anotado (o no hay
    # manifiesto). Puede ser una versión anterior sin tocar, o cambios de los dos.
    find_base "$rel" "$current_hash" "$base"
    if [ "$BASE_SAME" = true ]; then
      if [ "$dry_run" = false ]; then
        write_file "$rendered" "$dest"
        make_executable "$rel"
      else
        plan_write "$rendered" "$rel"
      fi
      record "$rel" "$new_hash"
      updated=$((updated + 1))
      echo "ACTUALIZADO: $rel (era una versión anterior, sin cambios tuyos)"
    elif merge_changes "$rel" "$rendered"; then
      if [ "$dry_run" = false ]; then
        write_file "$WORK_DIR/merged" "$dest"
        make_executable "$rel"
      else
        plan_write "$WORK_DIR/merged" "$rel"
      fi
      record "$rel" "$new_hash"
      merged_count=$((merged_count + 1))
      echo "FUSIONADO: $rel conserva tus cambios y suma los de la plantilla (revísalo: git diff -- $rel)"
    else
      [ "$CLASHES" -gt 0 ] || cp "$rendered" "$WORK_DIR/merged"
      if [ -e "$dest.harness-new" ] && ! cmp -s "$WORK_DIR/merged" "$dest.harness-new"; then
        echo "Se conserva $rel.harness-new. Resuelve la propuesta anterior antes de volver a actualizar." >&2
        exit 1
      fi
      if [ "$dry_run" = false ]; then
        write_file "$WORK_DIR/merged" "$dest.harness-new"
      fi
      record "$rel" "$new_hash"
      printf '%s\n' "$rel" >>"$CONFLICT_PATHS"
      conflicts=$((conflicts + 1))
      if [ "$CLASHES" -gt 0 ]; then
        marked=$((marked + 1))
        echo "CONFLICTO: $rel: $CLASHES parte(s) que cambiasteis los dos → $rel.harness-new trae lo demás ya unido y esas partes marcadas"
      else
        echo "CONFLICTO: $rel modificado localmente → versión nueva en $rel.harness-new"
      fi
    fi
  fi
done <"$WORK_DIR/hashes"
check_git_exclusions

# ── Registro de skills: fusionar entradas de las skills incluidas ──
DEST_LOCK="$DEST_DIR/.claude/skills/skills.lock"
TEMPLATE_LOCK="$TEMPLATE_DIR/.claude/skills/skills.lock"
if [ "$upgrade" = true ] && [ -f "$DEST_LOCK" ] && [ -f "$TEMPLATE_LOCK" ]; then
  merged="$WORK_DIR/skills.lock"
  cp "$DEST_LOCK" "$merged"
  while IFS="$TAB" read -r name rest; do
    case "$name" in ''|'#'*) continue ;; esac
    # Si algún archivo de esa skill quedó en conflicto, se mantiene la entrada actual.
    if grep -q "^\.claude/skills/$name/" "$CONFLICT_PATHS"; then
      echo "AVISO: skill $name con conflictos; su entrada de skills.lock no se actualiza"
      continue
    fi
    if grep -q "^\.claude/skills/$name/" "$DELETED_PATHS"; then
      echo "AVISO: skill $name quitada por ti; no se vuelve a registrar"
      continue
    fi
    # Cambiaste archivos de una skill de terceros: vale la huella que aceptaste
    # con skills-lock relock, no la de la plantilla.
    if [ "${rest##*"$TAB"}" != "-" ] && grep -q "^\.claude/skills/$name/" "$KEPT_PATHS"; then
      echo "AVISO: skill $name con cambios tuyos; se conserva su entrada de skills.lock (si ./init.sh la rechaza, revísala y ejecuta scripts/skills-lock relock $name)"
      continue
    fi
    awk -F '\t' -v n="$name" '$1 != n' "$merged" >"$merged.tmp"
    printf '%s\t%s\n' "$name" "$rest" >>"$merged.tmp"
    mv "$merged.tmp" "$merged"
  done <"$TEMPLATE_LOCK"
  if ! cmp -s "$merged" "$DEST_LOCK"; then
    echo "ACTUALIZADO: .claude/skills/skills.lock (skills incluidas)"
    [ "$dry_run" = true ] || write_file "$merged" "$DEST_LOCK"
  fi
fi

# ── Decisión de stack nueva en un proyecto con una feature en curso ──
# La feature empezó antes de que existiera el gate de stack: queda exenta (solo
# avisa) para no bloquear el proyecto a mitad de trabajo; el gate aplica desde
# la siguiente.
if [ "$upgrade" = true ] && [ "$stack_doc_new" = true ] && [ "$dry_run" = false ] &&
  [ -f "$DEST_DIR/feature_list.json" ]; then
  current="$(cd "$DEST_DIR" && bash scripts/feature-list-query first in_progress name 2>/dev/null || true)"
  if [ -n "$current" ]; then
    awk -v name="$current" '
      !done && NR > 1 && /^status:/ {
        print
        print "exenta: " name "    # ya estaba in_progress al instalar el gate de stack; aplica desde la siguiente"
        done = 1
        next
      }
      { print }
    ' "$DEST_DIR/docs/stack.md" >"$WORK_DIR/stack.md"
    write_file "$WORK_DIR/stack.md" "$DEST_DIR/docs/stack.md"
    echo "AVISO: '$current' ya estaba in_progress: queda exenta del gate de stack. Decide el stack (harness-stack-advisor) antes de la siguiente feature"
  fi
fi

# ── Gate de producto nuevo en un proyecto con specs ya aprobadas ──
# Esas specs se escribieron antes de que existiera docs/product.md: quedan
# exentas (init.sh solo avisa y C11 no aplica); el gate aplica desde la
# siguiente spec.
if [ "$upgrade" = true ] && [ "$product_doc_new" = true ] && [ "$dry_run" = false ] &&
  [ -f "$DEST_DIR/feature_list.json" ]; then
  exempt="$(cd "$DEST_DIR" && bash scripts/feature-list-query active 2>/dev/null |
    awk -F '|' '$2 == "spec_ready" || $2 == "in_progress" {printf "%s%s", sep, $1; sep = ", "}' || true)"
  if [ -n "$exempt" ]; then
    awk -v names="$exempt" '
      !done && NR > 1 && /^status:/ {
        print
        print "exenta: " names "    # specs anteriores al gate de producto; C11 no aplica a ellas"
        done = 1
        next
      }
      { print }
    ' "$DEST_DIR/docs/product.md" >"$WORK_DIR/product.md"
    write_file "$WORK_DIR/product.md" "$DEST_DIR/docs/product.md"
    echo "AVISO: specs anteriores al gate de producto, quedan exentas: $exempt. Define el producto (harness-product-design) antes de la siguiente spec"
  fi
fi

# ── Archivos que la plantilla ya no incluye ──
if [ "$upgrade" = true ] && [ -f "$MANIFEST" ]; then
  while IFS="$TAB" read -r rel _; do
    case "$rel" in ''|'#'*) continue ;; esac
    if [ ! -e "$TEMPLATE_DIR/$rel" ] && [ -e "$DEST_DIR/$rel" ]; then
      # Dentro de una skill de terceros incluida, un archivo de más cambia su
      # huella y bloquea ./init.sh: si no lo tocaste, se elimina.
      skill="${rel#.claude/skills/}"
      if [ "$skill" != "$rel" ] && locked_in_template "${skill%%/*}" &&
        [ "$(sha256_file "$DEST_DIR/$rel")" = "$(manifest_hash "$rel")" ]; then
        [ "$dry_run" = true ] || write_file - "$DEST_DIR/$rel"
        echo "ELIMINADO: $rel ya no forma parte de la skill ${skill%%/*}"
        continue
      fi
      say_file OBSOLETO "$rel" "ya no forma parte de la plantilla (elimínalo si no lo usas)"
    fi
  done <"$MANIFEST"
fi

# ── Manifiesto ───────────────────────────────
if [ "$dry_run" = false ]; then
  mkdir -p "$(dirname "$MANIFEST")"
  {
    echo "# harness-manifest v1 — lo usa apply-template.sh --upgrade; no editar a mano"
    echo "# template-revision: $(template_revision)"
    echo "# project: $PROJECT_NAME"
    echo "# stack: $STACK"
    sort "$NEW_MANIFEST"
  } >"$WORK_DIR/final-manifest"
  write_file "$WORK_DIR/final-manifest" "$MANIFEST"
fi

echo ""
# init.config.sh es del proyecto y --upgrade no lo sustituye. Las opciones que
# la plantilla añadió después se agregan al final, con su explicación y su
# valor vacío o comentado, que no cambia nada hasta que el humano lo decida.
if [ "$upgrade" = true ] && [ -f "$DEST_DIR/init.config.sh" ] && [ -f "$TEMPLATE_DIR/init.config.sh" ]; then
  new_options="$(awk '
    FILENAME == ARGV[1] {
      sub(/^[[:space:]]*(#[ ]?)?(export[[:space:]]+)?/, "")
      if (match($0, /^[A-Z][A-Z0-9_]*=/)) have[substr($0, 1, RLENGTH-1)] = 1
      next
    }
    /^[[:space:]]*$/ { note = ""; used = 0; next }
    /^#? ?[A-Z][A-Z0-9_]*=/ {
      name = $0
      sub(/^#? ?/, "", name)
      sub(/=.*/, "", name)
      if (name != "PROJECT_NAME" && !have[name]) {
        if (!used) printf "\n%s", note
        print ($0 ~ /^#/ ? "" : "# ") $0
        have[name] = used = 1
      }
      assigned = 1
      next
    }
    /^#/ && !/^#  +[A-Z][A-Z0-9_]*=/ {
      if (assigned) { note = ""; used = 0 }
      assigned = 0
      note = note $0 "\n"
    }
  ' "$DEST_DIR/init.config.sh" "$TEMPLATE_DIR/init.config.sh")"
  if [ -n "$new_options" ]; then
    names="$(printf '%s\n' "$new_options" | sed -n 's/^#\{0,1\} \{0,1\}\([A-Z][A-Z0-9_]*\)=.*/\1/p' | sort -u | tr '\n' ' ')"
    if [ "$dry_run" = true ]; then
      printf '%s\n' "$new_options" | sed 's/^/+/'
      echo "init.config.sh: se añadirían opciones nuevas, vacías o comentadas (sin efecto hasta que las rellenes): $names"
    else
      {
        cat "$DEST_DIR/init.config.sh"
        printf '\n# ── Opciones nuevas del harness (añadidas por --upgrade el %s) ──\n' "$(date +%Y-%m-%d)"
        printf '# Vacías o comentadas no cambian nada: rellénalas si te sirven.\n\n'
        printf '%s\n' "$new_options"
      } >"$WORK_DIR/config.updated"
      write_file "$WORK_DIR/config.updated" "$DEST_DIR/init.config.sh"
      echo "init.config.sh: añadidas al final opciones nuevas, vacías o comentadas (sin efecto hasta que las rellenes): $names"
    fi
  fi
fi

# Skills que el proyecto ya tenía antes de que existiera el registro: ./init.sh
# las rechaza hasta que alguien las registre
if [ "$upgrade" = true ] && [ "$dry_run" = false ]; then
  unregistered="$(cd "$DEST_DIR" && bash scripts/skills-lock verify 2>&1 | sed -n 's/^✗ \([^:]*\): instalada sin registrar.*/\1/p' | tr '\n' ' ' || true)"
  if [ -n "$unregistered" ]; then
    echo "AVISO: ya tenías estas skills sin registrar y ./init.sh no pasará hasta que lo estén: $unregistered"
    echo "  Si es tuya: bash scripts/skills-lock add-local <skill>. Si es de terceros, revísala y fíjala: bash scripts/skills-lock install (ver skill harness-stack-skills)"
  fi
fi
# Con un .gitattributes propio, el de la plantilla no entra solo
if [ -f "$DEST_DIR/.gitattributes" ] && ! grep -q '^/init\.sh[[:space:]].*eol=lf' "$DEST_DIR/.gitattributes"; then
  echo "AVISO: tu .gitattributes no fija LF para el harness y en Windows ./init.sh no arrancaría. Añade las líneas de $TEMPLATE_DIR/.gitattributes"
fi

if [ "$upgrade" = true ]; then
  if [ "$strict" = true ]; then
    excluded=false
    for file in "$TEMPLATE_DIR"/lib/harness/*.py; do
      rel="lib/harness/${file##*/}"
      expected="$DEST_DIR/$rel"
      if [ "$dry_run" = true ] && [ -f "$WORK_DIR/planned-${rel##*/}" ]; then
        expected="$WORK_DIR/planned-${rel##*/}"
      fi
      if [ ! -s "$expected" ]; then
        echo "Instalación incompleta. Falta $rel." >&2
        exit 1
      fi
      if git -C "$DEST_DIR" rev-parse --show-toplevel >/dev/null 2>&1; then
        rc=0
        "${ignore_repo[@]}" check-ignore -q -- "$rel" || rc=$?
        if [ "$rc" != 1 ]; then
          echo "No se pudo confirmar la inclusión de $rel en Git. Revisa la regla y el índice." >&2
          excluded=true
        fi
      fi
    done
    # Todos, no solo el primero: la regla culpable puede ser la de cualquiera.
    [ "$excluded" = false ] || exit 1
  fi
  if [ "$dry_run" = false ] && [ -n "${HARNESS_UPGRADE_VERIFY:-}" ]; then
    (cd "$DEST_DIR" && bash -e -o pipefail -c "$HARNESS_UPGRADE_VERIFY") || exit $?
  fi
  echo "Resumen: $copied nuevos, $updated actualizados, $merged_count fusionados, $conflicts en conflicto, $kept con cambios tuyos conservados, $deleted borrados por ti (respetados)."
  if [ "$conflicts" -gt 0 ]; then
    echo ""
    echo "Resuelve cada conflicto comparando tu archivo con su .harness-new, por ejemplo:"
    echo "  diff -u <archivo> <archivo>.harness-new"
    echo "Integra lo que quieras conservar y borra el .harness-new."
    [ "$marked" -eq 0 ] ||
      echo "Cada parte marcada muestra tu versión, la base anterior y la plantilla nueva. Integra las dos ediciones y quita las marcas antes de sustituir el archivo."
  fi
  echo ""
  echo "Después ejecuta ./init.sh dentro de $DEST_DIR"
  exit 0
fi

# ── Preguntas (--preguntar) ──────────────────
# Las respuestas se validan antes de escribirlas: init.config.sh se ejecuta
set_config() { # variable valor
  local tmp
  tmp="$(mktemp "${TMPDIR:-/tmp}/harness-config.XXXXXX")"
  awk -v v="$1" -v val="$2" 'index($0, v "=\"\"") == 1 && !done { print v "=\"" val "\""; done = 1; next } { print }' \
    "$DEST_DIR/init.config.sh" >"$tmp"
  cat "$tmp" >"$DEST_DIR/init.config.sh"
  rm -f "$tmp"
}
# Pregunta hasta tener una respuesta válida (o Enter); la deja en REPLY
ask_valid() { # pregunta validador
  while :; do
    printf '%s ' "$1"
    IFS= read -r REPLY || { REPLY=""; return 0; }
    [ -z "$REPLY" ] || "$2" "$REPLY" || continue
    return 0
  done
}
valid_profile() { case "$1" in eco|lite|standard|full) return 0 ;; esac; echo "  Escribe eco, lite, standard o full, o pulsa Enter"; return 1; }
valid_paths() { case "$1" in *[\"\$\`\\\']*) echo "  Sin comillas, \$, \` ni \\"; return 1 ;; esac; }
valid_checks() {
  local check
  for check in $1; do
    case "$check" in install|build|test|lint|typecheck|format|audit) ;; *) echo "  '$check' no existe: usa install build test lint typecheck format audit"; return 1 ;; esac
  done
}
valid_answer() { case "$1" in s|S|si|sí|Si|Sí|n|N|no|No) return 0 ;; esac; echo "  Escribe s o n, o pulsa Enter para no usarlo"; return 1; }
if [ "$ask" = true ] && [ -f "$DEST_DIR/init.config.sh" ]; then
  echo ""
  echo "Configuración (Enter = dejarlo vacío; se cambia luego en init.config.sh)"
  ask_valid "Perfil: eco (rápido, sin repetir tests), lite (solo tests), standard (build y tests) o full (todo):" valid_profile
  [ -z "$REPLY" ] || set_config HARNESS_PROFILE "$REPLY"
  ask_valid "Rutas críticas (globs separados por espacios, p. ej. src/auth/* migrations/*):" valid_paths
  [ -z "$REPLY" ] || set_config CRITICAL_PATHS "$REPLY"
  ask_valid "Controles obligatorios (install build test lint typecheck format audit):" valid_checks
  [ -z "$REPLY" ] || set_config REQUIRED_CHECKS "$REPLY"
  ask_valid "¿Usarás OmniRoute para sumar Kilo Code al equipo? Es opcional (s/n):" valid_answer
  case "$REPLY" in
    [sS]*)
      HARNESS_ROOT="$DEST_DIR" bash "$DEST_DIR/scripts/harness" omniroute on >/dev/null
      echo "  Activado. Lo que falta por preparar te lo dice: bash scripts/harness omniroute" ;;
  esac
  echo "Guardado en init.config.sh: HARNESS_PROFILE, CRITICAL_PATHS, REQUIRED_CHECKS y OMNIROUTE_ENABLED"
fi

if [ "$copied" -eq 0 ]; then
  echo "Nada que sustituir (todos los archivos ya existían en destino)."
  echo "Para actualizar un proyecto existente usa: $0 --upgrade $DEST_DIR"
fi

echo ""
echo "Listo. Próximos pasos:"
echo "  0) Pide al leader que defina el producto (skill harness-product-design) y después"
echo "     el stack (harness-stack-advisor): si partes de una idea lo recomienda; si ya hay"
echo "     código, lo diagnostica (puedes conservar el tuyo)"
echo "  1) Cuando haya código, dentro de $DEST_DIR: bash scripts/harness setup"
echo "     Detecta cómo se instala, compila y prueba, lo ejecuta y lo guarda en init.config.sh"
echo "  2) Rellena $DEST_DIR/docs/conventions.md"
echo "  3) Ejecuta ./init.sh dentro de $DEST_DIR"
echo "  4) Añade features a $DEST_DIR/feature_list.json"
echo "  5) Revisa .gitignore (ya incluye .env, claves y .obsidian/) y añade lo especifico de tu stack"
echo "  6) Pide al leader que ejecute la skill harness-stack-skills para proponer skills"
echo "     adecuadas a tu stack (nada se instala sin tu aprobación)"
echo "  7) Revisa .github/workflows/harness.yml y añade la instalación de tu stack"
echo ""
echo "Cómo se usa cada herramienta (perfiles, ramas, equipo, OmniRoute, Obsidian): docs/guia.md"
