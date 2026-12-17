# 031 — Comando `harness`, hooks de git para cualquier agente y shellcheck

Origen: lo que quedaba del plan integral y se puede hacer en Bash. El humano
dio permiso para descargar shellcheck.

## Cambios

| Punto | Cambio |
|---|---|
| CLI `harness` (sin Rust) | `scripts/harness` reúne los scripts con nombres cortos: <br>• `status`: features por estado, la siguiente, el equipo y el contexto fijo de las skills; <br>• `check [--fresh]`: `./init.sh` compacto, y con `--fresh` sin recibos; <br>• `doctor`, `team …`, `skills …`, `report`, `hooks`. |
| Vista en vivo (TUI ligera) | `harness watch [segundos]` redibuja `status` hasta Ctrl-C. Fuera de una terminal no borra la pantalla |
| Hooks para cualquier cliente | `.githooks/`: <br>• `pre-commit` bloquea archivos de secretos (respeta `SECRETS_ALLOW`), claves privadas y tokens con forma conocida en lo añadido (sin mostrarlos), y skills que no cuadran con `skills.lock`; <br>• `pre-push` bloquea el push forzado y borrar ramas remotas. <br>Valen con Codex, Gemini, OpenCode, Antigravity o a mano |
| Activarlos | `harness hooks` pone `core.hooksPath=.githooks`. Si ya hay hooks propios no los pisa. `--off` los quita. `./init.sh` avisa si están sin activar. `docs/security.md`: recomendado en `internal` y obligatorio en `public` |
| No saltárselos | El guardián de Claude Code bloquea `--no-verify` en commit, push, merge y rebase, y cualquier cambio de `core.hooksPath` |
| shellcheck | Con shellcheck 0.12 (el del CI): 0 avisos. Corregidos: <br>• dos `grep -q` al final de una tubería con `pipefail` (SC2337): podían dar un falso negativo, incluido al buscar el commit de la aprobación; <br>• una variable sin usar; <br>• un `HOME=` sin comillas. |

## Pruebas

- `apply-template-test.sh`: `harness` (`status` cuenta las features y dice
  cuál sigue, `watch`, `skills`, órdenes inválidas, `help`) y
  `.gitattributes` con LF para el script nuevo.
- `hardening-test.sh`: hooks reales:
  - commit con `.env`, con token y con skill sin registrar: rechazados;
  - commit normal: pasa;
  - push forzado y borrado de rama contra un remoto local: rechazados;
  - aviso de `init.sh`, `--off`, y que no pisa los hooks propios.
- `guard-test.sh`: `--no-verify` y `core.hooksPath`.

## Alcance y evolución

Los comandos Bash y `watch` cubren el uso diario. Una aplicación CLI/TUI
independiente correspondería a otro repositorio. OmniRoute queda fuera del plan.
El [plan 034](034-resiliencia-y-presupuesto.md) añadió presupuestos por ronda
y recibos de consumo a los límites de rondas de esta versión.

La licencia MIT está en `LICENSE`. La publicación de `v2.0.0` consta en `STATUS.md`.
