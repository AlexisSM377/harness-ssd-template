# 029 — Skills según el stack y ahorro de tokens

Origen: "Harness SDD 2.0 · Anexo de skills y ahorro de tokens" (H2, H6, H8–H10,
R81–R88), más la petición del humano: que las skills se propongan **según el
stack y la arquitectura de cada proyecto** para ahorrar tokens y obtener menos
código, más limpio y correcto a la primera. No son skills fijas de un framework.

## Cambios

| Punto | Cambio |
|---|---|
| H2 cambio mínimo | Skill propia `harness-cambio-minimo` (≈425 tokens al usarla). El implementer la sigue en defectos y cambios pequeños. No lanza agentes extra ni `/simplify` y da la ruta de lo que cambió en vez de copiarlo. El reviewer añade "Alcance del diff": cada archivo tiene motivo y un parche corto no puede quitar validaciones ni contrato (R87) |
| H8 por stack | `harness-stack-skills` trata la eficiencia como necesidad transversal. Propone: <br>• la guía o el MCP oficial del framework y versión detectados; <br>• reglas `.claude/rules/<módulo>.md` con `paths:` sacadas de `docs/architecture.md`; <br>• activación manual para skills grandes o raras; <br>• filtros de salida como herramienta opcional, con un solo filtro por comando. <br>El perfil tiene una sección "Ahorro y velocidad" con el coste en contexto y cómo comprobarlo. Las skills de "respuesta breve" no se proponen: son personales |
| H8 revisión | Criterio 6 de revisión: coste en contexto. Entre dos equivalentes gana la más corta y estrecha, y más de ~3000 tokens exige un motivo |
| H8/H10, R81–R83 | `skills-lock audit`: <br>• por skill, alcance (proyecto/personal), cliente (Claude, Codex, Gemini, agy, OpenCode), carga (auto/manual) y tokens aproximados fijos y al usar; <br>• contexto fijo total; <br>• `COLISIÓN` si dos copias del mismo nombre difieren, `AVISO` si son idénticas. <br>Solo lee: nunca escribe en `~` y funciona sin `HOME` |
| H9, R88 | `agent-team report` muestra los intentos de integrar por feature y aclara que la salida está en KiB de logs locales, no en tokens, y que el coste de una feature son todas sus rondas |
| H6, R85/R86 | Ya cubierto por `HARNESS_COMPACT=1` (plan 027/028): el log completo queda en local y el código de salida no cambia. RTK no se instala: se documenta como opcional y sin apilar |

## Pruebas

- `tests/hardening-test.sh`: `audit` detecta una colisión entre el proyecto y un
  `HOME` falso, marca la skill personal manual con coste fijo 0, avisa de las
  copias idénticas y funciona sin `HOME`. El perfil personal queda idéntico
  (contenido y permisos).
- `tests/agent-team-test.sh`: el informe muestra los intentos por feature y la
  aclaración de unidades.

## Fuera de esta fase

- Medir los tokens reales por tarea: el cliente no los expone a los scripts.
  Se comparan sesiones con `/context` y `/usage`, como dice el anexo §7.
- Adaptadores de skills por cliente (copias en `.agents/skills/`).
- Instalar RTK o skills de terceros concretas: se proponen por proyecto y el
  humano las aprueba.
