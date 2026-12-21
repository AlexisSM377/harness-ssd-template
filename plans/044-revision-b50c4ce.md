# 044 · Entrega y recursos sobre b50c4ce

Revisión del 21 de diciembre de 2026. La [ejecución original de CI](https://github.com/AlexisSM377/harness-ssd-template/actions/runs/50855830644)
terminó con éxito en macOS y con error en Ubuntu, al final de
`resources-test.sh`. La comprobación de sustitución de una carpeta falló
también en una prueba local sobre ext4. Al borrar y recrear la carpeta,
el sistema puede asignar de nuevo el mismo inodo al mismo propietario.

En Linux, las nuevas carpetas de compilación llevan una marca aleatoria
en un atributo extendido. Se contrasta con el registro del adaptador al
reabrir, inventariar o limpiar. Si falta la marca en un registro antiguo
o el volumen no admite el atributo, se conserva la ejecución con sus
archivos desechables para revisión manual. No se borran las compilaciones.

## Casos de regresión

| Prueba | Resultado local en Linux |
|---|---|
| `verdict-test.sh`, entrega A5 y A6 | Una aprobación dentro de un bloque de código no autoriza la entrega. El caso ambiguo conserva la base, dos reservas y ningún resultado. Un rechazo fuera del ejemplo sí cuenta. |
| Entrega E6 y E6-sub | `fix` conserva el motivo del bloqueo, el rol de autor y su único turno. Tras resolverlo se reanuda el borrador con `specs`. La implementación espera la aprobación humana. |
| Entrega E7 y E7-sub | Al repetir la corrección se mantienen el panel p3, tres turnos, 150 tokens reservados en la simulación y un resultado pendiente. Sin respuesta o con otro commit se pide conciliación. Retirar la aprobación impide lanzar la corrección. |
| `operations-test.sh`, `reports-test.sh` | pnpm sale con 19 y Cargo con 23. Al recibir el aviso el supervisor retira su grupo antes de la escritura tardía. El proceso ajeno sigue vivo y no se emite el informe. Un exceso ya ocurrido se registra por separado. |
| Revisión M06–M09 | Se conserva la compatibilidad con bloques antiguos. En un monorepo, la vista previa usa el prefijo real, las exclusiones privadas, las reglas superiores y el índice. Las dos modalidades fallan con el mismo módulo excluido o vacío y pasan tras corregirlo. |
| `resources-test.sh` | En tmpfs y ext4 se cuentan una vez los bloques de un mismo archivo enlazado dos veces en Cargo y una en Vitest. Se conserva la compilación y se retira la salida independiente. Una sustitución con el mismo inodo bloquea la limpieza. |
| `format-test.sh` | El hook de Python usa JSON compacto y conserva los acentos cuando Node no está disponible. |

Las pruebas de coordinación usan Git real y dobles de Herdr y de los
clientes de IA. Las reservas son simuladas. Las pruebas del supervisor
usan procesos reales y lanzadores simulados. Solo cubren procesos que
permanecen en el grupo supervisado.

## Memoria del resumen de errores

Medianas de tres ejecuciones alternadas por versión en Linux con gawk,
sin otras suites en paralelo. Se comparó el `init.sh` de `b50c4ce` con el
optimizado en la misma instalación de prueba. Se usó Full con
`check --brief --fresh`, `LOG_MAX_KIB=4096` y un comando que imprime
4 194 287 bytes y sale con 17. Cada registro tiene 349 523 líneas de
`ERROR 00001` o de éxito, seguidas por `ERROR demo`.

| Entrada | Tiempo anterior | Tiempo actual | Pico anterior | Pico actual | Consola en ambas |
|---|---:|---:|---:|---:|---:|
| Errores repetidos | 1,571 s | 0,775 s | 95,1 MiB | 10,9 MiB | 1 032 bytes |
| Éxitos y error final | 1,085 s | 0,768 s | 55,0 MiB | 11,0 MiB | 995 bytes |

El pico corresponde a `RUSAGE_CHILDREN.ru_maxrss`. Se conservaron el
registro, el error final y la salida 17. El resumen guarda las últimas
15 líneas y hasta ocho entradas distintas por categoría. El tamaño de
la consola no mide el consumo facturado por el proveedor.

## Validación local

Se ejecutaron por lotes las 30 suites de `tests/run.sh` en Linux. Se
comprobaron la sintaxis Bash, ShellCheck 0.10.0 con nivel de advertencia
y el caso de Go nativo con Go 1.24.4. Para las pruebas que requieren
Node se usó la versión 24.22.3. La prueba de integraciones necesitó un
servidor local en 127.0.0.1. También se probó en Linux la ruta de `ps`
sin `waitid`. La ejecución remota enlazada corresponde a la base anterior.
