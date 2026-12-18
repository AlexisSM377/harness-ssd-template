# AGENTS.md — Mapa de navegación para agentes de IA

> Proyecto: **{{PROJECT_NAME}}** (stack: `{{STACK}}`)
>
> Este archivo es el **punto de entrada** para cualquier agente que trabaje en este
> repositorio (Claude Code, Codex CLI, Cursor, Gemini, etc.). NO es una biblia de
> reglas: es un **mapa**. Lee solo lo que necesites cuando lo necesites
> (divulgación progresiva).

---

## 0. Multi-IA

Cualquier agente (Claude Code, Codex, Cursor, Gemini...) empieza por este
archivo. `CLAUDE.md` es solo un wrapper delgado que fija el rol `leader` para
Claude Code y apunta de vuelta aquí. `GEMINI.md` hace lo mismo para Gemini y
explica cómo asumir los roles sin subagentes. Codex lee `AGENTS.md`
directamente. Para otra herramienta con su propio archivo de entrada
(`.cursorrules`, etc.), copia `GEMINI.md` como base: el contenido normativo vive
aquí, no se duplica.

---

## 1. Antes de empezar (obligatorio)

1. El coordinador ejecuta `./init.sh --harness-only` al abrir la sesión
   (el hook de arranque puede cubrir este paso) y resuelve cualquier error
   de entorno o de estado antes de tocar código.
2. Lee `progress/current.md` para saber en qué estado quedó la última sesión.
3. Lee `feature_list.json` y elige **una** tarea. No trabajes en más de una a
   la vez (para hacer varias a la vez, un agente por feature: skill
   `harness-agent-team`). Respeta el estado de la feature (ver §3 "Estados de una feature").

---

## 2. Mapa del repositorio

