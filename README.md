# Harness SDD Architecture

Harness SDD es una plantilla para coordinar agentes de programación a partir
de especificaciones aprobadas. Cada requisito se vincula con sus pruebas y
sus commits. El equipo puede trabajar en paralelo en copias de Git, revisar
los cambios e integrarlos localmente cuando pasan los controles del proyecto.

[Verificar la plantilla](#verificación-de-la-plantilla) ·
[Usar el equipo de agentes](#varias-features-a-la-vez-equipo-de-agentes) ·
[Consultar modelos, cuota y costes](template/docs/providers.md)

## Alcance del repositorio

Este repositorio mantiene la plantilla, el instalador y los scripts Bash que
coordinan y verifican el trabajo de los agentes. El comando `scripts/harness`
y la vista `watch` siguen incluidos. Una aplicación CLI/TUI independiente
se desarrollaría en otro repositorio.

### Estado de la plantilla

En proyectos con frontend y backend, `bash scripts/harness check --brief`
puede probar solo la parte modificada. La revisión repite esas pruebas
de forma independiente. La integración y CI verifican las dos partes.
Consulta [cómo separar los comandos](template/docs/verification.md#separar-las-pruebas-de-frontend-y-backend)
y los [casos de prueba](plans/055-pruebas-por-area.md).

La [revisión de `e0f9d00`](plans/054-revision-e0f9d00.md) verifica las reglas
del worktree de destino, reduce el coste de medir los informes y amplía
las pruebas de diagnóstico de Jest y Rust.

La [revisión de `666f48e`](plans/053-revision-666f48e.md) conserva las
reglas booleanas de Git, verifica los auxiliares de los hooks, incluye
los parches en el presupuesto de disco y distingue los mensajes de
consola de Jest y las causas de pánico de Rust.

La [revisión de `78df057`](plans/052-revision-78df057.md) comprueba los
cambios en los hooks activos y el mensaje final de Git, limita los
informes acumulados y compara por separado los fallos dentro de un archivo.

La [revisión de `27ab26b`](plans/051-revision-27ab26b.md) reproduce la rama
y los padres de la fusión para los hooks, registra sus copias retenidas y
compara fallos por prueba. Cubre también los auxiliares que cambian de
grupo y las conversiones entre archivos y carpetas.

La [revisión de `f39a121`](plans/050-revision-f39a121.md) ejecuta los
hooks de fusión en una copia aislada del árbol probado. También distingue
los resultados de CTest y Jest, limita la combinación de informes JUnit
y retira las etapas supervisadas si se interrumpe el lector.

La [revisión de `a3e7911`](plans/049-revision-a3e7911.md) vincula el
cierre de Git al árbol probado y protege los cambios preparados en la
copia principal. También cubre los veredictos después de listas, los
resultados con color y los procesos auxiliares entre etapas de prueba.

La [revisión de `05d135a`](plans/048-revision-05d135a.md) protege las
pausas durante la integración y el reintento tras una colisión de archivos.
También cubre la lectura de informes, el uso de reservas y la conservación
de identificadores externos.

La [revisión de `7b33048`](plans/047-revision-7b33048.md) cubre las casillas
y los comentarios en los veredictos, los reintentos sobre una base nueva,
las reservas de tareas retiradas y los fallos de prueba. Incluye una
[migración opcional de identificadores](template/docs/specs.md#schema-de-una-entrada-en-feature_listjson).

La [revisión de `ac1db54`](plans/046-revision-ac1db54.md) cubre las decisiones
contradictorias en listas, el código dentro de citas y la verificación de la
tarea y sus dependencias antes de integrar, tanto manualmente como con `team run`.

La [revisión de `2d28a6a`](plans/045-revision-2d28a6a.md) vincula cada
veredicto a los requisitos aprobados, protege la cabecera del informe y
conserva el diagnóstico al cancelar pruebas. También cubre la actualización
estricta, la reapertura manual y el inventario de adaptadores.

La [revisión de `b50c4ce`](plans/044-revision-b50c4ce.md) cubre los ejemplos
de Markdown, la aprobación humana al retomar una tarea, las correcciones
repetidas y la cancelación de procesos. También verifica la vista previa en
monorepos, el uso de disco y la memoria del resumen de errores.

Se mantienen las protecciones de la [auditoría A–E](plans/043-auditoria-a-e.md).
Un veredicto que no sea exactamente `APROBADO` o `RECHAZADO`, o que aparezca
dos veces, detiene la integración. Ningún rol arranca con un agente fuera del
equipo aprobado. El adaptador de Cargo y Vitest retira sus procesos al fallar.
Las actualizaciones estrictas aceptan la regla `/lib/*` del proyecto y la vista
previa valida las reglas finales. Las 30 suites incluyen estos casos y los
anteriores [E1–E5](plans/042-auditoria-e1-e5.md).

**El commit [`c8dcd84`](https://github.com/AlexisSM377/harness-ssd-template/commit/c8dcd8486bbaabf8e808b300f4bcb24fb370f333)
de `main` pasó las 28 suites en [Ubuntu](https://github.com/AlexisSM377/harness-ssd-template/actions/runs/50373002332/job/155404682717)
y [macOS](https://github.com/AlexisSM377/harness-ssd-template/actions/runs/50373002332/job/155404683198).**
En ambos sistemas se ejecutó `go test -json`, se comprobó la sintaxis de Bash
y se pasó ShellCheck. Las pruebas de coordinación simulan Herdr, los clientes de IA,
las cuotas y los recibos.

La última publicación etiquetada sigue siendo [v2.1.0](https://github.com/AlexisSM377/harness-ssd-template/releases/tag/v2.1.0).
Desde esa publicación, `main` incorporó las [correcciones F01–F08](plans/039-revision-integracion.md),
la [revisión M01–M05](plans/040-revision-main.md) y los
[controles de operación del equipo](plans/041-control-operativo.md).

### Control del equipo en un proyecto con el Harness instalado

| Para qué | Comando desde la copia principal |
|---|---|
| Consultar tareas, plazas, memoria, disco y cuota local | `bash scripts/harness watch` |
| Obtener el estado en JSON para automatizaciones | `bash scripts/harness status --json` |
| Confirmar un envío incierto sin repetirlo | `bash scripts/harness team reconcile <feature>` |
| Ejecutar la verificación completa del perfil con salida breve | `bash scripts/harness check --fresh --brief` |
| Conciliar recibos y detectar rondas sin justificar | `bash scripts/harness team billing --strict` |

Sustituye `<feature>` por el nombre de la tarea. Si `billing --strict` devuelve `3`, faltan justificantes o aún no hay rondas
registradas. La [conciliación por proveedor](template/docs/providers.md#conciliar-por-proveedor)
distingue cargos acreditados, cobertura de suscripción y reservas pendientes.
La salida breve reduce el texto visible. El ahorro de tokens o dinero depende
del uso real del cliente.

### Correcciones anteriores F01–F08 en [`f4c60ac`](https://github.com/AlexisSM377/harness-ssd-template/commit/f4c60ac38f3495afdb97171820e687d53d6af56e)

| Caso | Qué cambia |
|---|---|
| F01 · Entrega Full | La tarea conserva el perfil más exigente entre la configuración, el entorno y las rutas críticas, incluso al cambiar de terminal. Full exige revisión independiente y vuelve a verificar el candidato antes de integrarlo. |
| F02 · Presupuesto | Antes de reintentar un envío, el coordinador comprueba el consumo actualizado y cuenta cada reserva una sola vez, tanto en tokens como en dinero. |
| F03 · Copias de Git | El instalador identifica las reglas que excluyen módulos de `lib/harness/` y limita las excepciones a los archivos de la plantilla. |
| F04 y F08 · Recursos | Si falta memoria para el primer agente, quedan cero plazas nuevas. Si hay trabajo aprobado bloqueado por RAM o disco, `team run` explica el motivo y devuelve `3`. |
| F05 y F06 · Informes | Go cuenta solo las subpruebas finales cuando hay casos anidados. El adaptador de unittest permite importar desde la raíz y conserva el diagnóstico de clases o módulos omitidos sin contarlos como aprobados. |
| F07 · Recuperación | Tras perder una sesión de Herdr, el equipo puede reiniciar al mismo implementador y reservar al otro agente para revisar. Si la sesión aún puede estar activa, conserva el turno para evitar duplicarlo. |

### Novedades de [v2.1.0](https://github.com/AlexisSM377/harness-ssd-template/releases/tag/v2.1.0)

- **Antes de actualizar**, revisa [cómo acreditar las pruebas](template/docs/verification.md).
  Cuando el perfil exige pruebas, el ejecutor debe generar un informe TAP o
  JSON de Jest con casos aprobados. El instalador puede revertir una
  actualización fallida y conserva las ediciones concurrentes detectadas.
- **Al trabajar en equipo**, la limpieza conserva las copias con archivos
  ajenos, incluidos los ignorados. En Full, quien haya implementado una
  tarea queda excluido de su revisión, también después de un relevo.
- **Para controlar recursos y gasto**, consulta la [guía de operación](template/docs/team-operations.md).
  Incluye las cuotas conjuntas en Linux, la recuperación tras un corte,
  las pruebas por impacto en desarrollo y los presupuestos por ronda.

El [índice de planes](plans/README.md) enlaza cada corrección con sus pruebas.

## Origen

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
| 5 | Jerarquía de agentes/skills | `template/.claude/agents/` (4 subagentes y el rol `leader` de la sesión principal) + `template/.claude/skills/` (convención plana, ver su README) + skills según el stack (`template/scripts/detect-stack`, skill `harness-stack-skills`) |
| 6 | Disciplina TDD | `template/docs/verification.md`, `template/specs/_template/tasks.md` |
| 7 | Trazabilidad Requisito→Test→Commit | `template/specs/_template/traceability.md`, `template/CHECKPOINTS.md` (C4, C5) |
| 8 | Automatización `init.sh` | `template/init.sh` + `template/init.config.sh` (comandos del proyecto) + `template/.github/workflows/harness.yml` (CI del proyecto) |
| + | Seguridad | `template/CHECKPOINTS.md` (C8), `template/docs/security.md`, `template/.claude/settings.json` (permisos, hook guardián y sandbox), `template/.claude/hooks/guard`, `template/scripts/audit-deps`, `template/scripts/skills-lock`, skill `security-vuln-patch` |
| + | Herramientas que faltan | `template/scripts/setup-tools`: dice qué falta (sandbox, gestor de paquetes, formateadores, `REQUIRED_TOOLS`) y cómo instalarlo; `--install` lo instala pidiendo los permisos de administrador en una ventana del sistema |
| + | Producto y diseño propios | `template/docs/product.md`, `template/docs/visual-direction.md`, skill `harness-product-design` (con `generic-tells.md`), checkpoint C11 y skills por oficio (front, back, fullstack) con `scripts/detect-stack --roles` |
| + | Librería de componentes | Skill `harness-ui-library` (con `libraries.md`), `template/docs/stack.md` §5.1: compara las mejores para el framework elegido, elige el humano (una, varias o ninguna) y busca la skill de cada una |
| + | Formato del código | `template/scripts/format`, `template/.claude/hooks/format`, `template/.oxfmtrc.json`, `template/.editorconfig`, skill `harness-code-format`, checkpoint C10 |
| + | Mapas del proyecto | `template/scripts/project-maps`, skill `docs-project-maps`, `template/docs/maps/`, `template/.graphifyignore`: grafo (graphify), diagramas del código (archify), diagrama del stack (stack-diagram) y diagramas de flujo en español para presentar el sistema (`diagram-design`, incluida); los otros tres, opcionales |
| + | Hooks de git | `template/.githooks/`: secretos, skills y push forzado bloqueados en git, con cualquier agente (Codex, Gemini, OpenCode…). `bash scripts/harness hooks` los activa |
| + | Comando único | `template/scripts/harness`: `status`, `check`, `doctor`, `watch` (vista que se refresca sola), `team …`, `skills …` y `report`, sobre los scripts de siempre |
| + | Equipo de agentes | `template/scripts/agent-team`, skill `harness-agent-team`: reparte las features aprobadas entre los agentes instalados (Claude Code, Codex, OpenCode, Antigravity) con [herdr](https://herdr.dev) |

---

## Uso

```bash
./apply-template.sh <dir-proyecto-destino> <nombre-proyecto> [stack]
```

- `<dir-proyecto-destino>` debe **existir ya** (el script no lo crea).
- Copia `template/` (incluidos los archivos ocultos de `.claude/`) al destino.
  En la instalación inicial omite los archivos que ya existen. Si Git excluye
  módulos de la plantilla, puede añadir excepciones a `.gitignore`. Revisa
  esas reglas con `git diff -- .gitignore`.
- Sustituye `{{PROJECT_NAME}}` y `{{STACK}}` en los archivos recién copiados.
  `[stack]` es opcional: si se omite, se detecta de los manifiestos del destino
  (`package.json`, `pyproject.toml`, `go.mod`, `Cargo.toml`…) con
  `scripts/detect-stack`; si no hay ninguno, queda `"por definir"`.
- Deja `init.sh` ejecutable (`chmod +x`).
- Incluye un `.gitattributes` que mantiene los archivos del harness con saltos de
  línea LF: sin él, Git para Windows los cambia y Bash no puede ejecutarlos. Si tu
  proyecto ya tiene uno, copia en él las líneas de `template/.gitattributes`.

- Guarda en `.claude/harness-manifest.tsv` el hash de cada archivo instalado,
  para poder actualizar después.

### Actualizar un proyecto que ya tiene el harness

Antes de escribir, tanto la simulación como la actualización revisan las
asignaciones simples de `init.config.sh` sin ejecutarlas. Si aparece un aviso
de pruebas, comprueba que el adaptador genere el [informe obligatorio](template/docs/verification.md).
Una configuración dinámica o un script externo requieren comprobación directa.
La ausencia del aviso no garantiza que el informe sea válido.

```bash
./apply-template.sh --upgrade --dry-run <dir-proyecto>   # ver el plan
./apply-template.sh --upgrade <dir-proyecto>
```

Si Git excluye archivos necesarios, revisa la regla que muestra el instalador.
Si la regla está en el `.gitignore` de la raíz, el instalador propone y aplica
excepciones para los módulos distribuidos de `lib/harness/`. Las exclusiones
privadas de `.git/info/exclude` o de la configuración global se mantienen
locales. El instalador muestra cómo añadir a Git cada módulo exacto tras
revisarlo. Las reglas anidadas y los módulos personalizados requieren revisión.

Una versión anterior podía dejar un bloque con `/lib/*` que ocultaba código
nuevo de la aplicación. Para revisar el diff de la reparación sin escribir,
ejecuta desde esta plantilla

```bash
bash apply-template.sh --upgrade --repair-gitignore --strict --dry-run <dir-proyecto>
```

Si el cambio es correcto, repite sin `--dry-run`. El instalador conserva una
exclusión propia de `lib/` y pide revisión manual si el bloque cambió.
Comprueba `git status --untracked-files=all` antes de añadir archivos que
ahora sean visibles. La actualización también enumera las opciones que
faltan en `init.config.sh` y las añade comentadas, respetando los valores locales.

Si un clon recibió el manifiesto sin los módulos, revisa la propuesta con
`bash apply-template.sh --upgrade --repair-modules --dry-run <dir-proyecto>`.
Para aplicarla, repite la orden sin `--dry-run`. La reparación requiere
historial completo y respeta las eliminaciones registradas en la rama.
Comprueba `git diff -- .gitignore` y, después del commit,
`git ls-tree -r --name-only HEAD -- lib/harness/`. Valida una copia nueva
con `bash scripts/harness check --fresh` antes de repartir trabajo.
Para bloquear una actualización si faltan módulos Python o Git los ignora,
usa `--upgrade --strict`. Si falla, el instalador revierte sus escrituras.
Con `--repair-gitignore`, la vista previa estricta evalúa la eliminación
propuesta en una copia temporal. Revisa el índice antes de crear el commit.

Durante una actualización real, el instalador guarda los archivos que va a
cambiar en un diario privado en `.harness-upgrade/`. Ante un fallo o una señal
capturable restaura los archivos originales y retira los nuevos, siempre que
nadie los haya vuelto a editar. La vista previa no abre el diario. Puedes
exigir una validación adicional en un proyecto de confianza:

```bash
HARNESS_UPGRADE_VERIFY='bash init.sh --harness-only' bash apply-template.sh --upgrade <directorio>
```

Un código de salida distinto de cero activa la reversión. El diario cubre
las escrituras del instalador, sin revertir cambios externos del verificador.
Un conflicto con propuesta `.harness-new` es un resultado previsto. Si hay
ediciones simultáneas o un corte brusco, puede quedar el diario. Cada archivo
`N.entry` indica las huellas anterior y nueva y la ruta. El contenido anterior
está en `N.before` cuando existía. Compara las versiones en orden inverso y
guarda las ediciones antes de retirar el diario. No publiques esos respaldos.

Para cada archivo del harness compara tres versiones (la instalada según el
manifiesto, la tuya y la nueva de la plantilla):

| Caso | Resultado |
|---|---|
| No lo modificaste | Se actualiza (`ACTUALIZADO`) |
| Lo modificaste y la plantilla no cambió | Se respeta tu versión |
| Es una versión anterior de la plantilla, sin cambios tuyos (aunque no haya manifiesto) | Se actualiza (`ACTUALIZADO`) |
| Lo modificaste y la plantilla también cambió, sin chocar | Se unen los dos (`FUSIONADO`), solo si tu archivo está en un commit, para que puedas volver atrás. Revísalo con `git diff` |
| Los dos cambiasteis lo mismo | Tu versión se queda; la nueva va a `<archivo>.harness-new` (`CONFLICTO`), con el resto ya unido y solo esas partes marcadas. `./init.sh` avisa hasta que lo resuelvas |
| Es nuevo en la plantilla | Se copia |
| Ya no está en la plantilla | Se avisa (`OBSOLETO`), no se borra |

En una propuesta de texto con historial, cada bloque muestra los cambios
locales tras `<<<<<<< tu versión`, el texto que sirvió de base tras
`||||||| plantilla anterior` y el nuevo tras `=======`. Al integrar un
`AGENTS.md`, conserva las decisiones del proyecto sobre permisos, concurrencia
y acceso a servicios. Incorpora los controles compatibles de la plantilla.
Revisa el diff, quita las marcas y retira la propuesta resuelta. Ejecuta
`bash init.sh --harness-only` y repite la vista previa antes del cierre fresco.

Conserva el contenido del proyecto (`feature_list.json`, `STATUS.md`,
`progress/`, `specs/`, `init.config.sh`, `docs/conventions.md`,
`docs/architecture.md`, `docs/security.md`, `docs/stack.md`, `docs/product.md`,
`docs/visual-direction.md`, `.editorconfig`, `.oxfmtrc.json`), y fusiona `skills.lock`
conservando tus skills. Las nuevas opciones de `init.config.sh` se añaden
comentadas y se muestran en la vista previa. No se ejecuta tu configuración.

Para [Cargo y Vitest juntos](template/docs/verification.md#cargo-y-vitest-en-un-mismo-proyecto)
hay un adaptador que acredita ambos paquetes en un único informe JUnit.

**Antes de actualizar**, adapta `TEST_CMD` si utilizas perfiles, rutas críticas
o exiges `test`. El comando debe generar un informe TAP, Jest, JUnit XML, TRX o Go JSON
en `HARNESS_TEST_REPORT`. Sustituye cualquier adaptador que solo escriba un
número en `HARNESS_TEST_COUNT_FILE`. Consulta los
[ejemplos de adaptadores por ejecutor](template/docs/verification.md#acreditar-pruebas-obligatorias).
Sin esa evidencia, la prueba obligatoria falla.

Los proyectos instalados antes de que existiera el
manifiesto también se pueden actualizar. Para reconocer versiones anteriores y unir
cambios hace falta el historial de git de esta plantilla (un clon completo); sin
él, toda diferencia es un conflicto.

Próximos pasos tras aplicar la plantilla (el script los imprime al terminar):

0. Pedir al `leader` que defina el producto (skill `harness-product-design`) y
   después el stack (`harness-stack-advisor`).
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

## Antes de la primera spec: producto y dirección visual

```
idea o proyecto ──► harness-product-design ──► docs/product.md ──► GATE HUMANO ──► stack y skills ──► docs/visual-direction.md ──► GATE HUMANO ──► sistema-de-diseno
                    (entrevista por rondas)     (para quién, qué     (approved o     (ver abajo)        (si hay interfaz:            (dirección      (primera feature
                                                 lo hace distinto,    skipped)                           2-3 direcciones, o la        elegida)        con interfaz)
                                                 vocabulario, voz)                                       actual documentada)
```

Lo genérico aparece cuando el agente rellena con valores por defecto lo que
nadie decidió: para quién es, cómo se llaman las cosas, qué tono tiene, qué
aspecto tiene. La skill `harness-product-design` lo decide una vez contigo y lo
deja escrito para todas las sesiones:

- **Producto (`docs/product.md`):** te entrevista por rondas de como máximo 6
  preguntas. Cubre usuarios, problema, qué lo hace distinto, tareas clave,
  vocabulario del dominio, reglas del negocio, voz y tono, superficies y lo
  que queda fuera. En las decisiones (a quién apuntar, nombres, voz, alcance)
  trae su recomendación y respondes "sí" para aceptarla; en los hechos que
  solo tú sabes (cómo se resuelve hoy, qué lo hace distinto, reglas del
  negocio) pregunta sin sugerir, y lo que no sepas queda marcado como
  supuesto. Lo que puede averiguar leyendo el código no te lo pregunta.
- **Dirección visual (`docs/visual-direction.md`), si hay interfaz:** propone 2 o 3
  direcciones que difieren en algo de fondo, sacadas del mundo del producto,
  cada una con paleta (con contraste comprobado), tipografía, boceto del
  layout, iconos e imágenes, y un elemento memorable. Antes de enseñarlas,
  revisa que ninguna sea lo que propondría para cualquier proyecto parecido.
  Tú eliges y queda como tokens, componentes, estados (vacío, cargando,
  error…), textos, mínimo de accesibilidad y una lista de patrones
  prohibidos. Si ya tienes marca o una interfaz que quieres conservar, la
  documenta en vez de proponer otra. Al aprobarla se crea la feature
  `sistema-de-diseno`, que lleva los tokens al código y desactiva la paleta
  por defecto del framework (en Tailwind, `--color-*: initial`).
- **Se aplica en cada feature:** `spec_author` escribe los requisitos con el
  vocabulario del producto y los estados de la interfaz; el `implementer` usa
  solo los tokens; el `reviewer` comprueba el checkpoint **C11** (vocabulario,
  tokens, estados, textos reales, accesibilidad y ningún patrón de
  `generic-tells.md`).
- **Backend incluido:** entidades y endpoints con los nombres del dominio (no
  `Item` ni `/api/data`), reglas del negocio en el `domain` con su test,
  errores con código estable y mensaje útil, y nada de configurabilidad que
  nadie pidió.

`./init.sh` avisa mientras el producto esté sin definir, y si el proyecto
tiene interfaz (`scripts/detect-stack --roles` detecta frontend o móvil, o
`docs/product.md` §8 marca web, móvil o escritorio) sin dirección visual.
Falla si hay una feature `spec_ready` o `in_progress` sin producto definido
(las que ya estaban en marcha al actualizar el harness quedan exentas). Si no
quieres definir el producto o la dirección visual, marca `status: skipped` y
la casilla de aprobación con la fecha: es tu decisión, no la del agente.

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
- **Librería de componentes, si hay interfaz.** Con el framework decidido, la
  skill `harness-ui-library` compara 3 o 4 librerías para él (ver
  [Librería de componentes](#librería-de-componentes)) y tú eliges en la misma
  aprobación del stack.
- **Decides tú.** `status: kept` conserva tu stack, y el harness solo te
  ayuda a dejarlo bien. Ninguna feature pasa a `in_progress` sin `approved` o
  `kept` con tu aprobación marcada. `./init.sh` lo comprueba.
- **pnpm en JS/TS, siempre.** `scripts/stack-check` avisa de lockfiles de
  npm, yarn o bun, de la falta de `packageManager: "pnpm@X.Y.Z"`, de Node sin
  versión fijada, de monorepos sin `pnpm-workspace.yaml`, de Python sin
  lockfile, de imágenes Docker sin versión y de Tailwind v4 escaneando
  `.claude/` (genera clases que no usas; dice qué línea añadir). Los permisos
  piden confirmación ante `npm install`, `yarn add` o `bun add`.
- **C9** obliga a que cada dependencia nueva entre con el gestor del proyecto,
  sea estable y mantenida, no duplique otra y no añada avisos de `stack-check`.
- **C10** obliga a que el código de cada feature quede con formato (ver
  [Formato del código](#formato-del-código)).

Criterios, señales de alerta y perfiles de partida (web con SEO, panel interno,
API, datos/IA, móvil, CLI, escritorio):
`template/.claude/skills/harness-stack-advisor/criteria.md`.

---

## Librería de componentes

```
framework elegido ──► harness-ui-library ──► docs/stack.md §5.1 ──► ELIGES TÚ ──► harness-stack-skills ──► feature
                      (compara y puntúa       (3-4 opciones y        (una, varias    (skill de cada una,     (instala y conecta
                       las mejores)            "ninguna")             o ninguna)      o su MCP o llms.txt)    el tema con tus tokens)
```

- **Depende del framework:** `libraries.md` trae candidatas para React, Vue y
  Nuxt, Angular, Svelte, HTML del servidor o cualquier framework (daisyUI,
  Bootstrap) y móvil. Versión, licencia y mantenimiento se comprueban en npm
  antes de proponerlas.
- **Puntuación sobre 100:** encaje con el framework, accesibilidad, adaptación a
  tu diseño, cobertura de lo que necesita el producto, mantenimiento y licencia,
  y apoyo para la IA.
- **Una, varias o ninguna:** si eliges dos kits con estilo completos, te avisa del
  coste (dos sistemas visuales, más peso), pero decides tú.
- **Una skill por librería elegida**, con la misma revisión y la misma casilla que
  las demás. Muchas librerías publican la suya (Nuxt UI, Material UI, Chakra,
  daisyUI…). Si la oficial no pasa la revisión de seguridad, como la de
  shadcn/ui en la revisión del 2026-12-15, se usa su MCP o su `llms.txt` oficial.
- **Avisa de las licencias:** PrimeVue 5 y PrimeNG 22, por ejemplo, ya no son de
  código abierto.

`./init.sh` avisa si hay interfaz y el stack está aprobado pero no se ha decidido
la librería, y falla si `ui_library` tiene un valor sin tu casilla con fecha. Los
proyectos cuyo `docs/stack.md` es anterior a esta decisión no reciben avisos:
pídesela al leader cuando quieras.

---

## Cómo funciona el ciclo SDD

```
pending ──────────► spec_ready ──────────► in_progress ──────────► done
   │                    │                       │                    │
   │  spec_author       │  GATE HUMANO          │  implementer       │  reviewer
   │  escribe            │  aprueba requirements  │  TDD por R-id      │  valida
   │  requirements.md    │  .md (obligatorio)     │  actualiza          │  CHECKPOINTS
   │                    │                       │  traceability.md   │  C1..C11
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

## Varias features a la vez: equipo de agentes

Al instalar o actualizar, el equipo usa por defecto sesiones de suscripción de
Claude Code y Codex. **Antes del primer lanzamiento**, consulta
`bash scripts/harness team quota` y la [guía de cuota incluida](template/docs/providers.md#antes-de-lanzar-el-equipo).
El equipo espera a que el titular verifique la cuota y los ajustes de pago.
OpenCode y Antigravity requieren el modo externo opcional.

Con [herdr](https://herdr.dev), el harness reparte las features entre los agentes. Pídele al
leader "usa varios agentes", o hazle caso a `./init.sh` cuando avise de que hay
features que pueden ir a la vez.

```
              ┌─ copia «reservas»:  Claude implementa → Codex revisa ─┐
specs         ├─ copia «pagos»:     Codex implementa → Claude revisa ─┤ se une a tu rama,
aprobadas ────┤                                                       ├ ./init.sh en verde
por ti        └─ «avisos» espera: depende de «reservas»  ─────────────┘ e integra (sin push)
```

| Tú decides | Lo hace solo |
|---|---|
| Qué agentes participan y cuántas features a la vez: una vez por proyecto (`.claude/agent-team.md`) | Detectar herdr y los agentes (`agent-team doctor`) |
| Aprobar las specs, todas juntas | Escribirlas a la vez, una por agente (`agent-team specs`), con las preguntas para ti al final |
| Contestar si un agente pregunta algo | Ver qué puede ir a la vez (`depends_on` y `files_affected`) y crear una copia (worktree) por feature |
| El `git push` | Revisar con un agente **distinto** del que implementó, corregir lo rechazado y resolver choques (hasta 3 rondas) |
| | Relevar al agente que se quede parado, e integrar en local lo que pasa `./init.sh` ya unido |

```bash
bash scripts/harness             # resumen: features, siguiente, equipo, coste de las skills
bash scripts/harness watch       # resumen, recursos, cuotas y recibos cada 5 s
bash scripts/harness hooks       # protecciones en git para cualquier agente
bash scripts/agent-team doctor   # qué hay instalado y qué falta
bash scripts/agent-team specs    # qué features no tienen spec; con nombres o --all, las escribe
bash scripts/agent-team plan     # qué puede empezar ya y qué espera
bash scripts/agent-team run      # inicia o reanuda la cola aprobada
bash scripts/agent-team report   # dónde se van el tiempo y el disco
bash scripts/agent-team resources --watch 10  # CPU, memoria, cachés y espacio libre
bash scripts/agent-team artifacts  # salidas registradas candidatas a retirada
bash scripts/agent-team inventory  # vista previa de tamaños y motivos de conservación
bash scripts/agent-team cleanup  # copias integradas que no se pudieron borrar
```

Si `run` devuelve `3`, revisa el motivo de la pausa. Para comprobar los recursos
usa `bash scripts/harness team resources`. Tras un corte, sigue la
[guía de recuperación](template/docs/team-operations.md#continuar-tras-un-corte).
Un `0` indica que terminó la cola ejecutable. Puede haber especificaciones
pendientes de aprobación. Para integrar una tarea concreta, usa
`bash scripts/harness team integrate <feature> --strict`. Puede iniciar una
ronda correctiva y devuelve `3` si la tarea sigue abierta. Consulta el
[estado de la tarea](template/docs/team-operations.md#panel-y-recuperación)
antes de repetir la orden.

### Cuota y operación del equipo

- **Cuota y facturación.** La [lectura automática](template/docs/providers.md#lectura-automática-de-la-cuota)
  usa ventanas de Codex y eventos de Claude Code. El titular autoriza el uso
  de la suscripción. El [piloto anterior](plans/038-piloto-suscripciones.md)
  registró 15 011 tokens entre dos roles. Ambos importes quedaron pendientes
  de [conciliación por proveedor](template/docs/providers.md#conciliar-por-proveedor).

- **Modelos y costes.** Puedes elegir el modelo según la tarea y el rol,
  registrar el consumo de Claude Code y Codex, conciliar cargos por proveedor
  y activar OmniRoute o sccache. Consulta la [guía de integraciones](template/docs/providers.md).
  La selección usa la disponibilidad y el historial por rol. El registro de
  rondas se activa en modo de suscripción. Las tarifas y las rutas externas
  son opcionales.
- **Selección adaptativa.** Con `TEAM_MODEL_ROUTING=1` y
  `TEAM_ADAPTIVE_ROUTING=1`, el selector puede subir un nivel si fallaron al
  menos dos de las tres últimas rondas comparables. Solo usa modelos permitidos.
  Full y la revisión conservan el nivel complejo. Esta opción puede aumentar
  el consumo. Consulta la [política de selección](template/docs/providers.md#ajustar-el-nivel-con-resultados-anteriores).
- **Gasta más, aunque tarde menos.** Cada feature usa al menos dos sesiones de agente,
  y cada agente recibe el código y gasta la cuota de su cuenta.
- **No se quitan protecciones.** Claude trabaja en modo `auto`, con los permisos y el
  guardián del proyecto. Codex, aislado y con su revisión automática de excepciones.
  OpenCode no tiene aislamiento: por eso se marca aparte al aprobar.
- **Nadie escribe dentro de un agente.** El encargo va en un archivo al arrancar. La
  primera vez, Claude y Codex preguntan si confías en la carpeta: ábrelos una vez y
  respóndelo tú.
- **"Terminado" se demuestra.** No basta con que herdr lo diga: hace falta el informe
  en un commit, y que el reviewer no haya tocado código.
- **Cuida la máquina.** No crea otra copia si el disco libre baja de
  `MIN_FREE_DISK_MIB` (2048 por defecto en `init.config.sh`): la feature espera
  y dice por qué. Instala una sola vez por candidato al integrar. Si una copia
  integrada no se puede borrar, la anota en `.agent-team/cleanup/` en vez de
  olvidarla, y `agent-team cleanup` lo reintenta sin forzar. Conserva archivos
  ignorados como `.env` o dependencias instaladas, salvo las salidas internas
  registradas e intactas. La integración se detiene si un archivo entrante
  colisiona con una ruta local o si el contenido probado cambia durante los
  controles. Conserva los cambios antes de reintentar. Las copias antiguas sin identidad registrada necesitan
  revisión manual. El margen `WORKTREE_GROWTH_MIB` se multiplica por las plazas
  del equipo en cada volumen comprobado. Con `WORKTREE_GROWTH_MIB=auto` usa el
  pico de las últimas 20 ejecuciones cerradas con medición más un 25 %.
  Sin historial, el margen adicional es cero.
- **Límites de disco.** `TEAM_WORKTREE_LIMIT_MIB` limita el tamaño de la copia
  y `TEAM_OUTPUT_LIMIT_MIB` el de sus salidas administradas. El
  [supervisor](template/docs/team-operations.md#supervisar-recursos) comprueba
  el uso por muestreo. Puede haber excesos entre mediciones. Al detectar uno
  detiene a los procesos de su grupo y conserva los archivos. Para separar
  las compilaciones por ejecución consulta [las salidas por adaptador](template/docs/team-operations.md#salidas-por-adaptador).
- **Admisión y reintentos.**
  La ruta real de trabajo se comprueba al conocerla, antes de instalar o lanzar
  el agente. `agent-team report`
  resume tiempos, fallos y disco por fase. Si `./init.sh` falla igual dos veces
  seguidas al integrar, para y te avisa en vez de gastar otra ronda de agente.
  No lanza más agentes que núcleos tiene la máquina ni con poca memoria
  (`MIN_FREE_RAM_MIB`), y `MAX_FIX_ROUNDS` fija cuántas rondas de corrección
  se permiten por feature.
- **Sincronización de skills.** Si en el equipo hay Codex o Antigravity,
  `bash scripts/skills-lock sync-clients` les copia las skills a `.agents/skills/`.
  El registro `.harness-copias` guarda una huella por copia. Si hay cambios
  locales, el comando conserva la carpeta y señala el conflicto. Revisa el diff
  e incorpora tus cambios en la fuente antes de volver a sincronizar.
  Las copias antiguas sin huella se adoptan solo si coinciden con la fuente.
  La estimación cuenta cada nombre una vez por cliente, dando prioridad al
  perfil personal en Claude y al proyecto en los demás. La carga real puede variar.
- **Si prefieres coordinar tú varias features a mano**, sube `MAX_IN_PROGRESS` en
  `init.config.sh`. Por defecto es 1, y `./init.sh` no pasa con más.
- Fuera de herdr usa una sesión propia del proyecto y no toca las tuyas. Dentro, los
  agentes aparecen en tu barra lateral.

## Verificación de la plantilla

Ejecuta estas órdenes desde la raíz de este repositorio. Las pruebas usan
directorios temporales y simulan Herdr, los clientes de IA, la cuota y los
recibos. Puedes comprobar el Harness sin conectar cuentas ni instalarlo
en una aplicación propia.

```bash
bash tests/run.sh                                  # las 30 suites de esta revisión
bash tests/verdict-test.sh                         # formatos aceptados del veredicto
bash tests/delivery-test.sh                        # veredictos, equipo aprobado, revisiones e historial
bash tests/control-test.sh                         # sesiones, concurrencia e integración
bash tests/operations-test.sh                      # panel, recibos, modelos y disco
bash tests/main-review-test.sh                      # solo M01–M07
bash tests/integration-review-test.sh               # solo los 13 escenarios F01–F08
bash tests/integration-review-test.sh F01-sub F07   # solo Full y recuperación en suscripción
```

El caso F05 siempre comprueba informes JSON de ejemplo y ejecuta también
`go test -json` cuando `go version` identifica la herramienta. Una instalación
ausente o un ejecutable homónimo se indican como omisión local. La CI de esta
revisión exige Go tanto en Ubuntu como en macOS. Para exigirlo también en local, ejecuta
`HARNESS_REQUIRE_GO=1 bash tests/integration-review-test.sh F05`.
Un error de `go test` siempre hace fallar la prueba.

El [flujo de CI](.github/workflows/ci.yml) comprueba la sintaxis de Bash
y aplica ShellCheck en Ubuntu y macOS. Ubuntu ejecuta `bash tests/run.sh all`.
En macOS se reparten las mismas suites entre `bash tests/run.sh delivery`
y `bash tests/run.sh rest`. Cada suite imprime su duración y código de salida.
También puedes iniciarlo manualmente desde la pestaña Actions.

### Piloto opcional de actualización y uso de disco

Para comprobar la migración desde `fa9b2d0` y medir dos trabajos simultáneos
en el volumen del proyecto, ejecuta el piloto opcional en una rama de confianza.

```bash
TMPDIR="$PWD" python3 tests/pilot.py
```

Requiere los dos commits en el historial local, Git, Bash, tar, du, Python 3
y Node.js con `node:test`. Exporta la plantilla publicada y el último commit
local a directorios temporales. Los cambios sin commit quedan fuera del piloto.
Comprueba la simulación, los motores de consulta, el cierre fresco, la
conservación de la configuración y una segunda actualización. Después ejecuta
las suites de coordinación e instalación en paralelo, con agentes simulados.

Las dos líneas JSON separan la migración del muestreo. `project_kib` es el
tamaño del proyecto de prueba. `simultaneous_peak_kib` es la mayor suma
observada en los dos directorios de trabajo en una misma ronda de muestreo.
Se excluyen la copia del proyecto, la plantilla de origen y las cachés externas.
El muestreo espera medio segundo entre lecturas. Puede omitir picos breves.
`discarded` cuenta muestras incompletas y `min_free_kib` mide el volumen entero.
Comprueba el destino de `TMPDIR` si comparas disco físico y memoria temporal.

### Controles en un proyecto con el Harness instalado

Además de probar el instalador, la suite verifica que `init.sh` haga cumplir los
gates de aprobación humana y trazabilidad definidos por el ciclo SDD, así como
la sincronización entre `STATUS.md` y `feature_list.json`. Los formateadores,
los gestores de paquetes y las ventanas de permisos (pkexec, UAC) se prueban
con versiones falsas: la suite no instala nada ni pide contraseñas.

Además, `./init.sh` avisa, sin ponerse en rojo, de lo que conviene ver pronto:
las specs que esperan tu aprobación, las ya aprobadas cuya feature sigue en
`pending`, y los requisitos sin fila en la tabla de trazabilidad (al cerrar la
feature, esto último sí es un error).

Si ya tienes hooks ejecutables en la ruta predeterminada o utilizas otra ruta,
`bash scripts/harness hooks` conserva tu configuración. Para combinarlos, llama a
los hooks de `.githooks/` desde los correspondientes hooks propios y propaga el
código de error de ambos.

Con `RESULT_CACHE` en `init.config.sh`, `./init.sh` no repite un paso que ya
pasó con el mismo código, comando y perfil. Nunca lo hace en CI, con `full`, al
integrar ni para el revisor. Usa `EXTERNAL_INPUT_CHECKS="test"` si las pruebas
dependen de servicios, variables o archivos ignorados. Cada repetición invalida
el recibo anterior antes de arrancar. Con `APPROVERS`, una spec solo cuenta como aprobada
si la línea de aprobación entró en un commit firmado por una de esas personas.

Para gastar menos tokens, `harness-stack-skills` propone, según el stack y la
arquitectura de cada proyecto, la guía oficial del framework, reglas que solo
se cargan al tocar un módulo y qué skills dejar en activación manual. Cada
propuesta indica cuánto contexto ocupa. `bash scripts/skills-lock audit` lo
estima por cliente (bytes divididos entre cuatro) y avisa si una skill personal choca con la del
proyecto. Para arreglos pequeños, el implementer sigue `harness-cambio-minimo`.

Al instalar, `--preguntar` pide el perfil, las rutas críticas y los controles
obligatorios. Al actualizar, `--upgrade` añade al final de `init.config.sh` las
opciones nuevas como comentarios, sin cambiar las tuyas.

`HARNESS_PROFILE` (`lite`, `standard` o `full`) fija qué controles son
obligatorios según lo que cueste equivocarse, y `CRITICAL_PATHS` sube a `full`
las features que tocan rutas delicadas (autenticación, migraciones, pagos). En
`full`, la revisión la hace un agente distinto o un humano. Una spec aprobada
deja de valer si sus requisitos cambian después del commit de la aprobación:
`./init.sh` lo detecta y pide renovarla.

Un verde con comandos vacíos lo dice al final (`Verde sin: build, test…`). Con
`REQUIRED_CHECKS="test"` en `init.config.sh`, un `TEST_CMD` vacío hace fallar
`./init.sh`. Cada perfil también exige pruebas aunque la variable esté vacía. Con
`HARNESS_COMPACT=1 ./init.sh`, la salida de cada paso va a `.harness-logs/` y
en pantalla queda solo el resumen y, si falla, las líneas de error. Así los
agentes leen menos texto, y `agent-team` lo usa al integrar. Cada registro
compacto conserva hasta 4096 KiB del final. Consulta [los límites por proceso
y por registro](template/docs/verification.md#tamaño-de-registros-y-consumo-de-los-trabajadores)
para ajustar `WORKER_JOBS`, `WORKER_CPU_SECONDS`, `WORKER_VMEM_MIB` y `LOG_MAX_KIB`.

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
| **2. Hook guardián** (`hooks` → `.claude/hooks/guard`) | Revisa **cada** llamada antes de ejecutarla, con el comando completo y las rutas. Bloquea leer o enviar secretos con cualquier comando (`grep`, `python3`, `curl -F @.env`, `< .env`, `. ./.env`) o herramienta (Read, Grep, Edit), e instalar skills con el CLI aunque se escriba con comillas o en un comando compuesto. Pide confirmación para otros usos de `.env` (`cp .env.example .env`), copiar o clonar en `.claude/skills/` (copiar desde una skill, como sus plantillas, no pregunta), crear una skill nueva, tocar `skills.lock`, los permisos o los hooks, y publicar en la galería pública de stack-diagram. Mencionar `.env` en un documento, en el mensaje de un commit o en lo que buscas con `grep` no cuenta como leerlo | Analiza el texto: un comando ofuscado (base64, variables) puede pasar |
| **3. Sandbox** (`sandbox`) | El sistema operativo aísla los comandos de Bash: no pueden leer `.env` (`denyRead`) ni escribir fuera del proyecto (salvo las cachés de pnpm y uv) ni tocar `.claude/settings*` ni `.claude/hooks`, y la red solo llega a npm, GitHub, PyPI y OSV (otro dominio te pide permiso). No depende de cómo se escriba el comando | Necesita Seatbelt (macOS, incluido) o `bubblewrap` + `socat` (Linux y WSL2). En Windows nativo no existe. Las herramientas Read, Edit y Write, los hooks y WebFetch corren fuera del sandbox: por eso existen las capas 1 y 2 |

Detalles del sandbox:

- **Sigue preguntando como antes** (`autoAllowBashIfSandboxed: false`): añade
  aislamiento, no quita confirmaciones.
- **Si faltan sus requisitos, Claude Code arranca igual pero sin aislamiento y
  sin avisar.** No se fuerza `failIfUnavailable` porque bloquearía el arranque en
  Windows y en máquinas sin esas herramientas. `./init.sh` avisa de lo que falta
  (`sudo apt install bubblewrap socat` en Debian y Ubuntu), y `/sandbox` dentro
  de Claude Code muestra su estado.
- **`project-maps render`, `stack` y `flow` corren fuera del sandbox** (`excludedCommands`): Chrome
  no puede arrancar dentro del sandbox de Linux, y hace falta para revisar los
  diagramas. `agent-team` también: tiene que hablar con herdr y crear copias fuera
  del proyecto. Cada agente que lanza lleva sus propias protecciones.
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
`systematic-debugging` para investigar fallos, `diagram-design` para los
diagramas de flujo, `fixing-accessibility`, `improve-ui` y `fixing-motion-performance`
para pulir la interfaz, `docs-readme-sync` para mantener su README, `harness-stack-advisor` para decidir o migrar el stack,
`harness-stack-skills` para elegir skills según el stack y lo que tenga el
proyecto (front, back o fullstack), `harness-ui-library` para
comparar y elegir librería de componentes, `harness-product-design` para que
features e interfaz no salgan genéricas, `security-vuln-patch` para parchear
vulnerabilidades de dependencias, `harness-agent-team` para hacer varias features a
la vez con varios agentes, `docs-project-maps` para los mapas del
proyecto y `harness-code-format` para que todo el código quede con formato. La lista completa, con su origen, está en
`template/.claude/skills/README.md`.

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
5. Limita la propuesta (máximo 2 skills por tecnología, oficio o necesidad, 8
   por stack y 12 por ejecución)
   porque cada skill instalada ocupa contexto en todas las sesiones. Además
   puede proponer servidores MCP oficiales y comandos para `init.config.sh`.
6. Se detiene. El humano marca `[x]` en `.claude/stack-profile.md` y solo
   entonces el leader instala, registra en el catálogo y anota las rechazadas
   para no volver a proponerlas.

Además del stack, la skill busca skills **por oficio**, según lo que tenga el
proyecto (`scripts/detect-stack --roles`: frontend, mobile, backend, data):

| Oficio | Cuándo | Qué busca |
|---|---|---|
| Diseño visual | Hay interfaz web o móvil | Una skill de criterio visual para construir y una de revisión de interfaz (accesibilidad, guías web) |
| Frontend | Hay interfaz | Buenas prácticas del framework: rendimiento, composición, estado |
| Backend y API | Hay servidor o API | Diseño de APIs, manejo de errores, patrones del framework |
| Base de datos | Hay base de datos u ORM | Diseño de esquemas, índices, migraciones |

Un proyecto fullstack recibe los dos grupos. Para no empezar de cero,
`harness-stack-skills/sources.md` trae candidatas ya revisadas para cada
oficio, con su puntuación y su revisión fijada (por ejemplo `frontend-design`
de Anthropic, `web-design-guidelines` y `vercel-react-best-practices` de
Vercel, `api-design-principles` y `supabase-postgres-best-practices`), y las
rechazadas con el motivo (algunas muy instaladas descargan binarios o tienen
auditorías en `fail`). Se vuelven a comprobar antes de proponerlas. Las
skills de PRD o de specs no se proponen: chocan con el gate de specs del
harness, y el producto lo define `harness-product-design`.

Para la interfaz se apoya también en [UI Skills](https://github.com/ibelick/ui-skills),
de tres formas:

- **Incluidas en cada proyecto** (de `ibelick/skills`, fijadas en `skills.lock`):
  `fixing-accessibility` y `fixing-motion-performance`, que usan el implementer y el
  reviewer, e `improve-ui`, que audita una pantalla existente y solo informa.
- **Según el stack**: las mejores de su catálogo para cada tecnología, ya puntuadas
  y con una revisión previa; el agente las lee enteras antes de proponerlas. Si `detect-stack` encuentra Vue, Nuxt, Svelte, React Native, Expo,
  Tailwind, React Router, GSAP o Three.js, se proponen en el perfil y tú marcas
  cuáles quieres. También hay para SwiftUI y Jetpack Compose si `docs/stack.md` los
  declara.
- **Su catálogo, solo para descubrir** (casi 900 skills de interfaz por tema) y,
  con React, su directorio de librerías en `harness-ui-library`. Lo que se
  encuentra ahí pasa la misma revisión y tu casilla. No se usa `npx ui-skills` ni
  su MCP para cargar skills: entregan en el momento instrucciones de terceros sin
  revisar ni fijar.

La skill cubre también **necesidades transversales**: pruebas,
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
  respaldo. `AUDIT_LEVEL` fija la severidad mínima (por defecto `high`) y
  `AUDIT_EXCLUDE="legacy/*"` se salta código heredado que no puedes parchear; siempre
  dice qué se saltó.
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

## Herramientas que faltan

`./init.sh` avisa de lo que falta en la máquina para el harness y el proyecto:
git, node o python3, el sandbox de Claude Code en Linux (bubblewrap y socat),
`REQUIRED_TOOLS`, pnpm o uv según el proyecto y el formateador de cada
lenguaje que usa. `bash scripts/setup-tools` explica para qué sirve cada cosa
y cómo instalarla en tu sistema; `--install` la instala (todo, o solo lo que
nombres):

| Dónde | Con qué | Permisos de administrador |
|---|---|---|
| Proyecto o usuario | `pnpm add -D`, `uv add --dev`, `uv tool install`, `pipx`, `rustup`, `corepack` | No hacen falta |
| Linux | apt, dnf, pacman, zypper o apk | Ventana de contraseña del sistema (pkexec). Sin escritorio, sudo en la terminal o el comando exacto para ejecutarlo tú |
| macOS | Homebrew | No los pide. Si algo los necesita, sale la ventana de contraseña de macOS |
| Windows | winget | Ventana de "¿Permitir que esta aplicación haga cambios?" (UAC): pulsa Sí |

- El agente nunca ve ni escribe la contraseña: la pide el sistema al humano,
  y el agente avisa en el chat antes de que salga la ventana.
- Solo usa gestores de paquetes. Nunca ejecuta scripts descargados de
  internet (`curl … | sh`); si es la única vía, explica cómo hacerlo a mano.
- `--install` corre fuera del sandbox de Claude Code (necesita red y
  permisos), como `project-maps render`.

---

## Formato del código

Todo lo que escribe el agente queda con formato, en tres niveles:

| Nivel | Lenguajes | Quién da el formato |
|---|---|---|
| 1 | JS, TS, JSX, TSX, JSON, CSS, SCSS, Less, HTML, Vue, Svelte, Astro, GraphQL, YAML, TOML, Markdown | [oxfmt](https://oxc.rs/docs/guide/usage/formatter.html) (`pnpm add -D --save-exact oxfmt`) |
| 2 | Python, Go, Rust, Shell, C/C++, Java, Kotlin, Dart, Swift, Elixir, Terraform, Lua, Zig, PHP, Ruby, C# | Su formateador oficial, si está instalado (ruff, gofmt, rustfmt, shfmt, clang-format…) |
| 3 | SQL, R, Scala, XML, Dockerfile… o un lenguaje cuyo formateador falta | El agente, con las reglas de la skill `harness-code-format` |

- **Automático:** el hook `PostToolUse` `.claude/hooks/format` formatea cada
  archivo justo después de que el agente lo escribe. Es la integración que
  recomienda la documentación de oxc para agentes. Si el lenguaje no tiene
  formateador, o tiene un error de sintaxis, se lo dice al agente. Si el
  formateador no está instalado, le pide instalarlo con `scripts/setup-tools`.
- **A mano y en CI:** `bash scripts/format` formatea el proyecto,
  `--check` solo comprueba y `--tools` dice qué formateadores hay. Con
  `FORMAT_CMD="bash scripts/format --check"` en `init.config.sh`, `./init.sh`
  y el CI fallan si queda código sin formato (C10).
- **No toca el harness:** quedan fuera los archivos instalados por el harness,
  `docs/`, `specs/`, `progress/`, `.claude/` y los mapas generados, así
  `--upgrade` no los ve como modificados. Para excluir más, `FORMAT_EXCLUDE`.
- **Nunca descarga nada:** usa oxfmt de `node_modules/.bin` o el del PATH,
  nunca `npx`. Un formateador que falta se avisa, no se instala solo.
- **Lenguajes sin formateador** (SQL, por ejemplo): avisa de los archivos con
  líneas de más de 100 caracteres, para partirlas a mano.
- Configuración en `.oxfmtrc.json` y `.editorconfig`, nunca como parámetros.

---

## Mapas del proyecto: grafo para la IA y diagramas para personas

La skill `docs-project-maps` y `scripts/project-maps` mantienen cuatro mapas que
crecen con el proyecto. Los diagramas de flujo vienen listos; los otros tres son
opcionales y se proponen en el perfil de `harness-stack-skills`. Cada uno responde a una pregunta distinta:

| Pregunta | Mapa |
|---|---|
| ¿Cómo funciona el sistema? (para presentarlo a cualquiera) | Diagramas de flujo, con diagram-design |
| ¿Cómo está hecho el código? | Diagramas, con archify |
| ¿Qué tecnologías usa y dónde corre? | Diagrama del stack, con stack-diagram |
| ¿Dónde está cada cosa? (para la IA) | Grafo, con graphify |

### Diagramas de flujo: cómo funciona el sistema, en español

[diagram-design](https://github.com/cathrynlavery/diagram-design) dibuja flujos,
carriles por persona, pasos o estados como un HTML que se abre sin conexión,
con tamaño de diapositiva. Aquí no se usa Mermaid.

```
docs/maps/src/<nombre>.flow.html ──► project-maps flow ──► docs/maps/<nombre>.html
 (lo escribe el agente a partir        (¿todo en español?      + captura PNG para revisar
  de lo que ya funciona)                ¿sin red? ¿bien trazado?)   o poner en una diapositiva
```

- **100 % en español, y se comprueba.** `project-maps flow` no publica un diagrama
  con palabras en inglés, tildes o eñes que faltan (`SI`, `VALIDACION`), preguntas
  sin `¿` o huecos de la plantilla, y dice qué poner en su lugar. Incluye los
  textos para lectores de pantalla. Las marcas con palabras en inglés se declaran
  en el propio diagrama (`nombres-propios: Google Calendar`), igual que una palabra
  correcta que parezca un error (`palabras-admitidas: ultima`). Detecta lo habitual,
  no es un corrector ortográfico: la captura también se revisa.
- **Habla del producto, no del código:** usa el vocabulario de `docs/product.md` y
  dibuja solo lo que ya funciona.
- **Se mantiene solo lo necesario:** `./init.sh` avisa si cambió el producto o se
  cerraron features desde la última revisión.
- **Incluida en cada proyecto**, copiada tal cual del commit revisado y con su huella
  en `skills.lock`. Puntúa 49/100 con la tabla del harness (autor individual y un
  aviso de Snyk), así que no se propondría sola: está por decisión expresa. La
  revisión, y cómo quitarla de un proyecto, en la skill `docs-project-maps` §1.

### Grafo, código y stack

| | Grafo (IA) | Diagramas (personas) | Diagrama del stack (personas) |
|---|---|---|---|
| Herramienta | [graphify](https://github.com/Graphify-Labs/graphify) (`uv tool install graphifyy`) | [archify](https://github.com/tt-a1i/archify), instalada con `skills-lock` fijando el commit | [stack-diagram](https://github.com/caru-ini/stack-diagram), instalada con `skills-lock` fijando el commit revisado |
| Qué muestra | Módulos, símbolos y relaciones del código | Estructura del código: capas, módulos, flujos, datos | Tecnologías y servicios del proyecto y cómo se conectan, con logotipos oficiales |
| Salida | `graphify-out/GRAPH_REPORT.md` + `graph.json` (versionados) | `docs/maps/<nombre>.html` desde `docs/maps/src/<nombre>.<tipo>.json`, con índice en `docs/maps/README.md` | `docs/maps/<nombre>.html` desde `docs/maps/src/<nombre>.stack.html` + `<nombre>.icons`, en el mismo índice |
| Privacidad | Por defecto solo código, sin modelos: nada sale de la máquina | Sin llamadas de red (se desactiva la comprobación de actualizaciones) | Solo descarga logotipos. Su galería pública no se ofrece, y publicar en ella pide tu confirmación |
| Actualización | `project-maps graph` al cerrar cada feature; opcional `graphify hook install` para cada commit | El agente **edita** la fuente JSON cuando una feature cambia la arquitectura y ejecuta `project-maps render` | El agente **edita** el borrador cuando cambia el stack y ejecuta `project-maps stack`, que genera capturas en tema claro y oscuro para revisarlo |
| Quién lo usa | `explorer` e `implementer` consultan el grafo (`graphify query`, `callers`, `importers`) antes de buscar a mano | Cualquiera: los HTML se abren sin instalar nada | Cualquiera, y quien decide el stack o una migración (diagrama actual y de destino) |

`./init.sh` avisa (sin bloquear) cuando el código cambió después del grafo o
cuando los diagramas pueden haber quedado desfasados (cambió el stack,
`docs/architecture.md`, `docs/stack.md`, o se cerraron features desde la
última revisión). `.graphifyignore` evita que el código de las skills
instaladas en `.claude/` entre en el grafo.

stack-diagram puntúa 43/100 con la tabla del harness, por debajo del mínimo de
60 para proponerla sola. Por eso solo se instala si la aceptas expresamente; la
revisión y los motivos están en la skill `docs-project-maps`.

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

## Licencia

[MIT](LICENSE): cualquiera puede usar, copiar, modificar y distribuir el harness,
incluso en proyectos cerrados o comerciales, manteniendo el aviso de copyright.
La licencia es del harness, no de tus proyectos: `apply-template.sh` no copia
`LICENSE`, y cada proyecto elige la suya. Las skills de terceros incluidas
conservan su propia licencia (ver `template/.claude/skills/README.md`).
