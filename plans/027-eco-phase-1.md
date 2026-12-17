# 027 — Eco, fase 1: proteger la máquina, no repetir trabajo y medir

Origen: auditoría estática "Harness SDD 2.0 Full Eco" (hallazgos A01–A04) sobre
`8a1fce3`. Cada hallazgo se comprobó primero en el código. De la propuesta se
toma solo lo que cabe en Bash, sin binario nuevo y sin cambiar el
comportamiento de los proyectos que no lo activen.

## Cambios

| Hallazgo | Problema verificado | Cambio |
|---|---|---|
| A02 (P0) | `drop_copy` borraba el estado aunque herdr no pudiera retirar la copia: la copia y su rama quedaban huérfanas, sin registro | El estado pasa a `.agent-team/cleanup/<feature>` con el motivo. `status`, `init.sh` y el nuevo `agent-team cleanup` lo muestran. `cleanup` reintenta con herdr y, si no, con `git worktree remove` sin forzar. Borra la rama solo con `-d` (ya unida) |
| A04 (P1) | Al integrar con la base avanzada, `cmd_integrate` instalaba (`run_install`, con el fallo ignorado) y justo después `init.sh` volvía a instalar | Se quita la llamada. Instala `init.sh`, una vez por candidato |
| A03 (P0) | Con `TEST_CMD` vacío, `init.sh` termina en verde | Nueva `REQUIRED_CHECKS` en `init.config.sh` (install build test lint typecheck format audit). Vacía, todo sigue igual pero el resumen dice `Verde sin: …`. Con un control dentro, su comando vacío hace fallar `init.sh` |
| A01 (P0) | El paralelismo solo cuenta features, no el disco | Antes de crear una copia, `plan_lines` comprueba el disco libre (`MIN_FREE_DISK_MIB`, 2048 por defecto; `AGENT_TEAM_MIN_FREE_MIB` en el entorno; 0 lo desactiva). Si no llega, la feature queda en espera con el motivo |
| Medición (P0 de la hoja de ruta) | No había datos para decidir qué optimizar | `.agent-team/metrics.tsv` anota fase, feature, agente, segundos, código, bytes de salida y disco libre al instalar y al integrar. `agent-team report` lo resume y avisa si una feature instaló más de una vez |
| Tokens (P2 de la hoja de ruta) | La salida completa de build y tests llega al modelo | `HARNESS_COMPACT=1 ./init.sh` manda la salida de cada paso a `.harness-logs/<paso>.log` (se ignora a sí misma en git) y muestra el resumen, más las líneas de error y el final si falla. Conserva `set -e` dentro del comando. `agent-team` lo usa al integrar, y el encargo del implementer lo pide |

## Pruebas

- `tests/agent-team-test.sh`: disco insuficiente (plan y start). Una instalación
  al crear la copia más una por prueba de integración, incluida la integración
  con la base avanzada (`e`); con el código anterior esta comprobación falla.
  Copia que herdr no puede borrar: queda anotada, `cleanup` se niega con
  archivos sin guardar y la borra cuando está limpia. `report`.
- `tests/apply-template-test.sh`: `Verde sin`, `REQUIRED_CHECKS` (falla, pasa
  con comando, nombre desconocido y `--harness-only`), modo compacto (código y
  líneas, línea de error, log completo, fallo a mitad de comando).

## Fuera de esta fase (decisión humana)

Licencia del repositorio y de las skills de terceros, versionado y releases,
perfiles Lite/Standard/Full, runtime en Rust con TUI, caché de resultados de
tests, presupuesto de tokens y OmniRoute.
