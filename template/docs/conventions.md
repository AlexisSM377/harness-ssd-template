# Conventions — {{PROJECT_NAME}}

> Reglas de estilo, nombres y patrones que todo el código de este proyecto
> debe seguir. Cuando tengas duda sobre cómo hacer algo, busca aquí primero.
>
> **Rellenar en la primera sesión del proyecto.** Este archivo es un esqueleto
> a completar con las convenciones reales de `{{STACK}}` — no lo dejes vacío
> más de una sesión de trabajo.

---

## Gestor de paquetes y dependencias

- **JS/TS: pnpm, siempre.** `pnpm install`, `pnpm add <paquete>`,
  `pnpm add -D <paquete>`, `pnpm dlx <herramienta>` (en vez de `npx`),
  `pnpm create <plantilla>`. En CI: `pnpm install --frozen-lockfile`.
- Versión de pnpm fijada en `package.json` (`"packageManager": "pnpm@X.Y.Z"`) y
  de Node en `.nvmrc` + `engines.node`.
- Un solo lockfile (`pnpm-lock.yaml`), versionado; monorepo con `pnpm-workspace.yaml`.
- Otros ecosistemas: su gestor estándar con lockfile (Python: uv).
- Criterios para aceptar una dependencia: `.claude/skills/harness-stack-advisor/criteria.md`.
- `bash scripts/stack-check` revisa todo lo anterior.

---

## Formato del código

- Lo pone `bash scripts/format`: oxfmt para JS/TS, JSON, CSS, HTML, YAML,
  TOML y Markdown; el formateador oficial para los demás lenguajes (ruff,
  gofmt, rustfmt…). El hook `.claude/hooks/format` lo aplica tras cada edición
  del agente.
- Opciones en `.oxfmtrc.json` y `.editorconfig` (o en la configuración del
  formateador de cada lenguaje), nunca como parámetros.
- Formateadores de este proyecto: <rellenar al decidir el stack, p. ej. "oxfmt
  (pnpm add -D --save-exact oxfmt), ruff"> — `bash scripts/format --tools`.
- Lenguajes sin formateador: `.claude/skills/harness-code-format/SKILL.md` §4.

## Nombres de archivos

<!-- Tabla tipo-de-archivo → patrón → ejemplo, análoga a la convención NestJS
     original: domain entity, repository interface, ORM entity, DTO, use case,
     controller, mapper, module, guard, etc. Adaptar a los tipos de archivo
     reales de {{STACK}}. -->

| Tipo | Patrón | Ejemplo |
|---|---|---|
| — | — | — |

---

## Tokens de inyección / resolución de dependencias

<!-- Si el stack usa inyección de dependencias con tokens string (como NestJS),
     documentar aquí la regla de que el token en el registro y el token en el
     punto de inyección deben ser byte-idénticos. -->

---

## DTOs / validación de entrada

<!-- Librería de validación usada, patrón de DTOs de creación vs actualización. -->

---

## Manejo de errores

<!-- Tabla situación → tipo de excepción/error → código HTTP o equivalente. -->

| Situación | Excepción/Error | Código |
|---|---|---|
| Recurso no encontrado | — | 404 |
| Conflicto | — | 409 |
| Sin autenticación | — | 401 |
| Sin permisos | — | 403 |
| Datos inválidos | — | 400 |

---

## Tests

<!-- Framework de test, convención de nombres de archivo, cómo se nombra un
     test que cubre un requisito (ver docs/verification.md para la disciplina
     TDD completa): -->

```
describe('R1: <resumen del requisito>', () => { ... })
```

---

## Commits

Conventional commits, en inglés:

```
feat(<scope>): <descripción> (R1,R2)
fix(<scope>): <descripción> (R3)
refactor(<scope>): <descripción>
```

El `<scope>` es el nombre de la feature o módulo. Los R-ids referencian los
requisitos de `specs/<feature>/requirements.md` que ese commit satisface.

---

## Variables de entorno

<!-- Lista de variables requeridas por el proyecto, sin valores reales. -->

`HARNESS_FAILURE_FD` es interno. El supervisor lo asigna al descriptor de
escritura de una tubería para recibir el código de fallo de Cargo o pnpm.
El proyecto no necesita configurarlo.

El [gestor de recursos](resources.md) acepta `HARNESS_RESOURCE_PROFILE`,
`HARNESS_RESOURCE_RAM_MIB`, `HARNESS_RESOURCE_DISK_MIB`,
`HARNESS_RESOURCE_GROWTH_MIB`, `HARNESS_RESOURCE_WAIT_SECONDS` y
`HARNESS_RESOURCE_LOAD_PERCENT`. Los adaptadores pueden consultar
`HARNESS_BUILD_JOBS`. `HARNESS_RESOURCE_LEASE` es interno y dura un paso.
