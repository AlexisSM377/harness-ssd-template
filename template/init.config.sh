#!/usr/bin/env bash
# init.config.sh — Comandos específicos del proyecto. Editar al instalar.

PROJECT_NAME="{{PROJECT_NAME}}"

# Binarios del stack que deben existir en PATH. El harness detecta
# automáticamente node o python3 para validar feature_list.json. Si falta
# alguno, bash scripts/setup-tools dice cómo instalarlo (--install lo hace).
REQUIRED_TOOLS=()

# Rama principal. El trabajo se hace en una rama de prueba (harness branch) y pasa
# a la principal probado y autorizado (harness publish). Se detecta main o
# master; indícala si tiene otro nombre. Con PROTECT_MAIN=0 no se vigila.
# MAIN_BRANCH="develop"
# PROTECT_MAIN=0

# Durante el desarrollo nadie prepara imágenes ni publicaciones: el código se
# compila y se prueba en local. Actívalo cuando quieras desplegar.
# DEPLOY_ENABLED=1

# Features en in_progress a la vez en esta copia del proyecto. Por defecto 1.
# Lo sube solo el humano, si decide llevar varias en paralelo: cada una en su
# rama y su copia, con su propio implementer y reviewer. Con scripts/agent-team
# no hace falta: cada agente ya tiene su copia.
# MAX_IN_PROGRESS=2

# scripts/agent-team no crea otra copia si el disco libre baja de este mínimo,
# en MiB (por defecto 2048; 0 lo desactiva). Súbelo si cada copia instala o
# compila mucho.
# MIN_FREE_DISK_MIB=10240
# Margen adicional por plaza del equipo en cada volumen comprobado.
# WORKTREE_GROWTH_MIB=512
# Reserva mínima por plaza con el modo auto, incluso en la primera compilación.
# WORKTREE_GROWTH_FLOOR_MIB=1024
# También admite auto para aprender de los picos de las últimas copias cerradas.

# Límites de ocupación total por trabajo. Cero desactiva el límite concreto.
# El supervisor comprueba el espacio y estos tamaños durante install e init.sh.
# TEAM_WORKTREE_LIMIT_MIB=8192
# TEAM_OUTPUT_LIMIT_MIB=4096
# Los informes y parches de hooks se suman entre intentos. Heredan TEAM_OUTPUT_LIMIT_MIB
# si existe. En otro caso el límite es 256 MiB. Cero desactiva ese tope.
# TEAM_HOOK_OUTPUT_LIMIT_MIB=256
# Lo mismo con la memoria disponible para lanzar otro agente, en MiB (por
# defecto 1024; 0 lo desactiva). Además, nunca va más de un agente por núcleo.
# MIN_FREE_RAM_MIB=4096
# Rondas de corrección por feature antes de pararla y preguntarte (por
# defecto 3, o 2 con eco). Es el tope de gasto: cada ronda es otro agente
# trabajando. Lo aplica agent-team y lo sigue el leader al trabajar sin equipo.
# MAX_FIX_ROUNDS=2
# Objetivo de contexto por encargo, en tokens aproximados. 0 elimina el objetivo.
# TEAM_CONTEXT_BUDGET=2000

# Límite por registro de paso en modo compacto, en KiB.
# LOG_MAX_KIB=4096

# Presupuesto independiente por informe de Cargo, Vitest y JUnit combinado.
# merge-junit lo aplica a la suma de entradas y también al XML final.
# TEST_REPORT_MAX_KIB=16384

# El presupuesto compartido se ajusta por defecto a CPU, RAM y disco.
# No cambia HARNESS_PROFILE. Para fijar un límite usa eco, balanced o
# performance. Para desactivarlo usa off. Ver docs/resources.md.
# HARNESS_RESOURCE_PROFILE=auto
# HARNESS_RESOURCE_WAIT_SECONDS=60
# HARNESS_RESOURCE_RAM_MIB=1024
# HARNESS_RESOURCE_DISK_MIB=2048
# Crecimiento por plaza en auto. Con un perfil manual el valor inicial es 0.
# HARNESS_RESOURCE_GROWTH_MIB=1024
# HARNESS_RESOURCE_LOAD_PERCENT=0

# Máximo opcional de trabajos en copias del equipo (Cargo, CMake y comandos
# que lean HARNESS_BUILD_JOBS). Límites por proceso, 0 los desactiva.
# WORKER_JOBS=1
# WORKER_CPU_SECONDS=0
# WORKER_VMEM_MIB=0

# Variables de entorno críticas, ej: ("DATABASE_URL" "JWT_SECRET")
REQUIRED_ENV_VARS=()

