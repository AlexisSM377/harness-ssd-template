# 039 · Revisión de integración sobre `7353eec`

La revisión cubre el coordinador, los informes y las actualizaciones. Las
pruebas crean proyectos temporales con Git y worktrees reales. Los clientes,
Herdr, el saldo y los recibos del equipo son simulados. El piloto de Go
ejecuta la herramienta local sin descargar dependencias.

En Linux pasaron las 24 suites anteriores y la nueva suite completa con
13 escenarios. Se ejecutaron por separado. Durante la primera pasada se
editó el instalador mientras Bash lo leía. Se repitió la suite afectada
con el archivo estable. Los 54 scripts pasaron `bash -n` y ShellCheck
terminó sin avisos de nivel warning o superior.

## Repetir una corrección

```bash
bash tests/integration-review-test.sh F01-sub F02-cost F03
bash tests/integration-review-test.sh
bash tests/run.sh
```

La primera orden selecciona tres variantes. La segunda ejecuta 13 escenarios
para los ocho hallazgos. La tercera incluye también las suites anteriores.
El caso F05 anuncia si falta Go y mantiene las muestras JSON sintéticas.
Los nombres que aparecen en la tabla corresponden a
[los casos ejecutables](../tests/integration-review-cases.sh).

## Resultado por hallazgo

| Caso | En `7353eec` | Cambio y comprobación local |
|---|---|---|
| F01, F01-lite, F01-full, F01-critical, F01-sub | Full exportado permitió autorrevisión y, en suscripción, integrar sin build. Full en el archivo protegía la entrega, aunque faltaba el perfil en el estado. | Se conserva el máximo entre configuración, entorno, historial de la tarea y rutas críticas. Los trabajadores reciben Full. Al cambiar de terminal, la revisión independiente y la compilación siguen siendo obligatorias. El archivo queda fuera de la base. |
| F02, F02-cost | El reintento envió una ronda con 90 medidos y 50 reservados sobre 100. | La comprobación vuelve a sumar el consumo y las reservas, contando la propia una vez. Bloquea 90 + 50 y admite 50 + 50. Se conservan las dos filas y hay exactamente dos envíos en total. Los límites de tokens y microdólares se prueban por separado. |
| F03 | Git excluía los módulos bajo `lib/` y el instalador omitía avisar. | Se muestra la regla vigente y se añaden excepciones para los módulos de la plantilla. La prueba comprueba ocho módulos, un informe JUnit, cuota y recursos desde un worktree nuevo. Conserva el código ajeno excluido y una eliminación registrada. |
| F04 | El límite daba una plaza con 1200 MiB disponibles. | Con mínimo de 1024 y reserva de 512 MiB, los límites son 0, 1 y 2 para 1200, 1536 y 2048 MiB. Una reserva imposible bloquea la copia, el turno y el asiento contable. Al recuperar memoria puede arrancar. |
| F05 | El padre de `TestA/api/v1` contaba como aprobado con la única hoja omitida. | El lector excluye todos los antecesores del mismo paquete. En muestras y con Go real, una hoja omitida no acredita el informe y una aprobada suma exactamente uno. |
| F06 | El descubrimiento aislado fallaba al importar desde la raíz. Una omisión de clase impedía generar TAP con un aprobado válido. | Se documentan `-t .` para paquetes y `--project-root` para carpetas simples. Los eventos de clase y módulo dejan diagnóstico sin sumar casos. Ambas estructuras acreditan un aprobado. Cero aprobados falla. |
| F07 | Al perder la sesión se excluía a ambos clientes. | En una copia verificada se reanuda con el mismo implementador y se preserva al otro cliente para revisar. La falta de respuesta, los cambios pendientes y la falta de autorización impiden el reinicio. |
| F08 | Una cola aprobada sin espacio terminó con código 0. | El resumen devuelve 3, identifica el bloqueo por espacio y distingue la espera de especificación. No se crea copia, reserva ni turno. |

### Corte simultáneo de la lista de espacios y del panel en F07

Una prueba adicional simuló un primer error de `workspace list` mientras
`agent get` tampoco respondía y el primer implementador seguía trabajando.
Antes de la corrección aparecían dos lanzamientos y dos reservas. Ahora se
conservan la identidad de la sesión, el único turno y su única reserva.
La prueba repite la comprobación con un espacio todavía accesible y con
el PID de un servidor vivo. Tras la pérdida real simulada, una copia limpia
y una autorización vigente permiten el relevo con revisión independiente.

## Recuperar una actualización anterior

En una segunda copia se reprodujo la secuencia `v2.1.0` → `7353eec` con
`lib/` excluido. El informe JUnit acreditaba un caso en la copia original.
El commit contenía 0 de 8 módulos y el worktree nuevo devolvía 2 al intentar
abrir `reports.py`. Se ejecutó la actualización corregida desde el worktree
incompleto y se guardó en Git. El siguiente worktree recibió 8 de 8 módulos
y el mismo informe acreditó un caso con salida 0.

Una comprobación adicional forzó el fallo de `HARNESS_UPGRADE_VERIFY`.
La reversión recuperó el árbol limpio original, incluida su regla de Git.
Si hay reglas internas en `lib/` o `lib/harness/`, el instalador pide revisar
las exclusiones para evitar exponer contenido ajeno. Un historial superficial
tampoco basta para restaurar un archivo que ya figuraba en el manifiesto.

## Migración y mediciones

Se instaló `v2.1.0` en un proyecto Go temporal con `lib/` ignorado. La
vista previa dejó el árbol limpio. Tras actualizar, el commit contenía los
ocho módulos y excluía `lib/harness/otro.py`. La segunda actualización dejó
el árbol sin diferencias. El worktree nuevo pasó los controles de compilación,
pruebas, lint, tipos, formato y auditoría configurados para el ejemplo.

| Control en el mismo worktree | Ejecuciones satisfactorias | Hojas aprobadas / omitidas | Bytes visibles | Líneas | Tiempo de pared |
|---|---:|---:|---:|---:|---:|
| `bash init.sh` | 1/1 | 1 / 1 | 2997 | 62 | 8,67 s |
| `bash scripts/harness check --fresh` | 1/1 | 1 / 1 | 3237 | 66 | 6,90 s |

Se midió una sola versión candidata, primero en modo normal y después en
compacto, con Go 1.27.5 en Linux. El contador suma salida estándar y errores.
Se usó `go test -count=1 -json` y se compartió la caché de compilación.
Había otras pruebas concurrentes. Este ejemplo de salida breve produjo
240 bytes adicionales en compacto. La muestra no permite inferir una mejora
de tiempo ni un ahorro de tokens.

En el ejemplo de F07 se aceptó una entrega tras tres lanzamientos simulados,
dos de implementación y uno de revisión. El registro conservó tres reservas
de 50 tokens por esa entrega, sin recibos de gasto. El piloto de migración
ejecutó cero rondas de IA. No hay coste por entrega
autenticada que medir aquí. Las reservas de F02 son datos sintéticos.
Las cifras del [piloto anterior](038-piloto-suscripciones.md) corresponden
a otro entorno y otra carga. La validación actual no repite la aplicación
Rust y web ni la medición de clientes autenticados.
