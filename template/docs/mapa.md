# Mapa del repositorio

> Todo lo que hay en el proyecto y cuándo abrirlo. Los agentes no necesitan leerlo
> entero: `AGENTS.md` §2 tiene lo habitual y `bash scripts/harness context <feature>`
> da las líneas exactas para una tarea.

## Archivos y carpetas

| Archivo / carpeta | Qué contiene | Cuándo abrirlo |
|---|---|---|
| `feature_list.json` | Features y su estado. Esquema en `docs/specs.md` | Al cambiar un estado. Para consultar, `harness context` |
| `specs/<feature>/` | requirements, design, tasks, traceability | Al trabajar esa feature |
| `progress/current.md` | Sesión actual | Siempre, al empezar |
| `progress/history.md` | Sesiones anteriores | Solo si falta contexto: búscalo, no lo leas entero |
| `docs/notas/` | Decisiones y lecciones que no se ven en el código | Las que indique `harness context` |
| `docs/product.md` | Usuarios, tareas, vocabulario, reglas, voz y fuera de alcance | **Antes de escribir una spec** y al nombrar entidades, rutas y textos |
| `docs/visual-direction.md` | Tokens, componentes, estados y prohibidos | Features con interfaz y su revisión (C11) |
| `docs/architecture.md` | Capas (Clean Architecture) y dónde vive el código | Antes de implementar |
| `docs/conventions.md` | Nombres, errores, DTOs, tests, commits, variables de entorno | Antes de escribir código |
| `docs/stack.md` | Stack aprobado con versiones | **Antes de la primera feature** y de añadir una dependencia |
| `docs/security.md` | Entradas externas, controles y riesgos aceptados | Si la feature recibe datos de fuera, y en cada revisión (C8) |
| `docs/specs.md` | Proceso SDD, estados y gates | Antes de escribir o aprobar una spec |
| `docs/verification.md` | Cómo se verifica una feature y disciplina TDD | Al configurar pruebas o si una comprobación falla |
| `docs/arranque.md` | Cómo arrancar la aplicación y comprobarla. Lo crea la skill `harness-app-check` la primera vez | Al entregar o revisar algo con comportamiento visible |
| `docs/eco.md` | Ritmo de cada rol con perfil `eco` | Con ese perfil |
| `docs/guia.md` | Cómo usar cada herramienta del harness, para personas | Si te preguntan cómo se usa algo |
| `docs/providers.md` | Modelos, cuota, Antigravity, OpenCode, Kilo y OmniRoute | El leader, al configurar el equipo |
| `docs/obsidian.md` | Este proyecto como bóveda de Obsidian | Si usas Obsidian |
| `CHECKPOINTS.md` | Criterios de "estado final correcto" (C1..C11) | Al revisar o autoevaluarte |
| `.claude/agents/` | Roles: spec_author, explorer, implementer, reviewer y leader (la sesión principal) | El tuyo |
| `.claude/skills/` | Catálogo en `.claude/skills/README.md` | La que indique tu rol |
| `.claude/stack-profile.md` | Skills propuestas, instaladas y rechazadas para el stack | Si `init.sh` avisa de que el stack cambió |
| `graphify-out/GRAPH_REPORT.md` | Grafo del código: módulos y relaciones (graphify) | **Antes de buscar en el código**. Después, `graphify query` (skill `docs-project-maps`) |
| `docs/maps/` | Diagramas para personas (archify, stack-diagram, flujos **siempre 100 % en español**). No se usa Mermaid | Al explicar el proyecto o si cambia la arquitectura, el stack o lo que hace |
| `init.config.sh` | Comandos de build, test y lint, y perfil | Antes de correr `init.sh` por primera vez |
| `.claude/hooks/guard`, `.claude/settings.json`, `.githooks/` | Permisos y guardianes: secretos, skills, push forzado | Si algo se bloquea, el mensaje dice por qué. No busques otra forma de hacerlo ni uses `--no-verify` |
| `.oxfmtrc.json`, `.editorconfig` | Reglas de formato | Para cambiarlas aquí, nunca como parámetros |
| `.github/workflows/harness.yml` | CI: `./init.sh` en cada PR y auditoría semanal | Al configurar el stack o si falla |
| `.claude/harness-manifest.tsv` | Hashes de lo instalado | No se edita a mano |

## Órdenes

| Orden (`bash scripts/…`) | Para qué |
|---|---|
| `harness` | `status`, `context`, `check`, `setup`, `branch`, `publish`, `protect`, `profile`, `doctor`, `watch`, `team …`, `omniroute`, `skills …`, `report`. Entrega y revisión: `check --delivery`. Integración: `check --fresh` |
| `agent-team` | Reparte features aprobadas entre Claude Code, Codex, Antigravity, OpenCode y Kilo con herdr. Solo el leader (skill `harness-agent-team`); el equipo aprobado está en `.claude/agent-team.md` |
| `test-node` | Pruebas de `node --test` con un informe que el harness acepta |
| `format` | Formato por lenguaje (oxfmt, ruff, gofmt, rustfmt…). Un hook lo aplica tras cada Edit o Write; relee el archivo antes de volver a editarlo. Úsalo tras crear archivos con Bash y antes de entregar (C10) |
| `project-maps` | Grafo y diagramas, y si están atrasados. Al cerrar cada feature |
| `setup-tools` | Qué herramientas faltan; `--install <nombre>` las instala. Los permisos de administrador los pide el sistema al humano |
| `stack-check` | pnpm, lockfile único, versiones fijadas. Al añadir dependencias y en cada revisión (C9) |
| `audit-deps` | Vulnerabilidades en dependencias. Si `init.sh` falla ahí o en una revisión de seguridad |
| `skills-lock` | Instala skills fijadas al commit revisado (nunca `npx skills add`) |
| `detect-stack` | Tecnologías y partes del proyecto (`--report`, `--roles`) |
