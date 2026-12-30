# Previsión de recursos y retención de compilaciones

La instalación conserva el comportamiento de los directorios existentes. La previsión
automática y la retirada de compilaciones se activan por separado. Para comprobar la
capacidad del equipo y examinar sus salidas usa la copia principal.

```bash
bash scripts/harness team resources
bash scripts/harness team inventory
bash scripts/harness team artifacts --builds --older-hours 168
```

## Compartir el equipo entre proyectos y agentes

El presupuesto compartido está activo por defecto en instalaciones nuevas y
actualizadas. Coordina tareas de cualquier lenguaje entre proyectos y agentes de
la misma cuenta. Necesita Bash, Python 3.9 o posterior y un directorio personal
local que permita escribir y bloquear archivos en Linux, WSL2 o macOS.

Desde la raíz de tu proyecto puedes consultar qué admite el equipo ahora.

```bash
bash scripts/harness resources
bash scripts/harness resources --json
```

En el JSON, `profile` indica la configuración, `effective_profile` el nivel elegido,
`slots` las plazas y `jobs` los trabajos que recibiría una tarea ahora. `reason` indica qué impide
iniciar otra tarea. El diagnóstico no reserva una plaza.

### Cómo decide auto

Al iniciar cada paso y al reintentar, se miden las CPU efectivas, la carga media
de un minuto, la memoria disponible y el espacio libre del volumen con menos
margen. En Linux se tienen en cuenta la afinidad del proceso y las cuotas de
CPU y memoria visibles en cgroups v2. Se descuenta la reserva mínima de RAM
y disco antes de aplicar la tabla. Se elige la primera fila que cumpla todas
las condiciones y pueda cubrir el crecimiento por plaza.

| Nivel elegido | CPU mínimas | Carga / CPU | RAM sobre el mínimo | Disco sobre el mínimo | Plazas × trabajos con otra tarea |
|---|---:|---:|---:|---:|---:|
| `performance` | 8 | ≤ 40 % | 8 GiB | 12 GiB | 2 × 4 |
| `balanced` | 3 | ≤ 65 % | 2 GiB | 4 GiB | 1 × 2 |
| `eco` | 1 | Cualquiera | Si se cumplen las reservas | Si se cumplen las reservas | 1 × 1 |

**Una tarea sola recibe casi todo el equipo:** las CPU menos dos y menos las que ya
ocupen otros programas, con 1 GiB de RAM disponible por trabajo sobre el mínimo.
Nunca recibe menos que en la tabla. Con 16 CPU libres y RAM suficiente son 14 trabajos.
Solo reserva los de la tabla: si entra otra copia, esta recibe los suyos y durante
ese rato puede haber algunos trabajos más que CPU.

Con `auto` se deja una CPU de margen en las reservas cuando hay más de una. En un
equipo de ocho CPU, dos plazas se reparten hasta tres trabajos cada una. La carga media
también incluye esperas y puede reflejar la carga del anfitrión. En Linux se
contrasta con los procesos en marcha y cuenta la menor, para que un paso recién
terminado no frene al siguiente. Los trabajos concedidos a otra tarea del harness
no cuentan como carga. Una carga ajena elevada reduce el paralelismo. El límite
opcional `HARNESS_RESOURCE_LOAD_PERCENT` permite además pausar los arranques. Las
tareas ya iniciadas acaban con los límites que recibieron.

Por defecto se piden 1 GiB de RAM disponible y 2 GiB de disco libre más
1 GiB de crecimiento previsto por plaza. Si quedan 2,5 GiB de disco, el paso
espera aunque haya CPU y RAM de sobra. Ajusta `HARNESS_RESOURCE_GROWTH_MIB`
si una compilación suele ocupar más. El control no borra archivos ni cambia
las pruebas para liberar recursos.

### Opciones por proyecto

Elige `HARNESS_RESOURCE_PROFILE` en `init.config.sh` o en el entorno antes de
iniciar el coordinador. Tiene prioridad el valor explícito del proyecto. Si
la variable falta o está vacía se usa `auto`. Al actualizar se conservan los
ajustes existentes, incluso un `off` explícito.

| Valor | Tareas simultáneas como máximo | Trabajos por tarea como máximo |
|---|---:|---:|
| `auto` (predeterminado) | 1 o 2 | Sola, las CPU menos dos. Con otra, de 1 a 4 |
| `eco` | 1 | 1 |
| `balanced` | 1 | 2 |
| `performance` | 2 | 4 |
| `off` | Sin coordinación adicional | Conserva los valores previos |

Se respeta la política más restrictiva entre las tareas activas y la que quiere
entrar. Solo se admite una tarea a la vez en cada copia. Dos worktrees distintos
pueden compartir las dos plazas. Se ajustan los trabajos a las CPU disponibles,
a los límites positivos ya configurados para las herramientas y, para los
trabajadores de Herdr, al máximo indicado en `WORKER_JOBS`. Sin ese ajuste,
los trabajadores siguen la decisión automática o usan un trabajo con perfiles manuales.

