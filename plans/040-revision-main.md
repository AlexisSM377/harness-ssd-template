# 040 · Auditoría de main sobre `f4c60ac`

El punto de partida es la [integración de F01–F08](039-revision-integracion.md).
Los seis escenarios siguientes reproducen los cinco hallazgos de la nueva
revisión. Se pueden repetir de forma independiente.

```bash
bash tests/main-review-test.sh M01 M03 M04
bash tests/main-review-test.sh M02 M02-clone M05
HARNESS_REQUIRE_GO=1 bash tests/integration-review-test.sh F05
bash tests/run.sh
```

| Caso | Antes | Resultado esperado con la corrección |
|---|---|---|
| M01 | A reanudaba el trabajo aunque B ocupaba la única plaza. | Con una plaza se conservan los dos turnos anteriores. Al recuperar capacidad hay un tercer turno de A. Una admisión incierta ocupa una sola plaza hasta la conciliación. |
| M02 | Una regla privada para `lib/` se publicaba en `.gitignore`. | Las exclusiones privadas y globales dan lugar a avisos por archivo. El clon conserva los módulos de la plantilla añadidos expresamente y admite `lib/app/nuevo.py`. |
| M02-clone | Un clon con manifiesto, sin módulos y sin la exclusión original se consideraba una eliminación voluntaria. | La actualización avisa de la instalación incompleta. La reparación explícita respeta la vista previa y una eliminación versionada. JUnit funciona desde otro worktree. |
| M03 | Al reutilizar `w1/p1` en una sesión distinta, parar A cerraba B. | B sigue abierta. A se reabre por ruta. Una ruta ajena bloquea el cierre y una generación anterior impide retirar la copia. |
| M04 | Tras perder al revisor, el único candidato independiente quedaba excluido. | En Full se conserva al mismo revisor. Sin cuota o presupuesto quedan dos turnos. Con ambos disponibles se completa la entrega en tres turnos. |
| M05 | Un `subTest` omitido impedía escribir TAP aunque otro método hubiera pasado. | Un método mixto acredita un caso. Los métodos totalmente omitidos no suman aprobados. Una aserción fallida o cero aprobados bloquean el informe. |

## Alcance

- Git, los clones locales independientes, los worktrees, Python y Go se ejecutan
  con sus herramientas nativas en [Ubuntu y macOS](https://github.com/AlexisSM377/harness-ssd-template/actions/runs/50373002332).
  F05 distingue el compilador de un ejecutable homónimo.
- Herdr y los clientes de IA son dobles de prueba. M03 fuerza la reutilización
  de identificadores. Su frecuencia en Herdr real queda sin medir.
- M01 simula las lecturas de memoria y el límite de procesadores. M04 usa
  cuotas y presupuestos de prueba, una prueba de Python real y comandos
  simulados para los demás controles. Los turnos del simulador no acreditan
  consumo de proveedor ni permiten estimar una factura.
