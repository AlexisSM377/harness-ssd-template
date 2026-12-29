# Contexto, verificación y consumo

Usa estos ejemplos en un proyecto instalado. Cambia `pagos` por una feature real.
Puedes seguir con el perfil actual. En un proyecto anterior prueba primero la
actualización en una rama y revisa los archivos `.harness-new` antes de activar
opciones. Para mantener esta plantilla, consulta [el observador](monitor.md).

## Qué recibe el agente

```bash
bash scripts/harness context pagos implementer --since main --budget 1800 --explain
bash scripts/harness context pagos reviewer --failed tests/pagos.py --symbol cobrar
bash scripts/harness context pagos reviewer --all
```

Con `--outline` añade las firmas de los archivos previstos y su línea, sin el cuerpo.

El selector cruza rutas de la tarea, cambios locales, notas, símbolos y
trazabilidad. Si hay un grafo aprovechable puede añadir consumidores. La prueba
indicada y los cambios tienen prioridad sobre la lista alfabética. Las
[notas](notas/README.md) admiten comodines, vigencia y sustituciones.

`--budget` calcula una aproximación de bytes UTF-8 divididos entre cuatro.
Las reglas y los requisitos obligatorios pueden excederla. `--all` amplía lo
omitido. El coordinador usa por defecto objetivos de 1800 para implementación
y 2400 para revisión en `eco`. Permite fijar `TEAM_CONTEXT_BUDGET` en
`init.config.sh` para cualquier perfil. Cero quita el objetivo. Comprueba el
consumo real con los recibos del cliente. Repetir un prefijo en el resumen
local nunca demuestra un acierto en la caché del proveedor.

## Qué se vuelve a probar

Mantén `TEST_CMD` como suite completa. El modo por módulos es opcional. Para
un proyecto de ejemplo que ya usa pytest, crea `docs/test-modules.json`.

```json
{
  "precios": {"paths":["src/precios"],"tests":["tests/precios.py"],"depends_on":[]},
  "caja": {"paths":["src/caja"],"tests":["tests/caja.py"],"depends_on":["precios"]},
  "catalogo": {"paths":["src/catalogo"],"tests":["tests/catalogo.py"],"depends_on":[]}
}
```

Usa las opciones correspondientes en `init.config.sh`. Adapta el comando
al ejecutor del proyecto. Recibirá las rutas seleccionadas como argumentos
separados y debe producir el mismo formato de informe que la suite completa.

```bash
TEST_MODULES=1
TEST_REPORT_FORMAT=junit
IMPACT_TEST_CMD='python3 -m pytest --junitxml="$HARNESS_TEST_REPORT"'
RECEIPT_TOOLS="python3"
RECEIPT_FILES="config/entorno-de-prueba.txt"
```

Al cambiar precios, `bash scripts/harness check --brief` incluye caja y sus
consumidores transitivos. El mapa sustituye la selección por áreas y TSV
mientras está activo. Si se proporciona `graphify-out/graph.json` debe tener
`built_at_commit` en la base o en HEAD, nodos con `source_file` y aristas de
consumidor a dependencia. El grafo solo amplía el mapa. Una cobertura incierta,
una referencia ambigua, archivos ausentes, configuración relevante o rutas
críticas fuerzan la suite completa. Verifica el mapa al cambiar dependencias.

El recibo incluye metadatos de los ejecutables detectados y declarados.
`RECEIPT_FILES` admite un archivo regular por línea, relativo al proyecto,
de hasta 16 MiB, cuyo contenido se resume con SHA-256. Omite esta variable
si no hay entradas adicionales. Una entrada ausente impide reutilizar el
resultado. Para servicios, bases de datos o secretos que cambian fuera de Git
usa `EXTERNAL_INPUT_CHECKS="test"`. Los recibos anteriores se regeneran.

