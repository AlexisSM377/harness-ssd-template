# 050 · Hooks, diagnósticos e informes sobre `f39a121`

La revisión parte de [f39a121](https://github.com/AlexisSM377/harness-ssd-template/commit/f39a1213836e7b2cca2714a12a267a300413d09b).
Los ensayos usan Git y procesos reales en proyectos temporales. Herdr,
los clientes de IA y los lanzadores de Cargo y pnpm son simulados.

## Cierre de Git

Los tres hooks de fusión trabajan en una copia privada de la base con el
índice del árbol probado. Un veto o una edición interrumpe la preparación
antes de ocupar `delivery`. La publicación conserva la comparación de la
referencia con el commit esperado. Si el resultado es incierto, el equipo
conserva la información necesaria para revisarlo.

| Pruebas | Resultado exigido |
|---|---|
| E15 y E15-run | Un cambio concurrente de la base exige repetir las pruebas. |
| E16-veto, E16-prepare y E16-msg | Cada hook ve `src-a.txt` preparado y puede vetarlo. Al reintentar se respeta el orden y se publica el mensaje actualizado. |
| E16-format y E16-add | Una edición con o sin `git add` se guarda en un parche. La copia principal y la revisión permanecen intactas. |
| E16-bookkeeping | Un veto del commit interno permite recuperar la copia revisada y repetir la integración. |

Los reintentos deben mantener dos reservas y producir una única entrega.
Los hooks de prueba distinguen la copia de implementación de la temporal
para poder verificar el cambio de directorio. Los hooks que dependan de
una ruta absoluta deben tenerlo en cuenta.

## Pruebas y recursos

- `worker-runtime-test.sh` comprueba los recuentos de CTest y .NET y los
  cambios de valores de Jest. E10-ctest exige dos reservas ante el fallo
  genérico. E10-jest y E10-jest-same comparan dos rondas con veinte líneas
  posteriores a la aserción.
- `reports-test.sh` comprueba entradas individuales, suma de entradas,
  salida exacta de 1024 bytes y exceso de un byte. Un exceso debe impedir
  la creación del informe.
- `operations-test.sh` interrumpe el lector durante Cargo y pnpm. Exige
  salidas 143 y 137, ausencia de escrituras tardías tras 1,2 segundos y
  continuidad del proceso ajeno.

Consulta la [guía del equipo](../template/docs/team-operations.md) y la
[guía de verificación](../template/docs/verification.md).
