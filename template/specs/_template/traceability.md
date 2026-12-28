---
feature: "<feature-name>"
status: draft        # draft | approved
tags: [harness, spec]
---

# Trazabilidad — [[<feature-name>]]

| Requisito | Test (archivo::nombre) | Commit (hash + mensaje) |
|---|---|---|
| R1 | pendiente | pendiente |

Usa una fila por requisito. Para varios casos separa las referencias con
`;` dentro de la misma celda. Escribe `archivo::nombre exacto del caso`
y el hash del commit implementado (al menos siete caracteres). La prueba
ya debe estar en Git. El informe de la suite completa debe identificarla.
Consulta [evidencia por caso](../../docs/specs.md#evidencia-por-caso).
Convención de commit: `feat(<scope>): <desc> (R1,R2)`.
El implementer actualiza esta tabla tras cada commit; el reviewer la valida
al aprobar (ver [[../../docs/specs|specs]] y [[../../CHECKPOINTS|CHECKPOINTS]] C5).
