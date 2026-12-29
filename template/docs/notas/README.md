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

## Vigencia y procedencia

Se pueden añadir estos campos al encabezado de la nota.

```yaml
fecha: 2026-12-28
vigente_hasta: 2027-03-31
fuente: ADR-12 en docs/decisiones.md
sustituye: [limite-anterior]
```

- Sin `vigente_hasta` la nota no caduca. La fecha incluye el día indicado según el reloj local. Las notas caducadas permanecen en disco y quedan fuera del resumen y del índice.
- `sustituye` enumera nombres de notas anteriores, sin carpeta. El contexto de una tarea prioriza la nota nueva y señala el antecedente si ambas aplican. Conserva la referencia original en `fuente` y revisa las contradicciones antes de dar por válida una decisión.
- El selector usa los archivos de Git que coinciden con las rutas previstas, incluidos los nuevos sin ignorar. Filtra las notas antes de recortar la lista de archivos. Prioriza la prueba indicada y los cambios, después las coincidencias por tarea y la fecha.

## Mantenerlas al día

`bash scripts/harness notes` señala las notas caducadas, sustituidas, sin fecha, sin destinatario,
con rutas que ya no existen o cuyo código cambió después de `fecha`. No borra nada. Si la nota
sigue siendo cierta, actualiza `fecha`. Antes de crear una, corrige la que ya trate ese tema.

## Consultar desde la terminal

```bash
bash scripts/harness context pagos implementer --since main --budget 1800
bash scripts/harness context pagos reviewer --failed tests/cobros.py --explain
bash scripts/harness context pagos --symbol cobrar
bash scripts/harness context pagos --all
```

`--since` compara con la base común de la referencia y HEAD. Sin esa opción se priorizan los cambios locales. El equipo pasa automáticamente el commit inicial de la tarea. `--failed` destaca la ruta local indicada y enlaza los requisitos que declaran casos en ese archivo. `--explain` expone el criterio de orden, la fuente de cada nota y las referencias de trazabilidad. Solo el informe real de pruebas puede acreditar esos casos.

`--symbol` busca texto literal dentro de las rutas seleccionadas y devuelve la primera coincidencia por archivo con su número de línea. Muestra hasta tres archivos y omite archivos mayores de 1 MiB. `--all` amplía las coincidencias, las rutas y las notas pertinentes. El contexto se calcula en local sin servicios externos.

`--outline` añade las firmas de los archivos previstos con su línea, sin el cuerpo. En Python usa el analizador del lenguaje. En los demás reconoce declaraciones por línea y puede omitir alguna.

`--budget N` reserva aproximadamente cuatro bytes por token. Limita la información complementaria y conserva los requisitos, las decisiones y las reglas que se incluyeron con `--reglas`. Si lo imprescindible supera el objetivo, avisa. `--budget 0` desactiva el objetivo. No combina `--budget` con `--all`. En equipo se puede ajustar `TEAM_CONTEXT_BUDGET` en `init.config.sh`. Sin ajuste, eco usa 1800 para especificar o implementar y 2400 para revisar. Los demás perfiles conservan el resumen habitual.