# Comandos del stack. Vacío = saltar con aviso. Rellenar cuando el proyecto
# tenga manifest. Ejemplo NestJS/pnpm:
#   REQUIRED_TOOLS=("node" "pnpm")
#   INSTALL_CMD="pnpm install"
#   BUILD_CMD="pnpm run build"
#   TEST_REPORT_FORMAT="jest"
#   TEST_CMD='pnpm exec jest --ci --json --outputFile="$HARNESS_TEST_REPORT"'
#   LINT_CMD="pnpm run lint"
#   TYPECHECK_CMD="pnpm exec tsc --noEmit"
#   FORMAT_CMD="bash scripts/format --check"
#   AUDIT_CMD="bash scripts/audit-deps"   # usa red; ver scripts/audit-deps --help
INSTALL_CMD=""
BUILD_CMD=""
# Si test es obligatorio, el adaptador TEST_CMD debe propagar los fallos
# y escribir un informe nuevo en "$HARNESS_TEST_REPORT". Formatos tap
# (predeterminado), jest, junit, trx o go-json. Ejemplos en docs/verification.md.
# TEST_REPORT_FORMAT="tap"
TEST_CMD=""
# Solo para desarrollo y revisión. TEST_CMD sigue siendo la suite completa.
# Indica los directorios relativos al proyecto y los comandos independientes.
# FRONTEND_DIRS="frontend web apps/frontend apps/web"
# BACKEND_DIRS="backend api apps/backend apps/api"
# FRONTEND_TEST_CMD='bash scripts/test-web'
# BACKEND_TEST_CMD='bash scripts/test-api'
# FRONTEND_TEST_FORMAT=junit
# BACKEND_TEST_FORMAT=tap
# El adaptador scripts/test-cargo-vitest ya identifica ambas partes.
LINT_CMD=""
TYPECHECK_CMD=""

# Perfil del proyecto (lo decide el humano): eco, lite, standard o full. Se
# cambia aquí o con: bash scripts/harness profile <perfil>. Cada uno
# exige un mínimo de controles, que se suma a REQUIRED_CHECKS:
#   eco y lite: test · standard: build test
#   full: build test lint typecheck format audit
# eco es para avanzar rápido con pocos tokens: prueba lo afectado, no repite lo
# que ya pasó con el mismo código y resume la salida. Al integrar y en CI se
# ejecuta todo. El ritmo de cada rol está en docs/eco.md.
# Vacío = como siempre. Con full, scripts/agent-team no deja que revise la
# feature el mismo agente que la implementó.
HARNESS_PROFILE=""
# Rutas en las que un error sale caro (autenticación, permisos, migraciones,
# pagos): si la rama de una feature toca alguna, agent-team la prueba y la
# revisa con perfil full aunque el proyecto tenga otro. Globs separados por
# espacios, por ejemplo:
# CRITICAL_PATHS="src/auth/* database/migrations/* src/billing/*"
CRITICAL_PATHS=""

# Controles obligatorios (los decide el humano). Vacío = como siempre: un
# comando vacío solo avisa y init.sh puede quedar en verde sin tests. Con un
# control aquí, dejar su comando vacío hace fallar init.sh. Valores: install
# build test lint typecheck format audit. Recomendado en cuanto haya tests:
# REQUIRED_CHECKS="test"
REQUIRED_CHECKS=""

# Recibos: los pasos de esta lista no se repiten si ya pasaron con el mismo
# código (versionado, cambiado y nuevo), el mismo comando y el mismo perfil.
# Ahorra tiempo en las vueltas de un agente. Nunca se usan en CI, con perfil
# full, con HARNESS_FRESH=1 ni al integrar con agent-team. El revisor solo los
# usa en eco, que activa los cuatro pasos por defecto (RESULT_CACHE="" lo evita).
# No ven variables de entorno ni archivos ignorados por git (.env).
# Valores: build test lint typecheck.
# RESULT_CACHE="lint typecheck test"
# Excluye pasos con entradas externas, incluso si figuran en RESULT_CACHE.
# EXTERNAL_INPUT_CHECKS="test"
# Entradas reproducibles para recibos. Ejecutables por nombre y un archivo por línea.
# RECEIPT_TOOLS="node python3"
# RECEIPT_FILES="config/toolchain.txt"
# Evidencia por caso para todos los cierres (auto respeta la cabecera de cada spec).
# HARNESS_EVIDENCE=auto
# Mapa de consumidores docs/test-modules.json en lugar de áreas, con IMPACT_TEST_CMD.
# TEST_MODULES=1

# Aprobación firmada (opcional): identidades (correo del firmante) que pueden
# aprobar specs. Con esto, la línea «Aprobado por humano» solo vale si entró en
# un commit con firma válida (git commit -S) de alguna de ellas. Necesita git
# configurado para verificar firmas (gpg, o gpg.ssh.allowedSignersFile con SSH).
# APPROVERS="tu-correo@ejemplo.com"

