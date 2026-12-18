# Operación del equipo y presupuesto

Las opciones de esta guía se configuran en `init.config.sh`. Por defecto, el
proyecto conserva la suite completa, no exige systemd y no contabiliza rondas
anteriores a la activación de la medición.

## Cuotas del equipo en Linux

Si necesitas límites conjuntos, habilita una o más de estas opciones.

```bash
TEAM_CPU_PERCENT=150
TEAM_MEMORY_MIB=4096
TEAM_TASKS_MAX=256
```

En este ejemplo, el conjunto dispone de hasta un núcleo y medio de tiempo
de CPU, 4096 MiB de memoria y 256 tareas, incluidos los hilos. Ajusta los
valores al proyecto. Una cuota demasiado baja puede interrumpir procesos.
Los mínimos de memoria y disco libre y los límites por proceso se siguen
comprobando. Consulta [los controles individuales](verification.md).

Se requiere Linux con cgroup v2, systemd de usuario, `systemd-run`, `systemctl`
y `busctl`. Inicia el equipo fuera de una sesión externa de Herdr. Se crea un
grupo temporal por directorio de proyecto y se verifican los límites efectivos
en `cpu.max`, `memory.max` y `pids.max` cuando se solicitan. Un proceso posterior
vuelve al grupo activo. Si no puede hacerlo, se detiene. Cierra la sesión
propia antes de cambiar cuotas. El grupo incluye al coordinador, el servidor
que inicia y sus descendientes que permanecen en el grupo. No cubre servicios
remotos, procesos independientes ni otras máquinas.

## Continuar tras un corte

Vuelve a ejecutar `bash scripts/agent-team run`. Si se estaban preparando
especificaciones, repite `bash scripts/agent-team specs --all` o la selección
original. No se instala ningún servicio de arranque al iniciar el sistema.

- El coordinador consulta las copias, los informes y las ramas existentes.
  Si el agente sigue trabajando, espera. Si se perdió el servidor y la copia
  conserva su identidad y el commit inicial sin cambios, puede relevar al
  agente usando el mismo límite de rondas. Un trabajo detenido por el
  usuario queda detenido.
- Si la integración quedó confirmada en la rama base, el coordinador recupera
  el cierre sin repetir el merge ni duplicar su entrada en el historial.
  Si no puede comprobar el estado, conserva la copia. Revisa el mensaje,
  `git status`, `git worktree list` y el historial de ambas ramas.
- El equipo serializa las ejecuciones que asignan trabajo. En sistemas sin
  `flock`, conserva el PID del titular y evita reclamar un bloqueo ambiguo.
  El bloqueo protege a los coordinadores que usan este mecanismo. Evita
  modificar manualmente las mismas copias durante la integración.

### Arranques y reservas pendientes

Si se agotan los recursos, la pausa solicitada con `stop` sigue vigente.
Para reanudar esa tarea usa `bash scripts/agent-team start <feature>`.
El coordinador confirma la ronda, su contador de correcciones y la huella
del fallo al acreditar el arranque. El estado compartido solo guarda la huella.
El detalle depurado se consulta en la copia del agente.

Antes de enviar un arranque, el coordinador puede reutilizar su reserva por
identificador. Una vez enviado, al repetir la orden consulta el panel de la
misma sesión. Si no puede verificarlo, se detiene. Contrasta `launch_id`,
`pane` y `workspace` de `.agent-team/launch-<feature>` con Herdr y con la fila
de `.agent-team/usage/rounds.tsv` si hay medición. Conserva la reserva mientras
haya dudas. Una fecha UTC inválida bloquea la admisión incluso en registros
históricos. Corrige la fila indicada a partir del registro original.

### Inventario y vista previa de disco

```bash
bash scripts/harness team inventory
bash scripts/harness team cleanup --dry-run
```

Ambas órdenes leen el inventario sin cerrar sesiones ni retirar archivos.
Muestran las copias activas, pausadas o retenidas y el último motivo de
conservación registrado. Los tamaños se calculan en KiB con `du` en el
volumen de cada ruta. Son medidas puntuales. La ocupación máxima durante
una compilación y las cachés externas requieren medición adicional.

Cada copia nueva recibe una ejecución en `.agent-team/runs/run.*/`.
El registro incluye la tarea, la fecha, la ruta canónica de `output/`, el
propietario, el dispositivo y el inode. Las rondas de esa copia comparten
`HARNESS_RUN_DIR` durante la instalación, el trabajo y la integración.
Un adaptador puede dirigir allí resultados propios si la variable tiene
valor y el cliente tiene permiso para escribir. Las copias antiguas y los
comandos fuera del equipo pueden carecer de esta variable.

La vista indica si se cerró la copia y cuánto ocupan sus salidas. El equipo
conserva esas salidas incluso tras `cleanup`. Revisa su contenido y los
procesos que puedan estar usándolas antes de intervenir. Los directorios
ignorados dentro de la copia siguen protegidos, cualquiera que sea su nombre.

