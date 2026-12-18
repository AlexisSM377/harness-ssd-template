# Modelos, consumo y caché de compilación

Las integraciones están desactivadas al instalar y al actualizar. La selección y
la contabilidad por proveedor requieren Python 3.9 o posterior. Las claves
pertenecen al entorno de la terminal que hace la consulta. Manténlas fuera del
repositorio, de los encargos y de las sesiones de trabajo de otros agentes.

## Elegir el modelo antes de lanzar una ronda

Crea `docs/team-models.json` en la copia principal. Sustituye los nombres de
ejemplo por modelos disponibles en cada cuenta. Incluye solo los clientes
que usarás. Cada cliente debe definir los tres niveles.

```json
{
  "claude": {"light": "haiku", "standard": "sonnet", "complex": "opus"},
  "codex": {"light": "modelo-pequeno", "standard": "modelo-base", "complex": "modelo-grande"},
  "omniroute": {"light": "local/mini", "standard": "local/base", "complex": "local/grande"},
  "openrouter": {"light": "vendor/mini", "standard": "vendor/base", "complex": "vendor/grande"}
}
```

Sustituye `mi-tarea` por una entrada de `feature_list.json`. La vista previa
imprime modelo solicitado, nivel y motivo. Funciona sin red ni saldo.

```bash
bash scripts/harness team model mi-tarea implementer claude
bash scripts/harness team model mi-tarea reviewer codex
```

| Primera condición aplicable | Nivel |
|---|---|
| Perfil Full, revisor, corrección o relevo | complex |
| Ruta crítica declarada, o alcance desconocido con rutas críticas configuradas | complex |
| Prioridad P0 o P1, cinco archivos o más, o dos dependencias o más | complex |
| Un archivo, sin dependencias, en Lite o sin perfil | light |
| Resto | standard |

Activa `TEAM_MODEL_ROUTING=1` en `init.config.sh` para pasar `--model` a
Claude Code, Codex u OpenCode en Herdr. Una política incompleta o un cliente
incompatible, como `agy`, detiene el lanzamiento antes de reservar. Se mantiene
la comprobación de independencia del revisor y el cierre fresco. Las rutas
declaradas orientan la selección inicial. El control de cambios reales sigue
siendo obligatorio. Si se mide el turno, `route.tsv` conserva lo solicitado.
El proveedor puede resolver un alias a otro nombre. El informe muestra el
modelo devuelto o `unknown` cuando el cliente lo omite.

## Consultar y medir

