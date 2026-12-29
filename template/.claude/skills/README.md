# Skills del proyecto

| Skill | Cuándo usarla | Origen |
|---|---|---|
| [find-skills](find-skills/SKILL.md) | El leader busca una capacidad concreta con el catálogo o con `npx skills find`. La instalación de una skill elegida tiene alcance de proyecto. | [Vercel, revisión 57217cf](https://github.com/vercel-labs/skills/tree/57217cf86ba38148a57af9e90d14a4c049558330/skills/find-skills) · [MIT](find-skills/LICENSE) |
| [systematic-debugging](systematic-debugging/SKILL.md) | El implementer reproduce un fallo inesperado, reúne evidencia y comprueba su hipótesis. El TDD y la entrega siguen `docs/verification.md`. | [Superpowers, revisión 22f0b46](https://github.com/obra/superpowers/tree/22f0b463e7a5e579904dd6211a520321035526f7/skills/systematic-debugging) · [MIT](systematic-debugging/LICENSE) |
| [diagram-design](diagram-design/SKILL.md) | Dibujar los diagramas de flujo, 100 % en español, que explican cómo funciona el sistema. No se usa sola: se entra por `docs-project-maps` §5, que manda sobre su `SKILL.md`. | [cathrynlavery, revisión 6496251](https://github.com/cathrynlavery/diagram-design/tree/649625125295c9befca4151a6c06838d2f735fd4/skills/diagram-design) · [MIT](diagram-design/LICENSE) y [licencias de sus iconos](diagram-design/THIRD_PARTY_LICENSES.md) |
| [fixing-accessibility](fixing-accessibility/SKILL.md) | El implementer al crear controles, formularios o diálogos web, y el reviewer al revisarlos: nombres accesibles, teclado, foco, errores. Arreglos mínimos. | [ibelick (UI Skills), revisión 9cbc21e](https://github.com/ibelick/skills/tree/9cbc21ecaadc099e4ba6478b051b615cbe9d066a/skills/fixing-accessibility) · [MIT](fixing-accessibility/LICENSE) |
| [improve-ui](improve-ui/SKILL.md) | Auditar una pantalla que ya existe contra el sistema de diseño del proyecto: como máximo 3 hallazgos con prueba. **Solo sus §1 a §5**, con el informe en `progress/ui_audit_<pantalla>.md`: sus planes (`design-plans/`) sustituirían a la spec. Cada hallazgo que elija el humano entra como feature `pending`. | [ibelick (UI Skills), revisión 9cbc21e](https://github.com/ibelick/skills/tree/9cbc21ecaadc099e4ba6478b051b615cbe9d066a/skills/improve-ui) · [MIT](improve-ui/LICENSE) |
| [fixing-motion-performance](fixing-motion-performance/SKILL.md) | El implementer al añadir o arreglar animaciones web que van a tirones, con la librería que ya haya. | [ibelick (UI Skills), revisión 9cbc21e](https://github.com/ibelick/skills/tree/9cbc21ecaadc099e4ba6478b051b615cbe9d066a/skills/fixing-motion-performance) · [MIT](fixing-motion-performance/LICENSE) |
| [docs-readme-sync](docs-readme-sync/SKILL.md) | Sincronizar las tablas de README.md y docs/mapa.md cuando cambia una ruta del harness. | Harness SDD |
| [harness-stack-advisor](harness-stack-advisor/SKILL.md) | Recomendar el stack para una idea, diagnosticar el de un proyecto existente y proponer mejoras (o endurecerlo si se conserva), o planificar la migración a un stack elegido (equivalencias, fases, tests de paridad, rollback). Prioriza stacks estables, escalables, optimizados y sin fricción al instalar; pnpm en JS/TS. Escribe `docs/stack.md` y espera aprobación. | Harness SDD |
| [harness-stack-skills](harness-stack-skills/SKILL.md) | El leader detecta el stack con `scripts/detect-stack`, busca skills para él con `find-skills`, las revisa (calidad, seguridad, compatibilidad) y las propone en `.claude/stack-profile.md`. Cubre cada oficio que tenga el proyecto (diseño visual, frontend, backend y API, base de datos; front, back o fullstack) y necesidades transversales: pruebas, deploy, seguridad, vulnerabilidades, SEO (solo si el proyecto es público) y ahorro de tokens: la guía oficial del framework y reglas por módulo de la arquitectura, con su coste en contexto. Instala solo lo que el humano aprueba. | Harness SDD |
| [docs-project-maps](docs-project-maps/SKILL.md) | Mantener los mapas mientras el proyecto crece: el grafo de graphify para que la IA navegue el código y, en `docs/maps/`, los diagramas de archify (cómo está hecho el código), el del stack (stack-diagram) y los de flujo (diagram-design), 100 % en español, para explicar y presentar cómo funciona el sistema. | Harness SDD |
| [harness-product-design](harness-product-design/SKILL.md) | Que features e interfaz no salgan genéricas. Entrevista al humano por rondas para escribir `docs/product.md` (usuarios, problema, qué lo hace distinto, vocabulario, reglas, voz) y, si hay interfaz, propone 2 o 3 direcciones visuales y deja la elegida como tokens y reglas en `docs/visual-direction.md`. Espera aprobación. | Harness SDD |
| [harness-ui-library](harness-ui-library/SKILL.md) | Elegir librería de componentes (Material UI, shadcn/ui, Mantine, Vuetify, Angular Material, Bootstrap, daisyUI…) para el framework de frontend del proyecto: compara y puntúa las mejores, el humano elige una, varias o ninguna en `docs/stack.md` §5.1, y después busca la skill (o el MCP o `llms.txt` oficial) de cada una. No instala. | Harness SDD |
| [harness-code-format](harness-code-format/SKILL.md) | Que todo el código que escribe el agente quede con formato: oxfmt para JS/TS y web, el formateador oficial para cada lenguaje (ruff, gofmt, rustfmt…) y reglas para formatear a mano los que no tienen. Explica cómo ponerlo en marcha en cada stack. | Harness SDD |
| [harness-agent-team](harness-agent-team/SKILL.md) | Hacer varias features a la vez con herdr y los agentes instalados (Claude Code, Codex, OpenCode, Antigravity): comprueba qué hay, pide aprobar el equipo una vez y reparte con `scripts/agent-team`. Implementa uno, revisa otro distinto y se integra en local solo lo que pasa `./init.sh`. | Harness SDD |
| [ponytail](ponytail/SKILL.md) | El implementer al escribir código nuevo: la solución completa más pequeña, sin opciones ni capas que nadie pidió. La spec, el TDD y `docs/architecture.md` mandan sobre ella. Activación manual: la nombra el rol. | [DietrichGebert, revisión c018488](https://github.com/DietrichGebert/ponytail/tree/c01848810e995f356b91dfcf5d1d24fa8c5dda67/skills/ponytail) · [MIT](ponytail/LICENSE) |
| [shipping-and-launch](shipping-and-launch/SKILL.md) | El leader antes de publicar en producción: lista previa, despliegue por fases, vigilancia y plan de vuelta atrás. Desplegar y hacer `git push` lo decide el humano. Activación manual. | [addyosmani, revisión 702dac3](https://github.com/addyosmani/agent-skills/tree/702dac3bb2282d8c88c003acb15070e21331cd08/skills/shipping-and-launch) · [MIT](shipping-and-launch/LICENSE) |
| [observability-and-instrumentation](observability-and-instrumentation/SKILL.md) | Al diseñar o implementar algo que correrá en producción: registros con campos, métricas, trazas y alertas que se puedan atender. Activación manual. | [addyosmani, revisión 702dac3](https://github.com/addyosmani/agent-skills/tree/702dac3bb2282d8c88c003acb15070e21331cd08/skills/observability-and-instrumentation) · [MIT](observability-and-instrumentation/LICENSE) |
| [harness-cambio-minimo](harness-cambio-minimo/SKILL.md) | El implementer, ante un defecto localizado o un cambio pequeño con spec aprobada: toca solo lo imprescindible, reutiliza lo que ya existe y conserva contratos, validaciones y pruebas. No sirve para rediseños ni migraciones. | Harness SDD |
| [harness-app-check](harness-app-check/SKILL.md) | El implementer al entregar y el reviewer al revisar algo con comportamiento visible: arranca la aplicación, comprueba lo que cambió y guarda en `docs/arranque.md` cómo se hace. | Harness SDD |
| [security-vuln-patch](security-vuln-patch/SKILL.md) | Auditar dependencias con `scripts/audit-deps`, triar cada hallazgo (severidad, uso real, tipo de salto) y parchearlo con implementer + reviewer. Las versiones mayores pasan por spec. | Harness SDD |

Las skills que instale `harness-stack-skills` se añaden a esta tabla con su
origen, revisión y licencia, como las importadas de arriba.

### Skills añadidas a petición del humano (23-12-2026)

Puntuación con la tabla de `harness-stack-skills/sources.md`. Cambio local en las
tres: `disable-model-invocation: true`, para que no ocupen contexto fijo.

| Skill | Puntos | Señales |
|---|---|---|
| `ponytail` | 75 = O10 A20 I20 E10 M10 Aj5 | 181K inst · 219K★ · pass/pass/pass. Solo su `SKILL.md`: sus hooks, plugins y banda de estado no se instalan |
| `observability-and-instrumentation` | 71 = O10 A20 I16 E10 M10 Aj5 | 86K inst · 126K★ · pass/pass/pass |
| `shipping-and-launch` | 59 = O10 A8 I16 E10 M10 Aj5 | 89K inst · 126K★ · pass/pass/**warn**. Snyk avisa de órdenes que cambian producción (`git revert && git push`). Un punto bajo el mínimo: entra porque el humano pidió skills de ese repositorio |

De `addyosmani/agent-skills` se descartó `browser-testing-with-devtools`: Snyk la
marca `fail` y arranca un servidor MCP con `npx …@latest`, sin versión fija. Las de
specs, TDD, revisión y depuración repiten lo que ya hace el harness.

El autor de ponytail mide menos código y coste con modelos Claude, y **más** coste
con modelos de razonamiento GPT-5. Si Codex tarda más con ella, quítala de su encargo.

### Estimar el contexto y compartir las skills

- `bash scripts/skills-lock audit` estima el contexto por cliente a partir
  del tamaño de las guías. Distingue la carga inicial de la activación manual
  y avisa de conflictos con guías personales. La estimación es orientativa.
  Para registrar consumo facturado, consulta la [guía del equipo](../../docs/team-operations.md).
- `bash scripts/skills-lock sync-clients` copia las guías de esta carpeta a
  `.agents/skills/`. Si una copia gestionada tiene cambios locales, conserva
  la copia y avisa del conflicto. Compara ambas versiones, incorpora los
  cambios compartidos en `.claude/skills/` y guarda las adaptaciones propias
  fuera de las carpetas generadas antes de volver a sincronizar.

### Memoria opcional con Claude-Mem

Si quieres recuperar investigaciones de sesiones anteriores, puedes instalar
Claude-Mem por separado para tu agente siguiendo su [guía de instalación](https://docs.claude-mem.ai/installation).
Es un complemento voluntario. La plantilla funciona por sí sola y las decisiones
aprobadas siguen en `specs/`, con el estado compartido en `feature_list.json` y `progress/`.

## Skills propias

> Claude Code descubre skills en `.claude/skills/<nombre>/SKILL.md`,
> **un solo nivel de profundidad**. Carpetas anidadas por categoría
> (`.claude/skills/<categoria>/<nombre>/SKILL.md`) NO se auto-detectan —
> es una limitación conocida y todavía abierta del propio Claude Code
> (anthropics/claude-code#28266, #40640), no un bug de esta plantilla.

## Convención: nombre plano con prefijo de track

En vez de anidar en subcarpetas, cada skill vive directo bajo `skills/` y
codifica su categoría ("track") como prefijo del nombre de carpeta:

```
.claude/skills/
  docs-readme-sync/SKILL.md
  security-audit/SKILL.md
  security-threat-model/SKILL.md
  frontend-a11y-check/SKILL.md
  git-ops-commit-msg/SKILL.md
```

Para skills propias usa `<track>-<skill-name>/SKILL.md`. Las seis skills
importadas conservan su nombre de origen.

## Tracks sugeridos

Punto de partida, no obligatorio — edítalo según las skills reales del
proyecto:

| Track | Prefijo | Para qué |
|---|---|---|
| harness | `harness-` | mantenimiento del propio arnés (stack, skills, estado) |
| agent-llm | `agent-llm-` | patrones de prompting/uso de Claude propios del proyecto |
| debug | `debug-` | triage y reproducción de bugs |
| security | `security-` | auditoría y modelado de amenazas |
| frontend | `frontend-` | React/UI y accesibilidad |
| testing | `testing-` | convenciones de test del stack elegido |
| refactor | `refactor-` | reescrituras seguras |
| docs | `docs-` | READMEs, changelogs, sincronía de docs |
| data | `data-` | consultas y transformaciones de datos |
| git-ops | `git-ops-` | mensajes de commit, PRs, rebases |

## Cómo añadir una skill nueva

1. Crea `.claude/skills/<track>-<nombre>/SKILL.md`.
2. Frontmatter mínimo:
   ```yaml
   ---
   name: <track>-<nombre>
   description: <una frase — qué hace y cuándo usarla; Claude Code la usa para decidir si aplica>
   ---
   ```
3. Verifica que quedó a un solo nivel: `find .claude/skills -mindepth 3 -name SKILL.md` debe salir vacío.
4. Regístrala: `bash scripts/skills-lock add-local <track>-<nombre>`. Si no,
   `./init.sh` falla con "instalada sin registrar".

## Registro de skills (`skills.lock`)

`skills.lock` anota cada skill instalada: origen, commit exacto, ruta y un
hash SHA-256 de sus archivos. `./init.sh` ejecuta `scripts/skills-lock verify`
y falla si:

- hay una skill sin registrar (alguien la instaló saltándose el gate),
- una skill de terceros cambió desde que se revisó, o
- una skill registrada ya no existe.

Las skills de terceros se instalan siempre con
`bash scripts/skills-lock install <nombre> <url> <sha-40> <ruta>`, nunca con
`npx skills add` o `update`, porque esos instalan la última versión y no la
revisada. Si un humano aprueba editar una skill de terceros, se acepta con
`bash scripts/skills-lock relock <nombre>` y se anota el motivo en este catálogo.

## Si la skill genera estado o cache local

Algunas skills crean su propia carpeta de estado o cache en la raíz del
proyecto para guardar configuración, logs, o resultados intermedios (por
ejemplo, una skill de diseño de UI que guarda un historial de revisiones).
Esa carpeta es tooling local, no contenido del proyecto:

1. Al instalar una skill así, añade su carpeta a `.gitignore` **en el mismo
   commit** que instala la skill — no lo dejes para después.
2. Si ya se commiteó por accidente: `git rm -r --cached <carpeta>`, añádela
   a `.gitignore`, commitea ambos cambios juntos.
3. Si no estás seguro de si una skill genera este tipo de carpeta, revisa su
   `SKILL.md` o su documentación antes de la primera vez que la uses.
