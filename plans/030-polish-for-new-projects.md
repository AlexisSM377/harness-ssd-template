# 030 — Pulido para usar la versión nueva en otros proyectos

Origen: lo que seguía pendiente de los planes 027–029 y del plan integral, y
que se puede hacer en Bash sin binario nuevo. Sin configurar nada, todo
funciona igual que antes.

## Cambios

| Punto | Cambio |
|---|---|
| Actualizar proyectos existentes | `--upgrade` añade al final de `init.config.sh` las opciones que la plantilla incorporó después (por párrafos, con su explicación), vacías o comentadas. No cambia valores del proyecto y no las repite. `--dry-run` solo las lista |
| Instalador con preguntas | `apply-template.sh --preguntar` pide perfil, rutas críticas y controles obligatorios, vuelve a preguntar lo inválido y no acepta caracteres que rompan `init.config.sh` |
| CPU y memoria | `agent-team` no lanza más agentes que núcleos (`AGENT_TEAM_CPUS` para cambiarlo) ni con menos memoria disponible que `MIN_FREE_RAM_MIB` (1024 por defecto; Linux `/proc/meminfo`, macOS `vm_stat`) |
| Presupuesto de rondas | `MAX_FIX_ROUNDS` configura el tope de rondas de corrección (antes fijo en 3). `agent-team report` cuenta las rondas de agente por feature |
| Skills en otros clientes | `skills-lock sync-clients [--check]` copia las skills a `.agents/skills/` (Codex, Gemini CLI, Antigravity). Solo toca sus copias y borra las que sobran. `./init.sh` falla si se quedan atrás, `audit` no avisa de ellas y `agent-team doctor` lo recuerda si hay codex o agy en el equipo |
| Aprobación firmada (R42) | `APPROVERS` en `init.config.sh`: la línea de aprobación tiene que entrar en un commit con firma válida (`%G?` = G) de una de esas identidades. Falla en `spec_ready` e `in_progress` y avisa en `done` |
| Recibos de pruebas | `RESULT_CACHE` (build, test, lint, typecheck). La clave incluye paso, comando, perfil, árbol de `HEAD`, diff y archivos nuevos no ignorados. Nunca en CI, con `full`, con `HARNESS_FRESH=1`, al integrar (agent-team lo pone) ni para el revisor (se borran sus recibos antes de lanzarlo) |

Arreglo encontrado por las pruebas: llamar al paso dentro de `… || return`
hacía que bash ignorase `set -e` y un fallo a mitad de `TEST_CMD` no paraba.

## Pruebas

- `apply-template-test.sh`: `--upgrade` y la configuración (`--dry-run`, sin
  tocar valores, sin repetir), `--preguntar` (inválidos, valores escritos,
  rechazo con `--upgrade`) y recibos (no repite, se invalida con un archivo
  nuevo, `HARNESS_FRESH`, CI, comando distinto, `install` rechazado).
- `agent-team-test.sh`: sin memoria, un núcleo, `MAX_FIX_ROUNDS`, rondas por
  feature en el informe, aviso de `doctor` para codex.
- `hardening-test.sh`: `sync-clients` (copia, no toca lo ajeno, `--check`,
  sobrantes, `init.sh`).
- `feature-gates-test.sh`: aprobación sin commit, sin firma, firmada por otra
  identidad y firmada por la de `APPROVERS` (claves SSH de prueba).

## Sigue fuera

Necesitan decisión humana o un proyecto aparte:

- runtime en Rust, TUI y CLI `harness`;
- OmniRoute y presupuesto en tokens reales (el cliente no los expone);
- hooks propios para Codex, Gemini y OpenCode;
- licencia y releases.
