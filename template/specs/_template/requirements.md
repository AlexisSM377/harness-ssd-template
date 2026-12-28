---
feature: "<feature-name>"
evidence: strict
status: draft        # draft | approved
tags: [harness, spec]
---

# Requisitos — [[<feature-name>]]

> Notación EARS. Cada requisito tiene id único R<n>, inmutable una vez aprobado.
> Ver [[design]] para las decisiones técnicas y [[../../docs/architecture|architecture]]
> para las reglas de arquitectura que la implementación debe respetar.
> Usa el vocabulario y las reglas de [[../../docs/product|product]]. Si la
> feature tiene interfaz, añade un requisito por cada estado de
> [[../../docs/visual-direction|visual-direction]] §6 que le aplique, con el
> texto que verá el usuario. Si un requisito se apoya en un **supuesto** de
> product, márcalo `(supuesto)`.

## Requisitos funcionales

- **R1**: WHEN <disparador> THE SYSTEM SHALL <respuesta observable>
- **R2**: WHILE <estado> THE SYSTEM SHALL <comportamiento>
- **R3**: IF <condición de error> THEN THE SYSTEM SHALL <manejo>
- **R4** (solo con interfaz; bórralo si no aplica): WHILE <la lista> está vacía THE SYSTEM SHALL mostrar "<texto en la voz del producto>" y la acción <primera acción>

## Decisiones que cambian las pruebas

> Antes de preguntar, consulta producto, contratos y decisiones previas. Agrupa
> hasta tres preguntas de alto impacto por ronda. Para dejar una pendiente usa
> `- [ ] D1 (R1) | ¿Pregunta? | pendiente | pendiente`. Al resolverla, escribe
> la respuesta y su fuente, marca la casilla y actualiza el requisito asociado.
> Si no hay decisiones abiertas ni resueltas, se puede eliminar este apartado.

## Fuera de alcance

- ...

## Aprobación

- [ ] Aprobado por humano (fecha: ____-__-__) ← usar YYYY-MM-DD; gate obligatorio antes de implementar
