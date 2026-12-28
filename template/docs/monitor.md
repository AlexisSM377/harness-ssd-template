# Revisar envíos a main desde otro equipo

El observador es opcional. Funciona en Linux o WSL en un clon dedicado y
de confianza, desde su raíz. Necesita Git, Python 3.9 o posterior, un remoto
`origin` de GitHub y `gh` con acceso de lectura a Actions. La otra PC debe
estar encendida. En WSL usa el sistema de archivos de Linux.

## Empezar en lectura

En un proyecto instalado ejecuta lo siguiente.

```bash
bash scripts/harness monitor --fetch --watch 90
```

Para mantener el propio repositorio de la plantilla usa esta variante.

```bash
python3 -I template/lib/harness/monitor.py --fetch --watch 90
```

Sin `--watch` hace una pasada. El intervalo mínimo es 30 segundos. Sin
`--fetch` usa la última referencia local de `origin/main`. Para otro flujo
de CI indica `--workflow pruebas.yml`. Por defecto busca `ci.yml` y envíos
directos a `main`. El proceso sigue la última punta observada. Puede saltarse
commits intermedios si llegan varios envíos entre consultas.

El observador espera una ejecución terminada del SHA exacto. Guarda sus
resultados en `harness-monitor/<sha>/` dentro del directorio Git común.
Los archivos `event.json` y `review.md` identifican el trabajo, el enlace
de CI, pasos fallidos y rutas del último commit. `green` indica que esa CI
pasó. `blocked` pide revisión, por ejemplo ante cancelación, un fallo de
infraestructura o una corrección interrumpida. `patch` indica una propuesta
comprobada localmente. Una fase terminal evita repetir trabajo con el mismo SHA,
incluso al cambiar opciones. Prueba el modo de corrección con otro commit.

## Corrección local con autorización explícita

Cada ejecución de Codex consume la cuota de la cuenta. Para habilitarla
necesitas una sesión local de Codex CLI compatible con `--ignore-user-config`,
`--ephemeral` y `--sandbox workspace-write`. Las opciones siguientes conceden
permiso para enviar contexto al proveedor. Úsalas únicamente en repositorios
aprobados para ese envío. `--allow` limita el parche que se acepta, no las
lecturas del agente. No uses este modo con datos confidenciales o código de
personas sin confianza. Si hay política de modelos del equipo o una variable
`OPENAI_API_KEY` activa, este camino queda bloqueado.

Elige una prueba concreta que sea reproducible sin instalar dependencias.
Crea un ejecutable externo de confianza, por ejemplo `$HOME/bin/verificar-contexto`
para un fallo del selector de la plantilla.

```bash
#!/usr/bin/env bash
set -eu
printf '%s\n' 'tests/context-test.sh' >"$HARNESS_MONITOR_CASE"
exec bash tests/context-test.sh
```

El verificador recibe la copia temporal como directorio de trabajo. Debe
devolver 1 si reproduce la regresión, 0 si pasa y otro código si falta algo.
Puede indicar el identificador público de la prueba en `HARNESS_MONITOR_CASE`.
Evita incluir logs, valores de usuario o secretos. La prueba se ejecuta con
los permisos del usuario, fuera del aislamiento de Codex. Para tareas
sensibles utiliza un usuario o contenedor dedicado, sin claves de publicación.

```bash
chmod +x "$HOME/bin/verificar-contexto"
python3 -I template/lib/harness/monitor.py --fetch --watch 90 \
  --codex --allow template/lib/harness/context.py \
  --check "$HOME/bin/verificar-contexto"
```

- El observador toma un bloqueo por clon, comprueba 3 GiB libres en temporales,
  obtiene el SHA en una copia desechable sin remoto y reproduce el fallo.
- Solo interviene Codex ante un paso de prueba o compilación reconocido y una
  reproducción local. Hay dos intentos como máximo. El verificador dispone de
  cinco minutos por ejecución y el agente de quince. Un parche repetido detiene
  el ciclo. El resultado se limita a 12 archivos y 500 líneas cambiadas.
- La cola conserva el número de intento y el último `candidate.patch` si lo
  hubo. Tras una interrupción, revisa el estado y los procesos. Un trabajo en
  fase `running` pasa a bloqueado al retomar. No se relanza automáticamente.
- Revisa `changes.patch` y confirma que su SHA sigue vigente. En otra rama usa
  `git apply --check` antes de aplicarlo. Ejecuta la suite completa y una revisión
  independiente. El observador carece de paso de publicación, integración o
  modificación de la copia original. No lo combines con otro corregidor automático
  para el mismo fallo.

## Avisos opcionales

Con `--notify discord` configura `HARNESS_DISCORD_WEBHOOK`. Con
`--notify telegram` configura `HARNESS_TELEGRAM_TOKEN` y `HARNESS_TELEGRAM_CHAT`.
Inyecta los secretos desde el entorno del proceso. El aviso incluye solo el
estado de bloqueo o corrección y el enlace al trabajo de GitHub, que identifica
el repositorio. Si el envío falla, consulta la cola. El fallo del aviso no
dispara otra ejecución del agente.
