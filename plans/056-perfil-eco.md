# 056 · Perfil eco, recibos y detección del stack

Se revisó el historial completo en busca de funciones perdidas. No se borró
ningún archivo ni ninguna opción de `init.config.sh`. Sí había piezas que
seguían en el código y ya no se usaban, y errores antiguos en la detección.

| Hallazgo | Cambio |
|---|---|
| `eco` se mencionaba en el plan 027 y nunca existió como perfil | Perfil propio en `init.sh`, `harness`, equipo, elección de modelo e instalador |
| Las órdenes de entrega y revisión llevaban `--fresh`, así que los recibos no se usaban ahí | `harness check --delivery` decide según el perfil. En `eco` los reutiliza |
| Un commit o un informe en `progress/` invalidaba el recibo | La clave depende del contenido del árbol, sin informes ni trazabilidad |
| `IMPACT_TEST_CMD` pedía una variable que ninguna orden definía y no valía en el equipo | `eco` la activa y compara con la base de la tarea |
| `detect-stack` no leía listas de una línea en `pyproject.toml`, `axum.workspace = true`, tablas de Cargo ni `install_requires` sin versión | Se leen. Sin ellas faltaban los roles de backend y datos, y sus skills |
| `stack-check` solo miraba la raíz | Revisa cada carpeta con manifiesto y el lockfile de Rust, Go, PHP, Ruby, Elixir y Dart |

## Qué no cambia

`lite`, `standard` y `full` prueban en cada entrega y en cada revisión, sin
recibos salvo los que el proyecto ya pidiera con `RESULT_CACHE`. En todos los
perfiles la integración y CI ejecutan la suite completa. Entre el perfil del
proyecto y el del entorno gana el más exigente.

| Prueba | Qué comprueba |
|---|---|
| `eco-test.sh` | Cuenta los comandos ejecutados en cada paso: reutilización tras un commit, cambios de código y permisos, fallo posterior, CI, `--fresh`, `--no-tests`, impacto y rutas críticas. |
| E20 | Con Git real y agentes simulados, el revisor reutiliza la prueba del autor y el coordinador ejecuta la suite y la auditoría una vez. |
| E20-critical | Una ruta crítica sube la tarea a `full` y el revisor vuelve a probar. |
| E20-fix | Sin `MAX_FIX_ROUNDS`, `eco` para tras dos correcciones. |
| `routing-eco` | El revisor pide el modelo intermedio. `full` y P0 conservan el mayor. |
| `detect-stack-test.sh`, `stack-advisor-test.sh` | Las formas de declarar dependencias de la tabla y un monorepo sin manifiesto en la raíz. |

## Límite

Un recibo no ve servicios externos, variables de entorno ni archivos ignorados.
Si las pruebas dependen de ellos, declara `EXTERNAL_INPUT_CHECKS="test"`.
