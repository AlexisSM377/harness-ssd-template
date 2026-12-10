#!/usr/bin/env bash
# init.sh — Verificación e inicialización del proyecto (stack-agnóstico)
# Debe terminar con exit code 0 para que el harness esté en estado válido.
set -e

harness_only=false
if [ "$#" -gt 0 ]; then
  if [ "$#" -ne 1 ] || [ "$1" != "--harness-only" ]; then
    echo "Uso: $0 [--harness-only]" >&2
    exit 2
  fi
  harness_only=true
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# shellcheck source=./init.config.sh
source ./init.config.sh

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

ok()   { echo -e "${GREEN}✅ $1${NC}"; }
warn() { echo -e "${YELLOW}⚠️  $1${NC}"; }
fail() { echo -e "${RED}❌ $1${NC}"; exit 1; }

echo ""
echo "══════════════════════════════════════════"
echo "  INIT — ${PROJECT_NAME} (Harness SDD)"
echo "══════════════════════════════════════════"
echo ""

# ── 1. ENTORNO ──────────────────────────────
echo "→ Verificando entorno..."

for tool in "${REQUIRED_TOOLS[@]}"; do
  command -v "$tool" > /dev/null 2>&1 ||
    fail "${tool} no encontrado. Cómo instalarlo: bash scripts/setup-tools (o bash scripts/setup-tools --install ${tool})"
  ok "${tool} disponible ($(command -v "$tool"))"
done

# ── 2. VARIABLES DE ENTORNO ─────────────────
echo ""
echo "→ Verificando variables de entorno..."

if [ "${#REQUIRED_ENV_VARS[@]}" -eq 0 ]; then
  warn "Sin variables de entorno requeridas configuradas en init.config.sh"
else
  if [ ! -f .env ]; then
    if [ -f .env.example ]; then
      warn ".env no encontrado. Copiando desde .env.example..."
      cp .env.example .env
      warn "Edita .env con tus credenciales antes de continuar"
    else
      fail ".env no encontrado y no existe .env.example"
    fi
  else
    ok ".env encontrado"
  fi

  check_env() {
    local var=$1
    if grep -q "^${var}=" .env 2>/dev/null; then
      ok "  ${var} definida"
    else
      warn "  ${var} no definida en .env (puede causar errores en runtime)"
    fi
  }

  for var in "${REQUIRED_ENV_VARS[@]}"; do
    check_env "$var"
  done
fi

# ── 3. DEPENDENCIAS ─────────────────────────
if [ "$harness_only" = false ]; then
  echo ""
  echo "→ Instalando dependencias..."
  if [ -n "$INSTALL_CMD" ]; then
    step_start=$SECONDS
    eval "$INSTALL_CMD"
    ok "Dependencias instaladas ($((SECONDS - step_start)) s)"
  else
    warn "INSTALL_CMD vacío en init.config.sh — se salta instalación"
  fi
fi

# ── 4. HARNESS — coherencia del arnés ───────
echo ""
echo "→ Verificando coherencia del harness..."

[ -f AGENTS.md ]             || fail "AGENTS.md no encontrado"
[ -f CLAUDE.md ]             || fail "CLAUDE.md no encontrado"
[ -f CHECKPOINTS.md ]        || fail "CHECKPOINTS.md no encontrado"
[ -f STATUS.md ]             || fail "STATUS.md no encontrado"
[ -f feature_list.json ]     || fail "feature_list.json no encontrado"
[ -f init.config.sh ]        || fail "init.config.sh no encontrado"
[ -f scripts/feature-list-query ] || fail "scripts/feature-list-query no encontrado"
[ -f scripts/validate-feature-gates ] || fail "scripts/validate-feature-gates no encontrado"
[ -f scripts/detect-stack ]  || fail "scripts/detect-stack no encontrado"
[ -f scripts/audit-deps ]    || fail "scripts/audit-deps no encontrado"
[ -f scripts/skills-lock ]   || fail "scripts/skills-lock no encontrado"
[ -f scripts/project-maps ]  || fail "scripts/project-maps no encontrado"
[ -f scripts/stack-check ]   || fail "scripts/stack-check no encontrado"
[ -f scripts/format ]        || fail "scripts/format no encontrado"
[ -f scripts/setup-tools ]   || fail "scripts/setup-tools no encontrado"
[ -f .claude/hooks/format ]  || fail ".claude/hooks/format no encontrado (formatea lo que edita el agente; ver skill harness-code-format)"
[ -f .claude/hooks/guard ]   || fail ".claude/hooks/guard no encontrado (guardián de secretos y skills; ver README §Permisos)"
[ -f progress/current.md ]   || fail "progress/current.md no encontrado"
[ -d specs ]                 || fail "specs/ no encontrado"
[ -d specs/_template ]       || fail "specs/_template/ no encontrado"
[ -f specs/_template/requirements.md ] || fail "specs/_template/requirements.md no encontrado"
[ -f specs/_template/design.md ]       || fail "specs/_template/design.md no encontrado"
[ -f specs/_template/tasks.md ]        || fail "specs/_template/tasks.md no encontrado"
[ -f specs/_template/traceability.md ] || fail "specs/_template/traceability.md no encontrado"
[ -f docs/architecture.md ]  || fail "docs/architecture.md no encontrado"
[ -f docs/conventions.md ]   || fail "docs/conventions.md no encontrado"
[ -f docs/verification.md ]  || fail "docs/verification.md no encontrado"
[ -f docs/specs.md ]         || fail "docs/specs.md no encontrado"
[ -f docs/obsidian.md ]      || fail "docs/obsidian.md no encontrado"
[ -f docs/security.md ]      || fail "docs/security.md no encontrado"
[ -f docs/stack.md ]         || fail "docs/stack.md no encontrado"

