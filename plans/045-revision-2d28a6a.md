# 045 · Cierre y diagnóstico sobre `2d28a6a`

En la [ejecución 28](https://github.com/AlexisSM377/harness-ssd-template/actions/runs/50862856022)
macOS pasó las regresiones y falló en ShellCheck 0.12.0. En
`tests/resources-test.sh`, `grep -q` podía cerrar la tubería antes de que
terminara el primer `grep`. Con `pipefail` esa carrera puede causar un error.
Una sola lectura con `awk` comprueba el aviso de la ejecución esperada.

En la [ejecución 29](https://github.com/AlexisSM377/harness-ssd-template/actions/runs/50870220949)
Ubuntu se detuvo en `operations-test.sh` tras E1. En Linux se reprodujo
la pérdida intermitente del mensaje de Vitest al usar `cat` de uutils
con la salida estándar y la de error dirigidas al mismo archivo. La prueba
mantiene abierta la tubería y recoge cada flujo en un archivo distinto.
El registro de CI identifica el escenario, el código y el diagnóstico.

En la [ejecución 30](https://github.com/AlexisSM377/harness-ssd-template/actions/runs/50873178651)
Ubuntu pasó. macOS conservó la salida 19 pero detectó la escritura tardía
en el caso sin límite de disco. Se reprodujo en Linux desactivando
`WNOWAIT` y añadiendo 140 ms por consulta de `ps` en una copia temporal.
El supervisor conserva al líder de sesión y el adaptador recoge directamente
al lanzador. Al cancelar la prueba se conceden 100 ms tras `SIGTERM` antes
de enviar `SIGKILL`, sin intercalar consultas de procesos. Con el mismo
retardo artificial pasaron los seis casos sin modificar la espera
de 0.8 s programada en el hijo.

## Pruebas de cierre

| Caso | Resultado comprobado en Linux |
|---|---|
| Requisitos, E8 y E8-race | Un borrador local, un cambio con aprobación caducada o renovada y un cambio durante las pruebas detienen la entrega. Tras sincronizar la nueva aprobación se puede pedir una revisión explícita e integrar. |
| Veredicto, A7–A9 y `verdict-test.sh` | La sangría y los comentarios HTML ocultan los ejemplos. Un rechazo fuera de la lista sí cuenta. Un informe ambiguo deja dos reservas y ningún éxito. |
| Diagnóstico, E10 | Dos aserciones distintas con salida 19 dan dos correcciones. Repetir la misma detiene la segunda. Sin diagnóstico se pide intervención. El registro previo queda fuera de la comparación. |
| Cancelación, `operations-test.sh` | Con un informe excesivo y salida 19 se conserva el error de tamaño. El hijo no escribe los 2 MiB, incluso sin límite de salida. No queda XML y el proceso ajeno sigue vivo. |
| Actualización, M02-legacy y M09-propuesta | Simular y aplicar con `--strict` devuelven 1 ante el bloque heredado o una propuesta previa distinta. Al reparar el bloque o retirar la propuesta resuelta ambas modalidades pasan. |
| Reapertura, E9 y E9-sub | El encargo identifica la decisión manual. El historial del autor anterior queda sin fallo atribuido. V16 permite cambiar de autor. |

## Inventario

En 15 ejecuciones cerradas con tres carpetas vacías por ejecución, la mediana
de tres consultas locales a `team inventory` bajó de 1.810 s a 0.377 s.
Una sola invocación de Python valida las identidades y las marcas de los
45 directorios. Al reemplazar una carpeta, el inventario señaló una sin
verificar y reconoció las otras 44. La limpieza vuelve a comprobar la identidad
de forma independiente. El resumen de errores mantiene su memoria acotada.

Las pruebas usan Git y procesos locales, con dobles de Herdr, los clientes
de IA, Cargo y pnpm en los casos de entrega. ShellCheck 0.12.0 se ejecutó
en Linux con los argumentos de CI. La validación de macOS corresponde al
runner de GitHub Actions.
