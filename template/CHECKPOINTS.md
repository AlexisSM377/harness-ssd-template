# CHECKPOINTS — Evaluación del estado final

> En sistemas multi-agente no se evalúa el camino, se evalúa el destino.
> Estos son los checkpoints objetivos que un reviewer (humano o agente) usa
> para decidir si una feature está realmente terminada.

---

## C1 — El arnés está completo

- [ ] Existen los archivos base: `CLAUDE.md`, `AGENTS.md`, `CHECKPOINTS.md`, `STATUS.md`, `init.sh`, `init.config.sh`, `feature_list.json`
- [ ] Existen los 7 docs: `docs/architecture.md`, `docs/conventions.md`, `docs/verification.md`, `docs/specs.md`, `docs/obsidian.md`, `docs/security.md`, `docs/stack.md`
- [ ] Existe `specs/` con al menos la plantilla `_template/`
- [ ] Existen los 5 agentes: `.claude/agents/leader.md`, `spec_author.md`, `explorer.md`, `implementer.md`, `reviewer.md`
- [ ] `./init.sh` termina con exit code 0

---

## C2 — El estado es coherente

- [ ] Máximo una feature en `in_progress` en `feature_list.json`
- [ ] Toda feature `done` tiene al menos un test que la cubre
- [ ] `progress/current.md` está vacío (plantilla) o describe la sesión activa
- [ ] `progress/history.md` tiene entrada de cada sesión cerrada

---

## C3 — El código respeta la arquitectura

- [ ] La arquitectura respetada es la documentada en `docs/architecture.md`
      (capas domain / application / infrastructure, regla de dependencia hacia adentro)
- [ ] Las entidades de domain no importan nada de infrastructure (ORM, HTTP, IO)
- [ ] Los repositorios/contratos en domain son interfaces puras, sin implementación
- [ ] La capa application solo depende de interfaces, nunca de la implementación concreta
- [ ] La capa infrastructure implementa las interfaces de domain, no al revés

---

## C4 — TDD: toda feature done tiene tests que nombran sus R-ids

- [ ] Cada requisito `R<n>` de `specs/<feature>/requirements.md` tiene al menos
      un test que lo nombra explícitamente (ej: `describe('R1: ...')` o
      equivalente en el framework de test del stack)
- [ ] El historial de commits de la feature muestra el patrón test-primero
      (test rojo → implementación → verde → refactor), no todo en un commit

---

## C5 — Trazabilidad: R → test → commit

- [ ] `specs/<feature>/traceability.md` existe y no tiene ninguna fila "pendiente"
- [ ] Cada requisito tiene su test y su commit registrados
- [ ] Los commits de la feature siguen el formato `feat(<scope>): <desc> (R1,R2)`

---

## C6 — Specs: toda feature done tiene spec aprobada

- [ ] `specs/<feature>/requirements.md` existe con `status: approved` en el frontmatter
- [ ] La casilla "Aprobado por humano" está marcada con fecha `YYYY-MM-DD`
- [ ] Ningún requisito fue modificado después de la aprobación sin pasar de nuevo por el gate

---

## C7 — Ninguna feature deja código huérfano de una que reemplaza

- [ ] Si esta feature reemplaza o vuelve obsoleto un componente/módulo de una
      feature anterior (UI, use-case, endpoint), ese código viejo fue
      eliminado en el mismo cierre — no se dejó "por si acaso"
- [ ] Los tests del código eliminado también se eliminaron (no quedan
      `.spec`/`.test` de un archivo que ya no existe)
- [ ] `grep`/búsqueda de importadores del módulo reemplazado no devuelve
      resultados fuera de su propio archivo de test (que también se elimina)

---

## C8 — Seguridad

- [ ] `bash scripts/audit-deps` no reporta hallazgos sobre `AUDIT_LEVEL`, o
      cada hallazgo está en `docs/security.md` §Riesgos aceptados con fecha de
      revisión vigente
- [ ] El diff de la feature no contiene secretos (claves, tokens, contraseñas,
      archivos `.env`); si `gitleaks` está instalado, `gitleaks detect` sale limpio
- [ ] Toda entrada externa nueva (endpoint, formulario, webhook, archivo
      subido, argumento de CLI) se valida en el borde y tiene al menos un test
      que rechaza una entrada malformada o maliciosa
- [ ] Toda operación nueva que lee o modifica datos de un usuario comprueba la
      autorización y tiene un test de acceso denegado
- [ ] No se desactivó ningún control de seguridad: verificación TLS, CSRF,
      escapado de HTML, CORS `*` con credenciales, SQL por concatenación
- [ ] Las entradas nuevas están en la tabla "Entradas externas" de `docs/security.md`
- [ ] Si la exposición es `public`, los errores no exponen trazas ni detalles
      internos al cliente

---

## C9 — Stack y dependencias

- [ ] `docs/stack.md` tiene `status: approved` o `kept` con aprobación humana, y
      el stack usado coincide con él. Si la feature añade una pieza nueva de
      stack (framework, base de datos, servicio externo, runtime), `docs/stack.md`
      se actualizó y un humano lo aprobó
- [ ] Toda dependencia nueva se añadió con el gestor del proyecto (en JS/TS,
      `pnpm add` o `pnpm add -D`) y el lockfile va en el mismo commit
- [ ] Cada dependencia nueva cumple `.claude/skills/harness-stack-advisor/criteria.md`:
      versión estable (no beta, rc ni canary), mantenida, licencia compatible y
      sin compilación nativa si hay alternativa precompilada
- [ ] No se añadió una segunda librería para algo que ya resuelve otra del proyecto
- [ ] `bash scripts/stack-check` no muestra avisos nuevos respecto a antes de la feature
- [ ] Si es una fase de migración (`docs/stack.md` en `migrating`): el proyecto
      queda en verde (build y tests), los tests de paridad de §6.3 pasan, el
      rollback de §6.5 para esta fase sigue siendo posible, y no se adelantó
      trabajo de otra fase

---

## C10 — Formato del código

- [ ] Los archivos que tocó la feature tienen formato:
      `bash scripts/format --check <archivos>` termina con "OK formato al día"
      (o `FORMAT_CMD` pasa en `./init.sh`)
- [ ] Cada lenguaje de la feature usa su formateador (oxfmt para JS/TS y web,
      el oficial para los demás; ver `.claude/skills/harness-code-format/SKILL.md`),
      con su configuración versionada. Si falta uno, la feature lo anota y
      propone instalarlo
- [ ] El código de lenguajes sin formateador sigue las reglas de §4 de esa
      skill: indentación coherente, una instrucción por línea, líneas de 100
      caracteres como máximo, bloques separados, nada amontonado
- [ ] Ningún formateo masivo de código ajeno a la feature mezclado con su
      lógica: si hizo falta, va en un commit aparte

---

**Cómo usar este archivo:**
El agente `reviewer` recorre cada checkbox relevante a la feature trabajada,
marca `[x]` o `[ ]`, y rechaza el cierre si queda alguno vacío en C1–C10.