for agent in leader spec_author explorer implementer reviewer; do
  [ -f ".claude/agents/${agent}.md" ] || fail ".claude/agents/${agent}.md no encontrado"
done
ok "Archivos del harness presentes"

# Ningún secreto versionado: un .env o una clave en git es una fuga, aunque
# después se borre del árbol de trabajo (queda en el historial).
if command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  # Plantillas sin valores (.env.example, .sample, .template, .dist, .defaults)
  # y claves públicas (*.pub) no son secretos. SECRETS_ALLOW (init.config.sh)
  # admite rutas concretas por convención del framework, p. ej. el .env de Symfony.
  TRACKED_SECRETS=$(git ls-files -- '.env' '.env.*' '*/.env' '*/.env.*' '*.pem' '*.key' '*.p12' '*.pfx' 'id_rsa*' 'id_ed25519*' |
    grep -Ev '\.env\.(example|sample|template|dist|defaults)$|\.pub$' |
    grep -vxF -f <(printf '%s\n' "${SECRETS_ALLOW:-}" | tr ' ' '\n') || true)
  if [ -n "$TRACKED_SECRETS" ]; then
    fail "Secretos versionados en git: $(echo "$TRACKED_SECRETS" | tr '\n' ' ')— quítalos con 'git rm --cached', ROTA las credenciales (siguen en el historial) y confirma que .gitignore los cubre"
  fi
  if [ -f .env ] && ! git check-ignore -q .env; then
    fail ".env existe pero .gitignore no lo ignora. Añade '.env' a .gitignore antes de continuar"
  fi
  ok "Sin secretos versionados"
fi

# Validar schema y seleccionar automáticamente node o python3 como runtime JSON
FEATURE_QUERY=(bash scripts/feature-list-query)
"${FEATURE_QUERY[@]}" validate ||
  fail "feature_list.json no cumple el schema documentado en docs/specs.md"
ok "feature_list.json válido"

# Verificar máximo 1 feature in_progress
IN_PROGRESS=$("${FEATURE_QUERY[@]}" count in_progress)

if [ "$IN_PROGRESS" = "0" ]; then
  ok "Sin features en progreso (sesión limpia)"
elif [ "$IN_PROGRESS" = "1" ]; then
  FEATURE_NAME=$("${FEATURE_QUERY[@]}" first in_progress name)
  warn "Feature en progreso: ${FEATURE_NAME}"
else
  fail "Más de 1 feature en in_progress (${IN_PROGRESS}). Resolver antes de continuar."
fi

# Verificar aprobación de specs listas/activas y trazabilidad de las completadas
while IFS='|' read -r name status; do
  [ -z "$name" ] && continue
  bash scripts/validate-feature-gates "$name" "$status" ||
    fail "Feature '${name}' no supera los gates de aprobación/trazabilidad"
  ok "Feature '${name}' supera los gates para ${status}"
done < <("${FEATURE_QUERY[@]}" active)

# Verificar que STATUS.md refleja el conteo real de feature_list.json
DONE_COUNT=$("${FEATURE_QUERY[@]}" count "done")
TOTAL=$("${FEATURE_QUERY[@]}" count all)
DECLARED_COUNTS=$(sed -n 's/.*Features completadas\*\*:[[:space:]]*\([0-9][0-9]*\)\/\([0-9][0-9]*\).*/\1\/\2/p' STATUS.md)