Activa `TEAM_TRACK_USAGE=1` o configura un [presupuesto con reserva](team-operations.md#tokens-y-coste).
Ejecutar `query` puede consumir cuota o generar un cargo. Requiere la política
de modelos incluso si la selección en Herdr está desactivada. Elige **una**
orden, desde la copia principal y con un texto que puedas compartir.

```bash
bash scripts/harness team query mi-tarea claude < pregunta.txt
bash scripts/harness team query mi-tarea codex < pregunta.txt
bash scripts/harness team query mi-tarea omniroute < pregunta.txt
bash scripts/harness team query mi-tarea openrouter < pregunta.txt
```

Cada orden reserva una ronda de rol `query` y devuelve la respuesta por
pantalla. Claude y Codex se ejecutan en un directorio temporal sin los archivos
del proyecto. Las consultas HTTP envían un mensaje de usuario. Si falla la
respuesta, comprueba la reserva antes de repetir. Cada invocación es un nuevo
intento. Una consulta no aprueba una tarea ni sustituye la revisión del equipo.

| Cliente | Evidencia automática |
|---|---|
| [Claude Code](https://code.claude.com/docs/en/headless) | JSON de resultado. Suma entrada, creación y lectura de caché. Distingue el precio de lista de otros importes comunicados. |
| [Codex](https://developers.openai.com/codex/noninteractive) | JSONL de turnos completos. Los tokens de caché ya están en la entrada. El importe queda pendiente. |
| [OmniRoute](https://github.com/cheaper-inference/OmniRoute/wiki/API-Reference) | Comprueba el catálogo local y envía la consulta a `/v1/chat/completions`. Si llega `usage.cost`, queda como comunicado por el intermediario. |
| [OpenRouter](https://openrouter.ai/blog/tutorials/llm-cost-per-customer/) | Con `OPENROUTER_API_KEY`, lee `usage.cost` de la respuesta HTTPS directa e identifica el cargo por el ID de generación. Las tarifas externas de una clave propia requieren su propio justificante. |

Para OmniRoute proporciona `OMNIROUTE_API_KEY` mediante tu gestor de secretos
y ajusta el puerto local. La siguiente orden solo consulta el catálogo.

```bash
export HARNESS_OMNIROUTE_URL=http://127.0.0.1:20128/v1
bash scripts/harness team omniroute
```

Solo se admite HTTP en 127.0.0.1, sin proxy ni redirecciones. El catálogo
filtra nombres incompatibles con la política. La presencia de un nombre no
garantiza que el servicio tenga un proveedor conectado. Comprueba también
dónde reenvía los datos la instancia local.

## Conciliar por proveedor

`bash scripts/harness team report` muestra el historial por tarea y rol y
añade subtotales por cliente, proveedor, modelo y tipo de importe. Solo
`billed` acredita un cargo. `list`, `reported` e importe desconocido mantienen
pendiente la ronda. Si la observación supera los tokens reservados, el
presupuesto retiene el valor mayor. Los cargos directos conservan los
decimales en USD y el saldo redondea cada uno hacia arriba al microdólar.

Para importar localmente el resultado de una ronda de Claude o Codex ya
registrada, toma su identificador de `.agent-team/usage/rounds.tsv`. Comprueba
que el resultado corresponda a ese turno antes de importarlo.

```bash
bash scripts/harness team observe round.ABC12345 < salida-del-cliente
```

Herdr sigue siendo interactivo. El harness no interpreta sus pantallas. Para
automatizar la conciliación, configura `TEAM_RECEIPT_DIR` en `init.config.sh`
con una carpeta absoluta privada del usuario, modo 700, fuera del proyecto
y exclusiva para esa instalación. El adaptador de confianza recibe
`HARNESS_ROUND_ID` y publica de forma atómica un archivo por cargo en
`$TEAM_RECEIPT_DIR/$HARNESS_ROUND_ID.json`. Este es un ejemplo ficticio de
la estructura, con el total de la ronda y un identificador único del proveedor.

```json
{
  "round_id": "round.ABC12345",
  "client": "claude",
  "provider": "anthropic",
  "model": "modelo-efectivo",
  "basis": "billed",
  "receipt_id": "cargo-123",
  "input_tokens": 120,
  "output_tokens": 30,
  "cost_micro_usd": 900
}
```

El adaptador debe verificar el origen del cargo. El harness confía en esa
carpeta y comprueba estructura, identidad, duplicados y concordancia con los
tokens observados. Importa al pedir el informe y antes de admitir otra ronda.
Conserva una huella del identificador para detectar reutilización. Un conflicto
bloquea la admisión. Las integraciones anteriores con `HARNESS_USAGE_FILE`
siguen funcionando. Usa una sola fuente de liquidación por ronda. El TSV
antiguo carece de proveedor, por lo que solo participa en los totales generales.
La plantilla no consulta la factura mensual ni deduce cargos a partir de
precios de catálogo.

## Compilaciones con sccache

Instala [sccache](https://github.com/mozilla/sccache) y crea una carpeta local
privada por proyecto, por ejemplo con `mkdir -p -m 700 "$HOME/.cache/demo-sccache"`.
Usa un entorno sin configuración de almacenamiento remoto. En `init.config.sh` añade

```bash
HARNESS_SCCACHE=1
HARNESS_SCCACHE_DIR="$HOME/.cache/demo-sccache"
HARNESS_SCCACHE_SIZE=1G
```

Usa una ruta propia, sin enlace simbólico y de hasta 85 caracteres para el
socket. Elige un tamaño entero en M o G. El harness configura el intermediario
de Rust, desactiva la compilación incremental de Cargo y configura los
lanzadores C y C++ de CMake. Genera un árbol de CMake nuevo para que lea el
entorno. Si ya hay otro intermediario, el paso falla. Para ver estadísticas
del servidor de esta caché, carga primero las variables del proyecto de confianza.

```bash
source ./init.config.sh
SCCACHE_SERVER_UDS="$HARNESS_SCCACHE_DIR/server.sock" sccache --show-stats
bash scripts/harness team resources
```

El equipo comprueba el espacio del volumen antes de admitir trabajo. La caché
es compartida entre las copias y queda fuera de la limpieza de artefactos.
Desactivar la opción conserva los datos y el servidor existente.
