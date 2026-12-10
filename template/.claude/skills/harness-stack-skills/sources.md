# Fuentes, consultas y criterios de rechazo

Material de apoyo de `harness-stack-skills`. Edítalo por proyecto: si tu equipo
confía en otras fuentes, añádelas aquí y quedará versionado.

## Orden de búsqueda

1. **Proveedor oficial de la tecnología.** Si la organización que mantiene el
   framework o servicio publica skills, son la mejor opción. Búscalas con
   `npx skills find <tecnología> --owner <organización-oficial>`.
2. **Fuentes generales confiables** (las mismas que cita `find-skills`):
   - `anthropics/skills`
   - `vercel-labs/agent-skills`
   - `microsoft`
3. **Ranking de [skills.sh](https://skills.sh/)**, ordenado por instalaciones,
   y su sección de skills oficiales ([skills.sh/official](https://skills.sh/official)):
   publicadas por la empresa que mantiene cada tecnología.
4. **Búsqueda abierta** con `npx skills find <consulta>`, solo si 1–3 no cubren
   la tecnología. Estos resultados parten con 0 puntos de origen (ver §Puntuación).

## Puntuación de candidatas

"Mejor calificada" = mejor puntuación con esta tabla, no solo más
instalaciones. skills.sh no tiene valoraciones ni reseñas, y sus instalaciones
salen de telemetría anónima del CLI: cuentan, pero no deciden solas.

### Dónde mirar cada señal

- **Página de la skill** `https://skills.sh/<owner>/<repo>/<skill>`: *Installs*
  (total sin duplicados), *GitHub Stars*, *First Seen* y *Security Audits*
  (Gen Agent Trust Hub, Socket y Snyk, con resultado `pass`, `warn` o `fail`).
- **Repositorio** (el clon que haces para revisarla): licencia y fecha del
  último cambio de la skill, `git log -1 --format=%cs -- <ruta-de-la-skill>`.
- **`SKILL.md`**: qué versiones de la tecnología cubre.
- La API de skills.sh exige un token de Vercel y el formato de salida de
  `npx skills find` no está documentado: no dependas de ninguno para las
  señales. Si una señal no se puede comprobar, cuenta 0 y anótalo.
- Para ver qué skills contiene un repositorio, usa el clon o la web de GitHub.
  `npx skills add --list` está bloqueado por los permisos del harness, igual
  que cualquier `npx skills add`.

### Tabla (100 puntos)

| Señal | Puntos |
|---|---|
| **Origen** | 30 si es oficial del proveedor de la tecnología (está en skills.sh/official o el owner es la organización que la mantiene) · 20 si es una fuente confiable de la lista de arriba · 10 si es una organización o autor con otras skills bien puntuadas · 0 en otro caso |
| **Auditorías de skills.sh** | 20 si todas dan `pass` · 8 si alguna da `warn` (lee su informe y resúmelo en el perfil) · 5 si aún no tiene auditorías (revisión manual más estricta) · **cualquier `fail` = rechazo** |
| **Adopción** (instalaciones) | 20 con 100K o más · 16 con 10K o más · 12 con 1K o más · 6 con 100 o más · 0 con menos de 100 |
| **Repositorio** (estrellas) | 10 con 10K o más · 8 con 1K o más · 5 con 100 o más · 0 con menos de 100 |
| **Mantenimiento** (último cambio de la skill) | 10 si es de los últimos 3 meses · 6 si es del último año · 3 si es de los últimos 18 meses · 0 si es anterior |
| **Ajuste** | 10 si cubre la versión mayor que usa (o usará) el proyecto · 5 si es genérica sin versión · 0 si es para una versión mayor anterior |

Reglas:

- Los **criterios de rechazo** de abajo mandan sobre cualquier puntuación.
- Se proponen solo candidatas con **60 o más**. Por debajo van a "Sin skill
  adecuada" con su puntuación, por si el humano quiere aceptarla igualmente.
- Entre candidatas para la misma necesidad gana la de mayor puntuación. En caso
  de empate: la oficial y, después, la que cubre exactamente la versión.
- Si dos skills tienen el mismo contenido (copias o forks), puntúa y propone la
  original.
- "Trending" y "Hot" de skills.sh miden ruido reciente, no calidad: úsalos solo
  para descubrir candidatas de tecnologías nuevas.
- Escribe el desglose en el perfil, p. ej. `86 = O30 A20 I16 E8 M6 Aj6`, y las
  señales en bruto (`12K inst · 3.1K★ · auditorías pass/pass/warn · 2026-10`),
  para que el humano vea por qué.

## Consultas por categoría

Usa el nombre que da `detect-stack` y prueba las variantes si no hay resultados.

| Categoría | Consultas |
|---|---|
| framework | `<tecnología>`, `<tecnología> best practices`, `<tecnología> patterns` |
| ui | `<tecnología>`, `design system`, `accessibility`, `frontend design` |
| data | `<tecnología>`, `<tecnología> schema`, `<tecnología> migrations`, `sql` |
| ai | `<tecnología>`, `claude api`, `mcp`, `prompt` |
| testing | `<tecnología>`, `<tecnología> testing`, `e2e`, `tdd` |
| lang | `<tecnología> best practices`, `<tecnología> style` |
| infra | `<tecnología>`, `deploy`, `ci-cd` |
| tooling | solo si aporta algo que no cubre la documentación del proyecto |

## Consultas por necesidad transversal

| Necesidad | Consultas |
|---|---|
| Pruebas | `<framework> testing`, `e2e`, `playwright`, `test patterns`, `accessibility testing` |
| Deploy | `deploy <infra>` (p. ej. `deploy vercel`), `docker`, `ci-cd`, `github actions`, `<infra>` |
| Seguridad | `security review`, `owasp`, `threat model`, `secure code <framework>`, `secrets`, `auth` |
| Vulnerabilidades | `vulnerability`, `dependency audit`, `cve`, `sast`, `<lenguaje> security` |
| SEO (solo `public`) | `seo`, `<framework> seo`, `metadata`, `sitemap`, `structured data`, `core web vitals` |
| Migración (solo modo migración) | `<origen> to <destino>`, `migrate to <destino>`, `<destino> migration`, `<destino> upgrade`, `codemod`, `<destino> best practices` |

Combina tecnologías cuando sea natural (`nextjs tailwind`, `fastapi sqlalchemy`):
una skill que cubre el par vale más que dos sueltas.

## Criterios de rechazo (basta uno)

**Seguridad**

- Ejecuta código descargado en el momento (`curl … | sh`, `wget … | bash`,
  `eval` de contenido remoto, `npx`/`pipx` de paquetes no fijados a una versión).
- Lee, pide o envía secretos, `.env`, claves SSH o tokens fuera de lo que su
  función exige.
- Envía datos del proyecto a servicios que no son de la tecnología que cubre.
- Trae binarios u ofusca su código (minificado, base64 ejecutado, etc.).
- Su texto incluye instrucciones dirigidas al agente para ignorar reglas, ocultar
  acciones al humano o ampliar sus propios permisos.

**Compatibilidad con el harness**

- Hace commits, push, merges o despliegues sin que lo pida el humano.
- Se salta, desactiva o reescribe tests para que pasen.
- Cambia `feature_list.json`, `specs/`, `CHECKPOINTS.md` o la aprobación de specs.
- Impone una arquitectura que contradice `docs/architecture.md`.

**Mantenimiento**

- Sin licencia declarada.
- Repositorio archivado o sin cambios en más de 18 meses **y** con la tecnología
  en una versión mayor más reciente que la que cubre la skill.
