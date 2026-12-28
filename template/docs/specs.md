# Specs — El proceso SDD completo

> SDD = Spec-Driven Development. Ninguna feature se implementa sin una spec
> aprobada por un humano. Este documento describe el ciclo completo.

---

## Quién escribe qué

| Rol | Escribe | Nunca hace |
|---|---|---|
| `spec_author` | `specs/<feature>/requirements.md` (requisitos EARS) | Escribir código |
| `explorer` | `progress/explore_<feature>.md` (investigación) | Escribir código o specs |
| `implementer` | Código + tests + `specs/<feature>/traceability.md` | Aprobarse su propia spec |
| `reviewer` | `progress/review_<feature>.md` (veredicto) | Editar código |
| Humano | Aprueba la spec (gate obligatorio) | — |

---

## Estados de una feature

```
pending → spec_ready → in_progress → done
```

1. **`pending`**: la feature existe en `feature_list.json`, sin spec o con la spec
   escrita y esperando al humano (`init.sh` lo recuerda). El `spec_author` no
   cambia el estado.
2. **`spec_ready`**: `spec_author` copió `specs/_template/` a
   `specs/<feature>/`, escribió requisitos EARS concretos y medibles en
   `requirements.md`, y un **humano marcó la casilla de aprobación**. Sin esa
   marca, la feature no puede estar en `spec_ready` ni pasar a `in_progress`;
   `init.sh` rechaza ambos estados si la aprobación no es válida.
3. **`in_progress`**: `implementer` trabaja siguiendo `specs/<feature>/tasks.md`
   (test rojo → verde → refactor por cada requisito), actualizando
   `traceability.md` tras cada commit.
4. **`done`**: `reviewer` valida contra `CHECKPOINTS.md` (C1–C11), en
   particular que `traceability.md` no tiene filas "pendiente" y que los
   tests nombran sus R-ids.

---

## Schema de una entrada en feature_list.json

Cada elemento del array es un objeto con estos campos:

| Campo | Tipo | Obligatorio | Significado |
|---|---|---|---|
| `id` | entero | sí | Único y estable, entre −9007199254740991 y 9007199254740991 inclusive |
| `external_id` | string | no | Identificador del sistema de origen, conservado como texto |
| `name` | string | sí | Slug usado como nombre de carpeta en `specs/<name>/` |
| `status` | string | sí | Uno de: `pending`, `spec_ready`, `in_progress`, `done` |
| `priority` | string | no | Valor libre (ej: `P1`/`P2`/`P3` o `alta`/`media`/`baja`) — elegir una convención por proyecto y mantenerla |
| `description` | string | no | Resumen de qué hace la feature; usado por `spec_author` como contexto inicial |
| `acceptance_criteria` | string[] | no | Lista de criterios en lenguaje natural; `spec_author` los traduce a requisitos EARS |
| `files_affected` | string[] | no | Rutas o módulos que probablemente toque la feature; pista para `explorer`/`spec_author`, no una restricción dura. `scripts/agent-team` la usa para no dar a la vez dos features que tocan lo mismo |
| `depends_on` | string[] | no | `name` de las features que tienen que estar `done` antes de empezar esta. `init.sh` rechaza nombres que no existen y ciclos |

Si importaste identificadores enteros fuera del rango seguro de JavaScript
o valores numéricos de `external_id`, genera una propuesta con Python 3
desde la raíz del proyecto. Parte del original con todos los dígitos.
Un valor que ya perdió precisión requiere volver a la fuente. Guarda la
salida en otro archivo para evitar truncar el original.

```bash
bash scripts/feature-list-query migrate-ids > feature_list.propuesta.json
git diff --no-index feature_list.json feature_list.propuesta.json
```

La propuesta convierte los enteros de `external_id` en texto y conserva
las cadenas existentes, incluidos sus ceros iniciales. Para un `id` fuera
de rango asigna el primer entero positivo libre y conserva todos los dígitos
en `external_id`. Si esa clave ya está ocupada, el comando se detiene.
Revisa las referencias externas
y las tareas activas antes de sustituir el archivo. Tras aceptar los cambios,
ejecuta `bash scripts/feature-list-query validate`. Las copias abiertas con
otra identidad necesitan una nueva revisión.

Ejemplo:

```json
{
  "id": 1,
  "name": "user-auth",
  "status": "pending",
  "priority": "P1",
  "description": "Permitir login con email y password",
  "acceptance_criteria": [
    "Usuario puede loguearse con credenciales válidas",
    "Sistema rechaza credenciales inválidas con 401"
  ],
  "files_affected": [
    "src/modules/auth/"
  ]
}
```

`init.sh` valida `id`, `name` y `status`, y usa `priority` al mostrar la próxima
feature. El resto es contexto opcional para `spec_author` — vale la pena
rellenarlo cuando ya se sabe, pero no bloquea nada si falta. Para procesar JSON,
el harness detecta automáticamente `node` o `python3`; no obliga a que el stack
de la aplicación use uno de ellos en particular.

---

## Cómo se crea la spec de una feature nueva

```
1. spec_author lee feature_list.json y docs/architecture.md
2. Copia specs/_template/ → specs/<feature-name>/
3. Escribe requirements.md: requisitos R1..Rn en notación EARS,
   concretos y verificables (no vagos)
4. Mantiene la feature en pending y aclara las decisiones abiertas.
5. El humano aprueba en requirements.md, marca la casilla y fecha la decisión.
6. El leader cambia la feature a spec_ready antes de lanzar implementer.
```