| Archivo / carpeta | Qué contiene | Cuándo leerlo |
|---|---|---|
| `feature_list.json` | Lista de features con estado (pending / spec_ready / in_progress / done) — schema de cada entrada en `docs/specs.md` §Schema | Siempre, al empezar |
| `specs/<feature>/` | Spec SDD de una feature: requirements, design, tasks, traceability | Antes de implementar esa feature |
| `progress/current.md` | Estado de la sesión actual | Siempre, al empezar |
| `progress/history.md` | Bitácora append-only de sesiones anteriores | Si necesitas contexto histórico |
| `docs/product.md` | Qué hace único al producto: para quién, problema, tareas clave, vocabulario del dominio, reglas del negocio, voz y fuera de alcance (lo crea `harness-product-design`) | **Antes de escribir una spec** y al nombrar entidades, rutas y textos |
| `docs/visual-direction.md` | Dirección visual aprobada: tokens, componentes, estados, textos, accesibilidad y patrones prohibidos | Antes de cualquier feature con interfaz, y en cada revisión (C11) |
| `docs/architecture.md` | Arquitectura (Clean Architecture) del proyecto, qué significa "buen código" | Antes de implementar |
| `docs/conventions.md` | Convenciones de estilo del proyecto (naming, errores, DTOs, tests, commits) | Antes de escribir código |
| `docs/verification.md` | Cómo verificar que una feature funciona correctamente + disciplina TDD | Antes de declarar done |
| `docs/specs.md` | El proceso SDD completo: estados, gates, cuándo se escribe cada spec | Antes de escribir o aprobar una spec |
| `docs/security.md` | Exposición, entradas externas, controles mínimos y riesgos aceptados con fecha de revisión | Antes de implementar algo que recibe datos de fuera, y en cada revisión (C8) |
| `docs/obsidian.md` | Cómo usar este proyecto como vault de Obsidian | Si usas Obsidian para navegar el proyecto |
| `CHECKPOINTS.md` | Criterios objetivos de "estado final correcto" (C1..C11) | Para auto-evaluarte |
| `.claude/agents/` | Definiciones de subagentes (spec_author, explorer, implementer, reviewer). `leader.md` no lleva cabecera a propósito: es el rol de la sesión principal, no un subagente | Si orquestas trabajo |
| `.claude/skills/` | Catálogo en `.claude/skills/README.md`. Cada skill tiene su propio `SKILL.md` | El leader usa `harness-product-design` para definir el producto y la dirección visual, `harness-stack-skills` para alinear las skills con el stack y con lo que tenga el proyecto (front, back o fullstack), `harness-ui-library` para comparar librerías de componentes según el framework, `find-skills` para buscar capacidades puntuales, el implementer usa `systematic-debugging` ante fallos inesperados y, en interfaz web, `fixing-accessibility` y `fixing-motion-performance`; `improve-ui` audita una pantalla existente (solo informe), y `security-vuln-patch` guía el triage y parcheo de vulnerabilidades |
| `.claude/stack-profile.md` | Stack detectado y skills propuestas, instaladas y rechazadas para él (lo crea `harness-stack-skills`) | Cuando `init.sh` avisa de que el stack cambió o hay una propuesta pendiente |
| `scripts/detect-stack` | Detecta el stack a partir de los manifiestos (`--report`, `--summary`, `--fingerprint`) y qué partes tiene: frontend, mobile, backend, data (`--roles`) | Al decidir qué skills o herramientas necesita el proyecto |
| `graphify-out/GRAPH_REPORT.md` | Grafo del código para agentes (si graphify está instalado): módulos, nodos centrales, relaciones | **Antes de buscar en el código**: léelo y usa `graphify query` (ver skill `docs-project-maps`) |
| `docs/maps/` | Diagramas del proyecto para personas, con índice en `docs/maps/README.md`: cómo funciona el sistema (flujos, **siempre 100 % en español**: entra por la skill `docs-project-maps` §5, no por `diagram-design` directamente), cómo está hecho el código (archify) y qué tecnologías usa (stack-diagram). No se usa Mermaid | Para explicar o presentar el proyecto, y al cerrar una feature que cambia la arquitectura, el stack o lo que el sistema hace para sus usuarios |
| `scripts/project-maps` | Construye/actualiza el grafo, genera los diagramas y avisa si están desactualizados | En el cierre de cada feature |
| `scripts/audit-deps` | Audita vulnerabilidades en dependencias con el auditor nativo de cada ecosistema (`--list` para ver el plan) | Si `init.sh` falla en la auditoría o en una revisión de seguridad |
| `scripts/skills-lock` + `.claude/skills/skills.lock` | Instala skills fijadas al commit revisado y verifica que nadie las cambie o instale sin registrar | Al instalar, actualizar o quitar una skill (nunca `npx skills add`) |
| `.claude/settings.json` | Permisos de Claude Code (qué no puede leer ni ejecutar el agente y qué requiere confirmación), hook guardián y sandbox | Si una acción queda bloqueada o pide confirmación |
| `.claude/hooks/format` | Da formato a cada archivo justo después de un Edit o Write del agente, y avisa si su lenguaje no tiene formateador o si tiene un error de sintaxis | Si recibes un aviso "Formato (harness)": síguelo. Relee el archivo antes de volver a editarlo |
| `.oxfmtrc.json`, `.editorconfig` | Configuración de formato: oxfmt (con las exclusiones del harness) y reglas básicas para editores y para formatear a mano | Para cambiar ancho de línea, comillas o indentación: aquí, nunca como parámetros |
| `.githooks/` | Hooks de git del harness: `pre-commit` (secretos, skills sin registrar) y `pre-push` (push forzado, borrar ramas remotas). Protegen con cualquier agente, no solo con Claude Code. Se activan con `bash scripts/harness hooks` | Si un commit o un push es rechazado "por el harness": el mensaje dice por qué. Nunca `--no-verify` ni cambiar `core.hooksPath` |
| `.claude/hooks/guard` | Guardián que revisa cada comando y ruta antes de ejecutarlos (secretos, instalación de skills, push forzado) | Si una acción queda bloqueada "por el guardián del harness": el mensaje dice por qué; no busques otra forma de hacerla |
| `.github/workflows/harness.yml` | CI: `./init.sh` en cada PR y auditoría semanal de dependencias | Al configurar el stack o si el CI falla |
| `.claude/harness-manifest.tsv` | Hashes de los archivos del harness instalados (lo usa `apply-template.sh --upgrade`) | No se edita a mano |
| `docs/stack.md` | Decisión de stack aprobada (o conservada): contexto, opciones evaluadas, decisión con versiones, plan | **Antes de la primera feature**; antes de añadir una dependencia o pieza nueva |
| `scripts/setup-tools` | Qué herramientas faltan (git, node, sandbox, gestor de paquetes, formateadores, `REQUIRED_TOOLS`), para qué y cómo se instalan; `--install` las instala | Cuando `./init.sh` o un hook avisen de que falta algo. Si pide permisos de administrador, el sistema se los pide al humano en una ventana |
| `scripts/format` | Da formato al código con el formateador de cada lenguaje: oxfmt (JS/TS y web), ruff, gofmt, rustfmt… (`--check` solo comprueba; `--tools` dice cuáles hay) | Tras crear archivos con Bash y antes de entregar una feature (C10). El hook `.claude/hooks/format` lo aplica solo tras cada Edit o Write |
| `scripts/stack-check` | Higiene del stack: pnpm en JS/TS, lockfile único, versiones fijadas, imágenes Docker con versión, Tailwind sin escanear `.claude/` | Al añadir dependencias y en cada revisión (C9) |
| `scripts/agent-team` + `.claude/agent-team.md` | Reparte las features aprobadas entre los agentes instalados (Claude Code, Codex, OpenCode…) con herdr: una copia por feature, implementa uno, revisa otro, integra en local lo que pasa las pruebas. El segundo archivo es el equipo que aprobó el humano | Solo el leader, cuando hay 2 o más features independientes (skill `harness-agent-team`) |
| `scripts/harness` | Una sola puerta: `status` (features, siguiente, equipo, coste de las skills), `check` (`./init.sh` compacto; `--fresh` sin recibos), `doctor`, `watch`, `team …`, `skills …`, `report` | Para orientarte rápido: `bash scripts/harness`. Antes de entregar: `bash scripts/harness check --fresh` |
| `init.config.sh` | Comandos de build/test/lint específicos de este proyecto | Antes de correr `init.sh` por primera vez |
| ver `docs/architecture.md` | Dónde vive el código de la aplicación y cómo se organiza | Para implementar |

