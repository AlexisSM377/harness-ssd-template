# Harness SDD Architecture

> Plantilla canónica y versionada para arrancar proyectos nuevos con un arnés
> completo de trabajo autónomo con agentes de IA: Harness SDD (Spec-Driven
> Development), Clean Architecture, integración con Obsidian, coordinación
> multi-IA, jerarquía de agentes/skills, disciplina TDD, y trazabilidad
> Requisito → Test → Commit.

Referencia conceptual: repo `betta-tech/harness-sdd` ("Harness Engineering":
specs por feature en notación EARS, `feature_list.json` con estados
`pending → spec_ready → in_progress → done`, agentes por rol, estado
persistido en disco, `init.sh` como verificación de salud). Esta plantilla
consolida y generaliza el patrón, previamente reconstruido a mano y con
variaciones en los proyectos propios `Sistema-Reservas` y `Tracker-Sales-OS`.

---

## Los 8 componentes y dónde vive cada uno

| # | Componente | Dónde vive |
|---|---|---|
| 1 | Patrón Harness SDD (specs, estados, gate humano) | `template/specs/`, `template/docs/specs.md`, `template/feature_list.json` |
| 2 | Clean Architecture | `template/docs/architecture.md` |
| 3 | Integración con Obsidian | `template/docs/obsidian.md`, frontmatter + wikilinks en `specs/` y `progress/` |
| 4 | Coordinación multi-IA | `template/AGENTS.md` (entrada canónica), `template/CLAUDE.md` (wrapper para Claude Code), `template/GEMINI.md` (wrapper para Gemini) |
| 5 | Jerarquía de agentes/skills | `template/.claude/agents/` (5 roles fijos) + `template/.claude/skills/` (convención plana, ver su README) + skills según el stack (`template/scripts/detect-stack`, skill `harness-stack-skills`) |
| 6 | Disciplina TDD | `template/docs/verification.md`, `template/specs/_template/tasks.md` |
| 7 | Trazabilidad Requisito→Test→Commit | `template/specs/_template/traceability.md`, `template/CHECKPOINTS.md` (C4, C5) |
| 8 | Automatización `init.sh` | `template/init.sh` + `template/init.config.sh` (comandos del proyecto) + `template/.github/workflows/harness.yml` (CI del proyecto) |
| + | Seguridad | `template/CHECKPOINTS.md` (C8), `template/docs/security.md`, `template/.claude/settings.json` (permisos, hook guardián y sandbox), `template/.claude/hooks/guard`, `template/scripts/audit-deps`, `template/scripts/skills-lock`, skill `security-vuln-patch` |

---

## Uso

```bash
./apply-template.sh <dir-proyecto-destino> <nombre-proyecto> [stack]
```

- `<dir-proyecto-destino>` debe **existir ya** (el script no lo crea).
- Copia todo `template/` (incluidos los archivos ocultos de `.claude/`) al
  destino, **sin sobrescribir** archivos existentes (los reporta como
  `SKIP: <archivo> ya existe`) — aplicar la plantilla dos veces es seguro
  (idempotente).
- Sustituye `{{PROJECT_NAME}}` y `{{STACK}}` en los archivos recién copiados.
  `[stack]` es opcional: si se omite, se detecta de los manifiestos del destino
  (`package.json`, `pyproject.toml`, `go.mod`, `Cargo.toml`…) con
  `scripts/detect-stack`; si no hay ninguno, queda `"por definir"`.
- Deja `init.sh` ejecutable (`chmod +x`).

- Guarda en `.claude/harness-manifest.tsv` el hash de cada archivo instalado,
  para poder actualizar después.

### Actualizar un proyecto que ya tiene el harness

```bash
./apply-template.sh --upgrade --dry-run <dir-proyecto>   # ver el plan
./apply-template.sh --upgrade <dir-proyecto>
```

Para cada archivo del harness compara tres versiones (la instalada según el
manifiesto, la tuya y la nueva de la plantilla):

