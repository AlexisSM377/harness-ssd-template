---
tags: [harness, obsidian]
---

# Obsidian: memoria del proyecto con pocos tokens

Abre la **raíz del proyecto** como bóveda (`Abrir carpeta como bóveda`). No hace
falta ningún plugin. Los agentes no necesitan que Obsidian esté abierto: leen los
mismos archivos Markdown.

```bash
bash scripts/harness context --obsidian   # una vez: índice y exclusiones
```

Crea `docs/INDICE.md` y, si la bóveda aún no tiene ajustes, excluye de la
búsqueda y del grafo las dependencias y los registros.

## Cómo ahorra tokens

Un agente gasta más leyendo para orientarse que escribiendo. Aquí lee un resumen
y abre solo las líneas que necesita.

| Pieza | Para qué |
|---|---|
| `bash scripts/harness context <feature> [rol]` | Requisitos aprobados, archivos previstos y quién los usa, notas relacionadas y en qué líneas está cada tema de los documentos |
| `docs/INDICE.md` | Features abiertas, notas y documentos con enlaces. Lo regenera `bash scripts/harness context` y no se versiona |
| `docs/notas/` | Lo que costó averiguar, una nota corta por tema. Se muestra solo a quien toca esos archivos ([[docs/notas/README|formato]]) |

En un proyecto de prueba, el paquete del implementer ocupa 2 KB. Los documentos
que su rol y `AGENTS.md` le mandaban abrir sumaban 59 KB. El ahorro real depende de
cuántas de esas líneas necesite después.

Con el equipo de agentes el paquete llega en `.agent-team/contexto.md`. Codex,
OpenCode y Kilo ya cargan `AGENTS.md` solos, así que no se les manda leerlo otra vez.

## Qué ves tú

- **`docs/tablero.base`**: tablas de specs con su estado, notas e informes. Usa el
  complemento básico *Bases* de Obsidian.
- **Grafo**: feature ↔ spec ↔ arquitectura ↔ notas, por los enlaces.
- **Edición directa**: si corriges una nota en Obsidian, el siguiente agente la
  lee corregida. Es la forma más barata de enseñarle algo al equipo.

`.obsidian/` está en `.gitignore`: son ajustes de tu aplicación.

## Enlaces

- Dentro de una spec, a sus hermanos por nombre: `[[design]]`, `[[requirements]]`,
  `[[tasks]]`, `[[traceability]]`.
- A `docs/` desde `specs/<feature>/`: `[[../../docs/architecture|architecture]]`.
- A una spec desde `progress/` o `docs/notas/`: `[[specs/<feature>/requirements|spec]]`.
