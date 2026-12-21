# 046 · Cierre de tareas activas sobre `ac1db54`

En el [commit anterior](https://github.com/AlexisSM377/harness-ssd-template/commit/ac1db54a134cfb590eea4d845daea34233d73b4c)
los cuatro primeros casos avanzaban la base desde ambas rutas. Las pruebas
de `tests/delivery-test.sh` crean un proyecto Full independiente para cada
ruta. Usan Git, Python y procesos locales con Herdr y los clientes de IA simulados.

| Prueba | Escenario | `integrate a --strict` | `run` |
|---|---|---:|---:|
| A10 | Aprobación escrita como código citado | 1 | 3 |
| A11 | Rechazo numerado tras una aprobación | 1 | 3 |
| A12 | Tarea devuelta a `pending` | 1 | 3 |
| A13 | Dependencia nueva de `b` sin terminar | 1 | 3 |
| A1 | `NO APROBADO` | 1 | 3 |
| A5 | Aprobación en un ejemplo delimitado | 1 | 3 |
| A14 | Cambio en `b` sin relación con `a` | 0 | 0 |

Los bloqueos conservan el commit base, la copia revisada y las dos reservas.
No se ejecutan las pruebas del candidato ni se registra una entrega. En A10 y
A11 el revisor aclara su informe. En A13 se completa la dependencia con su
trazabilidad. Repetir el cierre produce una sola entrega sin más turnos.

## Qué se comprueba

El lector conserva la sangría interna de las citas y listas antes de
interpretar un campo. Una decisión adicional visible fuera de los ejemplos
impide aprobar, incluso si aparece después del análisis.

Al crear la copia se registra su commit inicial. Para copias anteriores
se usa el commit de inicio de la revisión. `feature-list-query can-close`
compara la identidad por nombre e identificador y comprueba el estado
y las dependencias del commit base seleccionado. La comparación final de
la base con ese mismo commit sigue vigente tras las pruebas.

A15 cubre la reutilización del nombre con un identificador nuevo. Las pruebas
de `feature-list-query` verifican en Node y Python la eliminación de la tarea,
los estados no elegibles y dos dependencias simultáneas. Se incluye una
consulta a un commit anterior con el árbol de trabajo ya actualizado.