| Caso | Resultado |
|---|---|
| No lo modificaste | Se actualiza (`ACTUALIZADO`) |
| Lo modificaste y la plantilla no cambió | Se respeta tu versión |
| Lo modificaste y la plantilla también cambió | Tu versión se queda; la nueva va a `<archivo>.harness-new` (`CONFLICTO`). `./init.sh` avisa hasta que lo resuelvas |
| Es nuevo en la plantilla | Se copia |
| Ya no está en la plantilla | Se avisa (`OBSOLETO`), no se borra |

Nunca toca el contenido del proyecto (`feature_list.json`, `STATUS.md`,
`progress/`, `specs/`, `init.config.sh`, `docs/conventions.md`,
`docs/architecture.md`, `docs/security.md`), y fusiona `skills.lock`
conservando tus skills. Los proyectos instalados antes de que existiera el
manifiesto también se pueden actualizar: cualquier diferencia se trata como
conflicto.

Próximos pasos tras aplicar la plantilla (el script los imprime al terminar):

1. Editar `init.config.sh` con las herramientas y comandos reales del proyecto.
2. Rellenar `docs/conventions.md`.
3. Ejecutar `./init.sh` dentro del proyecto destino.
4. Añadir features a `feature_list.json`.
5. Revisa `.gitignore` (ya incluye `.obsidian/`) y añade lo específico de tu stack (`node_modules/`, `dist/`, etc.).
6. Pedir al `leader` que ejecute la skill `harness-stack-skills` (ver abajo).
7. Adaptar `.github/workflows/harness.yml` (instalación del runtime del stack).

### CI del proyecto

`template/.github/workflows/harness.yml` se copia al proyecto y ejecuta
`./init.sh` completo en cada PR y push a `main`: los gates de spec,
trazabilidad, skills y secretos se cumplen aunque alguien trabaje sin agente.
Cada lunes ejecuta `scripts/audit-deps --strict`, porque se publican
vulnerabilidades nuevas aunque el código no cambie. Solo hay que descomentar
la instalación del runtime y de los auditores de tu stack.

---

## Antes de la primera feature: decidir el stack

```
idea o proyecto ──► harness-stack-advisor ──► docs/stack.md ──► GATE HUMANO ──► features pending
                    (desde cero: recomienda;   (status: proposed)  (approved o kept)  (bootstrap o mejoras)
                     existente: diagnostica)
```

- **Desde una idea:** la skill `harness-stack-advisor` hace como máximo 6
  preguntas (tipo de producto, público o interno, escala, equipo,
  restricciones). Después evalúa 2 o 3 opciones con una matriz ponderada
  (estabilidad, mantenimiento, instalación sin fricción, escalabilidad,
  rendimiento, adecuación, seguridad) y recomienda una, con versiones
  verificadas en el momento, nunca de memoria. El plan de arranque se
  convierte en features normales.
- **Con un proyecto existente:** inventaría y diagnostica (higiene, soporte y
  fin de vida, dependencias deprecadas o duplicadas, compilación nativa
  problemática, cuellos de escala con evidencia). Propone siempre **conservar y
  endurecer** además de mejorar o migrar. Migrar solo se propone con un motivo
  fuerte, nunca por moda.
- **Migrar a algo concreto:** dile al leader "quiero migrar de X a Y". El
  destino lo eliges tú. El asesor lo valida (si ve un riesgo, lo explica con
  evidencia y te ofrece una alternativa, pero no lo cambia) y prepara en
  `docs/stack.md`:
  - la tabla de equivalencias pieza a pieza, con la guía y el codemod oficiales;
  - la estrategia (incremental por defecto, con lo viejo y lo nuevo conviviendo);
  - los tests de paridad y las métricas base;
  - las fases como features `migracion-*`, cada una en verde y reversible;
  - el rollback y los criterios de terminado.

  Al aprobarlo, el estado pasa a `migrating` y se buscan skills para el
  **destino** y para la propia migración. Las que solo sirven durante la
  migración se marcan como temporales y se quitan al terminar.