if [ -z "$DECLARED_COUNTS" ]; then
  STATUS_SYNC="NO_MATCH"
elif [ "$DECLARED_COUNTS" = "${DONE_COUNT}/${TOTAL}" ]; then
  STATUS_SYNC="OK"
else
  STATUS_SYNC="MISMATCH:${DECLARED_COUNTS} declarado vs ${DONE_COUNT}/${TOTAL} real"
fi

if [ "$STATUS_SYNC" = "OK" ]; then
  ok "STATUS.md sincronizado con feature_list.json"
elif [ "$STATUS_SYNC" = "NO_MATCH" ]; then
  fail "STATUS.md no tiene la línea 'Features completadas: X/Y' en el formato esperado"
else
  fail "STATUS.md desactualizado (${STATUS_SYNC#MISMATCH:})"
fi

# Actualizaciones del harness pendientes de resolver (apply-template.sh --upgrade)
PENDING_UPGRADES=$(find . -name node_modules -prune -o -name .git -prune -o -name '*.harness-new' -print | sed 's|^\./||')
if [ -n "$PENDING_UPGRADES" ]; then
  warn "Conflictos de actualización del harness sin resolver: $(echo "$PENDING_UPGRADES" | tr '\n' ' ')"
fi

# Riesgos de seguridad aceptados con fecha de revisión vencida
TODAY=$(date +%Y-%m-%d)
EXPIRED_RISKS=$(grep -oE 'revisar:[[:space:]]*[0-9]{4}-[0-9]{2}-[0-9]{2}' docs/security.md |
  sed -E 's/revisar:[[:space:]]*//' | awk -v today="$TODAY" '$0 < today' | wc -l | tr -d ' ')
if [ "$EXPIRED_RISKS" -gt 0 ]; then
  if [ "$harness_only" = true ]; then
    warn "${EXPIRED_RISKS} riesgo(s) aceptado(s) con revisión vencida en docs/security.md"
  else
    fail "${EXPIRED_RISKS} riesgo(s) aceptado(s) con revisión vencida en docs/security.md. Revísalos (renovar con nueva fecha, parchear o quitar) antes de entregar"
  fi
else
  ok "Sin riesgos aceptados vencidos"
fi

# Toda skill instalada está registrada y las de terceros no cambiaron desde su revisión
bash scripts/skills-lock verify ||
  fail "Skills sin registrar o modificadas desde su revisión (ver .claude/skills/skills.lock)"

# Herramientas que faltan (scripts/setup-tools): el sandbox de Claude Code
# (settings.json lo activa, pero sin bubblewrap y socat Claude Code arranca
# igual, sin aislamiento y sin avisar), el gestor de paquetes y los
# formateadores del proyecto. Solo avisa: instalar es bash scripts/setup-tools --install
while IFS= read -r line; do
  case "$line" in
    "OK "*) ok "${line#OK }" ;;
    "AVISO "*) warn "${line#AVISO }" ;;
  esac
done < <(bash scripts/setup-tools --summary 2>/dev/null || true)

