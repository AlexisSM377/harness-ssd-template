---
name: docs-project-maps
description: Keep two maps of the project up to date as it grows — a graphify knowledge graph so agents can navigate the code without grepping everything, and archify diagrams (docs/maps/) so people can understand the project. Use when setting them up, when init.sh warns that the graph or the diagrams are stale, when closing a feature that changed the architecture, or when someone asks to explain the project visually.
---

# docs-project-maps

| Mapa | Para quién | Herramienta | Dónde vive | Cuándo se actualiza |
|---|---|---|---|---|
| **Grafo** | Agentes de IA | [graphify](https://github.com/Graphify-Labs/graphify) (`graphifyy` en PyPI) | `graphify-out/GRAPH_REPORT.md`, `graphify-out/graph.json` | En cada commit (hook opcional) y siempre al cerrar una feature |
| **Diagramas** | Personas | [archify](https://github.com/tt-a1i/archify) | `docs/maps/<nombre>.html` + fuente `docs/maps/src/<nombre>.<tipo>.json` | Al cerrar una feature que cambia la arquitectura, y cuando `init.sh` avisa |

Las dos herramientas son opcionales e independientes. `bash scripts/project-maps
doctor` dice cuáles están disponibles.

---

## 1. Puesta en marcha (una vez, con aprobación humana)

Ambas son software de terceros: se proponen en `.claude/stack-profile.md`
(sección "Herramientas propuestas") y se instalan solo si el humano las marca.

### Graphify

1. El humano instala la herramienta (es global, no del proyecto):
   `uv tool install graphifyy` o `pipx install graphifyy`. El único repositorio
   oficial es `Graphify-Labs/graphify`; otros paquetes `graphify*` de PyPI no
   están afiliados.
2. Construye el grafo: `bash scripts/project-maps graph`. Por defecto hace dos
   pasos: `graphify extract . --code-only` (escribe `graph.json`) y
   `graphify cluster-only .` (escribe `GRAPH_REPORT.md`), ambos con
   `GRAPHIFY_BACKEND=none`: **solo código, sin modelos, nada sale de la máquina**. Para incluir documentación y PDFs (que sí
   se envían a un modelo), el humano debe cambiar `GRAPH_BUILD_CMD` en
   `init.config.sh` sabiéndolo.
   Sin modelo, las comunidades del informe se llaman "Community N". Para
   nombres descriptivos sin enviar código fuera, usa un modelo local
   (`GRAPHIFY_BACKEND=ollama` en `GRAPH_BUILD_CMD` y `GRAPH_UPDATE_CMD`).
   **No quites `GRAPHIFY_BACKEND=none` sin decidirlo:** graphify usa
   automáticamente cualquier clave de API presente en el entorno
   (`ANTHROPIC_API_KEY`, `GEMINI_API_KEY`, `OPENAI_API_KEY`…).
3. Opcional, para que se actualice solo en cada commit, checkout, merge y
   rebase: `graphify hook install` (hooks locales de git; cada persona lo
   ejecuta en su clon).
4. **No ejecutes `graphify install` ni `graphify claude install` por defecto.**
   Escriben en `CLAUDE.md`/`AGENTS.md` y añaden hooks a `.claude/settings.json`,
   que son archivos del harness. Si el humano los quiere (dan avisos automáticos
   antes de cada búsqueda), que sea con `--project` y **sin** `--strict`, y después:
   - revisa `git diff` de esos archivos y del nuevo `.claude/skills/graphify/`,
   - registra la skill: `bash scripts/skills-lock adopt graphify pypi:graphifyy <versión>`
     (`graphify --version`),
   - acepta que `apply-template.sh --upgrade` mostrará esos archivos como
     modificados.

### Archify

1. Elige el commit a instalar y **revisa** `archify/SKILL.md` y `archify/bin/`
   en esa revisión (criterios de `harness-stack-skills/sources.md`).
2. Instala fijando ese commit (nunca con `npx skills add`):
   ```bash
   bash scripts/skills-lock install archify https://github.com/tt-a1i/archify <sha-40> archify
   ```
3. Comprueba: `bash scripts/project-maps doctor`. Archify necesita Node.js 18+
   y **Chrome o Chromium**: verifica cada diagrama en un navegador sin ventana
   antes de darlo por bueno. Si el navegador no está en el PATH, define
   `ARCHIFY_CHROME` con su ruta. En contenedores o CI sin sandbox puede hacer
   falta `ARCHIFY_CHROME_NO_SANDBOX=1`.
4. El script desactiva la comprobación de actualizaciones de archify
   (`ARCHIFY_UPDATE_CHECK_DISABLED=1`), así no hace llamadas de red.
5. Ocupa unos 26 MB dentro de `.claude/skills/archify/`, porque trae sus
   dependencias incluidas y no necesita `pnpm install`. Su `package.json` y su
   `package-lock.json` no cuentan como stack del proyecto: `detect-stack`,
   `stack-check` y `audit-deps` ignoran `.claude/`.

---

## 2. Usar el grafo (todos los agentes)

Antes de buscar a mano en el código:

1. Lee `graphify-out/GRAPH_REPORT.md` para orientarte (módulos, nodos centrales).
2. Pregunta al grafo en vez de recorrer archivos:
   - `graphify query "<pregunta>"`
   - `graphify explain "<símbolo>"` · `graphify def <nombre>` · `graphify callers <nombre>`
   - `graphify importers <archivo-o-módulo>` · `graphify tests <nombre>`
   - `graphify path <A> <B>` (cómo se conectan dos piezas)
3. Abre solo los archivos que el grafo señala. El grafo orienta; la verdad es el
   código: verifica antes de afirmar algo.

Si `init.sh` dice que el grafo está desactualizado, ejecuta
`bash scripts/project-maps graph` antes de usarlo.

---

## 3. Diagramas para personas

### Conjunto base

Empieza con pocos diagramas y mantenlos vivos. Más vale tres fieles que diez viejos.

| Fuente | Tipo | Qué muestra | Cuándo |
|---|---|---|---|
| `docs/maps/src/arquitectura.architecture.json` | architecture | Capas (domain / application / infrastructure, ver `docs/architecture.md`), módulos y servicios externos | Siempre |
| `docs/maps/src/flujo-principal.dataflow.json` | dataflow | Cómo viaja un dato desde la entrada externa hasta la persistencia | Cuando exista el primer flujo completo |
| `docs/maps/src/modelo-datos.erd.json` | erd | Entidades y relaciones | Si hay base de datos |
| `docs/maps/src/<feature>.sequence.json` | sequence | Interacción paso a paso de una feature compleja | Solo para features que lo merecen |

Nombres en minúsculas con guiones; el tipo va en el nombre del archivo porque
`project-maps render` lo usa para llamar a archify.

### Crear o actualizar un diagrama

1. Sigue `.claude/skills/archify/SKILL.md` para el formato del JSON (campos
   obligatorios: `schema_version`, `diagram_type`, `meta.title` y
   **`meta.output`, que debe ser `docs/maps/<nombre>.html`**;
   `meta.quality_profile` es `showcase` salvo un ERD denso en su primera
   pasada, que puede ir en `standard`; para
   architecture: `components`, `boundaries`, `connections`, y
   `"layout": {"mode": "auto"}` en diagramas nuevos). Los ejemplos de
   `.claude/skills/archify/examples/` sirven de plantilla.
2. **Deriva el contenido del código real**, no de la spec ni de lo que debería
   existir. Usa el grafo para encontrar módulos y dependencias, y cita las rutas
   en el campo `sources` de cada componente cuando el esquema lo permita.
3. Para actualizar, **edita** la fuente existente (añade, quita o renombra lo
   que cambió). No crees un diagrama nuevo: perderías la disposición y el historial.
4. Escribe títulos y etiquetas en el idioma del equipo.
5. Genera: `bash scripts/project-maps render` (o `render <nombre>` para uno).
   Si archify rechaza el JSON, lee el diagnóstico que indica el script
   (`.archify/render/<nombre>/<fecha>/<nombre>.finalize-summary.json`),
   corrige y repite: un error nunca es éxito. Cada ejecución guarda su
   evidencia en una carpeta nueva, y al terminar bien se borran las anteriores.
6. Opcional, vista de módulos, dependencias cíclicas y puntos calientes:
   `bash scripts/project-maps analysis`. El HTML queda en
   `.archify/analysis/analysis/repo.analysis.html` y el resumen con los
   hallazgos principales en `.archify/analysis.log`. **Es local y no se
   versiona**: incluye extractos del código y rutas de tu máquina, y archify
   pide no compartirlo. Úsalo para orientarte o revisar el diseño, y lleva
   las conclusiones a `docs/architecture.md` o a una feature.
   El script excluye `.claude/`, `graphify-out/`, `.archify/` y `docs/maps/`.
   Sin esas exclusiones archify analizaría también su propio código.
   Para ajustar umbrales o reglas, crea un JSON (p. ej.
   `docs/maps/analysis.config.json`) y apúntalo con `MAPS_ANALYSIS_CONFIG` en
   `init.config.sh`. Esas exclusiones se añaden siempre.
7. `docs/maps/README.md` se actualiza solo (tabla entre los marcadores
   `maps:index`). Añade arriba, a mano, dos o tres frases para quien llega nuevo.

### Qué se versiona

- **Grafo:** solo `graphify-out/graph.json` y `graphify-out/GRAPH_REPORT.md`.
  El resto de `graphify-out/` (caché, `.graphify_*`, `manifest.json`,
  `graph.html` y las copias de seguridad con fecha que crea cada `update`) está
  en `.gitignore`. En un clon nuevo, el primer `update` reprocesa todo.
- **Análisis de código:** nada; vive en `.archify/`.
- **Diagramas:** las fuentes JSON, los HTML (para que cualquiera los abra sin
  instalar nada), `docs/maps/README.md` y `docs/maps/maps-state.tsv`. Se
  ignoran `.archify/` (evidencia de cada verificación) y los recibos que
  archify deja junto al HTML (`*.delivery.json`, `*.finalize.json`,
  `*.finalize-summary.json`, `*.browser-check.json`): se regeneran en cada
  `render` y pueden contener rutas locales de tu máquina.

---

## 4. En el ciclo del harness

- **Cierre de cada feature** (`leader`, tras la aprobación del reviewer):
  1. `bash scripts/project-maps graph` si graphify está instalado.
  2. Si la feature añadió o quitó un módulo, una capa, un servicio externo, una
     entidad o un endpoint público, actualiza los diagramas afectados y ejecuta
     `render`, en el mismo cierre.
  3. Si no cambió nada de eso y `status` avisa solo por "se cerraron features",
     ejecuta igualmente `render`: deja constancia de que se revisaron.
- **`./init.sh`** muestra `bash scripts/project-maps status` como aviso, nunca bloquea.
- Las salidas del grafo y de los diagramas no son código de la aplicación: el
  leader puede generarlas y editarlas.
