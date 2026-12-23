# 051 · Contexto de Git y reintentos sobre `27ab26b`

Esta revisión parte de [27ab26b](https://github.com/AlexisSM377/harness-ssd-template/commit/27ab26b854ab2d1813cce0e1f5ee7fbdf14d76e1).
Las pruebas de entrega usan Git real, proyectos temporales y dobles de
Herdr, clientes de IA, Cargo y pnpm. Los turnos contabilizan reservas.

| Pruebas | Resultado exigido |
|---|---|
| E16-branch y E16-head | Un veto por rama o por `MERGE_HEAD` conserva ambas copias y las dos reservas. Los tres hooks ven el mismo árbol. |
| E16-retained | Un archivo nuevo se conserva y aparece en `cleanup --dry-run`. El mismo candidato espera revisión antes de probar de nuevo. El siguiente intento puede escribir informes fuera del checkout. |
| E10-order-same | Invertir los mismos dos fallos deja cuatro reservas. El filtro conserva la multiplicidad de cada fallo. |
| E10-long y E10-diff | Cambiar el sufijo de un valor largo o el importe de una comparación multilínea permite corregir. Repetir el nuevo valor detiene la siguiente ronda. |
| Operaciones | Un auxiliar de Cargo que crea otro grupo en la misma sesión termina antes de iniciar Vitest. Un proceso ajeno sigue vivo. |
| E17-file y E17-dir | Las dos conversiones limpias se entregan. Los archivos sin seguimiento, ignorados, modificados y los enlaces que interfieren con la conversión bloquean el cierre. |

## Decisiones operativas

El repositorio de hooks tiene referencias privadas y lee los objetos de Git
del original. `team doctor` identifica los hooks. El inventario incluye los
directorios de recuperación anteriores a la actualización, aun si carecen
de metadatos. Los parches y los archivos retenidos son de revisión manual.
La reserva de disco estima el tamaño de la copia y conserva el mínimo de
espacio libre configurado.

El coordinador compara el diagnóstico depurado antes de recortar el
resumen visual. Si falta información para comparar un fallo, pide revisión.
Se conservan el presupuesto y el máximo de correcciones.

La [guía del equipo](../template/docs/team-operations.md) explica cómo
revisar una copia retenida. La [guía de verificación](../template/docs/verification.md)
describe qué procesos pertenecen a cada etapa y cómo tratar los servicios
persistentes.
