#!/usr/bin/env bash
# apply-template.sh — instala o actualiza el harness SDD en un proyecto
#
# Instalar:    ./apply-template.sh <dir-proyecto-destino> <nombre-proyecto> [stack]
# Actualizar:  ./apply-template.sh --upgrade [--dry-run] <dir-proyecto-destino>
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE_DIR="$SCRIPT_DIR/template"
MANIFEST_REL=".claude/harness-manifest.tsv"
TAB="$(printf '\t')"

usage() {
  echo "Uso: $0 <dir-proyecto-destino> <nombre-proyecto> [stack]"
  echo "     $0 --upgrade [--dry-run] <dir-proyecto-destino>"
  echo ""
  echo "  <dir-proyecto-destino>  Debe existir ya (este script no lo crea)."
  echo "  <nombre-proyecto>       Sustituye {{PROJECT_NAME}} en los archivos copiados."
  echo "  [stack]                 Sustituye {{STACK}}. Si se omite, se detecta de los"
  echo "                          manifiestos del destino (package.json, pyproject.toml,"
  echo "                          go.mod...) y, si no hay ninguno, queda \"por definir\"."
  echo ""
  echo "  --upgrade   Actualiza un proyecto que ya tiene el harness. Los archivos del"
  echo "              harness que no modificaste se actualizan; los que modificaste se"
  echo "              conservan y la versión nueva queda al lado como <archivo>.harness-new."
  echo "              Nunca toca specs, estado ni configuración del proyecto."
  echo "  --dry-run   Con --upgrade: muestra el plan sin cambiar nada."
  exit 1
}

# ── Argumentos ───────────────────────────────
upgrade=false
dry_run=false
positional=()
for arg in "$@"; do
  case "$arg" in
    --upgrade) upgrade=true ;;
    --dry-run) dry_run=true ;;
    -h|--help) usage ;;
    -*) echo "Opción desconocida: $arg" >&2; usage ;;
    *) positional+=("$arg") ;;
  esac
done

if [ "$upgrade" = true ]; then
  [ "${#positional[@]}" -eq 1 ] || usage
else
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

sed_escape() { printf '%s' "$1" | sed -e 's/[\/&]/\\&/g'; }

