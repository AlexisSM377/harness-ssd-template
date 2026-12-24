---
tags: [harness, nota]
---

# Notas del equipo

Lo que costó averiguar y no se ve en el código: por qué se descartó una opción,
un límite de un servicio externo, la causa de un fallo raro. Una nota corta
evita que el siguiente agente gaste los mismos tokens en llegar a lo mismo.

Una nota por archivo, `docs/notas/<tema>.md`:

```markdown
---
resumen: "La pasarela rechaza importes con más de dos decimales"
archivos: [src/pagos/**, src/api/cobros.ts]
features: [pagos]
fecha: 2026-01-31
tags: [nota]
---

Qué pasa, cómo se comprobó y qué hacer. Diez líneas como mucho.
Relacionado: [[specs/pagos/requirements|pagos]].
```

- **`resumen`** es lo único que se lee siempre. Escribe la conclusión, no el tema.
- **`archivos`** o **`features`** deciden a quién se le muestra: `harness context
  <feature>` incluye solo las notas que tocan lo que esa feature va a cambiar.
- Si una nota deja de ser cierta, corrígela o bórrala en el mismo cambio.
- Sin claves, datos personales ni registros copiados.
- Lo que ya dice la spec, el código o `docs/` no necesita nota.
