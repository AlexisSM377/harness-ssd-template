# harness-sdd-template — Status

**Última actualización**: 2026-12-28
**Última versión publicada**: Harness SDD 2.2.0 (`v2.2.0`)
**Licencia**: MIT (`LICENSE`)
**Pruebas**: 45 suites en `bash tests/run.sh`
**En producción**: n/a (es una plantilla, no un proyecto desplegable)

---

## En revisión

El [presupuesto de recursos](template/docs/resources.md) permite que los
proyectos de una misma cuenta se repartan las tareas pesadas por turnos.
Incluye `harness run`, `harness resources --json` y pruebas de contención,
cancelación, límites y reutilización de resultados. Viene activo (`auto`), se
desactiva con `off` y no cambia la calidad exigida en cada proyecto.

El [plan 060](plans/060-contexto-evidencia-y-recursos.md) añade presupuestos de
contexto, evidencia por caso, selección de pruebas por módulo, retención de
compilaciones y un observador local opcional. Sin nueva etiqueta de versión.

La skill `harness-app-check` arranca la aplicación al entregar y revisar, y guarda en
`docs/arranque.md` cómo se hace. El reviewer intenta refutar el informe ejecutándolo.

## Arranque asistido, menos contexto fijo y versión 2.2

El [plan 059](plans/059-arranque-contexto-y-version.md) añade `harness setup` y
`harness protect`, reduce a menos de la mitad las instrucciones que carga cada agente,
deja los diagramas para cuando se pidan y divide `agent-team` en módulos. Las novedades
para quien usa el harness están en [docs/novedades.md](docs/novedades.md).

## Rama de prueba, desarrollo en local y más clientes

El [plan 058](plans/058-ramas-clientes-y-guia.md) lleva el trabajo a una rama de
prueba y pide autorización para pasar a la principal, evita crear imágenes durante
el desarrollo, suma Antigravity y hasta tres OpenCode al equipo, y deja OmniRoute
solo para Kilo, como opción que se activa si se quiere. El README explica qué hace
el harness y la guía de cada herramienta está en `template/docs/guia.md`.

## Contexto mínimo, Kilo y OmniRoute

El [plan 057](plans/057-contexto-y-clientes.md) añade `harness context` y la
integración con Obsidian, suma Kilo Code y OpenCode Go al equipo, prepara
OmniRoute con sus registros recortados y corrige el arranque con OpenCode 2.
Incluye las skills `ponytail`, `shipping-and-launch` y
`observability-and-instrumentation`.

## Perfil eco y piezas reconectadas

El [plan 056](plans/056-perfil-eco.md) añade el perfil `eco`, vuelve a usar los
recibos en la entrega y la revisión, y corrige la detección del stack en
proyectos con frontend y backend en carpetas separadas.

## Pruebas de frontend y backend

El [plan 055](plans/055-pruebas-por-area.md) separa las pruebas por área
durante el desarrollo y la revisión. La entrega y CI conservan la suite completa.

## Auditoría sobre `e0f9d00`

La [revisión 054](plans/054-revision-e0f9d00.md) cubre la configuración
efectiva de Git, la validación de rutas en `doctor`, el espacio de los
hooks y las decisiones de reintento con Jest y Rust.

## Auditoría sobre `666f48e`

La [revisión 053](plans/053-revision-666f48e.md) cubre las reglas booleanas
y los auxiliares de Git, el presupuesto de recuperación de los hooks y
los diagnósticos de Jest y Rust.

## Auditoría sobre `78df057`

La [revisión 052](plans/052-revision-78df057.md) cubre las reglas locales
de fusión, los fallos por caso de Jest y Rust y el presupuesto de informes
de hooks. Se mantienen las comprobaciones del perfil Full.

## Auditoría sobre `27ab26b`

La [revisión 051](plans/051-revision-27ab26b.md) cubre el contexto de los
hooks, sus copias pendientes, el orden y contenido de los fallos,
la retirada por etapas y los cambios de estructura en Git.

## Auditoría sobre `f39a121`

La [revisión 050](plans/050-revision-f39a121.md) cubre los vetos de Git,
los cambios de los formateadores, las reservas ante errores de pruebas,
el límite de JUnit y las interrupciones del lector de informes.

