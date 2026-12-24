# 042 · Auditoría E1–E5 y uso de disco

Base `8dafd710b5e52faecf1aadf22d92944624227241`. Pruebas locales en Linux
del 18 de diciembre de 2026. Se usaron directorios temporales y dobles de
Herdr, Claude y Codex. Los resultados de rondas se refieren al coordinador.
No se utilizaron cuentas ni se midieron costes de proveedores.

## Regresiones

| Caso | Fallo de partida | Resultado con el cambio |
|---|---|---|
| E1 | El líder acababa con código 0 y 1,4 segundos después había 2 MiB nuevos. | Con tope de 1 MiB, ambos escenarios devuelven 75. El espacio al regresar y 1,4 segundos después es de 2 MiB. En el exceso inicial se conserva el primer archivo y se impide el segundo. Un proceso ajeno sigue vivo. |
| E2 | Repetir la revisión abría una tercera ronda. | En modo externo y suscripción Full se conserva el panel `p2`. Siguen dos reservas de 50 tokens simulados. Si cambia la versión o falta respuesta, se exige conciliación. |
| E3 | Después de dos actualizaciones estrictas, la regla heredada `/lib/*` seguía ocultando `lib/app/nuevo.py`. | Un clon de una instalación de `f4c60ac` admite el archivo tras `--repair-gitignore`. Se conservan los módulos, las reglas privadas y las exclusiones propias del proyecto. Un bloque alterado requiere revisión. |
| E4 | Faltaban resultados de rondas externas y de la revisión al integrar manualmente. | Cada recorrido de dos turnos guarda un resultado por rol. Dos fallos de tres implementaciones comparables elevan Lite a nivel estándar. Full conserva el nivel complejo. El revisor recibe un éxito al rechazar correctamente. |
| E5 | Faltaban tres opciones al actualizar desde `f4c60ac`. | La vista previa enumera `TEAM_WORKTREE_LIMIT_MIB`, `TEAM_OUTPUT_LIMIT_MIB` y `TEAM_ADAPTIVE_ROUTING`. Se conserva `export MIN_FREE_RAM_MIB=1357` y la segunda aplicación mantiene idéntico `init.config.sh`. |

La prueba del instalador utiliza el commit histórico cuando está disponible
y reproduce el bloque original en los checkouts sin historial. La reparación
es opcional. La guía para [actualizar](../docs/actualizar.md) explica cómo inspeccionar el diff.

En una comprobación adicional en Linux, desactivar `os.waitid` en el proceso
de prueba ejercitó la ruta que usa `ps`. El supervisor esperó a un hijo tardío,
propagó el código 9 del líder y, tras recibir SIGTERM en otra ejecución,
devolvió 143 sin que un hijo que ignoraba SIGTERM pudiera escribir más tarde.
La supervisión cubre a los procesos que permanecen en el grupo. El muestreo
permite excesos breves.

## Temporales e informes

Se ejecutó el adaptador con 1 024 resultados simulados de Cargo de nombres
largos y un caso de Vitest por trabajo. Se sincronizó el inicio de Vitest en
los dos trabajos y se muestreó cada 3 ms la suma de tamaños de archivos
regulares bajo `TMPDIR/harness-mixed.*`. Cada informe se validó con el lector
JUnit. La última columna suma los informes finales, fuera de ese directorio.

| Trabajos simultáneos | Aprobados | Pico anterior en bytes | Pico observado ahora en bytes | JUnit final en bytes |
|---|---:|---:|---:|---:|
| 1 | 1 025 | 2 059 415 | 0 | 1 043 679 |
| 2 | 2 050 | 4 118 830 | 0 | 2 087 358 |

Cada registro compacto ocupó 8 192 bytes con `LOG_MAX_KIB=8`. El lector
procesa la salida de Cargo por líneas y el XML de Vitest por FIFO. Las
mediciones excluyen RAM, metadatos, cachés y archivos de compilación. Las
pruebas rechazan informes interrumpidos y excesos de `TEST_REPORT_MAX_KIB`
en cada entrada y en el informe combinado.

## Ejecuciones nativas y reutilización

Con Cargo 1.100.1 y Vitest 3.2.7 se acreditó un caso de cada herramienta.
Se compiló y ejecutó también un programa mínimo en C con CMake 4.5.1.
Las carpetas de Cargo, CMake y Vitest ocuparon 7 812, 292 y 4 KiB
respectivamente en esta prueba pequeña. Los directorios registrados por
`--build-dir` se conservan para revisión manual. Una carpeta ajena o
sustituida se rechaza. La retirada protege un `.env` desconocido.

El adaptador Python desactiva la creación de bytecode durante el descubrimiento.
La entrega de prueba con `unittest` permitió retirar la copia. En Standard,
dos llamadas a `check --brief` ejecutaron una sola vez cada control de
`build` y `test`. La segunda identificó ambos recibos. Con `--fresh` y
en CI volvieron a ejecutarse los dos controles.

## Repetición local

```bash
bash tests/operations-test.sh
bash tests/delivery-test.sh
bash tests/main-review-test.sh M02-legacy M04
bash tests/resources-test.sh
bash tests/reports-test.sh
bash tests/run.sh
```

La ejecución completa incluye las regresiones anteriores. La comprobación
local de esta revisión cubre Linux. Las ejecuciones de CI anteriores en
macOS corresponden a otros commits.