## Pruebas por impacto solo durante el desarrollo

Define `IMPACT_TEST_CMD` como el comando que acepta una lista de rutas al final.
Por ejemplo, para Node.js con TAP plano y pruebas obligatorias, configura:

```bash
TEST_REPORT_FORMAT=tap
TEST_CMD='node --test --test-reporter=tap >"$HARNESS_TEST_REPORT"'
IMPACT_TEST_CMD='node --test --test-reporter=tap >"$HARNESS_TEST_REPORT"'
TEST_IMPACT_BASE=HEAD
```

Guarda en `docs/test-impact.tsv` una regla por línea. Separa el patrón y la
ruta a la prueba con un tabulador real. Incluye todas las dependencias
indirectas que deban probarse. Por ejemplo:

```text
src/orders/*	tests/orders.test.js
src/orders/*	tests/billing.test.js
src/billing/*	tests/billing.test.js
```

El equipo del proyecto mantiene este mapa. Conviene versionarlo y revisarlo
cuando cambien las dependencias. No se infiere un grafo automáticamente.
Con `HARNESS_DEVELOPMENT=1 bash init.sh` se combinan las pruebas de las reglas
que coinciden con los cambios desde la base común con `TEST_IMPACT_BASE`.
Con `HEAD` se consideran cambios locales, incluidos archivos nuevos sin ignorar.
Para incluir commits de una rama de trabajo, configura su rama base.

Si falta cobertura, no hay cambios, faltan pruebas o Git no puede calcular la
diferencia, se ejecuta la suite completa. También se conserva la suite completa
en Full, CI, los trabajadores del equipo y una verificación fresca. El resumen
parcial no sirve como evidencia de cierre. No exportes el modo de desarrollo
de forma permanente. Para la entrega usa `HARNESS_FRESH=1 bash init.sh`.

## Tokens y coste

Para medir sin presupuesto, activa `TEAM_TRACK_USAGE=1`. Para controlar la
admisión de nuevas rondas, configura uno o ambos límites con su reserva.

```bash
TEAM_BUDGET_PERIOD=project
TEAM_TOKEN_BUDGET=100000
ROUND_TOKEN_RESERVE=10000
TEAM_COST_BUDGET_MICRO_USD=5000000
ROUND_COST_RESERVE_MICRO_USD=500000
```

Un dólar equivale a 1 000 000 micro-USD. El ejemplo reserva 10 000 tokens y
0,50 USD antes de cada ronda, con un presupuesto de 100 000 tokens y 5 USD.
Los valores son ilustrativos. Elige un período:

| Valor | Rondas contabilizadas |
|---|---|
| `project` | Todo el historial registrado en esta copia del proyecto |
| `feature` | Todas las rondas de la funcionalidad |
| `day` | Rondas iniciadas durante el día UTC |
| `month` | Rondas iniciadas durante el mes UTC |

Cada lanzamiento registrado recibe la ruta `HARNESS_USAGE_FILE` en su entorno.
El adaptador de confianza del cliente debe escribir allí, al terminar la ronda,
una sola línea con tres enteros no negativos separados por tabuladores.
Los campos son tokens de entrada, tokens de salida y coste total en micro-USD
según el proveedor. Publica el archivo de forma atómica. Por ejemplo, tras
obtener las cifras reales del proveedor:

```bash
if [ -n "${HARNESS_USAGE_FILE:-}" ]; then
  tmp="$(mktemp "$HARNESS_USAGE_FILE.XXXXXX")" || exit 1
  printf '%s\t%s\t%s\n' "${input_tokens:?}" "${output_tokens:?}" "${cost_micro_usd:?}" >"$tmp" &&
    mv "$tmp" "$HARNESS_USAGE_FILE"
fi
```

Si el adaptador no dispone de alguna cifra, deja el recibo pendiente.
No sustituyas los datos desconocidos por ceros. No concedas al modelo acceso
a credenciales para producir recibos. El adaptador debe poder escribir en
la ruta asignada bajo `.agent-team/usage/` de la copia principal.

`bash scripts/agent-team report` muestra los importes registrados y las
reservas pendientes del historial completo. Cada fila por tarea y rol separa
los tokens de entrada y salida de las rondas medidas. Si aparece «incompleto»,
los totales medidos excluyen los recibos pendientes. Su reserva aparece
aparte. Una entrega integrada puede tener consumo pendiente. El coordinador conserva la reserva
si el cliente no informa o si el lanzamiento se interrumpe. Una evidencia
inválida bloquea nuevas reservas. Para conciliar las pendientes, consulta
`.agent-team/usage/rounds.tsv` y usa los datos reales del proveedor.

El presupuesto evita iniciar otra ronda que no cabe en el saldo. Una ronda en
curso puede gastar más que su reserva. Para imponer un máximo de facturación,
configura además los límites disponibles en el cliente o proveedor. El
harness no consulta cuentas ni precios y no calcula tokens a partir de logs.
