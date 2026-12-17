# 034 · Resiliencia y presupuesto

Los seis puntos se configuran según la [guía de operación del equipo](../template/docs/team-operations.md).
Los límites conjuntos, los presupuestos y la selección de pruebas requieren activación explícita.

| Punto | Resultado | Comprobación |
|---|---|---|
| 1. Recursos | Cuotas conjuntas de CPU, memoria y tareas en un grupo por proyecto. | Dos procesos en Linux compartieron el grupo y el identificador de invocación. Una configuración fallida impide arrancar. |
| 2. Recuperación | Al reanudar se comprueban sesión, copia y entrega. Una integración confirmada se registra una sola vez. | `agent-team-test.sh` interrumpe el coordinador y simula un corte tras el merge. |
| 3. Reversión | El instalador restaura en orden inverso y conserva las ediciones posteriores si falla la actualización. | `resilience-test.sh` compara archivos, permisos y manifiesto, y provoca un conflicto. |
| 4. Concurrencia | Se admite un coordinador que asigne trabajo por proyecto. | 24 competidores con el bloqueo tomado y un historial sintético de 1 000 rondas. |
| 5. Impacto | Un mapa de rutas permite una ejecución parcial de desarrollo. La duda obliga a ejecutar todas las pruebas. | Rutas con espacios, duplicados, cambios sin cobertura y controles de cierre. Prueba local adicional con Node y TAP. |
| 6. Presupuesto | Cada ronda reserva saldo y el adaptador puede acreditar consumo. Los recibos pendientes conservan su reserva. | Límites por proyecto, funcionalidad, día y mes con recibos sintéticos. |

La prueba de cuotas usa systemd de usuario. Las suites simulan Herdr y los clientes.
El consumo facturado y el comportamiento de los clientes reales siguen pendientes de medición.
La interfaz de usuario queda para una fase posterior.
