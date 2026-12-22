# 049 · Publicación y diagnóstico sobre `a3e7911`

La revisión parte de [a3e7911](https://github.com/AlexisSM377/harness-ssd-template/commit/a3e7911d18498da82caa710eb0cd5686114d7af6).
Las pruebas usan repositorios locales, procesos reales y dobles de
Herdr, los clientes de IA y los lanzadores Cargo y pnpm.

| Pruebas | Resultado exigido |
|---|---|
| E14-ignored | Si aparece un archivo ignorado al publicar, se conserva su contenido. Tras apartarlo, se puede reintentar con la misma revisión. |
| E15 y E15-run | Un commit externo antes de publicar frena ambas rutas. El reintento vuelve a probar la combinación. El árbol del commit y el del índice coinciden con el último árbol probado. El historial registra una entrega y se mantienen dos reservas. |
| E16 | Los cambios preparados antes de integrar evitan ejecutar la suite. Los que aparecen después también bloquean el cierre. Se conserva el índice ajeno y se puede pausar o reintentar. Se comprueban además los vetos de los hooks de fusión y mensaje. |
| A20 y A20-run | Un rechazo fuera de una lista contradice la cabecera. Las dos rutas esperan la aclaración del informe. El lector sigue ignorando el rechazo dentro del ejemplo. |
| E10 | `PASS` con color, `PASSED` de pytest y una ruta con `error` dejan dos reservas. Un `FAIL` rojo sí permite corregir. El registro local mantiene los códigos ANSI. |
| E10-stages y operaciones | El auxiliar de Cargo intenta escribir 2 MiB tras 0,8 s. Vitest tarda 1,6 s. Se exige que el archivo no aparezca, que el proceso ajeno continúe y que el informe combinado sea válido. |

## Publicación de código

La rama candidata contiene los cambios revisados y los archivos de
coordinación. `git commit-tree` fija el árbol comprobado y los dos padres.
La prueba de carrera intercepta la operación que publica el resultado,
ahora `git update-ref --stdin`. La transacción compara el valor anterior
de `HEAD` y se comprueba la rama activa antes de actualizar archivos.

El índice se prepara bajo su bloqueo exclusivo. `git read-tree -m -u`
comprueba las rutas locales al pasar entre los dos árboles. El cierre
propio se retira solo cuando se puede verificar su identidad. Ante un
corte entre la actualización de los archivos, la referencia y el índice,
se conserva la información de entrega para la conciliación.

Consulta la [guía del equipo](../template/docs/team-operations.md) para
reintentar la integración y la [guía de verificación](../template/docs/verification.md)
para los adaptadores. Las reservas son simuladas y el límite de disco
se sigue comprobando por muestreo.
