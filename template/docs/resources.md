# Previsión de recursos y retención de compilaciones

La instalación conserva el comportamiento de los directorios existentes. La previsión
automática y la retirada de compilaciones se activan por separado. Para comprobar la
capacidad del equipo y examinar sus salidas usa la copia principal.

```bash
bash scripts/harness team resources
bash scripts/harness team inventory
bash scripts/harness team artifacts --builds --older-hours 168
```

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