## Auditoría sobre `a3e7911`

La [revisión de publicación y diagnóstico](plans/049-revision-a3e7911.md)
cubre la actualización concurrente de la base, el índice del usuario,
los ejemplos en listas y las señales de fallo de los ejecutores.
El adaptador mixto retira los auxiliares de cada etapa por separado.

## Auditoría sobre `05d135a`

La [revisión de pausas y reintentos](plans/048-revision-05d135a.md)
cubre cinco correcciones, el retiro de procesos auxiliares y el reparto
de las 30 suites en macOS.

## Auditoría sobre `7b33048`

La [revisión de veredictos, reintentos y reservas](plans/047-revision-7b33048.md)
documenta seis correcciones y sus pruebas de regresión. Los proyectos con
identificadores enteros fuera del rango seguro pueden generar una propuesta
de migración sin modificar el archivo original.

## Auditoría sobre `ac1db54`

La [revisión del cierre de tareas activas](plans/046-revision-ac1db54.md)
compara siete escenarios en las dos rutas de entrega y comprueba la
reanudación sin reservas duplicadas.

## Auditoría sobre `2d28a6a`

La [revisión de cierre y diagnóstico](plans/045-revision-2d28a6a.md)
recoge los seis casos, la medición con 45 directorios y la corrección de
ShellCheck que bloqueó el trabajo de macOS en la ejecución 28.

## Auditoría sobre `b50c4ce`

La [revisión de entrega y recursos](plans/044-revision-b50c4ce.md) incluye
el fallo de Ubuntu al reutilizarse un inodo en ext4, los seis casos de la
auditoría y las mediciones de memoria en Linux.

## Auditoría sobre `48f26cc`

La [revisión A–E](plans/043-auditoria-a-e.md) cubre el veredicto completo y
único del revisor, el equipo aprobado en correcciones, relevos y
reanudaciones, la retirada de procesos del adaptador de Cargo y Vitest, la
regla `/lib/*` propia del proyecto y la vista previa estricta. También separa
las carpetas de compilación de las salidas desechables y pone primero la
causa en el resumen de un paso fallido. Validación local en Linux.

## Auditoría sobre `8dafd71`

La [revisión E1–E5](plans/042-auditoria-e1-e5.md) cubre el cierre del grupo de
procesos, las revisiones repetidas, la reparación explícita de reglas de Git,
el historial de modelos y las opciones que faltaban al actualizar. Incluye
mediciones de temporales y pruebas de salidas por ejecución en Linux.

## Control operativo

