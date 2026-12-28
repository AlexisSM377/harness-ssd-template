# 060 · Contexto, evidencia, recursos y revisión continua

Base de integración `7bf2e67` de la versión 2.2.0. Esta rama conserva los
cuatro perfiles y las órdenes actuales. La [guía de configuración](../template/docs/contexto-y-control.md)
detalla qué se activa en el proyecto. El [observador](../template/docs/monitor.md)
se ejecuta por separado en el equipo de desarrollo.

## Qué comprobar antes de integrar

| Riesgo | Comprobación reproducible | Señal de aceptación |
|---|---|---|
| Contexto irrelevante | `tests/context-test.sh` | El archivo modificado entre 20 y su nota por comodín tienen prioridad. Se conservan requisitos bajo presión de presupuesto. |
| Cierre sin prueba | `tests/evidence-test.sh` y `tests/feature-gates-test.sh` | Se rechazan duplicados, SHA ajenos y casos no ejecutados. El ejemplo de pagos falla al retirar la protección contra duplicados. |
| Prueba parcial incorrecta | `tests/impact-modules-test.sh` y `tests/eco-test.sh` | Incluye consumidores. Un mapa incierto o una base ambigua exigen la suite completa. |
| Saturación y borrado accidental | `tests/resource-forecast-test.sh` y `tests/build-retention-test.sh` | Reserva inicial, límites de cgroups y exclusión de salidas activas, ajenas o alteradas. |
| Regresión visual | `tests/visual-test.sh` y [comparación real](../template/docs/visual.md) | Una diferencia requiere revisión. La referencia permanece intacta. |
| Selección y envío | `tests/skill-policy-test.sh` | A/B pareado y bloqueo de rutas sin autorización antes de abrir una ronda. |
| Reintento duplicado | `tests/monitor-test.sh` | Un resultado por SHA con CI y Codex simulados. Se conserva la rama del usuario. |
| Omisión en CI | `tests/shards-test.sh` y `bash tests/run.sh delivery` | Los 133 casos se conservan exactamente una vez al reunir las partes. |

## Medición y límites

El primer ensayo del PR concentró las cinco suites generales más lentas en una
sola parte de macOS. Para equilibrarlas, `tests/suite-times.tsv` registra los
segundos de cada suite general del [ensayo inicial](https://github.com/AlexisSM377/harness-ssd-template/actions/runs/52337417768).
Se aplica el mismo cálculo de medianas cuando se piden varias partes. Una
sola parte conserva el orden original. Las pruebas usan nombres de archivos
reales con dobles para comprobar la unión sin multiplicar el trabajo.

El inventario de entregas sigue en `tests/delivery-test.sh`. La primera muestra de
`tests/delivery-times.tsv` procede de la ejecución 44 de CI en la base. Cada
parte usa la misma tabla. Se ponderan las últimas cinco muestras válidas por
plataforma y caso mediante su mediana. El historial de un caso nuevo usa la
mediana común. Con cobertura menor que la mitad se conserva el reparto por
turnos. Para añadir datos, revisa los registros `TIME` de ejecuciones completas
y registra en la tabla plataforma, identificador y segundos positivos, separados
por tabulaciones. No mezcles resultados parciales, repetidos o máquinas locales
con la muestra de CI.

Antes de recomendar cambios de perfil, compara cinco ejecuciones equivalentes
por sistema. Registra duración máxima por parte y total de CPU, aciertos de
recibos, tokens por tarea aceptada, reintentos, espacio mínimo libre y fallos
que escaparon al selector. El reparto simulado es una hipótesis. El tiempo de
una prueba no equivale al consumo de tokens.

El selector usa archivos locales. La caché del proveedor depende del cliente.
La evidencia comprueba resultados informados y requiere inspección de las
aserciones. La memoria se conserva como notas con vigencia. La corrección
automática termina en un parche local. Se dejan fuera la publicación automática,
la demostración formal, la instalación de Hermes y la modificación autónoma
de skills. Para retroceder, detén el observador, restaura el commit anterior en
una rama y conserva cualquier evidencia y personalización del proyecto.