- **Decides tú.** `status: kept` conserva tu stack, y el harness solo te
  ayuda a dejarlo bien. Ninguna feature pasa a `in_progress` sin `approved` o
  `kept` con tu aprobación marcada. `./init.sh` lo comprueba.
- **pnpm en JS/TS, siempre.** `scripts/stack-check` avisa de lockfiles de
  npm, yarn o bun, de la falta de `packageManager: "pnpm@X.Y.Z"`, de Node sin
  versión fijada, de monorepos sin `pnpm-workspace.yaml`, de Python sin
  lockfile y de imágenes Docker sin versión. Los permisos piden confirmación
  ante `npm install`, `yarn add` o `bun add`.
- **C9** obliga a que cada dependencia nueva entre con el gestor del proyecto,
  sea estable y mantenida, no duplique otra y no añada avisos de `stack-check`.

Criterios, señales de alerta y perfiles de partida (web con SEO, panel interno,
API, datos/IA, móvil, CLI, escritorio):
`template/.claude/skills/harness-stack-advisor/criteria.md`.

---

## Cómo funciona el ciclo SDD

```
pending ──────────► spec_ready ──────────► in_progress ──────────► done
   │                    │                       │                    │
   │  spec_author       │  GATE HUMANO          │  implementer       │  reviewer
   │  escribe            │  aprueba requirements  │  TDD por R-id      │  valida
   │  requirements.md    │  .md (obligatorio)     │  actualiza          │  CHECKPOINTS
   │                    │                       │  traceability.md   │  C1..C9
```

- Ningún agente se auto-aprueba una spec: el humano marca la casilla
  "Aprobado por humano" en `specs/<feature>/requirements.md` antes de que
  cualquier agente pase la feature a `in_progress`.
- El `implementer` sigue TDD estricto por requisito con pruebas focalizadas,
  actualiza `specs/<feature>/traceability.md` en cada commit y ejecuta
  `./init.sh` una vez sobre la entrega integrada.
- El `reviewer` ejecuta su propio `./init.sh` sobre esa misma versión. Al
  abrir y cerrar la sesión, el `leader` usa `./init.sh --harness-only` para
  comprobar el estado del harness.
- El `reviewer` no aprueba si queda alguna fila "pendiente" en
  `traceability.md`, si algún test no nombra su R-id, o si `init.sh` falla.

Detalle completo del proceso: `template/docs/specs.md`.

---

## Verificación de la plantilla

Este repositorio incluye comprobaciones de regresión para mantener coherentes
los documentos y archivos que se copian al proyecto destino:

```bash
bash tests/run.sh
```

Las pruebas no requieren dependencias externas aparte de Bash y las
herramientas POSIX utilizadas por los propios scripts.

GitHub Actions ejecuta esta suite y valida la sintaxis y el lint de los scripts
en Linux con GNU `sed` y macOS con BSD `sed`. La workflow también puede lanzarse
manualmente desde la pestaña Actions.

Además de probar el instalador, la suite verifica que `init.sh` haga cumplir los
gates de aprobación humana y trazabilidad definidos por el ciclo SDD, así como
la sincronización entre `STATUS.md` y `feature_list.json`.

---

## Multi-IA

`AGENTS.md` es el **punto de entrada canónico** — cualquier agente (Claude
Code, Codex CLI, Cursor, Gemini, etc.) empieza por ahí. `CLAUDE.md` es un
wrapper delgado que solo fija el rol `leader` para Claude Code y apunta de
vuelta a `AGENTS.md`.

`GEMINI.md` es el segundo ejemplo: un puntero para Gemini que además explica
cómo asumir los roles de uno en uno cuando la herramienta no lanza subagentes
(y prohíbe aprobar como `reviewer` el propio trabajo de `implementer`). Codex
lee `AGENTS.md` directamente. Para otra herramienta con su propio archivo de
entrada (`.cursorrules`, etc.), copia `GEMINI.md` como base — el contenido
normativo no se duplica, vive en un solo lugar.

---

## Permisos del agente: tres capas

