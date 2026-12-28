# AGENTS.md — Punto de entrada para agentes de IA

> Proyecto: **{{PROJECT_NAME}}** (stack: `{{STACK}}`)
>
> Vale para cualquier agente. Es un mapa, no una biblia: abre cada documento solo
> cuando lo necesites. En Claude Code la sesión principal es el `leader`
> (`CLAUDE.md`). Para otra herramienta con archivo propio, copia `GEMINI.md`.

---

## 1. Antes de empezar (obligatorio)

1. `./init.sh --harness-only`, si el hook de arranque no lo ejecutó ya. Resuelve sus
   errores antes de tocar código.
2. Lee `progress/current.md`: dice cómo quedó la última sesión.
3. `bash scripts/harness branch`: se trabaja en una rama de prueba.
4. `bash scripts/harness context`: elige **una** feature y respeta su estado (§3). Para
   varias a la vez, un agente por feature: skill `harness-agent-team`.

---

## 2. Mapa del repositorio

`bash scripts/harness context <feature> [rol]` da los requisitos, los archivos, las
notas del equipo y las líneas que importan de cada documento. Úsalo antes de abrir
documentos enteros. El mapa completo está en `docs/mapa.md`.

| Qué | Cuándo abrirlo |
|---|---|
| `specs/<feature>/` | Al trabajar esa feature |
| `docs/product.md`, `docs/visual-direction.md` | Antes de una spec, y al nombrar cosas o hacer interfaz |
| `docs/architecture.md`, `docs/conventions.md` | Antes de escribir código |
| `docs/stack.md` | Antes de añadir una dependencia |
| `docs/security.md` | Si la feature recibe datos de fuera |
| `docs/verification.md`, `docs/eco.md` | Al configurar pruebas, y con perfil `eco` |
| `CHECKPOINTS.md` | Al revisar (C1..C11) |
| `graphify-out/GRAPH_REPORT.md` | Si existe, antes de buscar en el código |
| `docs/guia.md` | Si te preguntan cómo se usa el harness |

| Orden (`bash scripts/…`) | Para qué |
|---|---|
| `harness check --delivery` · `check --fresh` | Entregar y revisar · integrar |
| `harness resources` · `harness run -- programa …` | Con presupuesto activo, usa `run` para cargas pesadas fuera de `check`. Ante una pausa revisa `docs/resources.md` |
| `harness setup` | Detectar, probar y guardar los comandos del proyecto |
| `format <archivos>` | Formato. Un hook lo aplica tras cada Edit o Write: relee antes de volver a editar |
| `setup-tools` · `audit-deps` · `stack-check` | Herramientas que faltan · vulnerabilidades · dependencias |

---

## 3. Estados de una feature (ciclo SDD)

`pending` → `spec_ready` → `in_progress` → `done`

- `pending`: sin spec, o con la spec esperando aprobación. La escribe `spec_author` y
  **para**: un humano marca "Aprobado por humano" en `specs/<feature>/requirements.md`.
  Ningún agente se la auto-aprueba.
- `spec_ready`: aprobada. `in_progress`: el `implementer` la hace con TDD.
- `done`: el `reviewer` la aprobó, cada requisito tiene su test y la trazabilidad está
  completa.

---

## 4. Reglas duras (no negociables)

- **Ninguna spec se escribe sin producto definido.** `docs/product.md` y, si hay
  interfaz, `docs/visual-direction.md` están `approved` o `skipped`. Lo decide y lo
  marca el humano (skill `harness-product-design`).
- **Ninguna feature se implementa sin stack decidido**: `docs/stack.md` en `approved` o
  `kept` (skill `harness-stack-advisor`).
- **No se implementa sin spec aprobada** por un humano.
- **Una sola feature a la vez por copia de trabajo.** `MAX_IN_PROGRESS` y el perfil
  (`harness profile`) los decide el humano.
- **Si tu encargo es `.agent-team/encargo.md`**, eres el rol que dice ese archivo, no el
  leader, y sus reglas mandan sobre §6 y §7.