**La aprobación cubre lo que se aprobó.** `./init.sh` compara los requisitos
(las líneas `- **R<n>**…` y su continuación) con los del commit que trajo la
línea `Aprobado por humano` actual. Si cambiaron después, la feature no puede
seguir en `spec_ready` ni en `in_progress`. En `done` se rechaza el cambio si
la versión aprobada o la actual incluye decisiones estructuradas o una
política de evidencia. Los cierres antiguos sin esos campos reciben un aviso. Para
renovarla, el humano revisa la spec y cambia esa línea: pone una fecha nueva o,
si es el mismo día, añade una nota al final (`… (fecha: 2026-12-17) revisada`).

### Decisiones pendientes

Consulta primero producto, contratos y decisiones ya aceptadas. Plantea hasta
tres preguntas por ronda si la respuesta cambia el comportamiento, el coste o
los permisos. Anota cada decisión en `requirements.md` con un identificador
propio y el requisito afectado. Antes de la aprobación, escribe la pregunta así.

```markdown
- [ ] D1 (R1) | ¿Dónde se redondea? | pendiente | pendiente
```

Tras confirmarlo, actualiza R1 y reemplaza esa misma línea con la decisión.

```markdown
- [x] D1 (R1) | ¿Dónde se redondea? | Al total de la venta | Producto §6
```

No uses barras verticales dentro de los campos. Una decisión estructurada
pendiente, sin fuente, duplicada o referida a un requisito inexistente impide
la aprobación. Se comparan con Git tanto las respuestas como la política
`evidence`. Si cambian, renueva la aprobación. Las preguntas en prosa siguen
requiriendo revisión humana.

## Notación EARS (Easy Approach to Requirements Syntax)

```
WHEN <disparador>            THE SYSTEM SHALL <respuesta observable>
WHILE <estado>                THE SYSTEM SHALL <comportamiento>
IF <condición de error> THEN  THE SYSTEM SHALL <manejo>
```

Cada requisito debe ser observable y verificable con un test — si no se puede
escribir un test que falle/pase para un requisito, el requisito está mal
escrito.

---

## Cuándo se actualiza traceability.md

- **El implementer**, inmediatamente después de cada commit que satisface un
  requisito: reemplaza la fila "pendiente" de ese `R<n>` con el test que lo
  cubre y el hash del commit.
- **El reviewer**, al validar el cierre de la feature: confirma que no queda
  ninguna fila "pendiente" antes de aprobar (CHECKPOINTS.md C5).

---

## Evidencia por caso

Conserva **una sola fila por requisito**. Para más de una prueba separa las
referencias con punto y coma. En el siguiente ejemplo sustituye el hash por el
commit real de la implementación.

```markdown
| Requisito | Test | Commit |
|---|---|---|
| R1 | tests/cobros.py::test_R1; tests/cobros.py::test_R1_reintento | 0123abc feat: deduplicar cobros |
```

El validador comprueba el archivo versionado y el commit de implementación,
que debe pertenecer al historial de `HEAD` o al de un padre registrado en
`MERGE_HEAD` durante una fusión pendiente. Necesita al menos siete caracteres de
hash y un historial suficiente. Al combinar ramas, el árbol que se prueba
puede diferir de ese commit. Por eso se calcula su identidad antes y después
de las pruebas, incluyendo los cambios locales que Git no ignora.

En `init.config.sh`, `HARNESS_EVIDENCE` admite estas opciones.

| Modo | Efecto |
|---|---|
| `auto` (predeterminado) | Exige evidencia para cada feature terminada con `evidence: strict` en su cabecera de requisitos. La plantilla nueva ya incluye esa marca. Comprueba las referencias con hash reconocido si hay historial de Git. En cierres anteriores sin migrar, ya confirmados en HEAD con requisitos y traza intactos, una referencia irrecuperable genera un aviso. |
| `strict` | Exige evidencia en todas las features terminadas. |
| `legacy` | Permite migrar historiales sin referencias recuperables. Mantiene las comprobaciones de estructura y la exigencia de cada spec que ya declare `evidence: strict`. |

Para migrar, al reabrir una feature anterior, revisa las referencias, agrega
`evidence: strict` a la cabecera y pide nueva aprobación. Una feature sin
evidencia se identifica como histórica. No se infiere que sus pruebas pasaron.

`bash scripts/validate-feature-gates <feature> done` solo valida la estructura
y las referencias. La coincidencia con casos aprobados se comprueba al
ejecutar la suite completa sobre el candidato con la feature en `done`. En
integración se hace automáticamente. A mano usa `bash scripts/harness check
--fresh`. El modo estricto necesita `TEST_CMD` y un informe nuevo. Un
resultado parcial, un recibo de una ejecución anterior o una comprobación
`--harness-only` no acreditan el cierre.

| Formato | Nombre después de `::` |
|---|---|
| TAP plano | Descripción exacta tras el número y el guion opcional. Con unittest, el identificador completo del método. |
| JUnit | Atributo `name` del caso. Si hay `file`, debe corresponder a la ruta de la tabla. |
| Jest | `fullName` o, si falta, `title`. La ruta de la suite, cuando se informa, también debe coincidir. |
| TRX | `testName` de un resultado aprobado. |
| Go JSON | `Test` de una prueba final aprobada. |

Un nombre ambiguo, omitido, pendiente o ausente bloquea el cierre. Cuando
el informe carece de ruta, solo se puede contrastar el nombre único y
comprobar por separado la existencia del archivo. En el registro de integración
figuran el árbol y los vínculos con el commit de implementación. El revisor
sigue comprobando la aserción. Por ejemplo, R1 debe fallar al quitar la
protección que evita cobrar dos veces una misma petición y pasar al restaurarla.

## Relación con Obsidian

Las specs usan frontmatter YAML y wikilinks (`[[requirements]]`,
`[[../../docs/architecture|architecture]]`) para que el grafo de Obsidian
conecte feature ↔ spec ↔ sesiones de progreso. Ver `docs/obsidian.md`.