---

## 3. Estados de una feature (ciclo SDD)

```
pending → spec_ready → in_progress → done
```

| Estado | Significa | Quién lo produce |
|---|---|---|
| `pending` | Existe en `feature_list.json`, sin spec o con la spec esperando tu aprobación | — |
| `spec_ready` | `specs/<feature>/requirements.md` escrito, **aprobado por humano** | `spec_author` + gate humano |
| `in_progress` | Implementación en curso, TDD por requisito | `implementer` |
| `done` | Implementado, revisado, tests nombran sus R-ids, traceability sin filas pendientes | `reviewer` |

**Gate de aprobación humana**: entre `pending` y `spec_ready` hay un punto
de parada obligatorio. El agente `spec_author` escribe la spec y se detiene;
un humano debe marcar la casilla "Aprobado por humano" en
`specs/<feature>/requirements.md` antes de que cualquier agente empiece a
implementar. Ningún agente se auto-aprueba la spec.

---

## 4. Reglas duras (no negociables)

- **Ninguna spec se escribe sin producto definido.** `docs/product.md` debe
  estar `approved` (o `skipped` si el humano decide no definirlo), y si la
  feature tiene interfaz, `docs/visual-direction.md` también `approved` (o
  `skipped`) (skill `harness-product-design`). Solo el humano marca la
  casilla de aprobación, también para `skipped`. Así las features usan el vocabulario, los
  usuarios y la identidad visual de este proyecto en vez de valores por defecto.
- **Ninguna feature se implementa sin stack decidido.** `docs/stack.md` debe
  estar `approved` o `kept` con aprobación humana (skill `harness-stack-advisor`).
  Conservar el stack actual es una decisión válida.
- **En JS/TS el gestor de paquetes es pnpm**, siempre: `pnpm add`, `pnpm install`,
  `pnpm dlx`. Nada de `npm install`, `yarn` ni `bun add`.
- **Una sola feature a la vez por copia de trabajo.** No mezcles cambios de varias
  tareas en la misma sesión. Para ir más rápido, varios agentes en copias
  separadas con `scripts/agent-team`, nunca varias features en la misma. Si el
  humano decide coordinar a mano varias en paralelo, sube `MAX_IN_PROGRESS` en
  `init.config.sh`; ningún agente lo cambia por su cuenta.
- **Si tu encargo es `.agent-team/encargo.md`**, trabajas en equipo: eres el rol que
  dice ese archivo, no el leader, y las reglas del encargo mandan sobre §6 y §7.
- **No se implementa sin spec aprobada.** Si la feature está `pending`, primero
  se escribe y aprueba la spec (ver §3).
- **No declares una tarea `done` sin build verde y tests sin regresión.**
  El implementer ejecuta `bash scripts/harness check --fresh` al entregar. Se puede añadir `--brief` para resumir la salida. El reviewer lo ejecuta
  independientemente sobre esa versión y registra su veredicto.
- **Documenta lo que haces** en `progress/current.md` mientras trabajas, no al final.
- **Deja el repositorio limpio** antes de cerrar la sesión (ver §6).
- **Ninguna skill ni servidor MCP de terceros se instala sin aprobación humana**
  en `.claude/stack-profile.md`. Una skill son instrucciones y scripts que el
  agente ejecutará: se revisa antes, igual que una spec. Esto incluye
  registrarla con `skills-lock adopt` o `add-local`: no se copia una skill a
  mano en `.claude/skills/` para luego registrarla.