# Formato del código (skill harness-code-format). El hook .claude/hooks/format
# ya formatea cada archivo que edita el agente; esto comprueba el proyecto
# entero en init.sh y en CI. Actívalo después de formatearlo una vez:
#   FORMAT_CMD="bash scripts/format --check"
FORMAT_CMD=""
# Rutas propias que no se formatean (patrones separados por espacios):
# FORMAT_EXCLUDE="src/generated/* legacy/*"

# Mapas del proyecto (skill docs-project-maps). Opcional: si no se definen,
# scripts/project-maps usa estos valores. Cambiar GRAPH_BUILD_CMD para incluir
# docs o PDFs ENVÍA ese contenido a un modelo; por defecto solo se lee código.
# GRAPH_BUILD_CMD="GRAPHIFY_BACKEND=none graphify extract . --code-only && GRAPHIFY_BACKEND=none graphify cluster-only ."
# GRAPH_UPDATE_CMD="GRAPHIFY_BACKEND=none graphify update ."
# Archivos que parecen secretos pero se versionan por convención del framework
# y no contienen credenciales reales (rutas exactas, separadas por espacios):
# SECRETS_ALLOW=".env .env.test"

# MAPS_ANALYSIS_LANGUAGE="ts"   # ts|py|java|go|rust|c|cpp (si no, se deduce del stack)
# MAPS_ANALYSIS_CONFIG="docs/maps/analysis.config.json"  # umbrales y reglas de archify code-analysis

# Auditoría de vulnerabilidades en dependencias. Vacío = saltar con aviso.
# Si se rellena, una vulnerabilidad sobre AUDIT_LEVEL bloquea ./init.sh
# (y por tanto la entrega y la revisión). AUDIT_LEVEL por defecto: high.
AUDIT_CMD=""
# Carpetas que scripts/audit-deps no audita, p. ej. código heredado de solo
# lectura que no puedes parchear (patrones separados por espacios). La
# auditoría dice siempre qué se saltó:
# AUDIT_EXCLUDE="legacy/*"

# Límites conjuntos opcionales. Requieren Linux, systemd de usuario,
# cgroup v2 y una sesión de Herdr iniciada por el coordinador.
# TEAM_CPU_PERCENT=150
# TEAM_MEMORY_MIB=4096
# TEAM_TASKS_MAX=256

# Selección solo para el ciclo local de desarrollo. Mapa docs/test-impact.tsv.
# TEST_IMPACT_BASE=HEAD
# IMPACT_TEST_CMD='set -o pipefail; node --test --test-reporter=tap >"$HARNESS_TEST_REPORT"'

# El registro es automático en suscripción y opcional en modo externo.
# TEAM_TRACK_USAGE=1

# Presupuestos de admisión y reservas por ronda (micro-USD y tokens).
# TEAM_BUDGET_PERIOD=project
# TEAM_TOKEN_BUDGET=100000
# ROUND_TOKEN_RESERVE=10000
# TEAM_COST_BUDGET_MICRO_USD=5000000
# ROUND_COST_RESERVE_MICRO_USD=500000

# Una carpeta de caché existente por línea. El equipo verifica el espacio
# libre de cada una antes de lanzar trabajo. No las limpia.
# TEAM_CACHE_DIRS="$HOME/.cache"

# Opcional. Al ejecutar team cleanup, retirar solo salidas registradas de
# ejecuciones cerradas desde hace estas horas. Cero desactiva esta opción.
# ARTIFACT_RETENTION_HOURS=0

# OmniRoute es opcional y viene desactivado: solo sirve para sumar Kilo Code al
# equipo. Se cambia aquí o con: bash scripts/harness omniroute on|off
# OMNIROUTE_ENABLED=1

# Integraciones opcionales. Ver docs/providers.md. Guarda las claves fuera del proyecto.
# TEAM_MODEL_ROUTING=1

# Permite subir un nivel de modelo tras dos fallos en las tres rondas
# comparables más recientes. Puede consumir más cuota.
# TEAM_ADAPTIVE_ROUTING=1
# TEAM_RECEIPT_DIR="$HOME/.local/share/mi-proyecto/recibos"
# HARNESS_SCCACHE=1
# HARNESS_SCCACHE_DIR="$HOME/.cache/mi-proyecto-sccache"
# HARNESS_SCCACHE_SIZE=1G

# Suscripciones y admisión adaptable. Ver docs/providers.md.
# En modo de suscripción la concurrencia baja al subir la carga o faltar RAM.
# TEAM_RAM_PER_AGENT_MIB=512
# TEAM_LOAD_CEILING_PERCENT=90