**La calidad va por separado.** Con `HARNESS_PROFILE=full` y
`HARNESS_RESOURCE_PROFILE=auto` se mantienen todas las comprobaciones de
`full`. El control se adquiere por paso de instalación, build, tests, lint,
formato, tipos y auditoría. También cubre las pruebas del asistente de
configuración y la instalación inicial en las copias del equipo. Un recibo
válido evita adquirir plaza. Su clave incluye el perfil de recursos. Con un perfil
manual incluye también el paralelismo, y se comprueba que los límites concedidos
coincidan con los previstos antes de guardar el recibo. Con `auto` el paralelismo
queda fuera, porque cambia con la carga del equipo: lo probado con un trabajo vale
aunque después se concedan más. Si tus pruebas dependen del paralelismo, fija un
perfil manual. `--fresh` continúa ejecutando las pruebas.

### Ejecutar otras cargas

Para una tarea puntual usa `bash scripts/harness run -- programa argumentos`.
Conserva las comillas y los argumentos del programa. Elige el ejemplo aplicable
a tu stack. Los comandos se ejecutan desde la raíz del proyecto.

```bash
bash scripts/harness run -- cargo check
bash scripts/harness run -- cmake --build build
bash scripts/harness run -- go test ./...
bash scripts/harness run -- dotnet build
bash scripts/harness run -- python3 -m unittest discover
bash scripts/harness run -- node scripts/generar.mjs
bash scripts/harness run -- bash -c 'make -j"$HARNESS_BUILD_JOBS"'
bash scripts/harness run -- bash -c './gradlew --max-workers="$HARNESS_BUILD_JOBS" test'
bash scripts/harness run -- bash -c 'pnpm exec vitest run --maxWorkers="$HARNESS_BUILD_JOBS"'
```

La plaza limita cuántas tareas arrancan aunque el programa ignore los límites
de hilos. Se exportan `HARNESS_BUILD_JOBS`, `CARGO_BUILD_JOBS`,
`RUST_TEST_THREADS`, `CMAKE_BUILD_PARALLEL_LEVEL`, `CTEST_PARALLEL_LEVEL`,
`GOMAXPROCS` y `DOTNET_PROCESSOR_COUNT`. Para otros ejecutores, conecta
`HARNESS_BUILD_JOBS` a su opción de paralelismo en un script del proyecto.
Evita opciones explícitas que suban el paralelismo. El gestor no instala
compiladores ni modifica archivos de configuración de las herramientas.

Usa `run` para procesos finitos en primer plano. Los pasos de `check` ya
tienen una plaza y deben llamar directamente a sus programas. Se rechaza
anidar tareas gestionadas. Un `run` suelto nunca acredita una entrega.
Las terminales que ejecutan directamente los binarios quedan fuera del control.

### Cuándo esperar y cómo diagnosticar

Este ejemplo pide 2 GiB libres de RAM y conserva 4 GiB libres de disco más
1 GiB de crecimiento previsto por plaza. Ajusta los valores al volumen más
pequeño, incluido el de temporales.

```bash
HARNESS_RESOURCE_PROFILE=balanced
HARNESS_RESOURCE_RAM_MIB=2048
HARNESS_RESOURCE_DISK_MIB=4096
HARNESS_RESOURCE_GROWTH_MIB=1024
HARNESS_RESOURCE_WAIT_SECONDS=120
```

- El mínimo de RAM predeterminado es 1024 MiB y el de disco 2048 MiB.
  El crecimiento por plaza empieza en 1024 MiB con `auto` y en cero con los
  perfiles manuales. Cada mínimo admite cero. Ante
  una lectura desconocida de RAM con mínimo positivo se conserva la pausa.
- Se comprueban proyecto, temporales, salidas del agente, carpetas de
  `TEAM_CACHE_DIRS` y la caché de sccache si se activa. Las carpetas deben
  existir. Al admitir se compara cada volumen con el mínimo más el crecimiento
  por todas las plazas del perfil. Esta previsión es conservadora.
- `HARNESS_RESOURCE_LOAD_PERCENT` de 1 a 100 pausa el inicio cuando la
  carga media de un minuto supera esa fracción de las CPU disponibles. Cero
  lo desactiva por defecto. La carga incluye esperas del sistema y puede
  reflejar la máquina anfitriona dentro de un contenedor.
- La espera máxima predeterminada es 60 segundos, configurable entre 0 y
  86400. Con cero se intenta una vez. Si falta capacidad, el comando sale
  con 75 y explica la pausa. Consulta `bash scripts/harness resources --json`.
  No reintentes en bucle ni cambies la calidad para saltarte una pausa.
- Las plazas se coordinan mediante bloqueos del sistema en
  `$HOME/.harness-workloads`. Se guardan identificadores locales y límites,
  sin rutas del proyecto, argumentos ni salidas. El sandbox de Claude Code permite
  escribir ahí, y el guardián crea la carpeta si falta. Los bloqueos se liberan al
  cerrar el último descriptor. Evita servidores persistentes en `run` y
  programas que cierren descriptores heredados. Los entornos con otro
  directorio personal o sin soporte de bloqueo local requieren coordinación aparte.

