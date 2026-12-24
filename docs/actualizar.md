# Actualizar un proyecto que ya tiene el harness

Haz commit de tu proyecto antes de empezar: así puedes volver atrás.

```bash
bash apply-template.sh --upgrade --dry-run <dir-proyecto>   # enseña el plan, no escribe
bash apply-template.sh --upgrade <dir-proyecto>
```

Necesita un clon completo de esta plantilla, con su historial. Sin él no puede
distinguir tus cambios de una versión anterior y toda diferencia cuenta como conflicto.

## Qué hace con cada archivo

| Caso | Resultado |
|---|---|
| No lo modificaste | Se actualiza (`ACTUALIZADO`) |
| Lo modificaste y la plantilla no cambió | Se respeta el tuyo |
| Los dos cambiasteis partes distintas | Se unen (`FUSIONADO`), solo si tu archivo está en un commit. Revísalo con `git diff` |
| Los dos cambiasteis lo mismo | El tuyo se queda y el nuevo va a `<archivo>.harness-new` (`CONFLICTO`) |
| Es nuevo | Se copia |
| Ya no está en la plantilla | Se avisa (`OBSOLETO`) y no se borra |

**Nunca se reemplaza lo tuyo:** `feature_list.json`, `STATUS.md`, `progress/`, `specs/`,
`init.config.sh`, `.editorconfig`, `.oxfmtrc.json` y, en `docs/`, `product.md`,
`stack.md`, `visual-direction.md`, `architecture.md`, `conventions.md` y `security.md`.
`skills.lock` se une y conserva tus skills. Las opciones nuevas de `init.config.sh` se
añaden al final, comentadas.

## Resolver un conflicto

El archivo `.harness-new` ya trae unido lo que no choca. En lo demás marca tres partes:

```
<<<<<<< tu versión
||||||| plantilla anterior
=======
```

Quédate con lo que quieras en tu archivo, borra las marcas y elimina el
`.harness-new`. En `AGENTS.md`, conserva las decisiones de tu proyecto. Después:

```bash
bash init.sh --harness-only
```

## Opciones para casos concretos

| Problema | Orden |
|---|---|
| Un clon no tiene los módulos de `lib/harness/` | `--upgrade --repair-modules --dry-run` y después sin `--dry-run` |
| Una versión antigua dejó `/lib/*` en `.gitignore` y oculta tu código | `--upgrade --repair-gitignore --strict --dry-run` y después sin `--dry-run` |
| Quieres que falle si falta un módulo o Git lo ignora | `--upgrade --strict` |
| Quieres comprobar algo más antes de darla por buena | `HARNESS_UPGRADE_VERIFY='bash init.sh --harness-only' bash apply-template.sh --upgrade <dir>` |

- Si Git ignora `lib/harness/` por tu `.gitignore` principal, se propone la excepción
  exacta. Las reglas de `.git/info/exclude`, las globales y las de otras carpetas no se
  tocan: te dice qué revisar.
- Después de reparar, mira `git diff -- .gitignore` y `git status --untracked-files=all`
  antes de hacer commit.

## Si se interrumpe

Los archivos que va a cambiar se guardan antes en `.harness-upgrade/`. Si algo falla,
se restauran solos, salvo los que alguien haya editado mientras tanto.

Con un corte brusco puede quedar esa carpeta. Cada `N.entry` indica la ruta y `N.before`
es el contenido anterior. Compara, recupera lo que falte y bórrala. No la subas a Git.

## Pruebas obligatorias en proyectos antiguos

Si usas un perfil, rutas críticas o exiges `test`, tu `TEST_CMD` debe escribir un informe
en `$HARNESS_TEST_REPORT` (TAP, Jest, JUnit, TRX o Go JSON). Un adaptador que solo
escriba un número en `HARNESS_TEST_COUNT_FILE` ya no vale. Hay ejemplos por ejecutor en
[verification.md](../template/docs/verification.md#acreditar-pruebas-obligatorias).

La actualización lee tu configuración sin ejecutarla y avisa si ve algo raro. Que no avise
no garantiza que el informe sea válido.

## Qué cambia al pasar a esta versión

- **`main` queda protegida.** Un commit directo se rechaza. Trabaja con
  `bash scripts/harness branch`, o pon `PROTECT_MAIN=0` si prefieres lo de antes.
- **No se crean imágenes durante el desarrollo.** Si ya despliegas con Docker, pon
  `DEPLOY_ENABLED=1`. Un `Dockerfile` que ya existía se conserva.
- **`AGENTS.md`, `CLAUDE.md` y los roles son más cortos.** Si los personalizaste, el nuevo
  queda en `<archivo>.harness-new`: copia ahí tus reglas y quédate con ese. La tabla con
  todos los archivos está ahora en `docs/mapa.md`.
- **Los diagramas ya no se actualizan en cada cierre.** Pídelos cuando los quieras.
- **OmniRoute se usa solo con Kilo.** Si tenías modelos `omniroute/…` en `opencode`,
  cámbialos por `opencode-go/…` en `docs/team-models.json`.
