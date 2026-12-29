# Desarrollar la plantilla

Este documento es para quien cambia el harness, no para quien lo usa.

## Dónde está cada cosa

| Pieza | Dónde |
|---|---|
| Instalador y actualización | `apply-template.sh` |
| Lo que se copia a cada proyecto | `template/` |
| Reglas y roles | `template/AGENTS.md`, `template/CHECKPOINTS.md`, `template/.claude/agents/` |
| Órdenes | `template/scripts/` |
| Equipo de agentes | `template/scripts/agent-team` y los módulos `team-*` que carga |
| Lógica en Python, solo con la biblioteca estándar | `template/lib/harness/` |
| Permisos y guardianes | `template/.claude/settings.json`, `template/.claude/hooks/`, `template/.githooks/` |
| Skills y sus huellas | `template/.claude/skills/`, `skills.lock` |
| Pruebas | `tests/` |
| Evals con agentes reales | `evals/` |
| Decisiones y revisiones | `plans/`, `STATUS.md` |
| Qué trae cada versión | `docs/novedades.md` |

## Principios

- **El estado vive en disco**, no en la conversación.
- **Los agentes se pasan rutas, no contenido.**
- **Se comprueba el resultado, no el camino** (`CHECKPOINTS.md`).
- **Nada depende de un framework.** Los comandos del proyecto están en `init.config.sh`.
- **Una opción nueva va comentada** en `init.config.sh` y su valor por defecto, en el
  código. Así `--upgrade` puede añadirla sin cambiar el comportamiento.
- **Compatible con Bash 3.2** y con las herramientas de macOS.

## Probar

```bash
bash tests/run.sh                     # todas las suites
bash tests/work-branch-test.sh        # una sola
bash tests/delivery-test.sh E21 E22   # casos concretos del equipo
bash tests/run.sh rest 1/2            # la mitad de las suites, sin las entregas
bash tests/run.sh delivery 2/2        # la mitad de los casos de entrega
```

Trabajan en carpetas temporales y simulan herdr, los clientes de IA, las cuotas y los
recibos. No instalan nada, no piden contraseñas y no gastan tokens.

El CI ejecuta lo mismo en Ubuntu y macOS, repartido en trabajos simultáneos, además de:

```bash
shellcheck --severity=warning apply-template.sh template/init.sh template/scripts/* \
  template/.claude/hooks/* template/.githooks/* tests/*.sh
```

Las máquinas del CI no tienen `pnpm` ni lo que haya en tu `~/.local`. Para no descubrirlo
allí, repite las suites sin tus herramientas, con `node` como único añadido:

```bash
limpio="$(mktemp -d)" && mkdir "$limpio/bin" "$limpio/home"
ln -s "$(node -p process.execPath)" "$limpio/bin/node"
env -i HOME="$limpio/home" PATH="$limpio/bin:/usr/bin:/bin" LANG=C.UTF-8 bash tests/run.sh
```

El `grep` y el `sed` de macOS son los de BSD: usa `grep -E` para las alternativas, porque
en un patrón básico `^a$\|^b$` no encuentra nada.

`integration-review-test.sh F05` usa `go test` si está instalado. Con
`HARNESS_REQUIRE_GO=1` falla si no lo está, como en CI.

## Evals: ¿trabajan mejor los agentes?

Las suites prueban los scripts. Las evals comparan dos versiones del harness con las mismas
cinco tareas y un agente real:

```bash
python3 evals/run.py --a main --b HEAD                     # solo enseña el plan
python3 evals/run.py --a main --b HEAD --run --trials 3    # gasta cuota
python3 evals/run.py --task moneda --run -- otro-cliente   # recibe el encargo por stdin
```

Cada sesión empieza en un proyecto nuevo con la spec aprobada y solo los ajustes del proyecto.
El criterio (`check.py`) está fuera de la copia. Se mide lo aceptado, lo dado por hecho sin
estarlo, los rechazos, el tiempo y el coste. Por defecto, cada sesión se corta a los 30 minutos
o a los 3 USD. El agente ejecuta órdenes en tu equipo sin aislamiento adicional, pero
`setup-tools --install` está desactivado: una eval no instala herramientas.

Úsalas al cambiar un rol o una regla, y también para quitar reglas: si nada empeora, sobraban.
Una tarea nueva necesita `task.json`, `repo/`, `solution/` y `check.py`.

## Piloto de actualización

Mide la migración desde una versión publicada y el disco de dos trabajos a la vez:

```bash
TMPDIR="$PWD" python3 tests/pilot.py
```

Necesita el historial completo y Node.js. Prueba el último commit, no los cambios sin
guardar. `simultaneous_peak_kib` es el máximo observado cada medio segundo, así que
puede perder picos breves.

## Antes de publicar un cambio

1. Pasa la suite completa y ShellCheck.
2. Si tocaste una skill, comprueba las huellas: `bash scripts/skills-lock verify`,
   dentro de `template/`.
3. Si añadiste una pieza, inclúyela en la tabla del `README.md` y, si hay que aprender
   a usarla, en `template/docs/guia.md`.
4. Anota en `docs/novedades.md` lo que nota quien usa el harness.
5. Actualiza `STATUS.md` y escribe el plan en `plans/`. El `README.md` explica qué hace
   el harness hoy: el historial no va ahí.