# Renderiza un archivo de la plantilla con los placeholders sustituidos.
# Sin "sed -i": funciona igual con GNU sed y BSD sed.
render() {
  sed "s/{{PROJECT_NAME}}/${PROJECT_NAME_ESC}/g; s/{{STACK}}/${STACK_ESC}/g" "$1" >"$2"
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

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/apply-template.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT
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

copied=0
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

while IFS= read -r -d '' src; do
  rel="${src#"$TEMPLATE_DIR"/}"
  dest="$DEST_DIR/$rel"
  rendered="$WORK_DIR/rendered"
  render "$src" "$rendered"
  new_hash="$(sha256_file "$rendered")"

  if [ ! -e "$dest" ]; then
    # Instalado antes según el manifiesto y ya no está: lo borró el proyecto a
    # propósito (p. ej. harness.yml o una skill quitada con skills-lock remove).
    # Se respeta y se recuerda con hash "-" para las siguientes actualizaciones.
    if [ "$upgrade" = true ] && [ -n "$(manifest_hash "$rel")" ]; then
      record "$rel" "-"
      printf '%s\n' "$rel" >>"$DELETED_PATHS"
      deleted=$((deleted + 1))
      echo "BORRADO: $rel lo quitaste tú; no se restaura (para recuperarlo, borra su línea de $MANIFEST_REL y repite --upgrade)"
      continue
    fi
    if [ "$dry_run" = false ]; then
      mkdir -p "$(dirname "$dest")"
      cp "$rendered" "$dest"
      make_executable "$rel"
    fi
    record "$rel" "$new_hash"
    copied=$((copied + 1))
    [ "$rel" != docs/stack.md ] || stack_doc_new=true
    [ "$rel" != docs/product.md ] || product_doc_new=true
    echo "OK: $rel copiado"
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

  current_hash="$(sha256_file "$dest")"
  base="$(manifest_hash "$rel")"
  if [ "$current_hash" = "$new_hash" ]; then
    record "$rel" "$new_hash"
  elif [ -n "$base" ] && [ "$new_hash" = "$base" ]; then
    # La plantilla no cambió este archivo: se respeta tu versión.
    record "$rel" "$base"
    kept=$((kept + 1))
  elif [ -n "$base" ] && [ "$current_hash" = "$base" ]; then
    # No lo modificaste: se actualiza.
    if [ "$dry_run" = false ]; then
      cp "$rendered" "$dest"
      make_executable "$rel"
    fi
    record "$rel" "$new_hash"
    updated=$((updated + 1))
    echo "ACTUALIZADO: $rel"
  else
    # Lo modificaste y la plantilla también cambió (o no hay manifiesto).
    if [ "$dry_run" = false ]; then
      cp "$rendered" "$dest.harness-new"
    fi
    record "$rel" "$new_hash"
    printf '%s\n' "$rel" >>"$CONFLICT_PATHS"
    conflicts=$((conflicts + 1))
    echo "CONFLICTO: $rel modificado localmente → versión nueva en $rel.harness-new"
  fi
done < <(find "$TEMPLATE_DIR" -type f -print0)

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
    awk -F '\t' -v n="$name" '$1 != n' "$merged" >"$merged.tmp"
    printf '%s\t%s\n' "$name" "$rest" >>"$merged.tmp"
    mv "$merged.tmp" "$merged"
  done <"$TEMPLATE_LOCK"
  if ! cmp -s "$merged" "$DEST_LOCK"; then
    echo "ACTUALIZADO: .claude/skills/skills.lock (skills incluidas)"
    [ "$dry_run" = true ] || cp "$merged" "$DEST_LOCK"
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
    cp "$WORK_DIR/stack.md" "$DEST_DIR/docs/stack.md"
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
    cp "$WORK_DIR/product.md" "$DEST_DIR/docs/product.md"
    echo "AVISO: specs anteriores al gate de producto, quedan exentas: $exempt. Define el producto (harness-product-design) antes de la siguiente spec"
  fi
fi

# ── Archivos que la plantilla ya no incluye ──
if [ "$upgrade" = true ] && [ -f "$MANIFEST" ]; then
  while IFS="$TAB" read -r rel _; do
    case "$rel" in ''|'#'*) continue ;; esac
    if [ ! -e "$TEMPLATE_DIR/$rel" ] && [ -e "$DEST_DIR/$rel" ]; then
      echo "OBSOLETO: $rel ya no forma parte de la plantilla (elimínalo si no lo usas)"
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
  } >"$MANIFEST"
fi

echo ""
if [ "$upgrade" = true ]; then
  echo "Resumen: $copied nuevos, $updated actualizados, $conflicts en conflicto, $kept con cambios tuyos conservados, $deleted borrados por ti (respetados)."
  if [ "$conflicts" -gt 0 ]; then
    echo ""
    echo "Resuelve cada conflicto comparando tu archivo con su .harness-new, por ejemplo:"
    echo "  diff -u <archivo> <archivo>.harness-new"
    echo "Integra lo que quieras conservar y borra el .harness-new."
  fi
  echo ""
  echo "Después ejecuta ./init.sh dentro de $DEST_DIR"
  exit 0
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
echo "  1) Edita $DEST_DIR/init.config.sh con las herramientas y comandos reales del proyecto"
echo "  2) Rellena $DEST_DIR/docs/conventions.md"
echo "  3) Ejecuta ./init.sh dentro de $DEST_DIR"
echo "  4) Añade features a $DEST_DIR/feature_list.json"
echo "  5) Revisa .gitignore (ya incluye .env, claves y .obsidian/) y añade lo especifico de tu stack"
echo "  6) Pide al leader que ejecute la skill harness-stack-skills para proponer skills"
echo "     adecuadas a tu stack (nada se instala sin tu aprobación)"
echo "  7) Revisa .github/workflows/harness.yml y añade la instalación de tu stack"
