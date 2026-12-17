# 033 · Integración y recursos

Cambios posteriores a la [primera revisión](032-auditoria-v01-v10.md).
La interfaz de usuario queda fuera de esta fase.

| Caso | Comportamiento previsto | Regresión |
|---|---|---|
| V11 | Comprobar altas y directorios antes de integrar en la principal o en la copia. Conservar un archivo ignorado que ocuparía una ruta entrante. | `agent-team-test.sh` |
| V12 | Sin primer commit o sin huella completa, ejecutar el control. Publicar el recibo solo si la huella sigue siendo la misma. | `apply-template-test.sh` |
| V13 | Verificar rama, commit, índice y archivos durante la prueba. Detenerse si se detectan ediciones y eliminar el restablecimiento forzado. | `agent-team-test.sh` |
| V14 | Distinguir un conflicto real de un fallo de Git y comprobar que el commit de cierre contiene el árbol probado. | `agent-team-test.sh` |
| V15 | Validar el plan TAP o las aserciones JSON de Jest. Exigir casos aprobados y una salida exitosa. | `worker-runtime-test.sh`, `apply-template-test.sh` |
| V16 | Registrar a todos los implementadores, incluidos los relevos. En Full quedan excluidos al revisar y al integrar. | `agent-team-test.sh` |
| V17 | Acotar los registros compactos y preservar el estado de salida aun cuando se truncan. | `apply-template-test.sh` |
| V18 | Acotar el paralelismo de compiladores compatibles y permitir límites de CPU y memoria virtual por proceso. | `worker-runtime-test.sh` |

## Límites de la verificación

Las pruebas de equipo usan Git real y simulan los clientes y Herdr. No se
debe editar una copia mientras se integra. La comprobación de rutas y la
operación de Git son pasos separados. Los informes proceden del ejecutor
configurado por el proyecto. Las cuotas agregadas del equipo dependen del
entorno de ejecución. La [guía de verificación](../template/docs/verification.md)
describe la migración y el alcance de los límites.