El [control operativo](plans/041-control-operativo.md) incluye recuperación de
sesiones, previsión y supervisión del disco, estado JSON, conciliación por
lotes y selección adaptativa de modelos. La [ejecución de CI de `c8dcd84`](https://github.com/AlexisSM377/harness-ssd-template/actions/runs/50373002332)
confirmó las 28 suites en Ubuntu y macOS, con Go nativo en ambos sistemas.

## Auditoría de main sobre `f4c60ac`

Las [regresiones M01–M05](plans/040-revision-main.md) se ejecutan con
`bash tests/main-review-test.sh`. La última etiqueta publicada entonces era
`v2.1.0`.

## Revisión de integración sobre `7353eec`

Las [regresiones F01–F08](plans/039-revision-integracion.md) se ejecutan con
`bash tests/integration-review-test.sh`. Puedes indicar casos concretos como
`F01-sub F02-cost F03`. El caso F05 también usa Go cuando está instalado.

## Suscripciones y consumo

El equipo usa de inicio Claude Code y Codex con una declaración temporal
de cuota incluida. Comprueba la [guía de proveedores](template/docs/providers.md)
antes de actualizar. La selección tiene en cuenta la carga y los resultados
por rol. Los importes estimados quedan separados de los recibos confirmados.
El [piloto de suscripciones](plans/038-piloto-suscripciones.md) documenta
el ciclo autenticado en un ejemplo, la lectura de cuotas, la prueba local
con OmniRoute y los máximos observados en dos cargas simultáneas. Los
[ensayos anteriores](plans/037-proveedores-y-cache.md) incluyen la caché
de compilación de Rust y CMake.

## Recursos y adaptadores en la rama de revisión

La [guía de operaciones](template/docs/team-operations.md) explica cómo
supervisar recursos y comprobar qué salidas registradas se pueden retirar.
Los [adaptadores](template/docs/verification.md) incluyen unittest, JUnit
XML, TRX y Go JSON. Consulta el [resultado del piloto](plans/036-recursos-y-adaptadores.md).

## Segunda revisión local sobre v2.1.0

Las correcciones R01–R07 y la vista previa de disco se prueban con
`bash tests/revision-test.sh`. Para repetir un caso aislado usa, por ejemplo,
`bash tests/agent-team-test.sh revision R02`. Los identificadores válidos son
R01 a R07 y `disk`. Consulta la [guía del equipo](template/docs/team-operations.md)
para recuperar una ronda y revisar los tamaños. La etiqueta publicada sigue
en la versión anterior a estas correcciones.

## Qué es este proyecto

Plantilla canónica versionada para arrancar proyectos nuevos con el arnés
Harness SDD (Spec-Driven Development). Ver `README.md` para los 8
componentes y `apply-template.sh` para instalarla en un proyecto destino.

---

## Cómo arrancar

```bash
./apply-template.sh <dir-proyecto-destino> <nombre-proyecto> [stack]
```

Este repo no tiene build — es documentación + shell scripts. Sus pruebas de
regresión se ejecutan con `bash tests/run.sh`. `template/init.sh` es el
`init.sh` que se copia al proyecto destino, no algo que se corre aquí.

---

## Estado actual

- Correcciones de `v2.1.0` en [la revisión V01–V10](plans/032-auditoria-v01-v10.md). La [segunda revisión V11–V18](plans/033-integracion-y-recursos.md) sustituye el recuento por un informe de casos.
- [Resiliencia y presupuesto](plans/034-resiliencia-y-presupuesto.md) añade cuotas de equipo, recuperación, reversión de actualizaciones, pruebas de concurrencia, selección por impacto y control de gasto.

- Los 8 componentes originales (specs, Clean Architecture, Obsidian,
  multi-IA, agentes, TDD, trazabilidad, `init.sh`) — estables desde
  `f76ff3f`, con 4 hardenings menores aplicados esta sesión (ver abajo).
- `template/.claude/skills/` — convención de skills reutilizables, plana con
  prefijo de track (`<track>-<nombre>/SKILL.md`). Ver
  `template/.claude/skills/README.md`. Detalle de la decisión y por qué no
  se anida por categoría: `plans/001-flat-skills-taxonomy.md`.
- `template/.gitignore` — **nuevo**, seed con `.obsidian/` + ruido de OS.
  Antes no existía ninguno (plan 009).
- `tests/` — pruebas de regresión del propio template; comprueban, entre otras
  cosas, que las referencias al rango de checkpoints no diverjan de
  `template/CHECKPOINTS.md`.
- `.github/workflows/ci.yml` — CI en Ubuntu y macOS para cubrir GNU/BSD `sed`;
  ejecuta validación sintáctica, las pruebas de regresión y ShellCheck.
- `template/scripts/feature-list-query` — validación y consultas de
  `feature_list.json` con autodetección de `node` o `python3`; el arnés ya no
  impone Node como herramienta del stack destino.
- `template/scripts/validate-feature-gates` — convierte en comprobaciones
  ejecutables la aprobación humana de specs y la trazabilidad completa de toda
  feature marcada `done`; `spec_ready` e `in_progress` también exigen aprobación.
- `template/init.sh` trata la divergencia entre `STATUS.md` y
  `feature_list.json` como error bloqueante, no como aviso.
- `template/scripts/detect-stack` + skill `harness-stack-skills` — **nuevo**
  (plan 011): detecta el stack desde los manifiestos, propone skills revisadas
  en `.claude/stack-profile.md` con gate humano, e `init.sh` avisa cuando el
  stack cambia. `apply-template.sh` usa el stack detectado si no se indica uno.
- `template/scripts/audit-deps` + skill `security-vuln-patch` — **nuevo**
  (plan 011, extensión): auditoría de vulnerabilidades por ecosistema con
  `AUDIT_CMD` opcional en `init.sh`, y triage/parcheo por el flujo del harness.
  `harness-stack-skills` cubre además pruebas, deploy, seguridad y SEO (solo
  proyectos `public`).
- Endurecimiento (plan 012): `.gitignore` con secretos e `init.sh` que falla si
  hay uno versionado; `scripts/skills-lock` + `skills.lock` (instalación fijada
  al commit revisado, verificación por hash en `init.sh`); permisos en
  `.claude/settings.json`; checkpoint C8 + `docs/security.md` con riesgos
  aceptados que vencen; `apply-template.sh --upgrade` con manifiesto y fusión
  a tres bandas; CI del proyecto destino con auditoría semanal; `GEMINI.md`.
- Mapas del proyecto (plan 013): `scripts/project-maps` + skill
  `docs-project-maps`. Grafo de graphify para agentes (solo código, sin red) y
  diagramas de archify en `docs/maps/` para personas; avisos en `init.sh` y
  paso en el cierre de cada feature.
- Decisión de stack (plan 014): skill `harness-stack-advisor` (recomienda desde
  una idea o diagnostica uno existente), `docs/stack.md` con gate humano
  (`approved`/`kept`) que bloquea `in_progress`, `scripts/stack-check` (pnpm,
  lockfile, versiones fijadas, Docker) y checkpoint C9 de dependencias.
- Migración dirigida y puntuación de skills (plan 015): Modo C de
  `harness-stack-advisor` (equivalencias, estrategia incremental, tests de
  paridad, fases `migracion-*`, rollback), estado `migrating` en
  `docs/stack.md`, búsqueda de skills para el stack destino con temporales, y
  puntuación de 100 puntos con las señales reales de skills.sh.
- Correcciones de la revisión de código (plan 016): 8 hallazgos confirmados y
  corregidos con prueba (permisos de skills, riesgos aceptados, `--upgrade` a
  mitad de feature, falsos positivos de secretos, auditoría, borrados respetados).
- Guardián y sandbox (plan 017): hook `PreToolUse` `.claude/hooks/guard` que
  revisa cada comando y ruta (secretos, skills, push forzado) y sandbox de
  Claude Code activado; `init.sh` avisa si faltan bubblewrap/socat.
- Diagrama del stack (plan 018): stack-diagram como tercer mapa opcional
  (`project-maps stack`), instalado fijando el commit revisado y solo con
  aprobación; `.graphifyignore` saca `.claude/` del grafo.
- Formato del código (plan 019): `scripts/format` con oxfmt para JS/TS y web
  y el formateador oficial de cada lenguaje; hook `PostToolUse`
  `.claude/hooks/format` que formatea lo que escribe el agente y le avisa en
  los lenguajes sin formateador (skill `harness-code-format`); checkpoint C10.
- Herramientas que faltan (plan 020): `scripts/setup-tools` dice qué falta,
  para qué y cómo instalarlo; `--install` lo instala y, si hacen falta
  permisos de administrador, el sistema se los pide al humano (ventana de
  contraseña en Linux y macOS, UAC en Windows).
- Producto y diseño propios (plan 021): skill `harness-product-design` que
  entrevista al humano y escribe `docs/product.md` (usuarios, vocabulario,
  reglas, voz) y, si hay interfaz, `docs/visual-direction.md` (dirección visual elegida
  entre 2 o 3, como tokens y reglas); checkpoint C11; `detect-stack --roles`
  y búsqueda de skills por oficio (diseño, frontend, backend, base de datos)
  con candidatas ya revisadas en `harness-stack-skills/sources.md`. Revisado
  el 2026-12-11 con dos revisiones independientes y dos sesiones reales de
  Claude Code: `skipped` y `not-applicable` exigen la casilla humana, una spec
  aprobada exige producto definido (con exención al actualizar), la entrevista
  no sugiere hechos y la dirección visual documenta la interfaz existente en
  vez de rediseñarla.
- Librería de componentes (plan 022): skill `harness-ui-library` que compara las
  mejores librerías para el framework elegido; el humano marca una, varias o
  ninguna en `docs/stack.md` §5.1 (`ui_library`) y `harness-stack-skills` busca
  la skill de cada una, con alternativas (MCP, `llms.txt`) cuando la oficial no
  pasa la revisión. `detect-stack` reconoce 31 librerías más, y shadcn por
  `components.json`.
- Diagramas de flujo y UI Skills (plan 023): diagram-design, incluida en
  la plantilla, como cuarto mapa (`project-maps flow`) para explicar y presentar cómo funciona el
  sistema, 100 % en español y comprobado por `check_flow.py`; tres skills
  de `ibelick/skills` incluidas (accesibilidad, animaciones, auditoría de
  interfaz), 16 candidatas puntuadas del catálogo UI Skills que se proponen según
  el stack detectado, y el catálogo solo para descubrir.
- Auditoría con ejecución real (plan 024): los cuatro subagentes llevan la cabecera
  que Claude Code exige para registrarlos (antes no se podían lanzar por su nombre),
  `--upgrade` respeta las skills modificadas, saltos de línea LF también en Windows
  y `stack-check` avisa si Tailwind escanea `.claude/`.
- Equipo de agentes (plan 025): `scripts/agent-team` y la skill `harness-agent-team`
  detectan herdr y los agentes instalados y, con una aprobación por proyecto,
  reparten las features con spec aprobada: una copia por feature, implementa uno,
  revisa otro y se integra en local lo que pasa `./init.sh`. `feature_list.json`
  admite `depends_on`. `agent-team specs` escribe varias specs a la vez.
- Mejoras sacadas de dos proyectos reales (plan 026): `--upgrade` reconoce versiones
  anteriores y une cambios, `MAX_IN_PROGRESS`, `AUDIT_EXCLUDE`, guardián sin falsos
  positivos por texto, aviso de specs que esperan aprobación y trazabilidad que
  no cuadra, y lista de entrega del implementer con los rechazos más repetidos.
- **Harness SDD 2.0** (planes 027–031, 2026-12-17). Todo es opcional: sin
  configurar nada, un proyecto funciona igual que antes.
  - Verificación:
    - `REQUIRED_CHECKS` y perfiles `HARNESS_PROFILE` eco/lite/standard/full;
    - `CRITICAL_PATHS` sube una feature a full, con revisión por otro agente;
    - salida compacta (`HARNESS_COMPACT=1`) con secretos tapados;
    - recibos (`RESULT_CACHE`) que nunca se usan en CI, en full ni al integrar.
  - Aprobación:
    - deja de valer si los requisitos cambian después de su commit;
    - opcionalmente, exige un commit firmado por `APPROVERS`.
  - Equipo de agentes:
    - una sola instalación al integrar;
    - mínimos de disco y memoria, como mucho un agente por núcleo;
    - `MAX_FIX_ROUNDS`, y para ante un fallo idéntico;
    - limpieza de copias (`cleanup`) e informe (`report`) con las rondas por feature.
  - Skills y tokens:
    - `harness-stack-skills` propone, por stack y arquitectura, la guía oficial
      del framework, reglas por módulo y activación manual, con su coste en contexto;
    - skill `harness-cambio-minimo`;
    - `skills-lock audit` (alcance, cliente, coste, colisiones);
    - `skills-lock sync-clients` (`.agents/skills/` para Codex, Gemini y Antigravity).
  - Uso diario:
    - `scripts/harness`: `status`, `check`, `doctor`, `watch`, `team`, `skills`, `report`, `hooks`;
    - `apply-template.sh --preguntar`;
    - `--upgrade` añade las opciones nuevas de `init.config.sh` sin tocar las del proyecto.
  - Seguridad con cualquier agente: hooks de git en `.githooks/`. Bloquean secretos,
    skills sin registrar, push forzado y borrar ramas. El guardián de Claude
    impide saltárselos con `--no-verify` o cambiando `core.hooksPath`.
  - Detalle de cada parte en `plans/027` a `plans/031`.
- `plans/` — usado por el skill `/improve` para planes de mejora de este
  mismo repo (plantilla). Planes 001–031 en `main`.

---

## Pendiente

- Validar el ciclo interactivo de Herdr con clientes reales en un
  proyecto autorizado. El ciclo autenticado del piloto usó las interfaces
  de línea de comandos y un ejemplo desechable.

- Conciliar importes con justificantes reales de cargo o cobertura por rol.
  El [presupuesto por ronda](template/docs/team-operations.md) conserva la
  reserva mientras falte el recibo. Una ronda en curso puede superar su reserva.

## Alcance

Se mantienen los comandos Bash de la plantilla. Una aplicación CLI/TUI
independiente correspondería a otro repositorio. El catálogo local de
OmniRoute y las consultas HTTP requieren activar el modo externo.

---

## Última sesión

**2026-12-17** — Harness SDD 2.0 a partir de una revisión externa, el "Plan
integral de evolución" (R1–R80) y el anexo de skills y tokens (R81–R88). Se
hizo en cinco rondas (planes 027–031), cada una con sus pruebas. La suite
completa está en verde y ShellCheck limpio en Linux. Durante el trabajo se
corrigieron tres fallos:

- un paso llamado dentro de `||`, que hacía que bash ignorara `set -e`;
- dos `grep -q` al final de tuberías con `pipefail`.

Se eligió la licencia MIT. El CI pasó de 10 a 25 minutos: la suite tarda unos
7,5 min en Linux. En el PR #4 el CI pasó en Ubuntu (4 min) y macOS (9 min); se
fusionó en `main` y se etiquetó `v2.0.0`.

**2026-12-15** — Plan 024: auditoría ejecutando el harness de verdad (Claude Code,
Bash 3.2, ShellCheck, clon con `core.autocrlf`, actualizaciones con cambios
propios). Cada fallo corregido en código tiene su prueba. Pendiente: macOS real y
una feature completa con los agentes.

**2026-12-10** — Plan 011: skills según el stack. Nuevo `detect-stack`
(determinista, sin red, bash 3.2/BSD-compatible), skill `harness-stack-skills`
(búsqueda vía `find-skills`, revisión de calidad/seguridad/compatibilidad,
presupuesto de contexto, propuesta con casillas y gate humano), aviso no
bloqueante en `init.sh` basado en huella del stack, detección automática en
`apply-template.sh`, y `tests/detect-stack-test.sh`. Suite completa en verde
en Linux; ShellCheck y macOS pendientes de CI.

**2026-07-28** — Se detectó que Claude Code no autodetecta skills anidadas
en subcarpetas por categoría (solo escanea `.claude/skills/<nombre>/SKILL.md`,
un nivel — anthropics/claude-code#28266, #40640, feature request abierto sin
shippear). Se descartó replicar la estructura anidada de una captura de
referencia ("loopkit" vault) y en su lugar se definió convención plana con
prefijo de track. Se agregó `template/.claude/skills/README.md` (convención
+ 9 tracks sugeridos) y un skill de ejemplo (`docs-readme-sync`). Se
actualizaron `README.md` y `template/AGENTS.md` para reflejar la nueva
ubicación (plan 001).

Más tarde en la misma fecha: self-audit directo de este repo (sin
subagentes, tamaño lo permite) via `/improve`, 4 findings encontrados y
planeados (007-010):
- **007**: `feature_list.json` no tenía schema documentado — se agregó
  sección "Schema de una entrada" en `docs/specs.md`.
- **008**: `apply-template.sh` usaba `sed -i` estilo GNU, rompía en
  macOS/BSD sed por defecto — ahora detecta el flavor y rama la invocación.
- **009**: no existía ningún `.gitignore` pese a que README/docs/obsidian.md
  instruían añadir `.obsidian/` — se agregó `template/.gitignore` seed.
- **010**: `init.sh` §4 (coherencia del arnés) no cubría 2 de los 5 docs que
  `CHECKPOINTS.md` C1 promete, ni `specs/_template/` — ahora los cubre.

Los 4 ejecutados vía `/improve execute` (4 executors en worktrees aislados,
uno por plan), revisados y aprobados individualmente, mergeados a `main`
secuencialmente (008 y 009 auto-mergearon limpio en `apply-template.sh`,
hunks no solapados). Smoke test de integración final
(`apply-template.sh` + `init.sh` corridos juntos contra un proyecto
scratch) confirmó todo verde post-merge. Worktrees y branches temporales
(4 `advisor/*` + 4 `worktree-agent-*`) limpiados. Resultado: verde.
Próximos pasos: ninguno pendiente de esta sesión — quedan 2 ideas de
dirección sin planear (ver `plans/README.md` §"Direction findings
surfaced"), no bloqueantes.

---

## Stack

N/A — este repo es la plantilla en sí (bash + markdown). El stack real vive
en cada proyecto destino, configurado en su `init.config.sh`.