`template/.claude/settings.json` protege secretos, skills e historia remota en
tres capas. Claude Code las **aplica**, no solo las documenta. Cada una cubre
lo que la anterior no ve:

| Capa | Qué hace | Límite |
|---|---|---|
| **1. Reglas de permisos** (`permissions`) | `deny`: leer `.env*` reales (a cualquier profundidad), `*.pem`, `*.key`, `~/.ssh`, `~/.aws`; instalar skills con `npx`, `pnpm dlx`, `bunx` o `yarn dlx`; `git push --force`; `npm audit fix --force`. `ask`: `git push`, `git reset --hard`, `git clean`, `git rebase`, cualquier llamada directa a `scripts/skills-lock`, instalar con `npm`, `yarn` o `bun` | Los comandos se comparan por su texto: `grep . .env` o `python3 -c "open('.env')"` no coinciden con `cat .env` |
| **2. Hook guardián** (`hooks` → `.claude/hooks/guard`) | Revisa **cada** llamada antes de ejecutarla, con el comando completo y las rutas. Bloquea leer o enviar secretos con cualquier comando (`grep`, `python3`, `curl -F @.env`, `< .env`, `. ./.env`) o herramienta (Read, Grep, Edit), e instalar skills con el CLI aunque se escriba con comillas o en un comando compuesto. Pide confirmación para otros usos de `.env` (`cp .env.example .env`), copiar o clonar en `.claude/skills/`, crear una skill nueva y tocar `skills.lock`, los permisos o los hooks | Analiza el texto: un comando ofuscado (base64, variables) puede pasar |
| **3. Sandbox** (`sandbox`) | El sistema operativo aísla los comandos de Bash: no pueden leer `.env` (`denyRead`) ni escribir fuera del proyecto (salvo las cachés de pnpm y uv) ni tocar `.claude/settings*` ni `.claude/hooks`, y la red solo llega a npm, GitHub, PyPI y OSV (otro dominio te pide permiso). No depende de cómo se escriba el comando | Necesita Seatbelt (macOS, incluido) o `bubblewrap` + `socat` (Linux y WSL2). En Windows nativo no existe. Las herramientas Read, Edit y Write, los hooks y WebFetch corren fuera del sandbox: por eso existen las capas 1 y 2 |

Detalles del sandbox:

- **Sigue preguntando como antes** (`autoAllowBashIfSandboxed: false`): añade
  aislamiento, no quita confirmaciones.
- **Si faltan sus requisitos, Claude Code arranca igual pero sin aislamiento y
  sin avisar.** No se fuerza `failIfUnavailable` porque bloquearía el arranque en
  Windows y en máquinas sin esas herramientas. `./init.sh` avisa de lo que falta
  (`sudo apt install bubblewrap socat` en Debian y Ubuntu), y `/sandbox` dentro
  de Claude Code muestra su estado.
- **`project-maps render` corre fuera del sandbox** (`excludedCommands`): Chrome
  no puede arrancar dentro del sandbox de Linux, y archify lo necesita para
  verificar los diagramas.
- **Si un comando legítimo falla por el sandbox** (otro registro de paquetes,
  una caché en otra ruta), añade el dominio a `network.allowedDomains` o la
  ruta a `filesystem.allowWrite`, en vez de desactivarlo.

Para que nadie pueda desactivar estas capas en su máquina, hay que repetirlas en
los *managed settings* de Claude Code (`/etc/claude-code/managed-settings.json`
en Linux), que ningún ajuste de usuario ni de proyecto puede anular.

Hook opcional de arranque. Si prefieres que Claude Code ejecute la
comprobación del `leader` al abrir cada sesión, añade a `"hooks"`:

```jsonc
"SessionStart": [
  { "hooks": [ { "type": "command", "command": "./init.sh --harness-only" } ] }
]
```

---

## Skills incluidas y memoria opcional

Cada proyecto recibe `find-skills` para descubrir capacidades,
`systematic-debugging` para investigar fallos, `docs-readme-sync` para
mantener su README y `harness-stack-skills` para elegir skills según el stack.