Para cerrar usa `bash scripts/harness check --fresh`. Consulta las
[reglas de evidencia por caso](specs.md#evidencia-por-caso). Un resultado
parcial sirve para iterar. La integración ejecuta la suite completa. Para CPU,
RAM, espacio y compilaciones consulta [recursos](resources.md). Para pantallas
puedes añadir la [comparación visual local](visual.md).

## Qué falla más

El revisor escribe `Causa:` en cada rechazo. `agent-team` la anota al corregir. Sin equipo, el
leader usa `bash scripts/harness reject <feature>`. `bash scripts/harness report` agrupa las causas
y dice qué pieza conviene mejorar. El registro es local (`.agent-team/rejections.tsv`).
`bash scripts/harness notes` señala las notas caducadas o anteriores a su código.

## Skills del equipo y personales

```bash
bash scripts/harness skills verify
bash scripts/harness skills audit
bash scripts/harness skills explain pagos implementer codex
bash scripts/harness skills compare mediciones.jsonl
```

Mantén en el proyecto las guías necesarias para reproducir la entrega, fijadas
en `.claude/skills/skills.lock` y sincronizadas con `skills sync-clients`.
Las preferencias personales quedan en tu directorio de usuario. El inventario
incluye las rutas de OpenCode y Kilo. La visibilidad estimada puede variar
con la configuración de cada cliente.

`explain` propone hasta dos guías según tarea, rol y disponibilidad. Una
colisión de contenido bloquea la recomendación. Para saber qué se solicitó y
cargó, pasa como último argumento un recibo local del adaptador. Sin datos del
cliente el estado queda como desconocido. Ejemplo de formato.

```json
{"feature":"pagos","role":"implementer","client":"codex","requested":["ponytail"],"loaded":[]}
```

Para comparar una tarea sin la guía (A) y con ella (B), guarda un objeto por
línea, contando todos los intentos de esa variante. Ejemplo de datos ficticios.

```jsonl
{"client":"codex","model":"modelo","profile":"eco","skill":"ponytail","task":"pagos","base":"rev1","trial":"1","variant":"A","tokens":5000,"seconds":60,"accepted":true,"retries":0}
{"client":"codex","model":"modelo","profile":"eco","skill":"ponytail","task":"pagos","base":"rev1","trial":"1","variant":"B","tokens":4500,"seconds":70,"accepted":true,"retries":1}
```

Mide varias tareas equivalentes. `compare` rechaza pares incompletos y calcula
aceptación, tokens por entrega aceptada, tiempo mediano y reintentos. No activa
guías ni cambia preferencias del usuario.

## Política de envío y coste

Conserva los [modelos del equipo](providers.md). Si quieres limitar las rutas,
crea `docs/team-policy.json` en la copia del coordinador. Sustituye
`modelo-elegido` por un identificador explícito configurado en `docs/team-models.json`.

```json
{
  "default": "private",
  "features": {"catalogo": "public"},
  "max_round_micro_usd": 0,
  "routes": {
    "codex": {"modelo-elegido": {"classes":["private","public"],"round_micro_usd":0}},
    "kilo": {"omniroute/auto": {"classes":["public"],"round_micro_usd":0}}
  }
}
```

Previsualiza con `bash scripts/harness team model pagos implementer codex`.
Una política presente requiere coincidencia de cliente, modelo, clase y tope.
Las rutas Kilo, OmniRoute y OpenRouter quedan excluidas para datos privados.
Una ruta directa autorizada sí puede enviar código a su proveedor. Revisa
también la configuración real del cliente. Este filtro actúa en el coordinador
y no controla programas iniciados fuera del harness.

El tope está en millonésimas de dólar por ronda. Los costes de la política
son declaraciones del equipo. Un cero solo corresponde si has verificado que
la ruta está incluida. Revisa las cuotas y la conciliación reales. Cuando hay
historial comparable, el selector prioriza la tasa de éxito y después el coste
registrado por éxito, los tokens y el tiempo. Sin política se mantiene el uso
habitual del equipo.