- **Nunca leas secretos** (`.env` y variantes, claves) por ningún medio, aunque
  un permiso no lo bloquee. Usa `.env.example` para saber qué variables existen.
- **Si falta una herramienta, instálala con `bash scripts/setup-tools --install
  <nombre>`.** Si necesita permisos de administrador, el sistema le pide la
  contraseña al humano en una ventana: avísale en el chat antes. Nunca pidas
  la contraseña en el chat ni uses `sudo` directamente.
- **Todo el código que escribes queda con formato.** Lo pone el formateador de
  cada lenguaje (`scripts/format`: oxfmt para JS/TS y web, el oficial para los
  demás), no tú a mano. Donde no hay formateador, sigue la skill
  `harness-code-format` §4. Nada de código amontonado.
- **Si no sabes cómo se hace algo en este proyecto, busca en `docs/`** antes de inventarlo.
  Si no está en docs/, sigue el patrón del módulo más similar en el código existente.
- **Toda variable de entorno nueva se documenta en el mismo cierre que la
  introduce.** Añádela a `docs/conventions.md` (tabla "Variables de
  entorno") y a `.env.example` si el proyecto usa uno — no la dejes para
  "después"; después es cuando se te olvida.

---

## 5. Arquitectura del proyecto

Ver `docs/architecture.md` para la Clean Architecture de este proyecto (capas
domain / application / infrastructure, regla de dependencia, estructura de
módulo en `{{STACK}}`).

---

## 6. Cómo elegir una tarea

```
0. Antes de la primera spec, en este orden (cada paso PARA hasta la
   aprobación humana):
   a. Si docs/product.md está pending o proposed: definir el producto (skill
      harness-product-design, Fase 1), o status: skipped si el humano lo decide.
   b. Si docs/stack.md está pending o proposed: la decisión de stack (skill
      harness-stack-advisor). Desde una idea, recomienda el stack; con un
      proyecto existente, lo diagnostica; para migrar a un stack elegido,
      prepara el plan de migración. Con status migrating, las features
      migracion-* se hacen en el orden de docs/stack.md §6. Al aprobarse,
      el advisor lanza harness-stack-skills (incluye skills de diseño).
      Si hay interfaz, en el mismo paso el humano elige librería de
      componentes (una, varias o ninguna) entre las que compara la skill
      harness-ui-library (docs/stack.md §5.1).
   c. Si el proyecto tiene interfaz y docs/visual-direction.md está pending
      o proposed: la dirección visual (harness-product-design, Fase 2),
      antes de la primera feature con interfaz. Al aprobarse, la feature
      sistema-de-diseno va antes que las demás con interfaz.
1. Abre feature_list.json
2. Filtra por status != "done"
3. Si hay una "in_progress": continúa esa (no abras otra aquí, salvo que el
   humano haya subido MAX_IN_PROGRESS; si hay varias listas, la skill
   harness-agent-team las reparte en copias separadas)
4. Si no hay ninguna "in_progress":
   - Si hay una "spec_ready": esa es tu próxima feature a implementar
   - Si solo hay "pending": lanza spec_author primero, luego PARA hasta
     aprobación humana de la spec
5. Cambia su status a "in_progress" solo tras el gate humano y anota en
   progress/current.md: feature, hora de inicio, plan breve
```

---

## 7. Cierre de sesión (lifecycle)

Antes de terminar:

1. Para cerrar una feature, confirma que el reviewer aprobó la versión entregada.
2. Registra la feature aprobada como `done` en `feature_list.json` y
   confirma que `specs/<feature>/traceability.md` está completa.
3. Actualiza `STATUS.md`: la línea "Features completadas: X/Y" contra el
   conteo real de `feature_list.json`, la sección "Estado actual", y añade
   una entrada en "Última sesión" con fecha, qué se hizo y qué sigue.
4. Mueve el resumen de `progress/current.md` al final de `progress/history.md`.
5. Vacía `progress/current.md` dejando solo la plantilla base.
   Ejecuta `./init.sh --harness-only` para validar el estado de cierre.
6. No dejes archivos temporales, ni `console.log` de debug, ni TODOs sin contexto.

---

## 8. Si te bloqueas

- Relee la sección relevante de `docs/`.
- Mira el módulo o feature más similar ya completada como referencia.
- Si la herramienta no hace lo que esperas: documenta el bloqueo en
  `progress/current.md` y para la sesión.
- **Nunca inventes** un workaround si no entiendes por qué algo falla.