### Skills según el stack

```
scripts/detect-stack ──► harness-stack-skills ──► .claude/stack-profile.md ──► GATE HUMANO ──► instalación
 (manifiestos, sin red)   (find-skills + revisión     (propuesta con casillas)     (marca [x])     (+ catálogo,
                           de calidad y seguridad)                                                   .gitignore)
```

1. `scripts/detect-stack` lee los manifiestos (hasta 3 niveles, así cubre
   monorepos) y clasifica lo que encuentra: lenguajes, frameworks, UI, datos,
   IA, testing, tooling e infraestructura. Es determinista y no usa red.
2. La skill busca candidatas por tecnología: primero el proveedor oficial y las
   fuentes confiables, luego el ranking de skills.sh y `npx skills find`.
3. Antes de proponer una skill, lee su `SKILL.md` y sus scripts. Descarta las
   que ejecutan código remoto, tocan secretos, contradicen las reglas del harness
   (commits automáticos, saltarse tests, aprobarse solas), no tienen licencia o
   tienen alguna auditoría de seguridad de skills.sh en `fail`.
4. **Puntúa cada candidata sobre 100** con las señales que publica skills.sh y
   su repositorio:

   | Señal | Puntos |
   |---|---|
   | Origen (oficial del proveedor de la tecnología, o fuente confiable) | 30 |
   | Auditorías de seguridad de skills.sh (Gen Agent Trust Hub, Socket, Snyk) | 20 |
   | Instalaciones | 20 |
   | Estrellas del repositorio | 10 |
   | Mantenimiento (último cambio) | 10 |
   | Ajuste a la versión que usa el proyecto | 10 |

   Para cada necesidad propone la mejor puntuada, y solo si tiene 60 o más. El
   perfil muestra el desglose y las señales en bruto. skills.sh no tiene
   valoraciones, y sus instalaciones salen de telemetría anónima: cuentan, pero
   no deciden solas.
5. Limita la propuesta (máximo 2 skills por tecnología y 8 por ejecución)
   porque cada skill instalada ocupa contexto en todas las sesiones. Además
   puede proponer servidores MCP oficiales y comandos para `init.config.sh`.
6. Se detiene. El humano marca `[x]` en `.claude/stack-profile.md` y solo
   entonces el leader instala, registra en el catálogo y anota las rechazadas
   para no volver a proponerlas.

Además del stack, la skill cubre **necesidades transversales**: pruebas,
deploy, seguridad y vulnerabilidades siempre, y **SEO solo si el proyecto es
público**. Pregunta una vez si el proyecto será `public` (indexable por
buscadores) o `internal` (uso propio), lo guarda en el perfil y no propone SEO
para sistemas internos. También puede proponer herramientas que no son skills,
como dependabot/renovate o activar la auditoría de dependencias.

Durante una **migración** (`docs/stack.md` en `migrating`) busca skills para el
stack **destino** y para la migración misma (guías, codemods). Marca como
temporales las que solo sirven mientras dura y las del stack viejo, y las
desinstala al cerrar `migracion-limpieza`.

### Vulnerabilidades: detectar y parchear

- `scripts/audit-deps` ejecuta el auditor nativo de cada lockfile que encuentra
  (`npm`/`pnpm`/`yarn`/`bun audit`, `pip-audit`, `govulncheck`, `cargo audit`,
  `bundle-audit`, `composer audit`). Si falta alguno, usa `osv-scanner` como
  respaldo. `AUDIT_LEVEL` fija la severidad mínima (por defecto `high`).
- Si se configura `AUDIT_CMD="bash scripts/audit-deps"` en `init.config.sh`,
  `./init.sh` audita en cada entrega y revisión: una vulnerabilidad sobre el
  umbral bloquea el cierre. Viene vacío porque necesita red.
- La skill `security-vuln-patch` convierte cada hallazgo en trabajo del
  harness: triage (severidad, si el código vulnerable se usa de verdad, tipo de
  salto de versión), parche mínimo del `implementer` (nunca `audit fix --force`),
  revisión del diff del lockfile por el `reviewer`, y gate humano para versiones
  mayores o riesgos aceptados.