Estos umbrales se comprueban **antes de arrancar**. Un comando aislado puede
crecer más de lo previsto. En el equipo de agentes se mantiene además el
supervisor de disco en ejecución. Para límites estrictos revisa las
[cuotas de grupo](team-operations.md) y las cuotas del sistema de archivos.
No se retira ninguna salida para conseguir plaza. Consulta el inventario
antes de usar la retirada opcional descrita más abajo.

## Reserva para la primera compilación

Ejemplo orientativo para un proyecto que necesita al menos 2 GiB por copia,
con 4 GiB adicionales de espacio libre. Ajusta los valores en `init.config.sh`.

```bash
MIN_FREE_DISK_MIB=4096
WORKTREE_GROWTH_MIB=auto
WORKTREE_GROWTH_FLOOR_MIB=2048
WORKER_JOBS=2
```

- La previsión de cada plaza parte del mínimo configurado incluso sin historial.
  Si se omite `WORKTREE_GROWTH_FLOOR_MIB`, sigue siendo cero. Con crecimiento
  numérico fijo se conserva la reserva anterior.
- El supervisor mide las copias y salidas del proyecto por dispositivo durante la
  instalación, la verificación y otros comandos. Cada fase usa los picos de sus
  últimas 20 ejecuciones cerradas. La previsión toma el mayor con un 25 % de margen
  y respeta el mínimo. Para historiales antiguos o dispositivos sin medición
  propia, como los de las cachés, usa el pico combinado de la copia y sus salidas.
- La admisión incluye las plazas activas en el máximo del perfil. Cada volumen se
  comprueba contra el mínimo libre más la previsión por plaza multiplicada por ese
  máximo. Varias rutas del mismo volumen se contrastan contra el mismo umbral.
  En el ejemplo, dos plazas necesitan al menos 8 GiB libres antes de empezar.
- El panel muestra la previsión por ruta. Si no hay margen, espera a que terminen
  trabajos o revisa el inventario. La medición periódica no impide picos breves.
  Para límites duros usa cuotas del sistema.
- En Linux con cgroup v2, el equipo considera las cuotas legibles de CPU y
  memoria de su grupo y de sus ascendientes visibles. Una fracción de núcleo
  permite una plaza. `AGENT_TEAM_CPUS` conserva la prioridad si se fija a mano.
  `WORKER_JOBS` limita el paralelismo por compilador que admita esa opción.
  Puedes consultar la [configuración del equipo](team-operations.md).

## Retirada opcional de salidas reproducibles

Utiliza este mecanismo solo si el adaptador puede garantizar que **todo** lo que
se escribe en una carpeta es desechable. Elige una etiqueta para cada carpeta.
En una ejecución activa del equipo, el adaptador puede usar esta secuencia.

```bash
set -e
salida="$(python3 -I lib/harness/artifacts.py --build-dir cmake --disposable)"
cmake -S . -B "$salida"
cmake --build "$salida" --parallel 2
# Solo después del último uso y cuando ya no se volverá a escribir ahí.
python3 -I lib/harness/artifacts.py --seal-build cmake
```

También se puede asignar la ruta a `CARGO_TARGET_DIR`, la salida de un proyecto
.NET o la caché privada de un ejecutor web. Usa siempre un directorio nuevo,
reservado a esa ejecución. Las rutas compartidas, los directorios del usuario y
`sccache` quedan fuera. La opción `--disposable` decide la política al crear la
carpeta. No puede convertir una carpeta preexistente. El sellado registra una
huella de las entradas y su contenido y no admite una segunda escritura.

Una vez cerrado el trabajo y transcurrido el plazo, comprueba la lista desde la
copia principal. Aplica la retirada únicamente después de revisar los candidatos.

```bash
bash scripts/harness team artifacts --builds --older-hours 168 --min-kib 1024
bash scripts/harness team artifacts --builds --older-hours 168 --min-kib 1024 --apply
```

La edad se cuenta desde el cierre confirmado y el tamaño se suma por ejecución.
Las dos órdenes vuelven a verificar cada candidata. La retirada de archivos
`--store` y `ARTIFACT_RETENTION_HOURS` siguen siendo independientes.

Esta política requiere Linux, marcas de identidad del sistema de archivos,
`/proc/self/fdinfo`, `lsof` y bloqueos exclusivos mediante `F_SETLEASE`. Si
faltan recursos, hay archivos abiertos, enlaces, montajes ajenos, contenido
modificado o una operación pendiente, el programa conserva las salidas. Los
árboles grandes necesitan un descriptor por entrada y el cálculo de las huellas
puede tardar. Si un compilador usa enlaces o mantiene procesos activos, conserva
su directorio para revisión manual. En macOS y sistemas incompatibles sigue
disponible el inventario habitual sin `--disposable`.

No modifiques los directorios ni sus registros durante la retirada. La operación
comprueba cada entrada de nuevo y nunca recorre rutas nuevas para borrarlas.
Un corte durante la retirada puede dejar archivos ya eliminados y otros
pendientes de revisión. Guarda solo resultados que se puedan volver a generar.
