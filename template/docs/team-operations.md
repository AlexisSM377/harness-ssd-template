# Operación del equipo y presupuesto

Al instalar o actualizar, consulta primero `bash scripts/harness team quota`.
El [modo de suscripción](providers.md#antes-de-lanzar-el-equipo) pausa los
lanzamientos si falta una declaración vigente del titular. La medición se
activa para las rondas nuevas. Se conserva la suite completa.

El coordinador ajusta las plazas para nuevos trabajos según la RAM disponible
sobre el mínimo y la carga media del último minuto. Por defecto en suscripción
reserva 512 MiB por plaza y limita el equipo a una plaza si la carga alcanza el 90 %
del número de procesadores disponibles. Este indicador incluye procesos en
espera. Ajusta `TEAM_RAM_PER_AGENT_MIB` y `TEAM_LOAD_CEILING_PERCENT` en
`init.config.sh` o usa 0 para desactivar cada ajuste. Se mantienen los mínimos
de RAM y disco y se dejan terminar los trabajos activos. Consulta el límite
actual con `bash scripts/harness team resources`.

Si falta memoria para la primera reserva, quedan cero plazas nuevas. Por
ejemplo, con un mínimo de 1024 MiB y una reserva de 512 MiB hacen falta
1536 MiB disponibles. `team run` devuelve **3** si queda trabajo aprobado
sin iniciar por falta de memoria o espacio. El resumen indica el motivo de
cada espera. Las tareas pendientes de especificación o aprobación no ocupan
plazas y por sí solas no causan ese código. Un 0 indica que la cola ejecutable
terminó. Comprueba también el estado de las especificaciones antes de entregar.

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
  agente usando el mismo límite de rondas. En suscripción puede reiniciar
  al mismo implementador y reservar al otro cliente para la revisión. Se
  comprueban de nuevo el equipo autorizado, la cuota y el presupuesto.
  El coordinador repite la consulta de espacios tras un error de conexión.
  Antes de sustituir un servidor propio comprueba el PID registrado en
  `.agent-team/server-pid` y si aún responde el espacio anterior. Solo
  publica otra identidad de sesión cuando Herdr vuelve a responder.
  Si el servidor sigue activo, falta el registro de una sesión antigua o
  quedan cambios sin acreditar, se conserva el turno. Comprueba el panel
  y el proceso antes de intervenir. Evita borrar los registros a mano.
  Un trabajo detenido por el usuario queda detenido.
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
identificador. Vuelve a sumar el consumo actualizado y las reservas pendientes,
incluida una sola vez la del reintento, tanto para tokens como para dinero.
Si se supera un límite, mantiene la reserva sin enviar el trabajo.
Una vez enviado, al repetir la orden consulta el panel de la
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

La vista indica si se cerró la copia y cuánto ocupan sus salidas. Los archivos
ignorados dentro de la copia siguen protegidos, cualquiera que sea su nombre.

### Supervisar recursos

Desde la copia principal, abre otra terminal y ejecuta
`bash scripts/harness team resources --watch 10`. Sin `--watch 10` se toma
una sola muestra. Ctrl+C cierra la vista. El comando lee la configuración
del proyecto, así que úsalo en proyectos de confianza.

La vista muestra memoria disponible, núcleos, tamaños de las copias y salidas,
y espacio libre por ruta. En Linux añade la carga del sistema. Si está activo
el grupo de systemd del equipo, también muestra su tiempo de CPU acumulado,
memoria actual y número de tareas. El muestreo con `du` puede ser costoso en
árboles grandes. Ajusta el intervalo en segundos.

En `init.config.sh`, define `TEAM_CACHE_DIRS` con una ruta existente por línea.
Por ejemplo, en una máquina que ya tiene ambas cachés:

```bash
TEAM_CACHE_DIRS="$HOME/.cache
/volumen/compilador"
```

El coordinador comprueba el espacio de las cachés, las copias activas, la
raíz y las salidas antes de admitir trabajo, incluso con la vista cerrada.
Una caché declarada que falte bloquea la admisión. Los procesos en curso
siguen trabajando aunque baje la reserva. La vigilancia no impone un límite
duro al volumen ni inicia borrados de emergencia.

### Salidas desechables

Por defecto el equipo conserva los resultados. Para marcar una salida propia
como desechable, el adaptador puede enviarla directamente por entrada estándar.
Este ejemplo registra una lista de archivos versionados en una copia de trabajo.

```bash
if [ -n "${HARNESS_RUN_DIR:-}" ]; then
  set -o pipefail
  git ls-files | python3 -I lib/harness/artifacts.py --store lista
fi
```

Cada ejecución de `--store` crea un fichero exclusivo con sufijo aleatorio
y registra su identidad, tamaño y SHA-256. Úsalo solo para ficheros
reproducibles. Si se escriben directamente otras salidas en el directorio,
se conserva el conjunto entero. Se pueden comparar la vista previa y la
retirada con los mismos umbrales.

```bash
bash scripts/harness team artifacts --older-hours 168 --min-kib 1024
bash scripts/harness team artifacts --older-hours 168 --min-kib 1024 --apply
```

La edad se cuenta desde el cierre confirmado y el tamaño se aplica al
conjunto de ficheros de cada ejecución. Los totales muestran bloques
asignados. El espacio que devuelve el sistema puede variar por compresión,
instantáneas o bloques compartidos. Mide el volumen de nuevo con `resources`.
Quedan intactos la carpeta y sus metadatos de inventario.

Para incluir esta revisión en cada `team cleanup`, configura
`ARTIFACT_RETENTION_HOURS=168`. Con cero o sin definir está desactivada.
`cleanup --dry-run` sigue mostrando el inventario general. Usa `artifacts`
sin `--apply` para examinar la elegibilidad de los ficheros.

Se requiere Python 3 para registrar y consultar las salidas desechables.
La retirada requiere Linux, `lsof` y un volumen compatible con bloqueos
exclusivos de archivo mediante `F_SETLEASE`. Si no se puede verificar la
actividad, la identidad, los enlaces o el contenido, se conservan los
archivos. No se adoptan directorios por su nombre ni se limpian cachés.
No modifiques manualmente las salidas durante la operación.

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

La [guía de proveedores](providers.md) explica cómo elegir modelos, medir
consultas, conciliar cargos y habilitar OmniRoute o sccache.

En modo externo, para medir sin presupuesto activa `TEAM_TRACK_USAGE=1`. Para controlar la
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

Para el adaptador TSV tradicional, cada lanzamiento registrado recibe la ruta `HARNESS_USAGE_FILE` en su entorno.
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