El checkpoint **C8** (`CHECKPOINTS.md`) obliga al `reviewer` a comprobar la
seguridad de cada feature: auditoría limpia o riesgos aceptados vigentes, sin
secretos en el diff, entradas externas validadas con test de rechazo,
autorización con test de acceso denegado y ningún control desactivado. Los
riesgos aceptados viven en `docs/security.md` con fecha `revisar:`; `./init.sh`
bloquea la entrega cuando una vence.

`init.sh` guarda una huella del stack: si añades o quitas una tecnología,
avisa (sin fallar) de que el perfil de skills está desactualizado. Cambiar de
versión una dependencia no dispara el aviso. El instalador las copia desde la plantilla y funciona
sin conexión. El catálogo del proyecto incluye las revisiones de origen y
las instrucciones para activar `claude-mem` si se desea memoria entre sesiones.
[Catálogo de skills](template/.claude/skills/README.md)

---

## Mapas del proyecto: grafo para la IA y diagramas para personas

La skill `docs-project-maps` y `scripts/project-maps` mantienen dos mapas que
crecen con el proyecto. Los dos son opcionales y se proponen en el perfil de
`harness-stack-skills`.

| | Grafo (IA) | Diagramas (personas) |
|---|---|---|
| Herramienta | [graphify](https://github.com/Graphify-Labs/graphify) (`uv tool install graphifyy`) | [archify](https://github.com/tt-a1i/archify), instalada con `skills-lock` fijando el commit |
| Salida | `graphify-out/GRAPH_REPORT.md` + `graph.json` (versionados) | `docs/maps/<nombre>.html` desde `docs/maps/src/<nombre>.<tipo>.json`, con índice en `docs/maps/README.md` |
| Privacidad | Por defecto solo código, sin modelos: nada sale de la máquina | Sin llamadas de red (se desactiva la comprobación de actualizaciones) |
| Actualización | `project-maps graph` al cerrar cada feature; opcional `graphify hook install` para cada commit | El agente **edita** la fuente JSON cuando una feature cambia la arquitectura y ejecuta `project-maps render` |
| Quién lo usa | `explorer` e `implementer` consultan el grafo (`graphify query`, `callers`, `importers`) antes de buscar a mano | Cualquiera: los HTML se abren sin instalar nada |

`./init.sh` avisa (sin bloquear) cuando el código cambió después del grafo o
cuando los diagramas pueden haber quedado desfasados (cambió el stack,
`docs/architecture.md`, o se cerraron features desde la última revisión).

Por defecto **no** se ejecuta `graphify install`, porque escribe en
`CLAUDE.md`/`AGENTS.md` y añade hooks a `.claude/settings.json`. Si quieres sus
avisos automáticos, la skill explica cómo hacerlo de forma revisada y
registrarlo con `skills-lock adopt`.

---

## Filosofía

- **Stack-agnóstico**: la plantilla no asume ningún framework. Los comandos
  de build/test/lint/instalación viven en `init.config.sh`, editado por
  proyecto. Para validar `feature_list.json`, el harness usa automáticamente
  `node` o `python3`, sin imponer uno como parte del stack de la aplicación. El
  ejemplo NestJS de `docs/architecture.md` es solo un apéndice ilustrativo.
- **El estado vive en disco, no en el chat**: `feature_list.json`,
  `progress/`, `specs/` — nunca en la memoria de una conversación.
- **Anti-teléfono-descompuesto**: los subagentes escriben su resultado en un
  archivo y devuelven solo la ruta. El contenido nunca viaja por chat.
- **No se evalúa el camino, se evalúa el destino**: `CHECKPOINTS.md` define
  criterios objetivos de "terminado", no pasos de proceso.
- **Placeholders mínimos**: solo `{{PROJECT_NAME}}` y `{{STACK}}`. Todo lo
  demás en la plantilla es contenido real, listo para usar o adaptar.

---