# Estado de la decisión de stack (docs/stack.md), usado abajo
STACK_DECISION=$(awk '
  NR == 1 && $0 == "---" { fm = 1; next }
  fm && $0 == "---" { exit }
  fm && /^status:[[:space:]]*/ { sub(/^status:[[:space:]]*/, ""); sub(/[[:space:]]*#.*/, ""); print; exit }
' docs/stack.md)
STACK_EXEMPT=$(awk '
  NR == 1 && $0 == "---" { fm = 1; next }
  fm && $0 == "---" { exit }
  fm && /^exenta:[[:space:]]*/ { sub(/^exenta:[[:space:]]*/, ""); sub(/[[:space:]]*#.*/, ""); print; exit }
' docs/stack.md)
DECISION_FP=$(awk '
  NR == 1 && $0 == "---" { fm = 1; next }
  fm && $0 == "---" { exit }
  fm && /^fingerprint:[[:space:]]*/ { sub(/^fingerprint:[[:space:]]*/, ""); sub(/[[:space:]]*#.*/, ""); print; exit }
' docs/stack.md)
# Verificar que el perfil de skills corresponde al stack actual (solo avisa:
# las skills ayudan al agente, pero su ausencia no invalida el proyecto)
STACK_PROFILE=".claude/stack-profile.md"
STACK_FP=$(bash scripts/detect-stack --fingerprint 2>/dev/null || echo "error")

if [ "$STACK_FP" = "error" ]; then
  warn "No se pudo detectar el stack con scripts/detect-stack"
elif [ ! -f "$STACK_PROFILE" ]; then
  if [ "$STACK_FP" = "none" ]; then
    ok "Sin manifiestos de stack todavía (perfil de skills no requerido)"
  else
    warn "Stack sin perfil de skills ($(bash scripts/detect-stack --summary)). Ejecuta la skill harness-stack-skills"
  fi
else
  PROFILE_FP=$(sed -n 's/^fingerprint:[[:space:]]*\([A-Za-z0-9]*\).*/\1/p' "$STACK_PROFILE" | head -n 1)
  PROFILE_STATUS=$(sed -n 's/^status:[[:space:]]*\([a-z]*\).*/\1/p' "$STACK_PROFILE" | head -n 1)
  PROFILE_MODE=$(sed -n 's/^mode:[[:space:]]*\([a-z]*\).*/\1/p' "$STACK_PROFILE" | head -n 1)
  if [ "$STACK_DECISION" = "migrating" ] && [ "$PROFILE_MODE" = "migration" ]; then
    # Durante la migración el stack cambia en cada fase; el perfil cubre el destino
    if [ "$PROFILE_STATUS" = "proposed" ]; then
      warn "Propuesta de skills para la migración esperando aprobación humana en ${STACK_PROFILE}"
    else
      ok "Perfil de skills en modo migración (se revisa al cerrar migracion-limpieza)"
    fi
  elif [ "$STACK_DECISION" = "migrating" ]; then
    warn "Migración aprobada sin skills para el stack destino. Ejecuta la skill harness-stack-skills (modo migración)"
  elif [ "$PROFILE_FP" != "$STACK_FP" ]; then
    warn "El stack cambió desde el último perfil de skills. Ejecuta la skill harness-stack-skills"
  elif [ "$PROFILE_STATUS" = "proposed" ]; then
    warn "Propuesta de skills esperando aprobación humana en ${STACK_PROFILE}"
  else
    ok "Perfil de skills al día con el stack"
  fi
fi

# Decisión de stack (docs/stack.md): gate antes de implementar
case "$STACK_DECISION" in
  approved|kept|migrating)
    grep -Eq '^[[:space:]]*-[[:space:]]*\[[xX]\][[:space:]]+Aprobado por humano[[:space:]]+\(fecha:[[:space:]]*[0-9]{4}-[0-9]{2}-[0-9]{2}\)' docs/stack.md ||
      fail "docs/stack.md tiene status: ${STACK_DECISION} pero falta la aprobación humana marcada con fecha AAAA-MM-DD"
    if [ "$STACK_DECISION" = "migrating" ]; then
      # El stack cambia en cada fase: no se compara la huella hasta terminar
      ok "Migración de stack en curso (docs/stack.md §6). Al cerrar migracion-limpieza, harness-stack-advisor la da por terminada"
    elif [ "$STACK_FP" != "error" ] && [ -n "$DECISION_FP" ] && [ "$DECISION_FP" != "$STACK_FP" ]; then
      warn "El stack instalado cambió desde la decisión de docs/stack.md. Revísalo con la skill harness-stack-advisor"
    else
      ok "Stack decidido (docs/stack.md: ${STACK_DECISION})"
    fi
    ;;
  proposed)
    warn "Propuesta de stack esperando aprobación humana en docs/stack.md"
    ;;
  pending|"")
    if [ "$STACK_FP" = "none" ]; then
      warn "Sin stack decidido. Si partes de una idea, pide al leader la skill harness-stack-advisor"
    else
      warn "Stack sin diagnosticar: ejecuta la skill harness-stack-advisor, o marca status: kept con aprobación para conservarlo tal cual"
    fi
    ;;
  *)
    fail "docs/stack.md: status '${STACK_DECISION}' desconocido (pending | proposed | approved | kept | migrating)"
    ;;
esac
if [ "$IN_PROGRESS" != "0" ] && [ "$STACK_DECISION" != "approved" ] && [ "$STACK_DECISION" != "kept" ] &&
  [ "$STACK_DECISION" != "migrating" ]; then
  CURRENT_FEATURE=$("${FEATURE_QUERY[@]}" first in_progress name)
  if [ -n "$STACK_EXEMPT" ] && [ "$STACK_EXEMPT" = "$CURRENT_FEATURE" ]; then
    warn "La feature '${CURRENT_FEATURE}' empezó antes del gate de stack (exenta). Decide el stack con harness-stack-advisor antes de la siguiente"
  else
    fail "Hay una feature in_progress sin decisión de stack aprobada. Resuelve docs/stack.md (harness-stack-advisor) antes de implementar"
  fi
fi

# Higiene del stack: pnpm en JS/TS, lockfile único, versiones fijadas (solo avisa)
while IFS= read -r line; do
  case "$line" in
    "OK "*) ok "Stack: ${line#OK }" ;;
    "AVISO "*) warn "Stack: ${line#AVISO }" ;;
  esac
done < <(bash scripts/stack-check 2>/dev/null || true)

# Mapas del proyecto: grafo para la IA y diagramas para personas (solo avisa)
while IFS= read -r line; do
  case "$line" in
    "OK "*) ok "Mapas: ${line#OK }" ;;
    "AVISO "*) warn "Mapas: ${line#AVISO }" ;;
  esac
done < <(bash scripts/project-maps status 2>/dev/null || true)

if [ "$harness_only" = true ]; then
  ok "Estado del harness verificado (${DONE_COUNT}/${TOTAL} features completadas)."
  exit 0
fi

# ── 5. BUILD ─────────────────────────────────
echo ""
echo "→ Build..."
if [ -n "$BUILD_CMD" ]; then
  step_start=$SECONDS
  eval "$BUILD_CMD" 2>&1
  ok "Build exitoso ($((SECONDS - step_start)) s)"
else
  warn "BUILD_CMD vacío en init.config.sh — se salta build"
fi

# ── 6. TESTS ─────────────────────────────────
echo ""
echo "→ Ejecutando tests..."
if [ -n "$TEST_CMD" ]; then
  step_start=$SECONDS
  eval "$TEST_CMD" 2>&1
  ok "Tests pasados ($((SECONDS - step_start)) s)"
else
  warn "TEST_CMD vacío en init.config.sh — se salta tests"
fi

if [ -n "$LINT_CMD" ]; then
  echo ""
  echo "→ Lint..."
  eval "$LINT_CMD" 2>&1
  ok "Lint sin errores"
else
  warn "LINT_CMD vacío en init.config.sh — se salta lint"
fi

if [ -n "${FORMAT_CMD:-}" ]; then
  echo ""
  echo "→ Formato..."
  eval "$FORMAT_CMD" 2>&1 ||
    fail "Hay código sin formato. Ejecuta: bash scripts/format (skill harness-code-format)"
  ok "Código con formato"
else
  warn "FORMAT_CMD vacío en init.config.sh — se salta la comprobación de formato (el hook sí formatea lo que edita el agente)"
fi

if [ -n "$TYPECHECK_CMD" ]; then
  echo ""
  echo "→ Typecheck..."
  eval "$TYPECHECK_CMD" 2>&1
  ok "Typecheck sin errores"
else
  warn "TYPECHECK_CMD vacío en init.config.sh — se salta typecheck"
fi

if [ -n "${AUDIT_CMD:-}" ]; then
  echo ""
  echo "→ Auditoría de dependencias..."
  # init.config.sh se carga sin exportar: el auditor es otro proceso
  [ -z "${AUDIT_LEVEL:-}" ] || export AUDIT_LEVEL
  (eval "$AUDIT_CMD") 2>&1 ||
    fail "Vulnerabilidades en dependencias sin aceptar. Usa la skill security-vuln-patch para triarlas y parchearlas"
  ok "Sin vulnerabilidades sobre el umbral (o solo riesgos aceptados y vigentes)"
else
  warn "AUDIT_CMD vacío en init.config.sh — se salta auditoría de dependencias"
fi

# ── 7. RESUMEN ───────────────────────────────
echo ""
echo "══════════════════════════════════════════"

PENDING_COUNT=$("${FEATURE_QUERY[@]}" count pending)

echo -e "${GREEN}✅ Todo verde. Listo para trabajar.${NC}"
echo ""
echo "  Features: ${DONE_COUNT}/${TOTAL} completadas | ${PENDING_COUNT} pendientes"
echo ""

if [ "$PENDING_COUNT" -gt 0 ]; then
  echo "  Próxima feature:"
  NEXT_ID=$("${FEATURE_QUERY[@]}" first pending id)
  NEXT_NAME=$("${FEATURE_QUERY[@]}" first pending name)
  NEXT_PRIORITY=$("${FEATURE_QUERY[@]}" first pending priority)
  echo "  [#${NEXT_ID}] ${NEXT_NAME} (${NEXT_PRIORITY:-sin prioridad})"
fi

echo ""
