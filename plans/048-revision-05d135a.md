# 048 · Pausas y reintentos sobre `05d135a`

La revisión parte de [05d135a](https://github.com/AlexisSM377/harness-ssd-template/commit/05d135a51fb72c3bf75f58c16189491a6fc4f7a6).
Los casos de entrega usan Git real, proyectos temporales, Herdr y clientes
de IA simulados. Las reservas comprueban el presupuesto local.

| Pruebas | Resultado exigido |
|---|---|
| E13 | Una pausa confirmada durante `TEST_CMD` o al crear el commit conserva la base, la copia revisada y dos reservas. El fallo de la prueba tampoco abre una corrección. `start` permite reanudar. Un `stop` en `post-merge` informa de que ya comenzó la entrega. |
| A18 y A19 | El comando en línea y la cita terminada dejan visible el rechazo. Ambas rutas esperan una aclaración antes de probar el candidato. La revisión aclarada permite una sola entrega. |
| E14 y E11 | La ruta local se conserva si aparece durante la prueba, en `post-commit` o al invocar `git merge`. Tras apartarla se repiten las pruebas. El coordinador solo retira un cierre propio intacto. |
| E10 | `0 failed` y un `PASS` con `error` en la ruta no justifican otra reserva. Se conserva el código 19. Una aserción diferente sí permite otra corrección. |
| `feature-list-query-test.sh` | Los dos motores rechazan un `external_id` que no sea texto antes de escribir. `migrate-ids` propone convertir enteros desde el original con Python 3. |
| `operations-test.sh` y E10-valid | El JUnit válido se acredita y el hijo residual no escribe al volver ni después. El supervisor conserva un proceso ajeno y permite terminar al adaptador y a los comandos ordinarios. |

## Duración y reparto de las pruebas

El [registro de macOS de la ejecución 33](https://github.com/AlexisSM377/harness-ssd-template/actions/runs/50908541937/job/157146948771)
sitúa la suite de entrega entre las 22:04:22 y las 22:17:59 UTC.
El trabajo se canceló al alcanzar 35 minutos durante `revision-test.sh`.

La CI mantiene una ejecución completa en Ubuntu. En macOS, el grupo
`delivery` ejecuta la suite de entrega y `rest` ejecuta las otras 29.
Cada trabajo de macOS tiene un límite de 45 minutos. ShellCheck y la
comprobación de sintaxis se ejecutan una vez por plataforma. El ejecutor
registra el tiempo y el código de cada suite. `hardening-test.sh` compara
ambas selecciones con la lista de suites y comprueba la propagación de errores.

El plazo de salida se aplica solo al grupo propio del adaptador.
Los límites de disco se miden por intervalos. Consulta la
[guía del equipo](../template/docs/team-operations.md) para gestionar
las pausas y la [guía de verificación](../template/docs/verification.md)
para configurar otros adaptadores.
