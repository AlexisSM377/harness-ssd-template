# 041 · Control operativo del equipo

El parche parte de `f4c60ac` e incluye la [revisión M01–M05](040-revision-main.md).
Los ensayos usan archivos temporales del Harness y conservan la independencia
del revisor Full. No requieren cuentas ni proyectos de aplicación.

## Cómo comprobarlo

```bash
bash tests/control-test.sh
bash tests/operations-test.sh
HARNESS_REQUIRE_GO=1 bash tests/run.sh
```

| Caso | Problema cubierto | Resultado exigido |
|---|---|---|
| C01 | El límite baja de dos plazas a una con dos revisiones aprobadas. | Se integran en serie, con cuatro turnos en total. |
| C02 | Falta la respuesta de Herdr y cambia la identidad guardada de la copia. | La tarea sigue pendiente hasta confirmar su identidad y panel. Repetir la conciliación conserva un solo arranque. El cierre importa los dos justificantes. |
| C03 | El candidato falla y se abre una corrección. | La integración estricta devuelve 3 y la base queda intacta. |
| C04 | Una compilación escribe 2 MiB en una salida limitada a 1 MiB. | Se detiene el comando y se conserva el archivo. No se abre una corrección ni se integra. |
| Panel | Una lectura de cuota está caducada y el disco simula presión. | El JSON distingue los límites de recursos, las declaraciones y las lecturas vigentes. |
| Coste | Lote parcial, completo, duplicado o de otra ronda. | Solo se completa con justificantes válidos. La repetición conserva los importes. |
| Selección | Tres rondas del mismo rol y modelo han fallado. | La adaptación opcional sube un nivel. Full conserva el nivel complejo. |
| Salida | Verificación Full con 1 000 líneas y después un fallo con código 17. | El formato breve conserva el registro, los casos acreditados y el código de fallo. |
| Capacidad | Mínimo imposible y primera ejecución cerrada con pico medido. | El comando se bloquea antes de empezar. La previsión excluye las copias abiertas. |
| Actualización | Falta un módulo eliminado por el usuario. | La actualización estricta falla y conserva la eliminación. |

## Límites de la evidencia

Git y los procesos de prueba son locales. Herdr, los agentes, los justificantes
y la cuota se simulan. Una medición de bytes de terminal no acredita ahorro
facturado. El supervisor trabaja por muestreo y no garantiza una cuota rígida.

La [ejecución de CI de `c8dcd84`](https://github.com/AlexisSM377/harness-ssd-template/actions/runs/50373002332)
pasó las 28 suites en Ubuntu y macOS, incluidos C04 y F05 con Go nativo.
En C04, el supervisor registra el motivo de la pausa antes de detener
el grupo de procesos.
