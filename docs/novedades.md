# Novedades

## En revisión, sin publicar

- La selección de contexto prioriza cambios y notas pertinentes, con presupuesto
  por rol y búsqueda de símbolos.
- Las specs nuevas vinculan requisitos, decisiones, commits e informes de casos.
  Consulta la [migración de evidencia](../template/docs/specs.md#evidencia-por-caso).
- Se pueden habilitar [pruebas por módulos, recibos ampliados, comparación de skills
  y restricciones de envío](../template/docs/contexto-y-control.md).
- El equipo incorpora reservas por volumen y [retirada optativa de salidas
  desechables](../template/docs/resources.md). Se puede comparar HTML estático
  con referencias aprobadas mediante [Playwright local](../template/docs/visual.md).
- El [observador opcional](../template/docs/monitor.md) sigue el estado de CI por
  commit. Las correcciones requieren configuración expresa y quedan en un parche.
- **El control de recursos viene activo** (`HARNESS_RESOURCE_PROFILE=auto`), también al
  actualizar un proyecto que no lo tenga definido. Con `off` se desactiva. Un cambio de
  carga del equipo no obliga a repetir lo que ya pasó. Consulta los
  [recursos](../template/docs/resources.md).
- El buscador propone skills desde 40/100 y explica las que quedan entre 40 y 59.
- Skill `harness-app-check`: el implementer y el reviewer arrancan la aplicación si cambia
  algo visible. La primera vez se guarda en `docs/arranque.md` cómo se hace.
- El reviewer intenta refutar el informe ejecutándolo y anota lo que no comprobó y lo más
  difícil de deshacer. El leader propone una regla si le corriges dos veces lo mismo.
- Evals: `evals/run.py` compara dos versiones del harness con cinco tareas y un agente real.
- `harness check` funciona dentro del sandbox de Claude Code: antes no podía reservar plaza
  en `~/.harness-workloads` y había que repetirlo fuera.
- Una tarea sola usa casi todas las CPU libres, en vez de cuatro como máximo, y un paso
  recién terminado ya no frena al siguiente. Otra copia puede entrar mientras tanto.
- Un aviso de escritorio dice cuándo el agente espera un permiso. Consultar
  `harness profile` ya no lo pide. Cambiar el perfil, sí.
- El revisor clasifica cada rechazo y `harness report` agrupa las causas.
- `harness notes` señala notas caducadas, huérfanas o anteriores a su código.
- `harness context <feature> --outline` añade las firmas de los archivos previstos.
- Sin equipo, el leader también se detiene al llegar a `MAX_FIX_ROUNDS` correcciones y
  enseña qué se intentó. `progress/current.md` guarda el último error, lo ya intentado y el
  siguiente paso, para retomar una sesión cortada.
- Las partes de entrega de la plantilla se equilibran según tiempos históricos.

## v2.2.0 (24 de diciembre de 2026)

Desde la `v2.1.0`. Cómo pasar a ella: [actualizar.md](actualizar.md).

### Empezar es más fácil

- `harness setup` detecta cómo se instala, compila y prueba el proyecto, ejecuta cada
  comando y guarda los que funcionan. Con frontend y backend en carpetas, une sus pruebas
  y además las separa.
- El instalador pregunta el perfil y si quieres OmniRoute (`--preguntar`).
- README nuevo y una guía con cada herramienta: `docs/guia.md` en tu proyecto.

### Menos esperas y menos tokens

- Perfil `eco`: prueba lo afectado por el cambio y reutiliza los resultados del mismo
  código. La suite completa se ejecuta al integrar y al pasar a `main`.
- Las instrucciones que cada agente carga siempre ocupan menos de la mitad.
- `harness context` da los requisitos, archivos y líneas de una tarea, sin abrir
  documentos enteros. Las notas de `docs/notas/` llegan a quien toca esos archivos, y se
  pueden escribir desde Obsidian.
- Los diagramas para personas se hacen cuando los pides, no al cerrar cada feature.
- Skills `ponytail`, `observability-and-instrumentation` y `shipping-and-launch`.

Medido con la misma feature pequeña de principio a fin, dos veces por versión: un 38 % menos
de tokens que la versión anterior, y el mismo tiempo. Detalle en el
[plan 059](../plans/059-arranque-contexto-y-version.md#medición-con-un-modelo-real).

### Más agentes

- Antigravity por suscripción, Kilo Code y hasta tres OpenCode a la vez, además de Claude
  Code y Codex.
- El equipo comprueba la cuota, elige el modelo según la tarea y vigila memoria y disco.
- OmniRoute es opcional, viene apagado y solo se usa desde Kilo.

### Más seguro

- Se trabaja en una rama de prueba. A `main` solo se llega con `harness publish`, que
  ejecuta todo y necesita tu autorización.
- `harness protect` pone la misma protección en GitHub, si se lo pides.
- No se crean imágenes ni archivos de despliegue hasta que lo pidas.
- Las pruebas obligatorias se acreditan con un informe caso por caso (TAP, JUnit, Jest,
  TRX o Go JSON), no con un número.
- La integración del equipo prueba el resultado exacto que se guarda, y recupera los
  trabajos cortados a medias sin repetirlos.
