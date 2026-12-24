# 035 · Piloto local de v2.1.0

El 18 de diciembre de 2026 se probaron copias temporales del propio Harness
en Linux. La base fue `fa9b2d0`. La plantilla candidata se instaló sobre una
copia que contenía los fuentes del repositorio en `src/`. Las pruebas usaron
Git real y dobles de Herdr y de los clientes. No se publicaron cambios.

## Migración y controles

- La simulación dejó limpio el árbol Git. El instalador añadió un archivo y
  actualizó diez sin conflictos. Conservó `init.config.sh` byte a byte,
  incluido el perfil Lite con `test` obligatorio. La repetición no añadió,
  actualizó ni fusionó archivos.
- El cierre fresco ejecutó dos aserciones con Node TAP sobre el recuento de
  funcionalidades con los motores Node.js y Python. En este piloto se verificó
  una lista vacía. La suite de consultas también cubre listas con datos.
- La regresión R02 completó una entrega simulada tras un rechazo, una reserva
  interrumpida y un arranque de respuesta incierta. Se contabilizaron dos
  rondas de implementación y dos de revisión. Con tres recibos el informe
  marcó la revisión como incompleta. Con cuatro quedó sin reservas pendientes.
  Los importes fueron sintéticos.
- Para repetir R01–R07 y la prueba de disco, ejecuta `bash tests/revision-test.sh`.
  El [piloto opcional](../docs/desarrollo.md#piloto-de-actualización) necesita
  que el repositorio conserve el commit de origen.

## Uso de espacio observado

Las suites `agent-team` y `apply-template` se ejecutaron en paralelo.
La tabla indica KiB asignados según `du`. Cada lectura conjunta suma los
dos directorios temporales en la misma ronda. Los máximos individuales
pueden corresponder a instantes distintos.

| Volumen y candidato | Muestras completas | Equipo, máximo | Instalador, máximo | Máximo conjunto | Mínimo libre del volumen |
|---|---:|---:|---:|---:|---:|
| tmpfs, `d42513c` | 233 | 79 988 | 39 812 | 97 372 | 16 131 152 |
| Btrfs, `7003938` | 279 | 79 968 | 39 828 | 109 136 | 959 334 324 |

La ejecución sobre Btrfs descartó diez muestras incompletas durante la
retirada de archivos temporales. La primera versión del medidor en tmpfs
no contaba descartes. Se excluyó un intento anterior en Btrfs en el que Git
detectó el repositorio padre. El piloto ahora limita esa búsqueda.

El muestreo separa el proyecto de prueba (20 232 KiB en Btrfs) de los dos
trabajos. Tampoco suma la plantilla de origen ni las cachés externas.
La concurrencia con otras pruebas afecta al espacio libre. Las lecturas
pueden omitir picos breves. Estos resultados describen las suites del
repositorio y no permiten dimensionar compilaciones de otros proyectos.

## Pendiente antes de ampliar el piloto

Validar una entrega con clientes autenticados y recibos del proveedor por
rol, medir las cargas y cachés de la aplicación destino y repetir la
migración en una copia recuperable de esa aplicación. Mantener las reservas
sin acreditar como pendientes. La [guía de operación](../template/docs/team-operations.md)
describe cómo revisar el inventario sin borrar salidas.
