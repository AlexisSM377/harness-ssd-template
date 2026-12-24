---
name: docs-readme-sync
description: Keep the tables of README.md and docs/mapa.md in sync when files move or new top-level pieces are added. Use when a file listed in either one is renamed, moved, or removed.
---

# docs-readme-sync

Cuando un archivo o carpeta de las tablas de `README.md` o de `docs/mapa.md` cambia
de ruta, se renombra o se elimina:

1. Busca todas las referencias a la ruta vieja:
   `grep -rn "<ruta-vieja>" README.md AGENTS.md docs .claude`
2. Actualiza cada fila afectada con la ruta nueva.
3. Si es una pieza nueva, añade una fila en vez de sobrescribir otra. En `AGENTS.md` §2
   va solo si los agentes la necesitan en casi todas las tareas: se carga en cada sesión.
4. No toques el resto de la tabla ni reordenes filas no afectadas.