- **No declares nada `done` sin build verde y pruebas sin regresión.** Implementer y
  reviewer ejecutan cada uno `bash scripts/harness check --delivery`. Al integrar a
  mano, `check --fresh`. Con perfil `eco`, el ritmo está en `docs/eco.md`.
- **Nada llega a la rama principal sin un sí explícito de la persona**, y solo con
  `bash scripts/harness publish --authorized`. Nadie hace `merge`, `commit` ni `push` ahí.
- **No se prepara el despliegue mientras nadie lo pida**: ni `Dockerfile`, ni imágenes, ni
  publicaciones, ni su CI. Una base de datos con `docker compose up -d` sí vale. Se
  activa con `DEPLOY_ENABLED=1`.
- **Ninguna skill ni servidor MCP de terceros se instala sin aprobación humana** en
  `.claude/stack-profile.md`, tampoco copiándola a mano.
- **Nunca leas secretos** (`.env` y variantes, claves) por ningún medio. Para saber qué
  variables hay está `.env.example`.
- **En JS/TS el gestor de paquetes es pnpm**: nada de `npm install`, `yarn` ni `bun add`.
- **Si falta una herramienta, instálala con `bash scripts/setup-tools --install
  <nombre>` antes de empezar la feature.** Con ella ya revisada no cambies herramientas ni
  dependencias: anótalo para la siguiente. Si pide contraseña, la pone el humano en una ventana: avísale. Nunca la
  pidas en el chat ni uses `sudo`.
- **Todo el código queda con formato** (`scripts/format`). Donde no hay formateador, sigue
  la skill `harness-code-format` §4.
- **Si no sabes cómo se hace algo aquí, busca en `docs/`** y en el módulo más parecido antes
  de inventarlo.
- **Toda variable de entorno nueva se documenta en el mismo cierre**, en
  `docs/conventions.md` y en `.env.example`.
- **Anota lo que haces en `progress/current.md` mientras trabajas**, no al final.
- **Si algo se bloquea, el mensaje dice por qué.** No busques otra forma de hacerlo ni uses
  `--no-verify`.

---

## 5. Arquitectura del proyecto

`docs/architecture.md`: capas domain, application e infrastructure, y dónde va cada cosa.

---

## 6. Cómo elegir una tarea

0. Antes de la primera spec, en este orden. Cada paso **para** hasta la aprobación humana:
   - `docs/product.md` en `pending` o `proposed`: skill `harness-product-design`, Fase 1.
   - `docs/stack.md` en `pending` o `proposed`: skill `harness-stack-advisor`. Al aprobarse,
     `harness-stack-skills` y, si hay interfaz, `harness-ui-library`. En una migración, las
     features `migracion-*` van en el orden de `docs/stack.md` §6.
   - Con interfaz y `docs/visual-direction.md` en `pending` o `proposed`:
     `harness-product-design`, Fase 2. Después, la feature `sistema-de-diseno` va primero.
1. Una `in_progress`: continúala. Si no hay, la siguiente `spec_ready`. Si solo quedan
   `pending`, `spec_author` y para.
2. Tras el gate humano, cambia el estado a `in_progress` y anota en `progress/current.md` la
   feature, la hora y un plan breve.

---

## 7. Cierre de sesión

1. El reviewer aprobó la versión entregada: marca `done` en `feature_list.json`, con
   `specs/<feature>/traceability.md` completa.
2. `STATUS.md`: "Features completadas: X/Y", "Estado actual" y "Última sesión".
3. Pasa el resumen de `progress/current.md` al final de `progress/history.md` y deja la
   plantilla vacía.
4. Sin archivos temporales, `console.log` de depuración ni `TODO` sin contexto.
5. `./init.sh --harness-only` en verde.

---

## 8. Si te bloqueas

Relee la sección de `docs/` y el módulo más parecido. Si no se resuelve, anótalo en
`progress/current.md` y para. **Nunca inventes** un atajo si no entiendes por qué algo falla.
