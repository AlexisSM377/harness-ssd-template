# 059 · Arranque asistido, menos contexto fijo y versión 2.2

Seis mejoras pendientes tras el plan 058.

| Hallazgo | Cambio |
|---|---|
| Sin `TEST_CMD` el harness no prueba nada, y rellenarlo a mano exigía conocer el formato de informe de cada ejecutor | `harness setup` lee los manifiestos, ejecuta cada comando y guarda solo los que funcionan. `init.sh` lo recuerda si hay código y no hay comandos |
| Los informes de `node --test` cuentan los `describe` como pruebas y el validador los rechaza | `scripts/test-node` escribe un caso por prueba |
| Jest y Go no se podían unir a otro ejecutor | `reports.py jest-junit` y `go-junit` los traducen para `merge-junit` |
| La sesión principal cargaba unos 9400 tokens estimados de instrucciones antes de empezar, con las mismas reglas repetidas en tres archivos | Unos 4400. Cada regla está en un sitio, el mapa completo pasa a `docs/mapa.md` y las descripciones de las skills se acortan |
| Al cerrar una feature pequeña, el leader lanzaba otro agente para dibujar un diagrama | Los diagramas para personas se hacen cuando se piden. El aviso sale con cinco features cerradas desde la última revisión, si ya hay diagramas |
| La protección de `main` era solo local | `harness protect` crea en GitHub una regla propia, con autorización y sin tocar las que ya existan. `--pr` exige además un pull request con el CI en verde |
| `agent-team` tenía unas 2400 líneas | Unas 600, y cinco módulos `team-*` por partes del recorrido. Las funciones no cambian |
| Sin perfil elegido, `TEST_CMD` no recibía `$HARNESS_TEST_REPORT` y escribía el informe dentro del proyecto o fallaba | La ruta se da siempre. Si las pruebas son opcionales, decide el código de salida |
| `.gitignore` no cubría `node_modules/`, `.venv/` ni `__pycache__/` | Se añaden |
| `python3 -m venv` falla en Debian y Ubuntu sin `python3-venv` | Con `uv` instalado, `harness setup` crea el entorno con él |

| Prueba | Qué comprueba |
|---|---|
| `starter-test.sh` | Detección por lenguaje, front y back unidos y separados, nada guardado sin permiso, un comando que falla no se guarda, lo ya configurado se respeta y `test-node` no oculta fallos |
| `work-branch-test.sh` | `protect` con un `gh` simulado: sin autorización no escribe, no duplica su regla, y quita solo la suya |
| Suites del equipo | El mismo comportamiento con `agent-team` dividido |

## Medición con un modelo real

La misma feature pequeña (cinco requisitos aprobados, 102 pruebas previas), de la spec al
cierre, con Claude Code y Sonnet. Dos ejecuciones por fila; todas terminaron en `done` con
la suite completa en verde.

| Versión y perfil | Tiempo | Tokens, con caché | Coste equivalente en API |
|---|---|---|---|
| Publicada (`dbf0584`), `standard` | 254 y 294 s | 1,7 y 2,1 M | 0,89 y 1,25 USD |
| Intermedia, `standard` | 207 y 467 s | 0,8 y 1,5 M | 0,57 y 0,78 USD |
| Intermedia, `eco` | 272 y 435 s | 1,2 y 2,4 M | 0,72 y 0,94 USD |
| Final, `eco`, con `test-node` | 259 y 300 s | 1,0 y 1,3 M | 0,61 y 0,69 USD |

De la publicada a la final, la media baja un 38 % en tokens y un 39 % en coste. **El tiempo
no baja**: en una feature tan pequeña manda lo que tarda el modelo, no las pruebas. Con dos
ejecuciones y tanta variación es una orientación, no una garantía. No separa cuánto aporta
el perfil y cuánto el resto, porque la versión final no se midió en `standard`.

Las ejecuciones intermedias descubrieron tres gastos que la versión final corrige:

- El leader abría `init.sh` y documentos enteros. `CLAUDE.md` le dice qué basta leer.
- Las pruebas con `describe` se rechazaban en TAP y el agente las reescribía. El mensaje
  indica ahora `test-node`, que es lo que propone `harness setup`.
- El formateador se instaló con la feature aprobada y hubo que revisarla otra vez.
  `harness setup` avisa antes y la regla pide no cambiar herramientas tras la revisión.

## Límites

- `harness protect` no se ha ejecutado contra un repositorio real.
- `harness setup` se ha probado de verdad con Node, Vitest con pytest y Rust. En Go, PHP,
  .NET, Jest y Poetry solo está comprobado qué comandos propone.

## Primera ejecución en CI

La suite local pasaba con las herramientas de quien desarrolla. En las máquinas de GitHub
fallaron tres suites, y revisarlo descubrió un cuarto caso:

| Fallo | Corrección |
|---|---|
| `harness setup` exigía `pnpm` en un proyecto de Node sin ninguna orden que lo usara, y `harness check` se paraba | El gestor solo se exige si alguna orden lo usa |
| Si el remoto tenía por defecto una rama `prueba/*`, `harness publish` la tomaba por la principal. Git lo anota solo al traer cambios desde la 2.48 | Una rama `prueba/*` nunca es la principal |
| Ubuntu superó los 35 minutos y las entregas de macOS rozaban los 45 | `tests/run.sh` acepta parte/total y el CI lanza las partes a la vez |
| `E20-critical` contaba con `grep '^web$\|^completa$'`, que en macOS no encuentra nada | `grep -cxE` |
| Con el Bash 3.2 original de GNU, `set -e` no se detiene al fallar un subshell: sin perfil, una suite que falla se daba por buena. El Bash de macOS lleva ese punto corregido | `run_tests` y la verificación del instalador comprueban el código de salida |
