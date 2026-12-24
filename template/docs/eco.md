# Perfil eco: rápido y con pocos tokens

> Aplica solo si `bash scripts/harness status` dice `perfil eco`. El humano lo
> activa con `bash scripts/harness profile eco`. Lee tu rol y vuelve al trabajo.

Eco quita repeticiones. La spec aprobada, el TDD, la revisión y las pruebas
completas al integrar siguen siendo obligatorias.

| Momento | Qué se ejecuta |
|---|---|
| Mientras escribes | Solo el test del requisito en curso |
| Duda de tipos, lint o build | `bash scripts/harness check --no-tests` |
| Entrega | `bash scripts/harness check --delivery`, una vez. Prueba lo afectado |
| Revisión | La misma orden. Reutiliza el resultado si el código es idéntico |
| Integración y CI | Todo, sin reutilizar nada. Aquí corre también la auditoría |

Si un cambio toca `CRITICAL_PATHS`, esa comprobación sube sola a `full`.

## Leader

- Lanza `explorer` solo si la spec no permite saber qué archivos tocar.
- Un implementer y un reviewer por feature. Agrupa los requisitos que tocan
  los mismos archivos en un solo encargo.
- Oriéntate con `bash scripts/harness context`, sin abrir `feature_list.json` ni
  el historial enteros. Da rutas y R-ids, no copies contenido. No releas los informes enteros.
- Si integras a mano, ejecuta `bash scripts/harness check --fresh`.

## Implementer

- Lee `bash scripts/harness context <feature>` y los archivos que vas a tocar.
  Nada más: ese resumen ya trae los requisitos y las notas.
- Escribe la solución completa más pequeña (`.claude/skills/ponytail/SKILL.md`).
- Por requisito: el test falla, escribes el mínimo y pasa. No ejecutes la
  suite entre requisitos.
- Haz una comprobación `--delivery` al final. Si falla, corrige y repite solo
  el test que falló antes de volver a lanzarla.
- Informe de 15 líneas como mucho: archivos, R-ids, resultado y pendientes.

## Reviewer

- Empieza por el diff contra la base. Abre otro archivo solo si el diff lo pide.
- Si la salida dice `pruebas ejecutadas ahora 0`, el resultado es el del
  implementer con ese mismo código. Anótalo así en tu informe.
- Usa `bash scripts/harness check --fresh` si algo no cuadra: un test que no
  comprueba lo que dice, una dependencia compartida o un resultado raro.
- Junta todos los motivos de rechazo en una sola vuelta.

## Qué más ahorra

- `IMPACT_TEST_CMD` con `docs/test-impact.tsv` (`docs/team-operations.md`), o
  `FRONTEND_TEST_CMD` y `BACKEND_TEST_CMD` (`docs/verification.md`): sin uno de
  los dos, la entrega ejecuta la suite completa una vez.
- Sin equipo, la comparación parte de `HEAD`: tras hacer commit, la entrega
  ejecuta la suite completa una vez y el revisor la reutiliza. Para contar
  también los commits de tu rama, antepone `TEST_IMPACT_BASE=main` a la orden.
- `EXTERNAL_INPUT_CHECKS="test"` si las pruebas dependen de una base de datos,
  de `.env` o de la red: así no se reutiliza un resultado que pudo cambiar.
- `RESULT_CACHE=""` desactiva la reutilización y conserva lo demás.
